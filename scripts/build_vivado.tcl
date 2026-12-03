# Creates the Vivado project, runs synthesis + implementation and writes the bitstream.
#   usage (from the repository root):
#     vivado -mode batch -source scripts/build_vivado.tcl          (full build)
#     vivado -mode gui   -source scripts/build_vivado.tcl -tclargs noimpl   (project only, open GUI)
# Result: vivado/uart_tlc.runs/impl_1/top_level.bit
set root [file normalize [file join [file dirname [info script]] ..]]
set proj_dir [file join $root vivado]

create_project uart_tlc $proj_dir -part xc7a100tcsg324-1 -force
set_property target_language VHDL [current_project]

# design sources (every block is our own VHDL, no IP)
set srcs {
  components gates dff_en dff_en_p half_adder mux2_1 mux2_4 mux8_1 comp1 comp4 comp_ge4
  compeqN counter4 counterN regN bin2bcd4 seg7_dec seg_display clk_div debouncer
  fsm_controller traffic_light baud_gen uart_tx uart_rx addr_decoder irq_gen uart
  char_rom uart_fsm debuggable_tlc top_level
}
foreach f $srcs { add_files -norecurse [file join $root src $f.vhd] }
set_property top top_level [get_filesets sources_1]

# constraints
add_files -fileset constrs_1 -norecurse [file join $root constraints pin_map.xdc]

# simulation sources (XSim). tb_system is the default simulation top.
foreach t {tb_char_rom tb_baud_gen tb_uart tb_seg_display tb_system} {
  add_files -fileset sim_1 -norecurse [file join $root sim $t.vhd]
}
set_property top tb_system [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {60ms} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

if {[lsearch $argv noimpl] >= 0} { return }

launch_runs synth_1 -jobs 4
wait_on_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
open_run impl_1
report_timing_summary -file [file join $proj_dir timing_summary.rpt]
puts "Bitstream: [file join $proj_dir uart_tlc.runs impl_1 top_level.bit]"
