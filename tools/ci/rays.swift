// Compiles mac_rays.metal down to the pipeline: with Apple's tracer, which these Macs cannot run, and with our own tree, which they can.
import Foundation
import Metal
let d = MTLCreateSystemDefaultDevice()!; print("RAYS", d.name, "raytracing", d.supportsRaytracing, "read-write tier", d.readWriteTextureSupport.rawValue)
let code = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8); var bad = false
for (name, head) in [("apple", ""), ("soft", "#define SOFT\n")] {
    do { let o = MTLCompileOptions(); o.languageVersion = .version3_0; let l = try d.makeLibrary(source: head + code, options: o); let p = try d.makeComputePipelineState(function: l.makeFunction(name: "trace")!); print("RAYS", name, "ok, threads", p.maxTotalThreadsPerThreadgroup) } catch { print("RAYS", name, "FAILED", error); bad = true }
}
exit(bad ? 1 : 0)
