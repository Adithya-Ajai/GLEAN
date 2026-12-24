# GLEAN

**Graph-based Learning for Exploration with Articulation and Negative feedback**

A robot that finds an object hidden somewhere in a closed-up home and picks it up. It decides **where to look** and **where to stand** so its arm can reach.

> **Status:** early development. GLEAN is built on [VLFM](https://github.com/bdaiinstitute/vlfm), and the first step is running VLFM unchanged. VLFM now installs and runs on an RTX 5060 laptop, and the v0 test episodes are picked. No benchmark results yet.

## The idea

Every door, drawer and cabinet starts closed, so looking around isn't enough. Robots on this task often go to the wrong place, or stop in a spot the arm can't work from. GLEAN targets both:

1. **One belief for every place the object could be.** Unexplored areas, closed doors, drawers and cabinets each get a chance of holding the object. The robot weighs that chance against the time it takes. An empty drawer lowers its own chance and raises the others.
2. **Standing spots the arm can use.** Before acting, the robot lists spots around the target and rejects those where it would hit something, can't reach, or would block the drawer.

## How it works

```
camera + depth
      |
      v
map                    free space, unexplored areas, doors, drawers, cabinets
      |
      v
belief                 chance the object is in each place
      |
      v
choose                 best chance for the time, or stop
      |
      v
drive, pick a spot, act
      |
      v
result  -->  back to the map and belief
```

## Roadmap

- [ ] **v0: VLFM.** Run it unchanged and save baseline results.
  - [x] Install scripts for Linux with no sudo, including RTX 50-series cards
  - [x] Install check passes on an RTX 5060 laptop (8 GB)
  - [x] First VLFM search: found a sofa in a free HM3D home, 90 steps (one episode, not a result)
  - [x] Full HM3D val homes downloaded
  - [x] Test set picked before any runs: 20 episodes, one per home ([episodes/v0_test.json](episodes/v0_test.json))
  - [ ] Run v0 on the test set and save per-episode results
  - [ ] Install check on Great Lakes
- [ ] **v1: Belief.** Doors, drawers, cabinets and unexplored areas in one list, with time as a cost.
- [ ] **v2: Standing spots.** Rules based on collisions, reach, and room for the drawer to open.
- [ ] **v3: Learned standing spots.** A small model trained on which spots worked.
- [ ] **Later: Memory.** Remember what was found where, for the next search in the same home.

## Planned experiments

- The same belief with and without good standing spots, on the same homes.
- Separate test sets for visible and hidden objects.
- Two scores for each run: reached the object, and picked it up.

## Setup

Needs Linux and an NVIDIA GPU. No sudo needed. Uses about 15 GB, plus model files and scenes.

```bash
bash scripts/install.sh        # on RTX 50-series cards: GPU=rtx50 bash scripts/install.sh
bash scripts/download.sh
bash scripts/check_install.sh  # on a machine with a GPU
```

On U-M's Great Lakes, run the first two on a login node, then:

```bash
sbatch --account=YOUR_ACCOUNT --partition=spgpu scripts/greatlakes_check.sbatch
```

`check_install.sh` should end with `All good.` Everything installs into `~/glean_env` (set `GLEAN_ENV` to change it). Run `source scripts/env.sh` to turn it on.

### Tested on

| Machine | Install check | VLFM search | Notes |
|---|---|---|---|
| Laptop, RTX 5060 8 GB, Ubuntu 24 | Passes | Works | YOLOv7 must run on the CPU: all four models on the GPU need more than 8 GB |
| No GPU | All but the GPU check | Not tried | VLFM modules load and Habitat draws, slowly |
| Great Lakes, A40 | Not yet | Not yet | |

### HM3D homes and episodes

`download.sh` gets three free HM3D example homes, and episodes for one of them. VLFM's benchmark needs the full HM3D homes, which need [access from Matterport](https://matterport.com/habitat-matterport-3d-research-dataset). Once access is approved, make an API token at [my.matterport.com/settings/account/devtools](https://my.matterport.com/settings/account/devtools), then:

```bash
MATTERPORT_TOKEN_ID=... MATTERPORT_TOKEN_SECRET=... bash scripts/download.sh
```

This adds the 100 val homes (about 5.3 GB), the HM3D ObjectNav v1 and v2 val episodes, and the v0 test set. Keep the token out of this repo.

### Running a search

VLFM uses four vision models, each running as a small server. Start them, wait until each prints `Running on http://localhost:...`, then run the test set:

```bash
source scripts/env.sh
export MOBILE_SAM_CHECKPOINT=data/mobile_sam.pt CLASSES_PATH=vlfm/vlm/classes.txt \
  GROUNDING_DINO_CONFIG=GroundingDINO/groundingdino/config/GroundingDINO_SwinT_OGC.py \
  GROUNDING_DINO_WEIGHTS=data/groundingdino_swint_ogc.pth
"$VLFM_PYTHON" -m vlfm.vlm.grounding_dino --port 12181 &
"$VLFM_PYTHON" -m vlfm.vlm.blip2itm --port 12182 &
"$VLFM_PYTHON" -m vlfm.vlm.sam --port 12183 &
CUDA_VISIBLE_DEVICES="" "$VLFM_PYTHON" -m vlfm.vlm.yolov7 --port 12184 &   # on the CPU, for 8 GB cards

"$VLFM_PYTHON" -m vlfm.run habitat.dataset.data_path=data/datasets/objectnav/v0_test/val/val.json.gz
```

On a card with more memory, drop `CUDA_VISIBLE_DEVICES=""` so YOLOv7 runs on the GPU, as in VLFM. VLFM's own launcher, `scripts/launch_vlm_servers.sh`, does the same in tmux, but only works if your `.bashrc` doesn't turn on another Python, such as Anaconda or ROS.

### Test episodes

[episodes/v0_test.json](episodes/v0_test.json) lists the 20 episodes every version is compared on: HM3D ObjectNav v1 val, as in VLFM's paper, one in each of its 20 homes, picked with a fixed seed before any runs. Never tune on them. [scripts/episode_sets.py](scripts/episode_sets.py) picks and builds episode sets. With 20 episodes, a success rate is only accurate to about ±11 points, so the set is for comparing versions on the same searches, not for matching VLFM's published numbers.

### Changes to VLFM's setup

VLFM's code is unchanged. To run on newer GPUs and PyTorch 2.7, the setup:

- builds GroundingDINO's GPU code with CUDA 12.8, with a two-line fix for PyTorch 2.7
- sets `TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1`, because PyTorch 2.6 and later refuse YOLOv7's weight file by default
- uses episode set v1 on the HM3D v0.2 meshes. VLFM's paper used the v0.1 meshes, so expect small differences.

VLFM's original instructions are in [README_VLFM.md](README_VLFM.md).

## Related work

- [VLFM](https://arxiv.org/abs/2312.03275): vision-language frontier maps, and the base of this repo
- [SSF](https://arxiv.org/abs/2611.00499): a belief that covers closed containers. GLEAN's belief is SSF-style, extended to room doors and whole homes
- [SCOUT](https://arxiv.org/abs/2603.05642): interactive object search over 3D scene graphs
- [RTNav](https://arxiv.org/abs/2608.26496): real-time object navigation, with a version of VLFM on newer PyTorch
- [MoMa-Pos](https://arxiv.org/abs/2403.19940) and [N2M](https://arxiv.org/abs/2509.18671): choosing where a mobile robot should stand
- [ForageBench](https://m-and-m-lab.github.io/ForageBench/): a benchmark for interactive object search

## Credits

GLEAN is built on [VLFM](https://github.com/bdaiinstitute/vlfm) by Naoki Yokoyama, Sehoon Ha, Dhruv Batra, Jiuguang Wang and Bernadette Bucher. If you use this code, please cite their paper:

```bibtex
@inproceedings{yokoyama2024vlfm,
  title={VLFM: Vision-Language Frontier Maps for Zero-Shot Semantic Navigation},
  author={Naoki Yokoyama and Sehoon Ha and Dhruv Batra and Jiuguang Wang and Bernadette Bucher},
  booktitle={International Conference on Robotics and Automation (ICRA)},
  year={2024}
}
```

## License

VLFM is released under the MIT License, and its copyright notice is kept in [LICENSE](LICENSE). Changes in this repo use the same license.

## Author

Adithya Ajai, Robotics MS student at the University of Michigan
