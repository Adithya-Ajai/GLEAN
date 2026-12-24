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
- **First VLFM search on the laptop, 2026-12-23:** one episode in home `00861-GLAQ4DNUx5U`, target sofa. Success, 0.06 m from the goal, SPL 0.33, 90 steps, 87 s. This is one episode, not a result.
  - Episodes are the HM3D ObjectNav **v2** val set, not the v1 set from the VLFM paper: v1 has no episodes in any free example home. v2 has 28 in this home, with the same 6 targets. `download.sh` fetches them and links the home where the episodes expect it.
  - **8 GB is not enough for all four models on the GPU.** Measured: desktop 0.8, YOLOv7 2.2, MobileSAM 0.2, GroundingDINO 0.8, BLIP-2 2.9 GB. `vlfm.run` then ran out of memory loading its PointNav policy (peak 7.7 GB). With YOLOv7 on the CPU (`CUDA_VISIBLE_DEVICES=""` for that server only, 0.5 s per image) the peak was 6.2 GB. On the CPU YOLOv7 runs in FP32, not FP16, so its detections may differ slightly from VLFM's own setup; on Great Lakes keep it on the GPU.
  - YOLOv7's weights need `TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1` on PyTorch 2.7 (set in `env.sh`).
- Not tested yet: Great Lakes, more than one episode in a row.
- **Likely Great Lakes problem:** the install runs on a login node with no GPU, so GroundingDINO probably builds without its GPU code there. The fix is probably CUDA 12.1 nvcc in the env plus `TORCH_CUDA_ARCH_LIST=8.6`, as the rtx50 path does for 12.0.
- **Full HM3D val homes on the laptop, 2026-12-24** (Matterport API token, about 5.3 GB): 100 homes with semantics. `download.sh` fetches them when `MATTERPORT_TOKEN_ID` and `MATTERPORT_TOKEN_SECRET` are set, and then unpacks the v1 (2000 episodes, 20 homes) and v2 (1000 episodes, 36 homes) val episodes. The token lives outside the repo; never commit it or print it.
- **v0 test set, picked 2026-12-24, before any v0 run:** `episodes/v0_test.json`. HM3D ObjectNav **v1** val, as in the VLFM paper, one episode per home in all 20 homes, `random.Random(0)`. Targets: sofa 7, chair 5, bed 3, toilet 2, tv_monitor 2, plant 1. v1 was made with the v0.1 meshes and these are v0.2, so expect small differences from the paper.
  - In v1 every `episode_id` is "0", so episodes are identified by their position in the home's content file. `build` checks each one's start position and target.
  - `python scripts/episode_sets.py build episodes/v0_test.json` (also run by `download.sh`) writes `data/datasets/objectnav/v0_test/val/`. Run it with `habitat.dataset.data_path=data/datasets/objectnav/v0_test/val/val.json.gz`.
  - 20 episodes is small: a success rate from it is about ±11 points (one standard error at 50%). It is for comparing GLEAN versions on the same searches, not for claiming VLFM's paper number.
  - Never tune on these. For looking at failures, use other v1 episodes or the v2 home `00861-GLAQ4DNUx5U`.
- **Next task:** run v0 (VLFM unchanged) on `episodes/v0_test.json`, save per-episode results, and tag `v0`. Decide where first: the laptop needs YOLOv7 on the CPU, Great Lakes does not.

### Running one search on the laptop

`launch_vlm_servers.sh` starts the servers in tmux, whose shells run `.bashrc` and turn Anaconda and ROS back on. Start them from a shell that has run `source scripts/env.sh` instead:

```bash
source scripts/env.sh
export MOBILE_SAM_CHECKPOINT=data/mobile_sam.pt CLASSES_PATH=vlfm/vlm/classes.txt \
  GROUNDING_DINO_CONFIG=GroundingDINO/groundingdino/config/GroundingDINO_SwinT_OGC.py \
  GROUNDING_DINO_WEIGHTS=data/groundingdino_swint_ogc.pth
"$VLFM_PYTHON" -m vlfm.vlm.grounding_dino --port 12181 &
"$VLFM_PYTHON" -m vlfm.vlm.blip2itm --port 12182 &
"$VLFM_PYTHON" -m vlfm.vlm.sam --port 12183 &
CUDA_VISIBLE_DEVICES="" "$VLFM_PYTHON" -m vlfm.vlm.yolov7 --port 12184 &   # CPU: 8 GB is not enough
# wait until all four print "Running on http://localhost:...", then:
"$VLFM_PYTHON" -m vlfm.run habitat.dataset.data_path=data/datasets/objectnav/hm3d/v2/val/val.json.gz \
  habitat_baselines.test_episode_count=1
```

Write the data path out in full: Hydra can't parse `{split}` in a command-line override.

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
