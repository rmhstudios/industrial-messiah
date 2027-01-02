//! Hardware rays on Apple chips. Godot 4.8 traces only with Vulkan, but hands out its own Metal device, queue and
//! textures. So the acceleration structures are built and the rays traced here, on that same queue, and Godot's
//! passes go on with the result. See "On a Mac" in docs/rendering/ray-tracing.md. Elsewhere `open` answers null.
use godot::prelude::*;

#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct MacRays {
    gpu: gpu::Gpu,
}
#[godot_api]
impl MacRays {
    /// The engine's own Metal device, from RenderingDevice.get_driver_resource.
    #[func]
    fn can(device: i64) -> bool {
        gpu::can(device as usize)
    }
    #[func]
    fn open(device: i64, queue: i64) -> Option<Gd<Self>> {
        match gpu::Gpu::open(device as usize, queue as usize) {
            Ok(gpu) => Some(Gd::from_object(Self { gpu })),
            Err(e) => {
                godot_error!("Metal rays: {e}");
                None
            }
        }
    }
    /// All meshes in shared buffers. geos: for each mesh how many parts, then first index and index count of each part.
    #[func]
    fn load(
        &mut self,
        pos: PackedByteArray,
        nrm: PackedByteArray,
        idx: PackedByteArray,
        mats: PackedByteArray,
        geos: PackedInt32Array,
        most: i64,
    ) -> GString {
        said(self.gpu.load(
            pos.as_slice(),
            nrm.as_slice(),
            idx.as_slice(),
            mats.as_slice(),
            geos.as_slice(),
            most as usize,
        ))
    }
    /// at: twelve floats for every instance, x y z axis and origin. ids: mesh, first material, mask. tex: depth, normals, light out, reflections out.
    #[func]
    fn trace(
        &mut self,
        cfg: PackedByteArray,
        at: PackedFloat32Array,
        ids: PackedInt32Array,
        tex: PackedInt64Array,
        size: Vector2i,
    ) -> GString {
        said(self.gpu.trace(
            cfg.as_slice(),
            at.as_slice(),
            ids.as_slice(),
            tex.as_slice(),
            size.x as usize,
            size.y as usize,
        ))
    }
    /// How long the graphics chip took for the last finished trace, in milliseconds.
    #[func]
    fn ms(&self) -> f64 {
        self.gpu.ms()
    }
}
/// Empty when all is well.
fn said(r: Result<(), String>) -> GString {
    GString::from(r.err().unwrap_or_default().as_str())
}

#[cfg(not(target_os = "macos"))]
mod gpu {
    pub enum Gpu {}
    pub fn can(_: usize) -> bool {
        false
    }
    impl Gpu {
        pub fn open(_: usize, _: usize) -> Result<Self, String> {
            Err("only on a Mac".into())
        }
        pub fn load(&mut self, _: &[u8], _: &[u8], _: &[u8], _: &[u8], _: &[i32], _: usize) -> Result<(), String> {
            match *self {}
        }
        pub fn trace(&mut self, _: &[u8], _: &[f32], _: &[i32], _: &[i64], _: usize, _: usize) -> Result<(), String> {
            match *self {}
        }
        pub fn ms(&self) -> f64 {
            match *self {}
        }
    }
}

#[cfg(target_os = "macos")]
mod gpu {
    use objc2::{rc::Retained, runtime::ProtocolObject as P, Message};
    use objc2_foundation::{NSArray, NSString};
    use objc2_metal::*;
    use std::ptr::NonNull;

    use crate::tree::{grow, invert, moved, plant, Bounds, NOTHING};

    type R<T> = Retained<P<T>>;
    type Blas = R<dyn MTLAccelerationStructure>;
    const FRAMES: usize = 4; // more than Godot keeps in flight
    const PATIENCE: usize = 6; // passes in a row that may run out of time. One hang takes all that are in flight with it
    const CODE: &str = include_str!("mac_rays.metal");

    /// What our own tree needs instead of `blas` and `scene`.
    #[derive(Default)]
    struct Soft {
        bufs: Vec<R<dyn MTLBuffer>>, // nodes, faces, roots, positions
        bounds: Vec<Bounds>,         // of each mesh
    }

