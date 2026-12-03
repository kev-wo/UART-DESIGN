# ModelSim / Questa script: compile everything, run one testbench, show waveforms.
#   from the repository root:   vsim -do "do sim/modelsim/run_sim.do tb_system"
#   testbenches: tb_system (default) tb_uart tb_baud_gen tb_char_rom tb_seg_display
onbreak {resume}
quietly set tb tb_system
if {$argc > 0} { quietly set tb $1 }

quit -sim
if {[file exists sim/modelsim/work]} { vdel -lib sim/modelsim/work -all }
vlib sim/modelsim/work
vmap work sim/modelsim/work

foreach f {components gates dff_en dff_en_p half_adder mux2_1 mux2_4 mux8_1 comp1 comp4
           comp_ge4 compeqN counter4 counterN regN bin2bcd4 seg7_dec seg_display clk_div
           debouncer fsm_controller traffic_light baud_gen uart_tx uart_rx addr_decoder
           irq_gen uart char_rom uart_fsm debuggable_tlc top_level} {
  vcom -93 -quiet -work work src/$f.vhd
}
foreach t {tb_char_rom tb_baud_gen tb_uart tb_seg_display tb_system} {
  vcom -93 -quiet -work work sim/$t.vhd
}

vsim -voptargs=+acc work.$tb
configure wave -signalnamewidth 1

switch $tb {
  tb_system {
    add wave -divider "Board I/O"
    add wave /tb_system/greset /tb_system/sscs /tb_system/sw1 /tb_system/sw2
    add wave /tb_system/mstl /tb_system/sstl
    add wave -radix unsigned /tb_system/bcd2 /tb_system/bcd1
    add wave /tb_system/rxd /tb_system/txd
    add wave -divider "Traffic light"
    add wave /tb_system/dut/state /tb_system/dut/count
    add wave -divider "UART FSM <-> UART bus"
    add wave /tb_system/dut/irq /tb_system/dut/sel /tb_system/dut/rw /tb_system/dut/addr
    add wave -radix hex /tb_system/dut/bus_c2u /tb_system/dut/bus_u2c
    add wave /tb_system/dut/u_cpu/q2 /tb_system/dut/u_cpu/q1 /tb_system/dut/u_cpu/q0
    add wave -radix unsigned /tb_system/dut/u_cpu/idx
    add wave /tb_system/dut/u_cpu/busy /tb_system/dut/u_cpu/i_inv
    add wave -divider "UART status"
    add wave /tb_system/dut/u_uart/tdre /tb_system/dut/u_uart/rdrf
    add wave -radix hex /tb_system/dut/u_uart/sccr
    add wave -radix unsigned /tb_system/nrx
  }
  tb_uart {
    add wave /tb_uart/clk /tb_uart/sel /tb_uart/rw /tb_uart/addr
    add wave -radix hex /tb_uart/din /tb_uart/dout
    add wave /tb_uart/irq /tb_uart/txd /tb_uart/rxd
    add wave /tb_uart/dut/en_bclk /tb_uart/dut/tdre /tb_uart/dut/rdrf /tb_uart/dut/oe /tb_uart/dut/fe
    add wave /tb_uart/dut/u_tx/q1 /tb_uart/dut/u_tx/q0 -radix unsigned /tb_uart/dut/u_tx/bct
    add wave -radix hex /tb_uart/dut/u_tx/tsr
    add wave /tb_uart/dut/u_rx/q1 /tb_uart/dut/u_rx/q0
    add wave -radix unsigned /tb_uart/dut/u_rx/ct1 /tb_uart/dut/u_rx/ct2
    add wave -radix hex /tb_uart/dut/u_rx/rsr /tb_uart/dut/u_rx/rdr
  }
  default { add wave -r /$tb/* }
}

run -all
wave zoom full
echo "=== $tb finished: look for PASSED / FAILED in the transcript above ==="
