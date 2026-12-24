#!/usr/bin/env bash
# Run on a Great Lakes login node: bash check_greatlakes.sh
# Read-only. Prints what is needed to write the install and job scripts.

section() { printf '\n== %s ==\n' "$1"; }

section "Slurm accounts"
my_accounts 2>/dev/null || sacctmgr -n show assoc user="$USER" format=account%30,partition%20,qos%30

section "GPU partitions"
sinfo -o "%.18P %.6D %.14l %G" | grep -E "PARTITION|gpu|viz"

section "Modules"
for name in python mamba conda cuda singularity apptainer gcc tmux; do
  echo "-- $name"
  module -t spider "$name" 2>&1 | grep -i "^$name" | tail -3
done

section "Storage"
df -h "$HOME" | tail -1
ls -d /scratch/*_root/*/"$USER" 2>/dev/null || echo "No scratch folder found"

section "System"
grep PRETTY_NAME /etc/os-release
ldd --version | head -1
command -v tmux git wget unzip
