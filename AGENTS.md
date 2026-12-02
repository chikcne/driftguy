# Agent Instructions

## After Making Changes

For every completed code or asset change, automatically:

1. **Verify** the Godot project loads cleanly (`godot --headless --path godot-proto --quit`) and check `git diff`.
2. **Commit** the changes with a concise, descriptive commit message.
3. **Push** to the remote branch (`git push`).
4. **Deploy to iPhone** by running `./godot-proto/deploy-ios.sh` (which repacks `DriftguyProto.pck`, builds with `xcodebuild`, and installs + launches on the connected iPhone). If no iPhone is connected or deployment fails, report the error clearly.
