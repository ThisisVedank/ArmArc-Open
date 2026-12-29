# ArmArc for macOS

This Blood 0.0.25 package uses the macOS file picker, save panel and a scrollable AppKit report through the system `/usr/bin/osascript`. It needs a logged-in macOS desktop and the ArmArc CLI. It has no third-party UI dependencies.

## Build and open

Run these commands from the project root. If `./bin/armarc` is missing, build it first with `./scripts/build.sh`.

```sh
mkdir -p desktop/run-local
(cd desktop && ../.tools/blood build -o run-local/armarc-desktop)
./desktop/run-local/armarc-desktop
```

Choose a Windows `.exe`. The report shows the output of `./bin/armarc inspect FILE`. You can select and copy text, open another file, or close the window.

Choose **Save Assembly** to run `./bin/armarc emit FILE`. If translation fails, ArmArc shows the CLI diagnostic and leaves your files untouched. On success, choose a destination ending in `.s`. ArmArc saves stdout exactly as emitted, replacing the destination atomically. Cancel returns to the report.

ArmArc passes file paths and report text as separate process arguments. It never runs the selected executable or the emitted assembly.

## Noninteractive validation

After building, run these commands from the project root.

```sh
(cd desktop && ../.tools/blood test && ../.tools/blood check && ../.tools/blood lint)
./desktop/run-local/armarc-desktop --validate
```

The tests cover literal arguments, native report text, cancellation and exact saves in an in-memory filesystem. The validation command loads the real inspection report into an offscreen AppKit view and checks the text. It also checks that the CLI emits assembly for `fixtures/arithmetic.exe` and can inspect but rejects emission for `holdouts/byte_order.exe`. It opens no dialogs and writes no assembly files.

## App bundle

Run `./scripts/desktop.sh` in the repository root to build and validate `build/ArmArc.app`. Use **Build ARM64** on supported inputs to create a new folder named after your EXE with the suffix `.armarc`. It contains `program.s` and a native command-line program. The builder refuses an existing folder. The bundle includes the compiler and requires Apple command line tools for linking. It is a local development build without distribution signing or notarization.
