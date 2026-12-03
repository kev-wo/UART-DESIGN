# Programs the Nexys A7 over USB-JTAG with bitstream/top_level.bit
#   vivado -mode batch -source scripts/program_board.tcl
set root [file normalize [file join [file dirname [info script]] ..]]
set bit  [file join $root bitstream top_level.bit]
if {![file exists $bit]} { puts "ERROR: $bit not found - run build.bat first"; exit 1 }

open_hw_manager
connect_hw_server -allow_non_jtag
open_hw_target
set dev [lindex [get_hw_devices xc7a100t*] 0]
if {$dev eq ""} { puts "ERROR: no xc7a100t found - is the board plugged in and on?"; exit 1 }
current_hw_device $dev
refresh_hw_device -update_hw_probes false $dev
set_property PROBES.FILE {} $dev
set_property FULL_PROBES.FILE {} $dev
set_property PROGRAM.FILE $bit $dev
program_hw_devices $dev
puts "PROGRAM OK"
close_hw_target
disconnect_hw_server
close_hw_manager
