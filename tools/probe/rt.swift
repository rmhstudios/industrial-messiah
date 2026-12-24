// Compiles mac_rays.metal both ways, down to the pipeline. The Macs that test this cannot run the version with Apple's tracer.
import Foundation
import Metal
let d = MTLCreateSystemDefaultDevice()!; print("PROBE", d.name, "raytracing", d.supportsRaytracing)
let code = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8); var bad = false
for (name, head) in [("apple", ""), ("soft", "#define SOFT\n")] {
    do { let o = MTLCompileOptions(); o.languageVersion = .version3_0; let l = try d.makeLibrary(source: head + code, options: o); let p = try d.makeComputePipelineState(function: l.makeFunction(name: "trace")!); print("PROBE", name, "ok, threads", p.maxTotalThreadsPerThreadgroup) } catch { print("PROBE", name, "FAILED", error); bad = true }
}
exit(bad ? 1 : 0)
