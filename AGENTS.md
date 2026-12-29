# Agent Instructions

## Workflow: one worktree per thread, landed automatically

Several threads work on this repo at once. Each works on its own branch in its own worktree, and lands on `main` by itself when it is done.

This is the user's standing, explicit permission to land on `main` in this repo with `./land.sh`. It overrides any general rule to ask before merging or pushing to `main`. Do not ask, and do not open a pull request.

For every completed code or asset change:

1. **Verify** that the change works and check `git diff`. Godot exits 0 even when scripts fail to parse, so read the output of `godot --headless --path godot-proto --quit` for `ERROR` lines, and run `godot-proto/tools/run.py checks` for changes to how the game plays (it also does a new worktree's first import).
2. **Commit** to this worktree's branch with a concise, descriptive message. Include the `.uid` files Godot generates for new scripts and shaders.
3. **Land** with `./land.sh`. It rebases onto the latest `main`, checks that the game loads, pushes, and updates the local `main` checkout. It retries by itself if another thread lands first.
4. **Deploy to iPhone**, on the Mac only: run `godot-proto/deploy-ios.sh` from the main checkout (the first entry of `git worktree list`), after landing. The Xcode project is gitignored and exists only there, and `main` holds every thread's work, so one thread's build does not drop another's. If no iPhone is connected or deployment fails, report the error clearly. On other machines, skip this and say the change is not on the phone yet.

## Heavy runs go through the queue

Start every Godot tool (censuses, test drives, benchmarks, `verify_*`, screenshots) with `godot-proto/tools/run.py`, not with `godot` directly:

```
godot-proto/tools/run.py census 35 7 biome=hell + census 35 99 biome=hell
godot-proto/tools/run.py checks
godot-proto/tools/run.py --window urban_shots from=urban_path shots=<folder>
```

- It imports only when needed, runs at most a quarter of the machine's threads at once across all worktrees, waits for memory, starts a run again if the memory guard kills it, and stops one that floods errors or grows past 1.5 GB. More runs at once finish no sooner: the processor is limited by its power.
- Put all the runs you need in one command, separated by `+`. It returns when they are done, with a short report of each and the path of its full log.
- For more than ten minutes of work, start it in the background and do something else or end the turn. Do not poll with `sleep`: each look re-reads the whole conversation.
- Try a change on one seed and a short stretch (`census 5 7 600`) before a full census on several seeds.
- Benchmarks compare only when they ran under the same load: put both sides in one command.

## Landing rules

- Land each finished request, including follow-ups in the same thread, from the same worktree. Small and often keeps conflicts small.
- Do not land unfinished or broken work, or work the user asked to hold or try out first.
- If `land.sh` stops on a conflict, resolve it yourself, keeping the intent of both sides, then recheck the affected behaviour and rerun it. Ask the user only when the two changes want opposite things.
- Do not edit, commit or switch branches in the main checkout or in another thread's worktree. Do not push to `main` any other way, and never force-push.
- `production` is separate. Landing never touches it; promote to it only when the user asks.
