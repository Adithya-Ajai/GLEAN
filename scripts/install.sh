#!/usr/bin/env bash
# Installs everything GLEAN v0 (plain VLFM) needs, in one folder, without sudo.
#   bash scripts/install.sh            Great Lakes and most NVIDIA cards (PyTorch 2.1, CUDA 12.1)
#   GPU=rtx50 bash scripts/install.sh  RTX 50-series laptops (PyTorch 2.7, CUDA 12.8)
# Safe to run again: finished steps are skipped. GLEAN_ENV sets where it goes (about 15 GB).
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_DIR="${GLEAN_ENV:-$HOME/glean_env}"
GPU="${GPU:-default}"
MM="$ENV_DIR/bin/micromamba"
export MAMBA_ROOT_PREFIX="$ENV_DIR/mamba" PIP_CACHE_DIR="$ENV_DIR/pip_cache" PYTHONNOUSERSITE=1
mkdir -p "$ENV_DIR/done"

step() {  # step <name> <command...>: runs once, stops the script if it fails
  if [ -f "$ENV_DIR/done/$1" ]; then echo "[skip] $1"; return; fi
  echo; echo "=== $1 ==="; "${@:2}"; touch "$ENV_DIR/done/$1"
}
run() { "$MM" run -p "$ENV_DIR/py" "$@"; }

get_micromamba() {
  curl -fsSL https://conda.anaconda.org/conda-forge/linux-64/micromamba-2.9.0-0.tar.bz2 | tar -xj -C "$ENV_DIR" bin/micromamba
}
make_env() {
  # "headless" renders without a screen, which a cluster needs. It works on a laptop too.
  "$MM" create -y -p "$ENV_DIR/py" -c conda-forge -c aihabitat \
    python=3.9 "habitat-sim=0.2.4=*headless_bullet*" numpy=1.26.4 "pip<25" "setuptools<70" git tmux wget unzip cxx-compiler libopengl libegl
}
torch_default() { run pip install torch==2.1.0 torchvision==0.16.0; }
torch_rtx50() { run pip install torch==2.7.1 torchvision==0.22.1 --index-url https://download.pytorch.org/whl/cu128; }
vision_models() {
  run pip install "spacy<3.8" salesforce-lavis==1.0.2 "opencv-python-headless==4.5.5.64" numpy==1.26.4
  run pip install --no-build-isolation --no-deps \
    "git+https://github.com/IDEA-Research/GroundingDINO.git@eeba084341aaa454ce13cb32fa7fd9282fc73a67"
}
vlfm_deps() {
  run pip install "flask>=2.3.2" "seaborn>=0.12.2" "open3d>=0.17.0" timm==0.4.12 supervision==0.6.0 addict yapf pycocotools trimesh \
    habitat-lab==0.2.420230405 habitat-baselines==0.2.420230405 numpy==1.26.4 \
    "git+https://github.com/naokiyokoyama/frontier_exploration.git" \
    "git+https://github.com/ChaoningZhang/MobileSAM.git" \
    "git+https://github.com/naokiyokoyama/depth_camera_filtering"
}
one_opencv() {  # other packages pull in a second copy, and the two overwrite each other
  run pip uninstall -y opencv-python opencv-python-headless
  run pip install --no-deps opencv-python-headless==4.5.5.64
}
this_repo() {
  run pip install --no-deps --no-build-isolation -e "$REPO"
  [ -d "$REPO/yolov7" ] || git clone --depth 1 https://github.com/WongKinYiu/yolov7.git "$REPO/yolov7"
  [ -d "$REPO/GroundingDINO" ] || git clone --depth 1 https://github.com/IDEA-Research/GroundingDINO.git "$REPO/GroundingDINO"
}

step micromamba get_micromamba
step python_and_habitat make_env
if [ "$GPU" = rtx50 ]; then step torch torch_rtx50; else step torch torch_default; fi
step vision_models vision_models
step vlfm_deps vlfm_deps
step one_opencv one_opencv
step this_repo this_repo
echo; echo "Installed. Next: bash scripts/download.sh, then scripts/check_install.sh on a machine with a GPU"
