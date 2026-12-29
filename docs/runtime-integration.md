# Launch recovery, Metal presentation and native Direct3D

This work follows the [paired experiments](dec28-results.md). Keep the existing render path as the default while we test the alternatives. Each process has one Windows runtime.

## Launcher

Bind checks to the game contents and the engine build. An executable replaced with one of equal size must trigger a recheck before Play. Verify the digest of the bytes the native translator consumes. The Wine helper must validate the original file before handing the path to Wine. Wine reopens the file, so this last check cannot guarantee protection against a concurrent replacement.

Remember an explicit rejection of a Windows operation for that combination and offer a separate Wine launch if available. Explain that running state will be lost. Honor an explicit engine selection and refresh missing engines. A guest exiting with 124 and a guest exhausting its instruction budget must never count as evidence of missing API support. Check process behavior with tiny Windows fixtures and the launcher.

## Metal presentation

Make the new path opt-in. Limit outstanding drawable requests and preserve synchronization for games that request it. Drain at transitions and report when presentation fails. Record acquisition, submission and completion separately. Time unpaced Aster with the same guest and native engine on both sides, including a warmup. Check frame counts, window sizes, visibility and queue use. Report completed calls separately from displayed frames. Keep the baseline default until separate display and latency tests support a change.

## Direct3D 11

Use the unmodified Windows Moonmoth executable. Transfer guest draw state through a checked Blood adapter to native ARM64 DXMT, and return the staging copy to the guest. Check all 48 samples and all 98,304 pixels against a Windows reference. Require a backend diagnostic, resource release and a negative control that cannot silently use another renderer. Keep native libraries and build artifacts out of version control.

## Independent game

Use an openly distributed Windows game, a fixed scene and isolated profiles. Record the first failure on each route. Compare speed only when the same game reaches a verified checkpoint and completes the same work. Refuse to assign an FPS value to a failed launch. The retail CrossOver app and physical input-to-display measurements remain separate requirements.
