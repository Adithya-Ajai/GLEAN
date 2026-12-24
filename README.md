# GLEAN

**Graph-based Learning for Exploration with Articulation and Negative feedback**

A robot that searches a house for a hidden object, opens drawers and cabinets to look inside, and learns from the ones that won't open.

> **Status:** early development. GLEAN is built on [VLFM](https://github.com/bdaiinstitute/vlfm). The first step is getting VLFM running on current hardware. No results yet.

## The idea

Most object search methods learn from what the robot *sees*. GLEAN also learns from what happens when the robot *tries something*.

If a drawer is stuck, the mug might still be inside. An empty drawer and a locked drawer mean different things, so GLEAN keeps two numbers for every container:

- **`p_object`**: the chance that the target is inside
- **`p_open`**: the chance that the robot can open it

| What happened | `p_object` | `p_open` | Likely next move |
|---|---|---|---|
| Opened, empty | Drops | Known | Search elsewhere |
| Gripper slipped | No change | Drops a little | Retry or change grasp |
| Seems locked | No change | Drops a lot | Move on, maybe return later |
| Couldn't reach | No change | No change | Move the base and retry |

## How it works

```
camera + depth
      |
      v
grid map + scene graph      rooms, containers, frontiers
      |
      v
belief                      p_object and p_open for each place
      |
      v
orchestrator                explore, open, retry, pick up or stop
      |
      v
action result  -->  back to the map and belief
```

1. **Map:** a grid map for driving and finding frontiers, and a scene graph for rooms, containers and frontiers.
2. **Belief:** frontiers start from a VLFM-style image-text score. Closed containers start from a language model's guess. Both are updated after every action.
3. **Orchestrator:** exploring and opening compete on the same scale:

   ```
   score = p_object * p_success / time
   ```

   For a container, `p_success` is `p_open`. For a frontier, it is the chance of reaching it.

## Roadmap

- [ ] **v0: VLFM baseline.** Port VLFM to newer GPUs and save baseline results.
- [ ] **v1: Belief.** Add the scene graph, closed containers, and updates when a place is empty.
- [ ] **v2: Arm feedback.** Learn from slipped, locked and unreachable attempts, using simulated force readings.
- [ ] **v3: Cost.** Include travel and arm time in each decision.
- [ ] **Full orchestrator.** Pick up the object, recover from failures, and know when to quit.

## Planned experiments

The main question: **does learning from failed arm actions help the robot find objects faster?**

- Compare v0 to v3 on the same episodes, with separate sets for visible and hidden objects.
- Raise the arm failure rate from 0% to 50% and measure success and search time.
- Include two extra baselines: VLFM that opens every container it passes, and a planner that uses only a language model.

## Setup

Full instructions will be added once the port works. The plan is two environments:

- **Simulator:** Habitat and the main code, with PyTorch on the CPU
- **Vision models:** a recent PyTorch build on the GPU, running as separate servers

With Habitat-Sim installed, these scenes download without an account:

```bash
python -m habitat_sim.utils.datasets_download --uids habitat_test_scenes --data-path data/
python -m habitat_sim.utils.datasets_download --uids hm3d_example --data-path data/
python -m habitat_sim.utils.datasets_download --uids replica_cad_dataset --data-path data/
```

The full HM3D dataset needs [access from Matterport](https://matterport.com/habitat-matterport-3d-research-dataset).

## Related work

- [VLFM](https://arxiv.org/abs/2312.03275): vision-language frontier maps, and the base of this repo
- [SSF](https://arxiv.org/abs/2611.00499): combines image and geometry evidence in one belief for interactive search
- [SCOUT](https://arxiv.org/abs/2603.05642): interactive object search over 3D scene graphs
- [PhysVLMM](https://arxiv.org/abs/2610.40539): physical beliefs about how doors and drawers will open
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
