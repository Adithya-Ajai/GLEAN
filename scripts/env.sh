# Turns on the GLEAN environment:  source scripts/env.sh
GLEAN_ENV="${GLEAN_ENV:-$HOME/glean_env}"
export PATH="$GLEAN_ENV/py/bin:$PATH" PYTHONNOUSERSITE=1 VLFM_PYTHON="$GLEAN_ENV/py/bin/python"
export HF_HOME="${HF_HOME:-$GLEAN_ENV/models/hf}" TORCH_HOME="${TORCH_HOME:-$GLEAN_ENV/models/torch}"
# Only this repo: a PYTHONPATH from elsewhere (ROS, for one) points at packages for another Python
export PYTHONPATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Let the graphics library find the machine's own NVIDIA driver. System folders go first: an active
# Anaconda sets this to its own folder, which lists only Mesa, and Habitat then finds no CUDA device.
export __EGL_VENDOR_LIBRARY_DIRS="/etc/glvnd/egl_vendor.d:/usr/share/glvnd/egl_vendor.d${__EGL_VENDOR_LIBRARY_DIRS:+:$__EGL_VENDOR_LIBRARY_DIRS}"
export MAGNUM_LOG=quiet HABITAT_SIM_LOG=quiet
# PyTorch 2.6+ refuses pickled model files by default; YOLOv7's weights are one. Only the official
# files from download.sh are loaded. PyTorch 2.1 ignores this.
export TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1
