#!/usr/bin/env bash
# Downloads the model files and the free test homes. Run after install.sh, on a machine with internet
# (on Great Lakes, a login node). Safe to run again.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
source scripts/env.sh
mkdir -p data "$TORCH_HOME/hub/checkpoints"

get() { [ -s "$2" ] && { echo "[have] $2"; return; }; echo "[get]  $2"; wget -q --show-progress -O "$2.part" "$1" && mv "$2.part" "$2"; }

get https://github.com/ChaoningZhang/MobileSAM/raw/master/weights/mobile_sam.pt data/mobile_sam.pt
get https://github.com/IDEA-Research/GroundingDINO/releases/download/v0.1.0-alpha/groundingdino_swint_ogc.pth data/groundingdino_swint_ogc.pth
get https://github.com/WongKinYiu/yolov7/releases/download/v0.1/yolov7-e6e.pt data/yolov7-e6e.pt
BLIP=https://storage.googleapis.com/sfr-vision-language-research/LAVIS/models/BLIP2
get $BLIP/eva_vit_g.pth "$TORCH_HOME/hub/checkpoints/eva_vit_g.pth"
get $BLIP/blip2_pretrained.pth "$TORCH_HOME/hub/checkpoints/blip2_pretrained.pth"
python -c "from transformers import BertModel, BertTokenizer; BertTokenizer.from_pretrained('bert-base-uncased'); BertModel.from_pretrained('bert-base-uncased')"

for scenes in habitat_test_scenes hm3d_example; do
  python -m habitat_sim.utils.datasets_download --uids $scenes --data-path data/ --no-replace
done

# The full HM3D val homes (about 5.3 GB) need a Matterport API token: see CLAUDE.md. Pass it in the
# environment, never in a file in this repo:
#   MATTERPORT_TOKEN_ID=... MATTERPORT_TOKEN_SECRET=... bash scripts/download.sh
if [ -n "${MATTERPORT_TOKEN_ID:-}" ] && [ -n "${MATTERPORT_TOKEN_SECRET:-}" ]; then
  python -m habitat_sim.utils.datasets_download --uids hm3d_val_v0.2 --data-path data/ --no-replace \
    --username "$MATTERPORT_TOKEN_ID" --password "$MATTERPORT_TOKEN_SECRET"
elif [ ! -d data/scene_datasets/hm3d/val ]; then
  echo "[skip] HM3D val homes: no Matterport token. Only the free example home will have episodes."
fi

# ObjectNav episodes. v2, not the v1 set VLFM was evaluated on: v1 has no episodes in any free example
# home. With the full val homes, unpack all of v2 val; without them, only the one free home that has
# episodes (00861-GLAQ4DNUx5U, 28 of them). Same 6 targets either way.
HOME_ID=00861-GLAQ4DNUx5U
EPISODES=data/datasets/objectnav/hm3d/v2/val
if [ -d data/scene_datasets/hm3d/val ]; then WANT="objectnav_hm3d_v2/val/content/*"; else WANT="objectnav_hm3d_v2/val/content/${HOME_ID#*-}.json.gz"; fi
NEED_ZIP=1
if [ -d data/scene_datasets/hm3d/val ]; then
  [ "$(ls "$EPISODES/content" 2>/dev/null | wc -l)" -gt 1 ] && NEED_ZIP=0
else
  [ -s "$EPISODES/content/${HOME_ID#*-}.json.gz" ] && NEED_ZIP=0
fi
if [ "$NEED_ZIP" = 1 ]; then
  get https://dl.fbaipublicfiles.com/habitat/data/datasets/objectnav/hm3d/v2/objectnav_hm3d_v2.zip data/objectnav_hm3d_v2.zip
  mkdir -p "$EPISODES/content"
  unzip -o -j -q data/objectnav_hm3d_v2.zip objectnav_hm3d_v2/val/val.json.gz -d "$EPISODES"
  unzip -o -j -q data/objectnav_hm3d_v2.zip "$WANT" -d "$EPISODES/content"
  rm data/objectnav_hm3d_v2.zip
else
  echo "[have] $EPISODES ($(ls "$EPISODES/content" | wc -l) homes)"
fi

# With the full val homes, also the v1 val episodes VLFM's paper reports on (2000 in 20 homes). They
# were made with the v0.1 meshes; these are v0.2, the same homes with some fixes. vlfm.run reads v1 by
# default. The v0 test set (episodes/v0_test.json) is picked from these.
V1=data/datasets/objectnav/hm3d/v1/val
if [ -d data/scene_datasets/hm3d/val ]; then
  if [ "$(ls "$V1/content" 2>/dev/null | wc -l)" -lt 20 ]; then
    get https://dl.fbaipublicfiles.com/habitat/data/datasets/objectnav/hm3d/v1/objectnav_hm3d_v1.zip data/objectnav_hm3d_v1.zip
    mkdir -p "$V1/content"
    unzip -o -j -q data/objectnav_hm3d_v1.zip objectnav_hm3d_v1/val/val.json.gz -d "$V1"
    unzip -o -j -q data/objectnav_hm3d_v1.zip "objectnav_hm3d_v1/val/content/*" -d "$V1/content"
    rm data/objectnav_hm3d_v1.zip
  else
    echo "[have] $V1 ($(ls "$V1/content" | wc -l) homes)"
  fi
  [ -f episodes/v0_test.json ] && python scripts/episode_sets.py build episodes/v0_test.json
fi

# The episodes name scenes as hm3d_v0.2/val/<home>, with the scene config in hm3d_v0.2/.
V02=data/scene_datasets/hm3d_v0.2
if [ -d data/scene_datasets/hm3d/val ]; then
  # The full download has exactly that layout under hm3d/, so hm3d_v0.2 is just a link to it.
  # Remove the example-only layout below if an earlier run made it (only links and a copied config).
  if [ -d "$V02" ] && [ ! -L "$V02" ]; then
    rm -f "$V02/val/$HOME_ID" "$V02/example" "$V02/hm3d_annotated_basis.scene_dataset_config.json"
    rmdir "$V02/val" "$V02"
  fi
  ln -sfn hm3d "$V02"
else
  # Only the free example homes: their scene config lists homes under example/. Links make both paths
  # point at the downloaded example homes; nothing is moved.
  mkdir -p "$V02/val"
  [ -s "$V02/hm3d_annotated_basis.scene_dataset_config.json" ] || cp data/scene_datasets/hm3d/example/hm3d_annotated_basis.scene_dataset_config.json "$V02/"
  ln -sfn ../hm3d/example "$V02/example"
  ln -sfn "../../hm3d/example/$HOME_ID" "$V02/val/$HOME_ID"
fi

# vlfm.run will not start without this placeholder file
[ -s data/dummy_policy.pth ] || python -m vlfm.utils.generate_dummy_policy
echo; echo "Downloads finished."
