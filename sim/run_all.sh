#!/usr/bin/env bash
# Analyse every source with GHDL and run all self-checking testbenches.
#   usage: sim/run_all.sh            (from the repository root)
#   VCD waveforms are written to sim/build/<tb>.vcd for viewing in GTKWave.
set -euo pipefail
cd "$(dirname "$0")/.."
W=sim/build
mkdir -p "$W"
SRC="components gates dff_en dff_en_p half_adder mux2_1 mux2_4 mux8_1 comp1 comp4 comp_ge4
     compeqN counter4 counterN regN bin2bcd4 seg7_dec seg_display clk_div debouncer
     fsm_controller traffic_light baud_gen uart_tx uart_rx addr_decoder irq_gen uart
     char_rom uart_fsm debuggable_tlc top_level"
for f in $SRC; do ghdl -a --std=08 --workdir=$W "src/$f.vhd"; done
ghdl -e --std=08 --workdir=$W top_level
status=0
for tb in tb_char_rom tb_baud_gen tb_uart tb_system; do
  ghdl -a --std=08 --workdir=$W "sim/$tb.vhd"
  extra=""
  [ "${VCD:-0}" = "1" ] && extra="--vcd=$W/$tb.vcd"
  echo "== $tb"
  ghdl --elab-run --std=08 --workdir=$W "$tb" --ieee-asserts=disable $extra 2>&1 \
     | sed 's/.*(report \(note\|error\)): //' > "$W/$tb.log" || true
  grep -E "PASSED|FAILED" "$W/$tb.log" || true
  grep -q "PASSED" "$W/$tb.log" || status=1
done
exit $status
