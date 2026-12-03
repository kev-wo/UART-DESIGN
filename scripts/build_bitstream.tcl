# Non-project batch build: synthesis -> place -> route -> bitstream, no run queue.
#   vivado -mode batch -source scripts/build_bitstream.tcl
# Output: bitstream/top_level.bit  (+ timing / utilization reports)
set root [file normalize [file join [file dirname [info script]] ..]]
set out  [file join $root bitstream]
file mkdir $out
set part xc7a100tcsg324-1

set srcs {
  components gates dff_en dff_en_p half_adder mux2_1 mux2_4 mux8_1 comp1 comp4 comp_ge4
  compeqN counter4 counterN regN bin2bcd4 seg7_dec seg_display clk_div debouncer
  fsm_controller traffic_light baud_gen uart_tx uart_rx addr_decoder irq_gen uart
  char_rom uart_fsm debuggable_tlc top_level
}
foreach f $srcs { read_vhdl [file join $root src $f.vhd] }
read_xdc [file join $root constraints pin_map.xdc]

synth_design -top top_level -part $part
opt_design
place_design
route_design
report_timing_summary -file [file join $out timing_summary.rpt]
report_utilization    -file [file join $out utilization.rpt]
write_bitstream -force [file join $out top_level.bit]
puts "BUILD OK: [file join $out top_level.bit]"
