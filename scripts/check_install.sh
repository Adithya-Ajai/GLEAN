#!/usr/bin/env bash
# Run on a machine with a GPU (on Great Lakes, inside a GPU job).
cd "$(dirname "${BASH_SOURCE[0]}")/.."
source scripts/env.sh
python scripts/check_install.py
