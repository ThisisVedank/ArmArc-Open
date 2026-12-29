# macOS window and input

ArmArc uses [AppKit and Metal](../engine/window_ffi.blood) directly from Blood. The host owns one window on the main thread. Guest code sees only its Windows handles and data. The presenter requires a Metal device even when running offscreen.

## Controls

Use the arrow keys, WASD, Space or Return as the game permits. Escape, Command-Q, Command-W and the window close button request an orderly exit. Minimize keeps the session open. Losing focus clears held keys and releases held mouse buttons.

Press **Command-1** for the default nearest filtering or **Command-2** for MetalFX spatial scaling. The window title shows **MetalFX 2×** while the scaler is active. The host reserves these shortcuts. Unmodified digits still go to the guest. MetalFX setup can briefly pause the first switch. The host keeps the scaler for later switches in the same window. If the GPU cannot create it, nearest filtering remains usable.

When launching through [the engine CLI](../engine/main.blood), set `ARMARC_SPATIAL=1` to start `play` in MetalFX mode. Set `ARMARC_VSYNC=0` to request unsynchronized display. These settings affect presentation. The `capture` command reads guest-resolution pixels before display scaling.

The [event pump](../engine/window_input.blood) reads this application's events. It handles physical A through Z and the top row of digits using US key positions, plus arrows, F1 through F12, Shift, Control, Option as Alt, Backspace, Tab, Enter, Home, End, Page Up, Page Down and Delete. macOS may handle a function key before the game receives it. The host passes a snapshot of key states, so a tap entirely between polls can go unseen. The game window does not handle text composition or monitor other apps. See [XInput controllers](xinput.md) for opt-in gamepad support.

Use the left, right or middle mouse button over the game image. Control-click also counts as a right click, even if you release Control first. Clicks in the black bars do nothing. A drag that starts inside the game can finish outside it. The window leaves the system cursor visible and does not confine it. It currently sends no scroll wheel, extra button or relative motion messages.

## Host calls

Call these functions from the main thread with `WindowKit` provided. D3D9 calls also require `GpuKit`.

| Call | Host behavior |
| --- | --- |
| `window_open(title, width, height, visible, vsync)` | Returns an optional presenter for a fixed source size. Use 1 through 8192 pixels per axis and at most 16,777,216 pixels in total. D3D9 limits each axis to 4096. Hidden mode creates a texture and leaves AppKit unopened. |
| `window_pump_input(win, mut keys, mut spatial, mut pointer)` | Reuse at least 256 bytes and one `ArcPointer` per window. Each Win32 virtual key indexes one byte, 1 for down and 0 for up. Start with the active scaling mode and apply any change after polling. Stop on false. |
| `window_set_spatial(mut win, enabled)` | Drains pending work before switching. An `.Ok` result gives the active mode. An `.Err` reports a failure and leaves the previous mode intact. |
| `window_present(win, bgra)` | Supply exactly `width * height * 4` bytes, top row first. Each pixel stores blue, green, red and an ignored byte. ArmArc copies the pixels before returning. |
| `window_present_gpu(win, gpu)` | Call after successful `gpu9_submit` or `gpu9_draw` with the same dimensions. This samples the D3D9 texture on the producer's queue. It needs no CPU readback. |
| `window_drain(win)` | Waits for pending presentation commands and checks completion. Use before reporting results. D3D9 hosts also call `gpu9_drain(mut gpu)` to check rendering. |
| `window_close(move win)` | Drains and frees the presenter. Then release the D3D9 device with `gpu9_close(move gpu)` if present. |

Stop on a false result from either present call or a drain. A minimized or hidden app skips presentation without treating that as a fault. A visible presentation can return before GPU completion. The next submission checks older commands as slots become available. A drain checks any commands still in flight.

## Pointer coordinates and events

Read [`pointer.events`](../engine/window_pointer.blood) before the next pump clears it. The pump handles at most 256 AppKit events per call. It combines consecutive moves that share the same button and modifier state. It keeps button transitions in order. A complete press and release can arrive in one poll. The per-event `message` holds the Win32 move, button-down or button-up code. The `buttons` mask includes left, right and middle buttons plus Shift and Control as held at the event. For polling, `pointer.buttons` contains just the buttons. The same state appears at virtual key indices 1, 2 and 4.

Both the current pointer and each event use signed framebuffer coordinates with the origin at the top left. The presenter and hit test share the same physical pixel rectangle, including Retina scaling and any bars. The source coordinates stay the same when MetalFX doubles the intermediate texture. `pointer.inside` reports whether the cursor lies over the game image in the focused window. Outside coordinates can be negative. The mapper clamps them to the signed 16-bit range before the host packs a Windows mouse message.

## Scaling and buffering

