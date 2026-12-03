#!/bin/bash
# Analyze and run tb_seg_display with GHDL in a separate work dir; writes a VCD for the docs.
set -e
cd "$(dirname "$0")/.."
W=sim/build_display
mkdir -p $W
for f in components gates dff_en dff_en_p half_adder mux2_1 mux2_4 comp1 counterN bin2bcd4 seg7_dec seg_display; do
  ghdl -a --std=08 --workdir=$W src/$f.vhd
done
ghdl -a --std=08 --workdir=$W sim/tb_seg_display.vhd
ghdl --elab-run --std=08 --workdir=$W tb_seg_display --vcd=$W/tb_seg_display.vcd 2>&1 | tee $W/run.log
grep -q "PASSED" $W/run.log
