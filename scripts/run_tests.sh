#!/usr/bin/env bash
# Compile and run every testbench with GHDL.
# Usage: ./scripts/run_tests.sh   (from the repository root)
set -e
WORK=build
mkdir -p "$WORK"
ghdl -a --std=08 --workdir="$WORK" rtl/present/*.vhd rtl/simon/*.vhd tb/*.vhd
for tb in tb_present_encryption tb_present_decryption tb_simon_encryption; do
    echo "=== $tb ==="
    ghdl -e --std=08 --workdir="$WORK" "$tb"
    ghdl -r --std=08 --workdir="$WORK" "$tb" --ieee-asserts=disable-at-0
done