    pub struct Gpu {
        soft: Option<Soft>,
        dev: R<dyn MTLDevice>,
        queue: R<dyn MTLCommandQueue>,
        pipe: R<dyn MTLComputePipelineState>,
        event: R<dyn MTLEvent>,
        tick: u64,
        bufs: Vec<R<dyn MTLBuffer>>, // normals, indices, materials
        blas: Vec<Blas>,
        all: Option<Retained<NSArray<P<dyn MTLAccelerationStructure>>>>,
        scene: Option<Blas>,
        scratch: Option<R<dyn MTLBuffer>>,
        placed: Vec<R<dyn MTLBuffer>>, // one per frame in flight
        sent: Vec<Option<R<dyn MTLCommandBuffer>>>,
        most: usize,
        frame: usize,
        ms: f64,
        late: usize,
    }

    /// Godot keeps owning it, we only hold on to it.
    fn borrow<T: ?Sized>(p: usize) -> Result<Retained<P<T>>, String>
    where
        P<T>: Message,
    {
        // SAFETY: the number comes from Godot's Metal driver, which documents it as a live object of exactly this kind.
        unsafe { Retained::retain(p as *mut P<T>) }.ok_or_else(|| "the engine gave no Metal object".into())
    }
    /// Lets a Mac without ray tracing use our own tree. Slow, for tests.
    fn soft() -> bool {
        std::env::var_os("MAC_RAYS_SOFT").is_some()
    }
    pub fn can(device: usize) -> bool {
        soft() || borrow::<dyn MTLDevice>(device).is_ok_and(|d| d.supportsRaytracing())
    }
    fn some<T>(x: Option<T>, what: &str) -> Result<T, String> {
        x.ok_or_else(|| format!("no room for {what}"))
    }
    fn bytes<T>(v: &[T]) -> &[u8] {
        // SAFETY: only used for plain numbers without gaps.
        unsafe { std::slice::from_raw_parts(v.as_ptr() as *const u8, size_of_val(v)) }
    }
    fn round(n: usize) -> usize {
        n.div_ceil(256) * 256
    }

    impl Gpu {
        pub fn open(device: usize, queue: usize) -> Result<Self, String> {
            let dev = borrow::<dyn MTLDevice>(device)?;
            let queue = borrow::<dyn MTLCommandQueue>(queue)?;
            let soft = soft().then(Soft::default);
            if soft.is_none() && !dev.supportsRaytracing() {
                return Err("this chip cannot trace".into());
            }
            let opt = MTLCompileOptions::new();
            opt.setLanguageVersion(MTLLanguageVersion::Version3_0);
            let lib = dev
                .newLibraryWithSource_options_error(
                    &NSString::from_str(&format!("{}{CODE}", if soft.is_some() { "#define SOFT\n" } else { "" })),
                    Some(&opt),
                )
                .map_err(|e| e.localizedDescription().to_string())?;
            let f = some(lib.newFunctionWithName(&NSString::from_str("trace")), "the shader")?;
            let pipe =
                dev.newComputePipelineStateWithFunction_error(&f).map_err(|e| e.localizedDescription().to_string())?;
            let event = some(dev.newEvent(), "an event")?;
            Ok(Self {
                soft,
                dev,
                queue,
                pipe,
                event,
                tick: 0,
                bufs: vec![],
                blas: vec![],
                all: None,
                scene: None,
                scratch: None,
                placed: vec![],
                sent: vec![None; FRAMES],
                most: 0,
                frame: 0,
                ms: 0.0,
                late: 0,
            })
        }
        fn buffer(&self, b: &[u8]) -> Result<R<dyn MTLBuffer>, String> {
            let p = NonNull::new(b.as_ptr() as *mut _).filter(|_| !b.is_empty()).ok_or("an empty mesh list")?;
            // SAFETY: Metal copies b.len() bytes from a slice that long.
            some(
                unsafe {
                    self.dev.newBufferWithBytes_length_options(p, b.len(), MTLResourceOptions::StorageModeShared)
                },
                "meshes",
            )
        }
        fn private(&self, n: usize) -> Result<R<dyn MTLBuffer>, String> {
            some(self.dev.newBufferWithLength_options(n.max(256), MTLResourceOptions::StorageModePrivate), "building")
        }

