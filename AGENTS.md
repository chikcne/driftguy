# Agent Instructions

## Workflow: one worktree per thread, landed automatically

Several threads work on this repo at once. Each works on its own branch in its own worktree, and lands on `main` by itself when it is done.

This is the user's standing, explicit permission to land on `main` in this repo with `./land.sh`. It overrides any general rule to ask before merging or pushing to `main`. Do not ask, and do not open a pull request.

For every completed code or asset change:

1. **Verify** that the change works and check `git diff`. Godot exits 0 even when scripts fail to parse, so read the output of `godot --headless --path godot-proto --quit` for `ERROR` lines (run it with `--import` first in a new worktree).
2. **Commit** to this worktree's branch with a concise, descriptive message. Include the `.uid` files Godot generates for new scripts and shaders.
3. **Land** with `./land.sh`. It rebases onto the latest `main`, checks that the game loads, pushes, and updates the local `main` checkout. It retries by itself if another thread lands first.
4. **Deploy to iPhone**, on the Mac only: run `godot-proto/deploy-ios.sh` from the main checkout (the first entry of `git worktree list`), after landing. The Xcode project is gitignored and exists only there, and `main` holds every thread's work, so one thread's build does not drop another's. If no iPhone is connected or deployment fails, report the error clearly. On other machines, skip this and say the change is not on the phone yet.

Rules:

- Land each finished request, including follow-ups in the same thread, from the same worktree. Small and often keeps conflicts small.
- Do not land unfinished or broken work, or work the user asked to hold or try out first.
- If `land.sh` stops on a conflict, resolve it yourself, keeping the intent of both sides, then recheck the affected behaviour and rerun it. Ask the user only when the two changes want opposite things.
- Do not edit, commit or switch branches in the main checkout or in another thread's worktree. Do not push to `main` any other way, and never force-push.
- `production` is separate. Landing never touches it; promote to it only when the user asks.
