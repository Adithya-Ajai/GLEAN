"""Checks that each part of the install works. Run it with scripts/check_install.sh."""
import importlib
import subprocess
import sys
import tempfile

import numpy as np

failed = []


def check(name, fn, required=True):
    try:
        note = fn()
        print(f"ok    {name}" + (f": {note}" if note else ""))
    except Exception as e:  # noqa: BLE001 - report every kind of failure and carry on
        print(f"{'FAIL' if required else 'skip'}  {name}: {type(e).__name__}: {str(e)[:300]}")
        if required:
            failed.append(name)


def gpu():
    import torch

    if not torch.cuda.is_available():
        raise RuntimeError("PyTorch sees no GPU. Expected on a login node; on a GPU node, something is wrong.")
    x = torch.rand(512, 512, device="cuda")
    (x @ x).sum().item()  # an unsupported card fails here, not above
    p = torch.cuda.get_device_properties(0)
    return f"{p.name}, {p.total_memory / 2**30:.0f} GB, PyTorch {torch.__version__}"


def modules():
    names = [
        "vlfm.mapping.value_map", "vlfm.mapping.obstacle_map", "vlfm.mapping.object_point_cloud_map",
        "vlfm.policy.itm_policy", "vlfm.policy.habitat_policies", "vlfm.policy.utils.pointnav_policy",
        "vlfm.vlm.blip2itm", "vlfm.vlm.grounding_dino", "vlfm.vlm.sam", "vlfm.vlm.yolov7",
        "vlfm.utils.vlfm_trainer", "vlfm.run", "frontier_exploration",
    ]
    for n in names:
        importlib.import_module(n)
    from vlfm.vlm import blip2itm, grounding_dino, sam

    # These modules hide a missing library until the model is used, so look for it now.
    for module, name in [(blip2itm, "load_model_and_preprocess"), (grounding_dino, "load_model"), (sam, "sam_model_registry")]:
        if not hasattr(module, name):
            raise ImportError(f"{module.__name__} could not load {name}")
    return f"{len(names)} modules"


def render():
    """Draws a small room, so it needs no downloads."""
    import habitat_sim
    import torch
    import trimesh

    with tempfile.TemporaryDirectory() as d:
        room = trimesh.creation.box((6, 3, 6))
        room.invert()
        block = trimesh.creation.box((1, 1, 1))
        block.apply_translation((0, -1, -2))
        path = f"{d}/room.glb"
        trimesh.Scene([room, block]).export(path)
        cfg = habitat_sim.SimulatorConfiguration()
        cfg.scene_id = path
        cfg.gpu_device_id = 0 if torch.cuda.is_available() else -1  # -1: slow, but needs no GPU
        cam = habitat_sim.CameraSensorSpec()
        cam.uuid, cam.sensor_type, cam.resolution, cam.position = "depth", habitat_sim.SensorType.DEPTH, [120, 160], [0, 0, 0]
        agent = habitat_sim.agent.AgentConfiguration()
        agent.sensor_specifications = [cam]
        sim = habitat_sim.Simulator(habitat_sim.Configuration(cfg, [agent]))
        depth = np.array(sim.get_sensor_observations()["depth"])
        sim.close()
    if depth.max() <= 0:
        raise RuntimeError("the picture came out empty")
    how = "on the GPU" if torch.cuda.is_available() else "without a GPU"
    return f"{how}, depth from {depth[depth > 0].min():.1f} to {depth.max():.1f} m"


def render_safely():
    """A graphics failure ends the whole process, so draw in a separate one."""
    p = subprocess.run([sys.executable, __file__, "render"], capture_output=True, text=True)
    lines = [x for x in p.stdout.splitlines() if x.startswith("depth: ")]
    if p.returncode or not lines:
        raise RuntimeError(" | ".join((p.stdout + p.stderr).strip().splitlines()[-3:]) or "it crashed")
    return lines[-1][7:]


if sys.argv[1:] == ["render"]:
    print("depth: " + render())
    sys.exit()

check("Python libraries", modules)
check("Habitat can draw", render_safely)
check("GPU", gpu)
print("\nAll good." if not failed else f"\nProblems with: {', '.join(failed)}")
sys.exit(bool(failed))
