# ArmArc on Apple Silicon, 28 December 2026

Keep ArmArc and Wine as separate launch choices. Test native DXMT as a graphics backend for the Blood runtime. There is enough evidence for that prototype, and too little to justify replacing Wine or making any new route the default.

We completed 60 pairs of timed replays on one M4 Pro. The data do not support a general 4× speedup. The only warm estimate above 4× was time to recognize a window in four launch pairs. Its interval extended below 4×. No experiment isolated the language used to implement the runtime.

ArmArc finished the complete Prism process sooner, while Wine ran the sustained software loop faster. The two paced graphics scenes completed 7.5% and 9.1% more Present calls per second on ArmArc. Both spent almost all of their time sleeping. Neither reached the proposed threshold of a 10% gain at the lower confidence bound. Once we removed Aster's delay, ArmArc spent most of the replay waiting to present frames. That wait is the first performance problem to investigate.

We could not measure physical display rate or input-to-photon latency. A suitable test needs a high-speed camera with an input-linked light or a switch sensor and photodiode, with at least 100 matched inputs per route. The retail CrossOver app was unavailable. WineCX is a separate build. No independently published 3D game reached a verified common scene on both ArmArc and Wine. We therefore cannot establish a competitive FPS or latency advantage.

## Recommended work

1. Fix launcher revalidation first. Check the selected file again at launch and record explicit runtime failures against the executable digest and engine version. Offer to restart with Wine when a supported alternative exists. A running game depends on the runtime that owns its handles, callbacks and memory.
2. Test a bounded presentation queue in Aster. Record time waiting for a drawable separately from drawing, submission, GPU completion and display. Honor the guest's synchronization request and bound frames in flight. Match output size and visibility across runs. Reject improvements that discard required frames or increase input lag. For a measured throughput win, require a lower confidence bound of 1.10× and an upper bound of 5% on any increase in p95 input latency.
3. Connect the unmodified Moonmoth executable to native DXMT through a checked Blood adapter. Require the same Windows pixel comparison and object release checks, then test a window. Use an independent title to decide whether the adapter adds compatibility.
4. Defer the Wine CPU callback test. The installed Wine runs through Rosetta. [Wine 11.23's requirements](https://github.com/wine-mirror/wine/blob/wine-11.23/README.md#requirements) list macOS 27 for native ARM64. We could not test that configuration on macOS 26.5.1.

See the [experiment protocol](dec28-experiments.md).

## Measurements on the M4 Pro

The Mac ran macOS 26.5.1 on AC power with one 120 Hz display. Wine Devel 11.23 ran through Rosetta. All timed tests ran sequentially. The hardware and software are specific to this Mac. A synthetic scene cannot predict an independent game's FPS.

Each row uses the median for each engine and the median of the within-pair ratios. Dividing the two displayed medians may give a different value. A ratio above one favors ArmArc for rates. For fixed work we divide Wine time by ArmArc time so that above one also favors ArmArc. The Blood analysis resampled complete pairs together 20,000 times and used the 2.5th and 97.5th percentiles. The intervals describe variation across runs and cannot account for systematic differences such as window sizes.

### Prism software rendering

Twenty-four alternating warm pairs replayed the same 1,440 frames. Every process returned the 48 expected checksums. An earlier cold pair is excluded. Both engines executed the same x64 binary. The host measured process duration with a monotonic clock. The guest used QueryPerformanceCounter around simulation, software drawing and checksumming without window presentation.

| Measurement | ArmArc | Wine 11.23 | Paired speed ratio | 95% interval | ArmArc wins |
| --- | ---: | ---: | ---: | ---: | ---: |
| Launch through exit | 259.64 ms | 396.96 ms | 1.509 | 1.487 to 1.564 | 24 of 24 |
| Inner loop | 219.49 ms | 189.73 ms | 0.865 | 0.862 to 0.870 | 1 of 24 |

The first launch took 1.74 seconds on ArmArc and 10.07 seconds on Wine. These single observations include setup costs. The difference outside the warm loop includes launch, loading, setup and exit.

Profiling was separate from timing. The original engine spent 564 of 636 main-thread samples in translated code. A diagnostic compiler gave blocks names and emitted byte-identical ARM64 instructions. In 1,471 samples inside translated code, drawing accounted for 82.3%, shared memory checks for 16.1% and checksumming for 1.6%. Horizontal fills alone accounted for 31.1% and already used vector stores. The profile identifies where to test a change. It does not establish which operation explains the gap to Wine.

### Aster and Direct3D 9

The guest rendered at 768 by 432 with no interpolation or spatial scaling. Its normal 16 ms sleep remained in the paced build. The same two clock calls after every Present ran on both engines and the second supplied each timestamp. Each trial produced 4,099 intervals from 4,100 completed calls. The two engines used identical bytes within each experiment. Each experiment used 12 pairs after warmup with six pairs in each order, randomly arranged.

A held frame returned the same game-state tag on both routes. After scaling the client area to guest coordinates, 98.13% of the pixels differed by at most eight channel levels. The foreground masks overlapped by 93.94%. An earlier capture passed the pixel threshold but resembled the previous frame. This is an approximate scene check. A hidden Wine verification run reported OpenGL framebuffer errors despite a correct game-state tag. We checked visible runs separately.

| Paced signal | ArmArc | Wine 11.23 | Paired rate ratio | 95% interval |
| --- | ---: | ---: | ---: | ---: |
| Guest calls per second | 57.22 | 52.94 | 1.075 | 1.067 to 1.088 |
| Guest 1% low | 47.96 | 43.53 | 1.062 | 0.993 to 1.148 |
| Window changes per second | 51.31 | 47.14 | 1.085 | 1.015 to 1.229 |
| Window 1% low | 23.82 | 20.51 | 1.045 | 0.948 to 1.249 |

| Intervals in milliseconds | ArmArc median | Wine median | ArmArc p95 | Wine p95 | ArmArc p99 | Wine p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Paced guest calls | 17.37 | 19.09 | 18.27 | 20.48 | 18.62 | 20.99 |
| Paced window changes | 16.72 | 16.86 | 33.51 | 34.13 | 36.23 | 43.51 |

The 1% low is the reciprocal of the mean of the slowest 1% of intervals. Each percentile in the table is the median of that percentile across runs. Both 1% low intervals include equal performance.

ScreenCaptureKit recorded only the game window for 60 seconds per trial, starting after warmup. A change required at least 16 interior pixels to change by more than eight levels on an RGB channel at 384 by 232. The native window measured 1,152 by 680 points, Wine 768 by 464. Across all 24 captures the sampler received 74,165 complete images and counted 68,235 changes. Its local queue never overran. Capture can coalesce updates and skip or duplicate images. This method cannot count physical display drops.

At the start of eight pairs macOS marked both windows offscreen. In three pairs it marked both onscreen. Pair nine was mixed. All 12 remain in the primary results. In a post hoc check of the 11 matched pairs, the guest ratio was 1.077 with a 95% interval of 1.068 to 1.090. The window ratio was 1.081 with an interval of 0.994 to 1.189. The window comparison therefore depends on which pairs we include. The initial visibility flag cannot describe a full minute.

### Aster without its 16 ms delay

The second build skips the deliberate Sleep only in the long replay. Both engines still receive the guest's immediate D3D9 presentation request. ArmArc disabled its host display synchronization for this series, and the primary runs had no active capture. This compares the routes under those conditions. The change from the paced series cannot be attributed to Sleep alone.

| Guest measurement | ArmArc | Wine 11.23 | Paired ArmArc / Wine | 95% interval |
| --- | ---: | ---: | ---: | ---: |
| Completed Present calls per second | 88.24 | 982.17 | 0.107 | 0.075 to 0.130 |
| 1% low in calls per second | 44.75 | 165.07 | 0.266 | 0.249 to 0.368 |
| Median interval | 8.60 ms | 0.63 ms | 14.20 | 10.49 to 15.95 |
| 95th percentile interval | 16.92 ms | 3.42 ms | 4.28 | 2.99 to 5.84 |
| 99th percentile interval | 19.82 ms | 4.88 ms | 3.52 | 2.82 to 4.52 |

Lower is better for intervals. Wine returned from Present sooner over the whole replay in all 12 pairs. A return only tells us when the application could continue. A 120 Hz panel cannot display 982 distinct frames per second. The native rate varied from 70.82 to 394.77 calls per second. The last two native runs were much faster than the earlier ones. We kept both. The primary unpaced runs have no visibility record.

On ArmArc, the median share of elapsed run time in the host presentation call increased from 0.41% with pacing to 95.67% without it. The latter interval was 94.70% to 96.31%. The paced run spent 97.10% of elapsed time in requested sleeps. Without Sleep, the guest timestamp span covered 99.54% of host run time. ArmArc logged 4,100 frames per run, and there were no framebuffer errors in the visible Wine trials. Presentation includes waiting for the window system and submission. Counting that time as CPU translation would misidentify the problem.

### Time until a recognizable window appeared

A separate Blood observer launched the paced Aster demo and watched only the selected game window. It required 128 bright pixels and 10,000 darker pixels with a blue channel of at least 12 in the interior. The timer includes launch, polling for the window, connecting ScreenCaptureKit and receiving an image. Detection can miss earlier frames. All ten observers succeeded with zero overruns.

* With a new native cache or Wine profile, one cold pair produced 1.48 seconds for ArmArc and 10.52 seconds for Wine.
* Four alternating warm pairs produced medians of 0.492 seconds for ArmArc and 2.589 seconds for Wine. ArmArc ranged from 0.488 to 0.494 seconds. Wine ranged from 1.225 to 7.342 seconds. The first image delivered to the observer already contained recognizable content on ArmArc every time.
* The median paired ratio was 5.29, with a wide 95% interval of 2.50 to 14.85. This small sample supports the direction of the launch difference. The interval includes values below four. This measurement says nothing about response to input during gameplay.

### Where the unpaced run waited

In a separate visible sample, 1,983 of 2,029 main-thread samples landed in CAMetalLayer nextDrawable, and 1,973 continued into a semaphore wait. This locates a wait for a display buffer. It does not show a slow CPU instruction or prove that removing that wait would produce more visible frames.

The same unpaced executable completed 4,100 frames in each of three additional ArmArc runs with window output disabled. The timestamp spans were 1.147, 1.005 and 1.031 seconds. The engine still recorded 4,100 Metal samples each time. This mode skips window work and changes event handling, so it only estimates the cost of that part of the pipeline.

We also recorded three one-second window probes per engine starting shortly after launch. Wine's corresponding complete replays reported about 706, 727 and 798 Present calls per second. The probes saw 21, 31 and 29 interior changes. ArmArc's probes saw 2, 1 and 1 changes. Those native diagnostic processes had a 1,800-frame stop condition. Two native observations had too few changes for interval statistics. These short startup captures can stall and cover only part of a replay. They are a warning against equating a successful call with a visible frame. They cannot rank either route by displayed FPS.

### Dawn Crossing and Direct3D 11

ArmArc used its existing renderer. The baseline here is Sikarugir WineCX 24.0.7 with DXMT 0.81. We repeated the 180-frame scene in order until 4,100 Present calls, preserving the 16 ms sleep and adding the same guest clock sampling used in Aster. Each route reproduced all 30 Windows samples with the instrumented executable before testing. We used six pairs in each order, randomly arranged. Each timed run lasted more than a minute. All 12 WineCX runs logged Winemetal and feature level 11_0.

| Guest measurement | ArmArc | WineCX with DXMT | Paired ArmArc / baseline | 95% interval |
| --- | ---: | ---: | ---: | ---: |
| Completed Present calls per second | 57.96 | 53.15 | 1.091 | 1.084 to 1.094 |
| 1% low in calls per second | 52.99 | 44.43 | 1.169 | 1.126 to 1.222 |
| Median interval | 17.28 ms | 18.95 ms | 0.912 | 0.908 to 0.914 |
| 95th percentile interval | 17.71 ms | 20.44 ms | 0.867 | 0.865 to 0.868 |
| 99th percentile interval | 17.89 ms | 20.65 ms | 0.865 | 0.861 to 0.871 |

ArmArc led on mean call rate in all 12 pairs. It spent 97.8% of its elapsed run time in the requested sleeps. This scene says more about pacing and scheduler behavior than GPU capacity.

A first attempt at the second native trial stopped after 1,796 frames with exit code zero and no timestamp output. We retained that log and restarted the pair. There are 24 complete runs in the table. Each contains 4,099 intervals.

Continuous capture failed calibration on WineCX. Four pilots could not locate a full-size window and two saw only a frozen thumbnail. We changed the observation protocol before timing. We requested three individual game-window images per run. In 23 of the 24 runs we obtained three distinct images. The second WineCX run lacked a complete image set. The first WineCX and ninth native runs began with thumbnail-size snapshots. Keeping just the nine pairs with complete image sets and full-size initial images on both sides gave 1.091, with an interval of 1.088 to 1.094. This was an exploratory sensitivity check. The snapshots cannot establish how many images the panel displayed.

After the series, we tried continuous capture again. A shell pipeline stopped the WineCX observer with status 141 and left its guest running. The overlapping ArmArc observation saw only 77 changes in 60 seconds. We excluded both observations and corrected the observer script. On a sequential repeat, both processes completed, and both 60-second streams had zero queue overruns. The observer counted 2,425 changes in 2,656 WineCX samples and 2,633 in 2,670 ArmArc samples. macOS initially marked both windows offscreen. This shows the observer can sometimes collect moving images on both routes. One repeat cannot establish a reliable window rate. None of these extra runs entered the paired analysis.

## Which runtime can run each program?

ArmArc executed the two unmodified x64 D3D11 programs through its existing renderer. The Wine tests used the same guest bytes and isolated profiles.

| Engine | Moonmoth | Dawn Crossing |
| --- | --- | --- |
| ArmArc's current renderer | 48 of 48 samples and all 98,304 pixels matched Windows WARP | All 30 samples matched |
| Wine Devel 11.23 | Device creation failed, exit 11 | Device creation failed, exit 12 |
| Wine Devel 11.23 with DXMT 0.81 | Exit 3 | Exit 3 |
| Sikarugir WineCX 24.0.7 | Device creation failed, exit 11 | Device creation failed, exit 12 |
| Same WineCX with DXMT 0.81 | 48 of 48 samples and all 98,304 pixels matched Windows WARP | All 30 samples matched, motion in three window thumbnails and a clean exit |

The matched WineCX configurations used the same loader and Mac driver. With DXMT we verified Winemetal loading, feature level 11_0 and the corresponding Apple Metal libraries. The reference image identifies pixel values. Matching WARP does not identify the device on the Mac. The pinned Wine 11.23 build lacks the Mac driver exports that DXMT needs. Copying the DLLs into that build failed even after feature level selection. A separate Sikarugir Wine 11.0 trial failed during profile initialization. No failed run contributes to a performance ratio. [DXMT 0.81](https://github.com/3Shain/dxmt/releases/tag/v0.81) and [Sikarugir engines](https://github.com/Sikarugir-App/Engines/releases/tag/v1.0) identify the dependencies.

### Standalone Blood to DXMT test

A native ARM64 Blood program called the [native DXMT build](https://github.com/3Shain/dxmt/blob/f9bff574266e135291e00099de2268738b1f72ce/docs/DEVELOPMENT.md) directly. No Wine loader or Windows DLL was present. It requested a hardware device at 11_0, uploaded padded texture rows, and checked readback in seven cases, three processes each. All 21 outcomes matched expectations.

* All three regular and all three indexed Moonmoth renders reproduced the exact 384 by 256 Windows WARP frame. The existing ArmArc path handles the non-indexed case.
* The incorrect sampler produced only 31 of 48 correct samples every time and failed the image check as intended. The clear, degenerate triangle and two small texture cases each passed all 256 pixels.
* All 267 checked COM Release results were zero. This checks returned reference counts. Long sessions and heap leaks remain untested.

The host replayed graphics calls directly. Running a Windows executable this way still requires ArmArc to map guest objects, buffers, calls and lifetimes onto DXMT. We did not test presentation on this direct path. This Mac lacked Apple's Metal compiler. The lab used matching upstream AIR resources and a local LLVM 15 build of native Winemetal. DXMT logged missing adapter and thread services. A distributable build still needs a reproducible toolchain.

### Launch and recovery

The isolated Blood launcher driver used a hidden AppKit window and simulated confirmation. In 12 cases it recorded 26 checks and 10 launch requests. No case issued a duplicate launch request. One stopped before starting a guest when the private Wine loader disappeared. We counted launcher requests rather than every operating system child. The interactive confirmation dialog remains untested.

* Wine took over when static inspection rejected an unsupported import. Fifteen solved in one move, undid the move and exited. An independent native Snake test matched 20 interpreter frame tags, 7,520 cell centers and the expected pickups, pause, resume, collision and restart. These are game-state checks.
* Replacing a 2,048-byte executable with different bytes of the same length at the same path made Play run the replacement without inspecting it again. The native engine translated the new bytes. The stale decision was in the launcher.
* GetModuleHandleW worked for the current module and failed for a named module. Recheck selected ArmArc again. The same program worked under Wine. A real guest exit and an ArmArc runtime failure both produced status 124.
* If Wine disappeared after inspection, Play failed and the model continued to report Wine as available.

Keep one runtime per launch. Bind inspection to the actual bytes that will run, remember compatibility failures by game and engine build, and refresh missing engine state. Offer a new Wine launch after an explicit compatibility failure. Never infer that failure from a numeric exit code alone. A fresh process loses the previous session's unsaved state.

### Independent game and renderer selection

We used the [official Windows x64 MinGW release of The Powder Toy 100.1.400](https://github.com/The-Powder-Toy/The-Powder-Toy/releases/tag/v100.1.400). The executable matched the release digest. ArmArc rejected thread-local storage initialization and callbacks during inspection. There was no native FPS comparison.

The game ran offline with separate data directories. A local replay through its built-in Lua interface placed 81 dust particles, paused the simulation, released it at tick 15 and sampled it at ticks 50 and 65. The pass condition required the tracked particle to move down more than ten pixels from y=60 by tick 50, two different game-generated screenshots and a clean process exit. A preliminary pilot was excluded.

All nine default-profile runs passed that checkpoint, three per engine. We asked SDL for Direct3D 11. Every one of those processes logged 64 Direct3D 9 Present calls. The WineCX plus DXMT runs created an 11_1 device, failed at SetRotation, unloaded Winemetal and continued under D3D9. A loaded DLL or a successful device creation is insufficient proof of the active renderer. [DXMT 0.81's swap chain](https://github.com/3Shain/dxmt/blob/v0.81/src/d3d11/d3d11_swapchain.cpp#L877-L879) returns E_NOTIMPL. The [SDL2 rendering path](https://github.com/libsdl-org/SDL/blob/SDL2/src/render/direct3d11/SDL_render_d3d11.c#L888-L896) checks rotation on Windows 8 and later. We repeated the test on copies of the two WineCX profiles reporting Windows 7.

All six Windows 7 profile runs met the same gameplay checkpoint. Neither profile emitted any D3D9 presents. The control logged 64 DXGI Present1 calls per run. DXMT retained Winemetal at 11_1 in all three runs. It still reported a swap-effect warning and a generic unimplemented operation. The control logged a Vulkan setup failure before recording presentation calls.

We then repeated both routes with a longer pause to collect process samples. The DXMT stack led from Winemetal into Metal's presentDrawable. The control sampled MoltenVK presenting Metal drawables. The game-generated images showed the dust falling. Mac window snapshots were small thumbnails with a welcome overlay and could not establish final screen quality. These results establish a working D3D11 path for the tested game under both profiles. DXMT did not uniquely enable a new playable title here.

## Build identifiers

These runs used the local ArmArc development snapshot with Blood 0.0.25 and the engine builds below. The research branch contains the protocol and observations. It does not replace the checkout, ship the local test harness or include third-party binaries. The local harness retains the full trial logs. Identifiers are SHA-256.

| Input | Digest |
| --- | --- |
| Prism engine | `e54662f3788a82b9714acef1b6424b6043f285901601990197482fa0b7342b51` |
| ArmArc engine used for window measurements | `4925fdc76360f7a480996d054cfff6e79b1767eebb03d08acc3ef3a4d208570a` |
| ArmArc compatibility launcher | `62fdc6ea4149567e8eab03e34eaf6c776c2a59d07a34554dc6e8edc8013a349b` |
| Prism replay | `0143929c3aa1d4d4a81882ca862f578f6e086f03024c33448e0ad47f245ea7b7` |
| Aster with pacing | `12c141d9df5da6adb95ea38e7ae056cf7ddd182ed78eba4233076faf21f5c99f` |
| Aster without Sleep | `f221f7e78b334a7c70929f12dfdfe87c03e033d4223b74813c9ccb41d363605d` |
| Original Moonmoth | `b710f56282d63e4cedba49184a54a8d1a746a57c48d9af60aa9e1ea2bab85928` |
| Moonmoth WARP reference | `82a0588ead5ad05e6120f0b71642f942924596a9f4dd1b06454a9b9d5fddbed7` |
| Original Dawn Crossing | `a7bb01c723c489d6d3b9589ea1aff1cfe438735087a0fd1cf88ce517b5fbfd9a` |
| The Powder Toy | `df32b616b31dabae10b82028731ebdfd6867c872198b81f29d418cbafbf460c3` |
| Instrumented Dawn Crossing | `56783fe86dea9882ca880342dcdc52fa3f8f81443aa527f4846a6e4ac7ed12a7` |
