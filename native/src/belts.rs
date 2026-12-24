//! Client side conveyor view. Turns network snapshots into MultiMesh buffers without touching a node per item.
use godot::classes::RenderingServer;
use godot::classes::rendering_server::MultimeshTransformFormat;
use godot::prelude::*;
use rustc_hash::FxHashMap;

#[derive(Default, Clone, Copy)]
struct V { id: i32, x: f32, y: f32, z: f32, ax: f32, ay: f32, az: f32, bx: f32, by: f32, bz: f32, speed: f32, item: u8, prog: f32, hide: bool }

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeBeltView {
    v: Vec<V>, shape_of: FxHashMap<i32, V>, moved: bool, caps: Vec<usize>, shape: Vec<u8>, color: Vec<[f32; 4]>, bufs: Vec<Vec<f32>>, counts: Vec<i32>,
    base: Base<RefCounted>,
}
#[godot_api]
impl NativeBeltView {
    /// shapes[i] = mesh slot for item i (1-based), colors[i] = tint.
    #[func]
    fn setup(&mut self, shapes: PackedInt32Array, colors: PackedColorArray, slots: i64) { self.shape = shapes.as_slice().iter().map(|&s| s as u8).collect(); self.color = colors.as_slice().iter().map(|c| [c.r, c.g, c.b, 1.0]).collect(); self.bufs = vec![vec![]; slots as usize]; self.counts = vec![0; slots as usize]; self.caps = vec![0; slots as usize]; }
    /// A belt was built, turned or bent. d: centre xyz, offset to where items enter xyz, offset to where they leave xyz, tiles per second, hidden flag.
    #[func]
    fn place(&mut self, id: i32, d: PackedFloat32Array) { let c = d.as_slice(); self.shape_of.insert(id, V { id, x: c[0], y: c[1], z: c[2], ax: c[3], ay: c[4], az: c[5], bx: c[6], by: c[7], bz: c[8], speed: c[9], hide: c[10] > 0.5, ..Default::default() }); self.moved = true; }
    #[func] fn forget(&mut self, id: i32) { self.shape_of.remove(&id); self.moved = true; }
    #[func] fn stale(&self) -> bool { self.moved }
    /// The order the server lists belts in. Items already on screen stay where they are.
    #[func]
    fn order(&mut self, ids: PackedInt32Array) {
        self.moved = false; let old: FxHashMap<i32, (u8, f32)> = self.v.iter().filter(|v| v.item != 0).map(|v| (v.id, (v.item, v.prog))).collect();
        self.v = ids.as_slice().iter().map(|id| { let mut v = self.shape_of.get(id).copied().unwrap_or(V { id: *id, hide: true, ..Default::default() }); if let Some(o) = old.get(id) { (v.item, v.prog) = *o; } v }).collect();
    }
    #[func] fn len(&self) -> i64 { self.v.len() as i64 }
    #[func]
    fn snapshot(&mut self, b: PackedByteArray) -> bool { let b = b.as_slice(); if b.len() != self.v.len() * 2 { return false; } for (v, c) in self.v.iter_mut().zip(b.chunks(2)) { let p = c[1] as f32 / 255.0; if v.item != c[0] || (v.prog - p).abs() > 0.35 { v.prog = p; } v.item = c[0]; } true }
    /// Advance, cull to `radius` around the camera and upload one buffer per item shape. Returns instances drawn.
    #[func]
    fn draw(&mut self, dt: f32, cam: Vector3, radius: f32, meshes: Array<Rid>, capacity: i64) -> i64 {
        let r2 = radius * radius; let cap = capacity as usize; for b in &mut self.bufs { b.clear(); } let mut n = 0;
        for v in &mut self.v {
            if v.item == 0 { continue; }
            v.prog = (v.prog + v.speed * dt).min(1.0); if v.hide { continue; }
            let (x, z) = (v.x - cam.x, v.z - cam.z); if x * x + z * z > r2 { continue; }
            let (t, dx, dy, dz) = if v.prog < 0.5 { (v.prog * 2.0 - 1.0, -v.ax, -v.ay, -v.az) } else { (v.prog * 2.0 - 1.0, v.bx, v.by, v.bz) }; let i = v.item as usize; let buf = &mut self.bufs[self.shape[i] as usize]; if buf.len() >= cap * 16 { continue; }
            let c = self.color[i]; let (s, q) = (dz, dx); // unit heading: half a tile is 1 m
            buf.extend_from_slice(&[q, 0.0, s, v.x + dx * t, 0.0, 1.0, 0.0, v.y + dy * t, -s, 0.0, q, v.z + dz * t, c[0], c[1], c[2], c[3]]); n += 1;
        }
        let mut rs = RenderingServer::singleton();
        for (k, b) in self.bufs.iter_mut().enumerate() { let c = (b.len() / 16) as i32; if c == 0 && self.counts[k] == 0 { continue; } self.counts[k] = c; let id = meshes.at(k);
            if c as usize > self.caps[k] { self.caps[k] = (c as usize).next_power_of_two().clamp(256, cap); rs.multimesh_allocate_data_ex(id, self.caps[k] as i32, MultimeshTransformFormat::TRANSFORM_3D).color_format(true).done(); }   // the whole buffer is sent each frame, so keep it no bigger than needed
            b.resize(self.caps[k] * 16, 0.0); rs.multimesh_set_buffer(id, &PackedFloat32Array::from(b.as_slice())); rs.multimesh_set_visible_instances(id, c); }
        n
    }
}