        pub fn load(
            &mut self,
            pos: &[u8],
            nrm: &[u8],
            idx: &[u8],
            mats: &[u8],
            geos: &[i32],
            most: usize,
        ) -> Result<(), String> {
            let (vb, ib) = (self.buffer(pos)?, self.buffer(idx)?);
            self.most = most;
            self.placed = (0..FRAMES)
                .map(|_| {
                    some(
                        self.dev.newBufferWithLength_options(
                            most * size_of::<MTLAccelerationStructureUserIDInstanceDescriptor>(),
                            MTLResourceOptions::StorageModeShared,
                        ),
                        "the scene",
                    )
                })
                .collect::<Result<_, _>>()?;
            if self.soft.is_some() {
                self.soft = Some(self.grow_trees(pos, idx, geos, vb)?);
                self.bufs = vec![self.buffer(nrm)?, ib, self.buffer(mats)?];
                return Ok(());
            }
            let (mut plans, mut at) = (vec![], 0);
            while at < geos.len() {
                let n = geos[at] as usize;
                let parts: Vec<_> = geos[at + 1..at + 1 + n * 2]
                    .as_chunks::<2>()
                    .0
                    .iter()
                    .map(|g| {
                        let d = MTLAccelerationStructureTriangleGeometryDescriptor::descriptor();
                        d.setVertexBuffer(Some(&vb));
                        d.setIndexBuffer(Some(&ib));
                        d.setIndexType(MTLIndexType::UInt32);
                        d.setOpaque(true);
                        // SAFETY: tight float triples, and indices written by effect.gd that stay inside both buffers.
                        unsafe {
                            d.setVertexStride(12);
                            d.setIndexBufferOffset(g[0] as usize * 4);
                            d.setTriangleCount(g[1] as usize / 3);
                        }
                        Retained::into_super(d)
                    })
                    .collect();
                let plan = MTLPrimitiveAccelerationStructureDescriptor::descriptor();
                plan.setGeometryDescriptors(Some(&NSArray::from_retained_slice(&parts)));
                plans.push(plan);
                at += 1 + n * 2;
            }
            // Build them all at once, each in its own piece of scratch memory.
            let sizes: Vec<_> = plans.iter().map(|p| self.dev.accelerationStructureSizesWithDescriptor(p)).collect();
            let scratch = self.private(sizes.iter().map(|s| round(s.buildScratchBufferSize)).sum())?;
            let small = some(
                self.dev.newBufferWithLength_options(plans.len() * 4, MTLResourceOptions::StorageModeShared),
                "sizes",
            )?;
            let cb = some(self.queue.commandBuffer(), "commands")?;
            let e = some(cb.accelerationStructureCommandEncoder(), "commands")?;
            let (mut big, mut off) = (vec![], 0);
            for (p, s) in plans.iter().zip(&sizes) {
                let a =
                    some(self.dev.newAccelerationStructureWithSize(s.accelerationStructureSize.max(256)), "meshes")?;
                e.buildAccelerationStructure_descriptor_scratchBuffer_scratchBufferOffset(&a, p, &scratch, off);
                off += round(s.buildScratchBufferSize);
                big.push(a);
            }
            e.endEncoding();
            // A second pass, so that every build is done when its size is read.
            let e = some(cb.accelerationStructureCommandEncoder(), "commands")?;
            for (i, a) in big.iter().enumerate() {
                e.writeCompactedAccelerationStructureSize_toBuffer_offset(a, &small, i * 4);
            }
            e.endEncoding();
            self.finish(&cb)?;
            // Tight copies take about half the memory and trace faster.
            // SAFETY: the chip has finished writing one u32 for each mesh.
            let tight = unsafe { std::slice::from_raw_parts(small.contents().as_ptr() as *const u32, big.len()) };
            let cb = some(self.queue.commandBuffer(), "commands")?;
            let e = some(cb.accelerationStructureCommandEncoder(), "commands")?;
            self.blas.clear();
            for (a, &n) in big.iter().zip(tight) {
                let b = some(self.dev.newAccelerationStructureWithSize((n as usize).max(256)), "meshes")?;
                e.copyAndCompactAccelerationStructure_toAccelerationStructure(a, &b);
                self.blas.push(b);
            }
            e.endEncoding();
            self.finish(&cb)?;
            self.all = Some(NSArray::from_retained_slice(&self.blas));
            self.bufs = vec![self.buffer(nrm)?, ib, self.buffer(mats)?];
            let s = self.dev.accelerationStructureSizesWithDescriptor(&self.plan(0, most));
            self.scene =
                Some(some(self.dev.newAccelerationStructureWithSize(s.accelerationStructureSize), "the scene")?);
            self.scratch = Some(self.private(s.buildScratchBufferSize)?);
            Ok(())
        }
        fn grow_trees(&self, pos: &[u8], idx: &[u8], geos: &[i32], vb: R<dyn MTLBuffer>) -> Result<Soft, String> {
            let word = |b: &[u8], i: usize| -> [u8; 4] { b[i * 4..i * 4 + 4].try_into().unwrap() };
            let spot = |i: usize| -> [f32; 3] {
                let v = u32::from_ne_bytes(word(idx, i)) as usize;
                std::array::from_fn(|k| f32::from_ne_bytes(word(pos, v * 3 + k)))
            };
            let (mut nodes, mut faces, mut roots, mut bounds, mut at) = (vec![], vec![], vec![], vec![], 0);
            while at < geos.len() {
                let n = geos[at] as usize;
                let (mut boxes, mut names) = (vec![], vec![]);
                for (part, g) in geos[at + 1..at + 1 + n * 2].as_chunks::<2>().0.iter().enumerate() {
                    for f in 0..g[1] as usize / 3 {
                        boxes.push((0..3).fold(NOTHING, |b, k| {
                            let p = spot(g[0] as usize + f * 3 + k);
                            grow(b, [p, p])
                        }));
                        names.push([part as u32, f as u32]);
                    }
                }
                let (first, mut order) = (faces.len() as u32, vec![]);
                let from = nodes.len();
                roots.push(plant(&boxes, &mut nodes, &mut order));
                nodes[from..].iter_mut().filter(|n| n.count > 0).for_each(|n| n.first += first);
                faces.extend(order.iter().map(|&i| names[i as usize]));
                bounds.push(boxes.iter().fold(NOTHING, |a, &b| grow(a, b)));
                at += 1 + n * 2;
            }
            Ok(Soft {
                bufs: vec![self.buffer(bytes(&nodes))?, self.buffer(bytes(&faces))?, self.buffer(bytes(&roots))?, vb],
                bounds,
            })
        }
        fn finish(&self, cb: &R<dyn MTLCommandBuffer>) -> Result<(), String> {
            cb.commit();
            cb.waitUntilCompleted();
            cb.error().map_or(Ok(()), |e| Err(e.localizedDescription().to_string()))
        }
        fn plan(&self, slot: usize, count: usize) -> Retained<MTLInstanceAccelerationStructureDescriptor> {
            let d = MTLInstanceAccelerationStructureDescriptor::descriptor();
            d.setInstancedAccelerationStructures(self.all.as_deref());
            d.setInstanceDescriptorBuffer(Some(&self.placed[slot]));
            d.setInstanceDescriptorType(MTLAccelerationStructureInstanceDescriptorType::UserID);
            // SAFETY: the stride of the structure `place` writes.
            unsafe { d.setInstanceDescriptorStride(size_of::<MTLAccelerationStructureUserIDInstanceDescriptor>()) };
            d.setInstanceCount(count);
            d
        }

