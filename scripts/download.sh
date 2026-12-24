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
echo; echo "Downloads finished."
