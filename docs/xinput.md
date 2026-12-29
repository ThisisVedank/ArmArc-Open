# XInput controllers

ArmArc starts with all four controller slots disconnected. Choose a source for the current engine process.

```sh
ARMARC_CONTROLLER=1 bin/armarc-engine play path/to/game.exe
ARMARC_CONTROLLER=keyboard bin/armarc-engine play path/to/game.exe
ARMARC_CONTROLLER=keyboard ARMARC_INPUT=validation/xinput/held.tsv \
  bin/armarc-engine run path/to/game.exe
```

Use `1` for already connected physical gamepads, `keyboard` for a virtual gamepad in slot 0, or `0` to disable controllers. An unset value also disables them. The engine accepts keyboard replay files for headless runs. Interactive play uses the window's own key state. No mode posts input to macOS.

## Physical gamepads

The [macOS adapter](../engine/xinput_macos.blood) polls Apple's [connected controllers](https://developer.apple.com/documentation/gamecontroller/gccontroller/controllers()) at most once per four milliseconds on the main thread. It examines up to 32 devices for [extended gamepad profiles](https://developer.apple.com/documentation/gamecontroller/gccontroller/extendedgamepad). It keeps previously assigned slots when the list changes order, then fills free slots in discovery order.

A, B, X, Y, the D-pad, shoulders, triggers, both sticks and their clicks map to their XInput counterparts. Menu maps to Start and Options to Back. Unavailable optional buttons have their capability bits cleared. Axes range from −32768 to 32767 with positive Y pointing up. Triggers range from 0 to 255. The game applies its own dead zones.

ArmArc does not pair controllers, set player indices, enable background monitoring or send vibration commands. The adapter leaves macOS in charge of focus and device discovery.

## Keyboard and replay

[Keyboard mode](../engine/xinput_poll.blood) reads the guest's virtual-key snapshot. It preserves normal keyboard input and maps held keys to the following controls.

| Keys | Gamepad |
| --- | --- |
| W, A, S, D | Left stick up, left, down, right |
| I, J, K, L | Right stick up, left, down, right |
| Arrows | D-pad |
| Space, B, X, Y | A, B, X, Y |
| Q, E | Left and right shoulders |
| Shift, Control | Left and right triggers |
| Z, V | Left and right stick clicks |
| Return, Backspace | Start, Back |

Opposing directions cancel. Keyboard axes and triggers travel to their endpoints. The replay format is a zero-based frame number, a tab, then comma-separated decimal virtual-key codes or `-` for no held keys. Each row replaces the previous set. See the [single-frame fixture](../validation/xinput/held.tsv).

## Windows interface

The [guest service](../engine/xinput.blood) accepts named imports from `xinput1_3.dll`, `xinput1_4.dll` and `xinput9_1_0.dll`. It checks the complete guest memory range before copying data. Mac object pointers never enter the guest.

| Function | Behavior |
| --- | --- |
| `XInputGetState` | Writes a 16-byte little-endian [state](https://learn.microsoft.com/en-us/windows/win32/api/xinput/ns-xinput-xinput_state). The packet changes when the reported controls or connection change. |
| `XInputGetCapabilities` | Accepts flags 0 and 1. Writes 20 bytes describing a gamepad, supported controls and silent motors. |
| `XInputEnable` | A false value reports neutral controls for connected slots. A nonzero value restores current input. [XInput 9.1.0](https://learn.microsoft.com/en-us/windows/win32/xinput/xinput-versions) lacks this export. |
| `XInputSetState` | Reads the four-byte vibration request. Zero succeeds. Nonzero requests return 50 for unsupported feedback. |

Status 1167 means disconnected. Status 160 means a null pointer, invalid slot or unsupported capabilities flag. An invalid mapped buffer on a connected slot stops the guest before any partial write. There is no battery, audio device, keystroke or ordinal-based XInput support.

## Verification

Run `./validation/xinput/check.sh` from the repository root after setup. It requires Clang and LLVM's `lld-link`. It runs nine Blood tests, reads an isolated [GameController snapshot](../validation/xinput/snapshot.blood), assembles the [Win64 guest](../validation/xinput/probe.S) once for each DLL and checks the interpreter and translated code. Set `ARMARC_ENGINE` to test an existing engine executable.

On the development Mac all 18 guest runs passed, covering a disconnected slot, a neutral keyboard pad and held-key replay. The detached Apple profile yielded `020000001a5140bf00c00020ff5f00e0` for a mixed button, trigger and axis sample. Its setters exist only in the fixture package. No physical gamepad was attached during validation, so live Bluetooth and USB input remain unverified.