        pub fn trace(
            &mut self,
            cfg: &[u8],
            at: &[f32],
            ids: &[i32],
            tex: &[i64],
            w: usize,
            h: usize,
        ) -> Result<(), String> {
            if self.bufs.is_empty() {
                return Err("no meshes yet".into());
            }
            let count = (ids.len() / 3).min(at.len() / 12).min(self.most);
            if count == 0 || tex.len() < 4 || cfg.len() < 256 {
                return Ok(());
            }
            // Everything that can fail on Godot's side comes first: Metal ends the game when an open encoder is dropped.
            let tex = tex[..4].iter().map(|&t| borrow::<dyn MTLTexture>(t as usize)).collect::<Result<Vec<_>, _>>()?;
            self.frame += 1;
            let slot = self.frame % FRAMES;
            if let Some(old) = self.sent[slot].take() {
                old.waitUntilCompleted(); // long done, unless the chip is several frames behind
                if let Some(e) = old.error() {
                    // Its time runs while it waits for the engine's own drawing. A slow frame there is no reason to do without rays from
                    // now on: that pass is lost, the next one is right again.
                    self.late += 1;
                    if e.code() != MTLCommandBufferError::Timeout.0 as isize || self.late > PATIENCE {
                        return Err(e.localizedDescription().to_string());
                    }
                    godot::prelude::godot_print!("Rays: a pass ran out of time, {} in a row", self.late);
                } else {
                    self.late = 0;
                    self.ms = (old.GPUEndTime() - old.GPUStartTime()) * 1000.0;
                }
            }
            // SAFETY: the buffer holds `most` of these, and the frame that read it last is over.
            let out = unsafe {
                std::slice::from_raw_parts_mut(
                    self.placed[slot].contents().as_ptr() as *mut MTLAccelerationStructureUserIDInstanceDescriptor,
                    count,
                )
            };
            for ((o, m), id) in out.iter_mut().zip(at.as_chunks::<12>().0).zip(ids.as_chunks::<3>().0) {
                let col = |i: usize| MTLPackedFloat3 { x: m[i], y: m[i + 1], z: m[i + 2] };
                *o = MTLAccelerationStructureUserIDInstanceDescriptor {
                    transformationMatrix: MTLPackedFloat4x3 { columns: [col(0), col(3), col(6), col(9)] },
                    options: MTLAccelerationStructureInstanceOptions::DisableTriangleCulling
                        | MTLAccelerationStructureInstanceOptions::Opaque,
                    mask: id[2] as u32,
                    intersectionFunctionTableOffset: 0,
                    accelerationStructureIndex: id[0] as u32,
                    userID: id[1] as u32,
                };
            }
            let mut extra = vec![];
            if let Some(s) = &self.soft {
                let boxes: Vec<Bounds> = at
                    .as_chunks::<12>()
                    .0
                    .iter()
                    .zip(ids.as_chunks::<3>().0)
                    .take(count)
                    .map(|(m, id)| moved(s.bounds[id[0] as usize], m))
                    .collect();
                let back: Vec<[f32; 12]> = at.as_chunks::<12>().0.iter().take(count).map(|m| invert(m)).collect();
                let (mut top, mut order) = (vec![], vec![]);
                plant(&boxes, &mut top, &mut order);
                extra = s.bufs.clone();
                extra.extend([self.buffer(bytes(&top))?, self.buffer(bytes(&order))?, self.buffer(bytes(&back))?]);
            }
            // Godot leaves its textures untracked, so the order is kept by hand, the way Godot does it between its own queues:
            // last frame has to be drawn before we read it, and we have to be done before this frame is drawn.
            let first = some(self.queue.commandBuffer(), "commands")?;
            self.tick += 1;
            first.encodeSignalEvent_value(&self.event, self.tick);
            first.commit();
            let cb = some(self.queue.commandBuffer(), "commands")?;
            cb.encodeWaitForEvent_value(&self.event, self.tick);
            if let (Some(scene), Some(scratch)) = (&self.scene, &self.scratch) {
                let e = some(cb.accelerationStructureCommandEncoder(), "commands")?;
                e.buildAccelerationStructure_descriptor_scratchBuffer_scratchBufferOffset(
                    scene,
                    &self.plan(slot, count),
                    scratch,
                    0,
                );
                e.endEncoding();
            }
            let e = some(cb.computeCommandEncoder(), "commands")?;
            e.setComputePipelineState(&self.pipe);
            // SAFETY: every index matches mac_rays.metal, and all objects live until the chip is done, because the command buffer holds them.
            unsafe {
                e.setBytes_length_atIndex(NonNull::new_unchecked(cfg.as_ptr() as *mut _), cfg.len(), 0);
                if let Some(scene) = &self.scene {
                    e.setAccelerationStructure_atBufferIndex(Some(scene), 1);
                }
                e.setBuffer_offset_atIndex(Some(&self.placed[slot]), 0, 2);
                for (i, b) in self.bufs.iter().enumerate() {
                    e.setBuffer_offset_atIndex(Some(b), 0, 3 + i);
                }
                for (b, i) in extra.iter().zip([6, 7, 8, 12, 9, 10, 11]) {
                    e.setBuffer_offset_atIndex(Some(b), 0, i);
                }
                for (i, t) in tex.iter().enumerate() {
                    e.setTexture_atIndex(Some(t), i);
                }
            }
            for b in &self.blas {
                e.useResource_usage(P::from_ref(&**b), MTLResourceUsage::Read);
            }
            let half = f32::from_ne_bytes(cfg[204..208].try_into().unwrap()) > 0.5; // sun_col.w
            e.dispatchThreads_threadsPerThreadgroup(
                MTLSize { width: if half { w.div_ceil(2) } else { w }, height: h, depth: 1 },
                MTLSize { width: 8, height: 8, depth: 1 },
            );
            e.endEncoding();
            self.tick += 1;
            cb.encodeSignalEvent_value(&self.event, self.tick);
            cb.commit();
            self.sent[slot] = Some(cb);
            let last = some(self.queue.commandBuffer(), "commands")?;
            last.encodeWaitForEvent_value(&self.event, self.tick);
            last.commit();
            Ok(())
        }
        pub fn ms(&self) -> f64 {
            self.ms
        }
    }
}
