# GLEAN: context for Claude Code

A robot finds an object hidden in a home where every door, drawer and cabinet starts closed, and picks it up.
The project decides **where to look** and **where to stand**. It is built on VLFM, and the long-term target is the ForageBench benchmark.

## Where things stand

- The repo is VLFM (MIT license) plus setup scripts. VLFM's own code is unchanged.
- `scripts/install.sh` was tested on a machine with no GPU: every VLFM module loads, Habitat draws a scene, and YOLOv7 and MobileSAM run.
- **Laptop, 2026-12-23:** `GPU=rtx50 bash scripts/install.sh`, `download.sh` and `check_install.sh` all pass ("All good": 13 modules, Habitat draws on the GPU, PyTorch 2.7.1+cu128). Fixes needed on the way:
  - GroundingDINO's GPU code needs CUDA 12.8 nvcc and gcc 13 inside the env (the system's CUDA 12.0 can't build for RTX 50), and a two-line `value.type()` → `value.scalar_type()` patch for PyTorch 2.7. Both are in `install.sh`.
  - An active Anaconda sets `__EGL_VENDOR_LIBRARY_DIRS` to a Mesa-only folder, so Habitat found no CUDA device. `env.sh` now puts the system folders first. It also no longer passes on an outside `PYTHONPATH` (ROS Jazzy adds Python 3.12 packages to it).
- Downloaded on the laptop: all model weights, BERT, `habitat_test_scenes` and `hm3d_example` (in `data/scene_datasets/`).
- Not tested yet: BLIP-2 and GroundingDINO inference on real images, whether all four models fit in 8 GB, Great Lakes.
- **Likely Great Lakes problem:** the install runs on a login node with no GPU, so GroundingDINO probably builds without its GPU code there. The fix is probably CUDA 12.1 nvcc in the env plus `TORCH_CUDA_ARCH_LIST=8.6`, as the rtx50 path does for 12.0.
- **Next task:** run one VLFM search in the free HM3D example home on the laptop.

## Machines

- **Laptop:** Ubuntu 24, RTX 5060 with 8 GB. Needs PyTorch built for CUDA 12.8 (`GPU=rtx50`). Memory will be tight with all four vision models loaded.
- **Great Lakes (U-M cluster, Slurm, no sudo):** the main place to run VLFM. The `spgpu` partition has A40 cards with 48 GB. Install and download on a login node, run on a GPU node.
- **MacBook Air M5, 16 GB:** editing, and tests that need no simulator.

## Commands

```bash
bash scripts/check_greatlakes.sh   # lists Slurm accounts, partitions and modules
bash scripts/install.sh            # safe to rerun; finished steps are skipped
bash scripts/download.sh           # model files and free scenes
source scripts/env.sh              # turn the environment on
bash scripts/check_install.sh
sbatch --account=ACCOUNT --partition=spgpu scripts/greatlakes_check.sbatch
./scripts/launch_vlm_servers.sh    # VLFM's four vision models, in tmux
python -m vlfm.run                 # VLFM's HM3D evaluation; needs the full HM3D data
```

## Plan

| Version | Adds |
|---|---|
| v0 | VLFM unchanged, about 20 saved searches |
| v1 | One belief over frontiers, closed doors, drawers and cabinets; time as a cost; check an object up close before stopping |
| v2 | Rule-based standing spots: no collision, within reach, room for the drawer to open, new spot after a failure |
| v3 | A small model that predicts which standing spots work |
| Later | Memory of a home across searches; ForageBench |

Tag each version in git so all of them can be rerun on the same episodes.

## Design decisions

- **Belief:** one number per frontier, door, drawer and cabinet, plus one entry for places not seen yet. They sum to 1. Not a voxel grid: a heavy belief map is slow, and thinking time counts on a real robot.
- **The belief replaces VLFM's choice of frontier.** VLFM's image score feeds into it. Do not keep two maps and average them.
- **Choosing:** chance x success / time.
- **Keep the decision separate:** `action = choose_action(belief, robot_state, options)`. In VLFM the choice is in `_get_best_frontier` in `vlfm/policy/itm_policy.py`.
- **Failures:** "opened and empty" lowers the chance the object is there. "Couldn't open" or "couldn't reach" does not.
- **Homes:** scanned HM3D homes have no drawers that open. Use ReplicaCAD for v1 onward. VLFM only accepts HM3D or MP3D and a fixed target list, so this needs small edits and new episodes.

## Evidence so far

From our own simulation of 3,000 generated homes. The arm model, failure rates and homes are assumptions, so trust the order, not the percentages.

| Version | Found and picked up in 10 minutes |
|---|---|
| SSF-like belief, stops 0.9 m away | 15% |
| Same belief, rule-based standing spots | 39% |
| Fused belief, rule-based spots | 41% |
| Fused belief, learned spots | 44.5% |
| If it knew the right room | 81% |

- Averaging the two maps was about 6 points worse than one belief.
- VLFM's image scores added nothing measurable. Test this with real images before dropping them.
- RL did no better than plain supervised learning for standing spots, and lookahead gained about 2% for search order. **RL is not in the plan.**
- Feeding arm reach back into the belief gave no gain. Not in the plan.

## Working rules

- Finish v0 before changing any VLFM code. Bugs must be traceable to one side.
- Pick the test episodes before tuning, and never tune on them.
- Always compare v1 onward against the same belief without the new part.
- Report "reached the object" and "picked it up" separately.
- Record failed and negative results too. Do not claim a gain without a run that shows it.
- Never commit scenes, model weights, videos, or Matterport tokens.
- Explain ideas in simple words with a short example before showing code.

## Check before claiming

- Similar work exists for every separate piece. Call the belief "SSF-style", not SSF: it is written from the paper's idea.
- ForageBench's public repo had stubs for its skills and no scenes or episodes when last checked in December 2026. Check again before planning around it.
- RTNav's repo has VLFM on PyTorch 2.1 (its VLFM folder is MIT). No license was visible at the top of that repo, so do not copy its other code without asking its authors.

## Papers

VLFM 2312.03275, SSF 2611.00499, SCOUT 2603.05642, RTNav 2608.26496, MoMa-Pos 2403.19940, N2M 2509.18671, PhysVLMM 2610.40539 (all arXiv). ForageBench: https://m-and-m-lab.github.io/ForageBench/
