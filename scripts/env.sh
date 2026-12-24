# Turns on the GLEAN environment:  source scripts/env.sh
GLEAN_ENV="${GLEAN_ENV:-$HOME/glean_env}"
export PATH="$GLEAN_ENV/py/bin:$PATH" PYTHONNOUSERSITE=1 VLFM_PYTHON="$GLEAN_ENV/py/bin/python"
export HF_HOME="${HF_HOME:-$GLEAN_ENV/models/hf}" TORCH_HOME="${TORCH_HOME:-$GLEAN_ENV/models/torch}"
export PYTHONPATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)${PYTHONPATH:+:$PYTHONPATH}"
# Let the graphics library find the machine's own NVIDIA driver
export __EGL_VENDOR_LIBRARY_DIRS="${__EGL_VENDOR_LIBRARY_DIRS:-/etc/glvnd/egl_vendor.d:/usr/share/glvnd/egl_vendor.d}"
export MAGNUM_LOG=quiet HABITAT_SIM_LOG=quiet
