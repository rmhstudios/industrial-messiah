import Metal
for d in MTLCopyAllDevices() {
    print("PROBE device", d.name, "raytracing", d.supportsRaytracing, "from render", d.supportsRaytracingFromRender, "unified", d.hasUnifiedMemory)
    for (n, f) in [("apple5", MTLGPUFamily.apple5), ("apple6", .apple6), ("apple7", .apple7), ("apple8", .apple8), ("apple9", .apple9), ("mac2", .mac2), ("metal3", .metal3)] { print("PROBE  ", n, d.supportsFamily(f)) }
    let src = """
    #include <metal_stdlib>
    #include <metal_raytracing>
    using namespace metal; using namespace raytracing;
    kernel void go(primitive_acceleration_structure a [[buffer(0)]], device float* o [[buffer(1)]], uint i [[thread_position_in_grid]]) {
        intersector<triangle_data> x; ray r(float3(i * 0.5f, 0.2f, 1.0f), float3(0, 0, -1)); auto h = x.intersect(r, a); o[i] = h.type == intersection_type::none ? -1.0f : h.distance; }
    """
    do {
        let lib = try d.makeLibrary(source: src, options: nil); let p = try d.makeComputePipelineState(function: lib.makeFunction(name: "go")!); print("PROBE pipeline ok")
        let v: [Float] = [-1, -1, 0, 1, -1, 0, 0, 1, 0]; let vb = d.makeBuffer(bytes: v, length: 36)!; let g = MTLAccelerationStructureTriangleGeometryDescriptor(); g.vertexBuffer = vb; g.vertexStride = 12; g.triangleCount = 1
        let ad = MTLPrimitiveAccelerationStructureDescriptor(); ad.geometryDescriptors = [g]; let sz = d.accelerationStructureSizes(descriptor: ad); print("PROBE size", sz.accelerationStructureSize)
        guard let a = d.makeAccelerationStructure(size: max(sz.accelerationStructureSize, 256)), let s = d.makeBuffer(length: max(sz.buildScratchBufferSize, 256), options: .storageModePrivate), let q = d.makeCommandQueue(), let o = d.makeBuffer(length: 16, options: .storageModeShared) else { print("PROBE no structure"); continue }
        let c = q.makeCommandBuffer()!; let e = c.makeAccelerationStructureCommandEncoder()!; e.build(accelerationStructure: a, descriptor: ad, scratchBuffer: s, scratchBufferOffset: 0); e.endEncoding()
        let k = c.makeComputeCommandEncoder()!; k.setComputePipelineState(p); k.setAccelerationStructure(a, bufferIndex: 0); k.setBuffer(o, offset: 0, index: 1); k.dispatchThreads(MTLSize(width: 4, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 4, height: 1, depth: 1)); k.endEncoding(); c.commit(); c.waitUntilCompleted()
        let r = o.contents().bindMemory(to: Float.self, capacity: 4); print("PROBE hits", r[0], r[1], r[2], r[3], "want 1 1? -1 -1, error", c.error as Any)
    } catch { print("PROBE failed", error) }
}
print("PROBE done")