The [presenter](../engine/window.blood) draws one full-screen triangle and samples the selected texture with nearest filtering. It forces alpha to 255, including for BGRX data. The initial window prefers an integer number of physical pixels per source pixel and shrinks to fit small displays. A 400 × 225 source can occupy 1200 × 675 points on a Retina display with a 2400 × 1350 drawable. Resizing preserves the aspect ratio. The presenter centers the image and clears any extra rows or columns to opaque black. The presenter updates the drawable size for the window's current backing scale. Arbitrary resize factors can give adjacent source pixels different displayed widths. At fractional scale factors, the fragment shader uses integer pixel centers to resolve ties the same way as pointer hit testing.

For visible software frames, the first upload allocates three reusable textures. The presenter retires the oldest of three outstanding commands before reusing a texture. The [direct D3D9 path](../engine/window_gpu.blood) skips those allocations. Hidden presentation normally waits for its render pass so tests can inspect the output immediately.

[MetalFX mode](../engine/window_spatial.blood) uses Apple's [spatial scaler](https://developer.apple.com/documentation/metalfx/mtlfxspatialscaler) to process each color image independently at twice the input width and height. The scaler writes a private GPU texture before the final draw. For example, a 400 × 225 source becomes 800 × 450 before the final fit to the display. On a 2400 × 1350 drawable this leaves a 3× nearest stretch. Spatial filtering changes edge detail and can shift a flat color by a channel value. For pixel art or exact color tests, use nearest. The guest keeps its original render resolution and frame count. This path does not use motion vectors, temporal reconstruction or generated frames.

The scaler uses the same command queue as its source. If a guest switches between GDI and D3D9, the presenter waits for the previous queue to finish before writing the shared MetalFX output. The first successful offscreen switch allocates a double-size readback target. Both modes keep that output size for the rest of the comparison.

`vsync` sets display synchronization on the [CAMetalLayer](https://developer.apple.com/documentation/quartzcore/cametallayer). The compositor and drawable availability can still limit throughput.

## Validate and measure

Run these from the repository root after setup. They use offscreen Metal textures and leave the desktop and keyboard alone.

```sh
cd engine
BLOOD_NO_VERDICT_CACHE=1 MTL_DEBUG_LAYER=1 ../.tools/blood test \
  -k window --engine native --release
BLOOD_NO_VERDICT_CACHE=1 ARMARC_WINDOW_POINTER_SWEEP=1 ../.tools/blood test \
  -k 'window pointer hit testing' --engine native --release --show-output
BLOOD_NO_VERDICT_CACHE=1 ARMARC_WINDOW_BENCH=1 ../.tools/blood test \
  -k 'window upload timing' --engine native --release --show-output
BLOOD_NO_VERDICT_CACHE=1 ARMARC_WINDOW_SPATIAL_BENCH=1 ../.tools/blood test \
  -k 'window spatial timing' --engine native --release --show-output
```

The [pointer tests](../engine/window_pointer_tests.blood) check Retina conversion, signed drag coordinates, Control-click, focus loss and short taps. They compare hit tests against every pixel of offscreen Metal renders, including horizontal and vertical bars, odd framebuffer dimensions and exact ties between adjacent texels. The optional sweep checks another 2,010,913 pixels across 136 source and output size combinations. These tests send no mouse events to macOS.

The [timing test](../engine/window_timing_tests.blood) compares waiting after every frame with queuing up to three frames. Both modes use the same offscreen output. Each warms up for eight frames. Eleven pairs alternate which mode runs first. Each timed batch includes upload, drawing and a final drain. The test verifies every byte of the last frame after timing. The reported median divides the middle batch time by the frame count.

A release run on an Apple M4 Pro with macOS 26.5.1 and Blood 0.0.25 produced these sample medians while other builds were active.

| Source | Frames per batch | Wait after every frame | Queue up to three |
| --- | ---: | ---: | ---: |
| 400 × 225 | 120 | 224 µs | 74 µs |
| 1200 × 675 | 90 | 598 µs | 321 µs |

The [spatial comparison](../engine/window_spatial_timing_tests.blood) uses the same queued uploads and doubled output size for both modes. It warms each mode for eight frames, alternates the order over eleven pairs, and checks every byte in each final image against that mode's warmup. The table gives the range of three separate run medians on the same machine. Other builds were active. The cost of initially creating the scaler falls outside the timed loop.

| Source → output | Frames per batch | Nearest | MetalFX spatial |
| --- | ---: | ---: | ---: |
| 400 × 225 → 800 × 450 | 120 | 69 to 183 µs | 108 to 608 µs |
| 1200 × 675 → 2400 × 1350 | 60 | 322 to 604 µs | 779 to 1602 µs |

MetalFX added work at these fixed input sizes. These values measure throughput for one stage of software presentation. They exclude the guest program, the window compositor and display pacing. They cannot establish game FPS, input latency or a performance advantage over another language.
