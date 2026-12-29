# WinMM sound effects

ArmArc exposes one waveform output device to a trusted Windows x64 program. In `play` and exported apps the first successful open starts an [AVAudioEngine](https://developer.apple.com/documentation/avfaudio/avaudioengine) on the default Mac output. Set `ARMARC_MUTE=1` to keep an interactive session silent. The `run`, `interpret` and `capture` commands always use a silent clock and leave the hardware alone.

## Supported calls

| Guest call | Behavior |
| --- | --- |
| `waveOutGetNumDevs`, `waveOutOpen` | Device 0 and `WAVE_MAPPER` select the same device. `WAVE_FORMAT_QUERY` validates the format without opening it. |
| `waveOutPrepareHeader`, `waveOutWrite` | Validate the Win64 header and data pages. Playback copies interleaved PCM into a host-owned buffer. A prepared block can be shortened to a whole number of frames. |
| `waveOutPause`, `waveOutRestart` | Pause the stream, including buffers queued before the first restart. Resume at the paused position. |
| `waveOutGetPosition` | Supports samples, bytes and milliseconds. Other requests return milliseconds and update the type field. |
| `waveOutReset` | Stop playback, mark all queued headers done and return the position to zero. |
| `waveOutUnprepareHeader`, `waveOutClose` | Return `WAVERR_STILLPLAYING` for a busy header or device. Finish or reset before releasing it. |

The guest supplies ordinary [WAVEFORMATEX PCM](https://learn.microsoft.com/en-us/windows/win32/api/mmeapi/ns-mmeapi-waveformatex). The bridge accepts unsigned 8-bit or signed little-endian 16-bit samples, mono or stereo, at 8,000 to 96,000 Hz. It validates block alignment and byte rate. The limits are 32 prepared headers, 16 queued buffers, one second per buffer and two seconds of remaining audio. A full queue returns `MMSYSERR_NOMEM`.

The bridge accepts `CALLBACK_NULL` only. Guest callbacks, looping headers, compressed or floating-point formats, audio capture, volume control, DirectSound and XAudio2 are outside this implementation. No Windows address is passed to AVFAudio.

## Timing and guest memory

The [player node](https://developer.apple.com/documentation/avfaudio/avaudioplayernode) consumes Float32 samples. The bridge reads its rendered frame count to determine completion. Muted execution uses the guest clock, including virtual sleep. Completion sets `WHDR_DONE` and clears `WHDR_INQUEUE` on the [original header](https://learn.microsoft.com/en-us/windows/win32/api/mmeapi/ns-mmeapi-wavehdr). The guest must keep it allocated and leave its data pointer and length intact until completion.

The host updates headers at Windows service boundaries, including after each guest sleep. A guest that only spins on memory cannot observe completion until it yields to the host. The reported position counts rendered frames, which can precede sound at the speakers by the hardware latency.

## Silent verification

On an Apple Silicon Mac, run these commands at the repository root. The Windows fixture requires Clang and `lld-link`. Set `LLD_LINK` if needed.

```sh
./validation/audio/check.sh
(cd engine && BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release -k waveOut)
```

The first command builds a freestanding x64 guest that submits one original low-amplitude impulse. It checks flags, position, pause, reset and close on the interpreter and translated ARM64 path with audio muted. The second checks queue limits, bad guest pointers, status codes, timing and PCM conversion. Three tests use [offline manual rendering](https://developer.apple.com/documentation/avfaudio/performing-offline-audio-processing) to verify mono and stereo samples in memory, including queue order through a pause and restart. They require manual mode before the graph starts and have no fallback to a speaker. These checks do not measure physical output latency or confirm audible playback.
