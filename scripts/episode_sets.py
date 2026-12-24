"""Fixed episode sets for comparing GLEAN versions on the same searches.

  python scripts/episode_sets.py pick  --source v1 --seed 0 --out episodes/v0_test.json
  python scripts/episode_sets.py build episodes/v0_test.json

pick: chooses one episode per home, at random with a fixed seed, and writes the list (which goes in git).
      It will not overwrite a list: a test set is chosen once, before any tuning.
build: writes data/datasets/objectnav/<list name>/val/ with only the listed episodes, in the same format as
       the source set, so `python -m vlfm.run habitat.dataset.data_path=...` can run exactly those.
"""
import argparse
import gzip
import json
import random
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SOURCES = {
    "v1": REPO / "data/datasets/objectnav/hm3d/v1/val",
    "v2": REPO / "data/datasets/objectnav/hm3d/v2/val",
}


def load(path: Path) -> dict:
    with gzip.open(path, "rt") as f:
        return json.load(f)


def save(data: dict, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(path, "wt") as f:
        json.dump(data, f)


def home_of(scene_id: str) -> str:
    return scene_id.split("/")[-2]  # hm3d/val/00800-TEEsavR23oF/TEEsavR23oF.basis.glb -> 00800-TEEsavR23oF


def pick(args: argparse.Namespace) -> None:
    out = Path(args.out)
    if out.exists():
        sys.exit(f"{out} already exists. A test set is picked once; delete it by hand only if that is intended.")
    content = sorted((SOURCES[args.source] / "content").glob("*.json.gz"))
    if not content:
        sys.exit(f"No episodes in {SOURCES[args.source]}. Run scripts/download.sh with the full HM3D val homes.")
    rng = random.Random(args.seed)
    chosen = []
    for path in content:  # sorted, so the same seed always gives the same list
        episodes = load(path)["episodes"]
        home = home_of(episodes[0]["scene_id"])
        if home in args.exclude:
            continue
        # Identify an episode by its place in the home's file: in v1 every episode_id is "0".
        index = rng.randrange(len(episodes))
        e = episodes[index]
        chosen.append({
            "home": home,
            "index": index,
            "object_category": e["object_category"],
            "start_position": e["start_position"],  # checked by build
            "geodesic_distance": round(e["info"]["geodesic_distance"], 3),
        })
    listing = {
        "source": f"HM3D ObjectNav {args.source} val",
        "rule": f"one episode per home: random.Random({args.seed}).randrange over each home's episodes, homes in sorted file order; index is the position in the home's content file",
        "excluded_homes": sorted(args.exclude),
        "episodes": chosen,
    }
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(listing, indent=2) + "\n")
    print(f"Wrote {len(chosen)} episodes to {out}")


def build(args: argparse.Namespace) -> None:
    listing = json.loads(Path(args.list).read_text())
    source = SOURCES[listing["source"].split()[2]]
    dest = REPO / "data/datasets/objectnav" / Path(args.list).stem / "val"
    wanted: dict = {}
    for e in listing["episodes"]:
        wanted.setdefault(e["home"], []).append(e)
    found = 0
    for path in sorted((source / "content").glob("*.json.gz")):
        data = load(path)
        if not data["episodes"] or home_of(data["episodes"][0]["scene_id"]) not in wanted:
            continue
        keep = []
        for want in wanted[home_of(data["episodes"][0]["scene_id"])]:
            e = data["episodes"][want["index"]]
            if e["object_category"] != want["object_category"] or e["start_position"] != want["start_position"]:
                sys.exit(f"{want['home']} episode {want['index']} is not the listed one: has the source changed?")
            keep.append(e)
        data["episodes"] = keep
        found += len(keep)
        save(data, dest / "content" / path.name)  # goals_by_category and category maps are kept as they are
    if found != len(listing["episodes"]):
        sys.exit(f"Found {found} of {len(listing['episodes'])} listed episodes in {source}")
    save(load(source / "val.json.gz"), dest / "val.json.gz")
    print(f"Wrote {found} episodes to {dest.relative_to(REPO)}")
    print(f"Run: python -m vlfm.run habitat.dataset.data_path={(dest / 'val.json.gz').relative_to(REPO)}")


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
sub = parser.add_subparsers(dest="command", required=True)
p = sub.add_parser("pick")
p.add_argument("--source", choices=SOURCES, default="v1")
p.add_argument("--seed", type=int, default=0)
p.add_argument("--exclude", nargs="*", default=[], help="homes to leave out, e.g. ones already looked at")
p.add_argument("--out", required=True)
p.set_defaults(fn=pick)
b = sub.add_parser("build")
b.add_argument("list")
b.set_defaults(fn=build)
args = parser.parse_args()
args.fn(args)
