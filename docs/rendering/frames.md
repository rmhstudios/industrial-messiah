# Upscaling, frame generation, latency

## Upscaling

FSR 1, FSR 2.2 and MetalFX come with Godot. FSR 2.2 also replaces anti-aliasing. No preset uses it, nor MetalFX Temporal or TAA: they shift the picture by a part of a pixel from frame to frame, and outlines, which are drawn after the solid things, jump with it. With the camera still 2.4 % of a distant view changed by more than 30 of 255 from one picture to the next, 0.6 % with SMAA. At full size `Settings.view` takes SMAA in their place. DLSS, XeSS and FSR 4 are not in the engine, and an extension cannot add them: the engine calls its own upscaler between the last effect and the tone curve, so they need a changed engine.

## Frame generation

`Between` makes 2, 3 or 4 pictures out of each drawn one, on every card and system. It is ours: no maker's kit covers Windows, Linux and Mac.

- The world and its paint go into a `SubViewport` that is drawn every nth frame. `between.gdshader` moves that painting to the eye of now, from the depth and the motion that `between.glsl` notes. The HUD is drawn on top every frame, so letters are never bent
- **It looks ahead, not back.** The next drawn picture is not waited for, so nothing arrives later than without it. The view turns with the mouse in every frame. Only what moves by itself is a guess, for at most three frames
- **Nothing in the world moves in between.** The engine takes motion from one frame to the next, and upscaling needs all of it. `World._process` asks `Between.step` first; anything else with a `_process` that moves things in the world must look at `between.fresh`
- **What moves by itself goes on across the screen as it did**, and only what the mouse did since is added. It is not moved as part of the world with its own motion taken out again: that is a straight line through a curve, and a dashboard 70 cm away jumped 10 pixels
- In a vehicle the world's step turns the view as well (`_carry`). The mouse alone would leave that out
- **It rests while it cannot keep the beat.** With vsync each picture stands for one refresh. When the next drawn one takes longer than n of them, the made ones rush by and the screen stands still: at 4x and 280 Hz a picture has to be drawn every 14 ms. `Pace` averages the real time between drawn pictures over 2 s, and after two stretches beyond n + 0.5 refreshes `Settings.rests` turns it off (`Settings.made`). Under a frame rate limit nothing queues up, so there the graphics time of the world counts as well. It tries again after 20 s with room to spare, twice as long after each rest, up to 10 minutes. A changed graphics option starts anew
- `Settings.fit` moves the render scale a little: the engine shifts the picture by parts of a pixel in a round, and every second frame would only meet half of a round of even length
- The engine loses the graphics time of a picture that is not drawn every frame. `Between._clock` reads it from the `RenderingDevice`, and `Settings.spent` is what each shown picture costs
- The painting is 3 % wider on both sides, for what a turn brings in
- Look at it: `--shot glide` with and without `--set-gen 1`, then `tests/between.py`. Without paint (`--set-post 0`) a made picture was 6.5 of 255 away from the drawn one, two drawn runs 5.4 from each other, and the last picture held still 13.4. In a cab: `--shot cab --only harvester/turn --row 12`

## Low latency

NVIDIA Reflex (`VK_NV_low_latency2`, Windows and Linux) and AMD Anti-Lag 2 (`VK_AMD_anti_lag`, Windows) let the driver say how long to wait before the next picture is begun, so that nothing queues up in front of the graphics card. Godot offers neither, so `native/src/swift.rs` is a small Vulkan layer between the engine and the driver.

- The setting writes `user://swift`. The next start finds it before the graphics card is opened and tells Vulkan's loader about the layer. Without the file nothing is loaded and nothing changes
- The wait is at the end of `vkQueuePresentKHR`: the engine reads the mouse right after it
- A driver that refuses gets the engine's own request again. `user://swift.try` lies there until 30 pictures were shown. A start that finds it knows that the last one crashed, and does without
- It rests while frame generation is on, and works again while that rests: there one picture in n is heavy, and the driver would pace all of them after it
- **Never run on a real card so far.** `tests/latency/run.sh` checks every call against a pretend driver of each maker, which knows the order and the numbers the specifications ask for
