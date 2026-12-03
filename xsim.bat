@echo off
rem Simulates with Vivado's simulator (XSim) and opens the waveform viewer.
rem   usage: xsim.bat [testbench]     default tb_system
rem   testbenches: tb_system tb_uart tb_baud_gen tb_char_rom tb_seg_display
setlocal
cd /d "%~dp0"
set TB=%1
if "%TB%"=="" set TB=tb_system
call scripts\find_vivado.bat || (pause & exit /b 1)
for %%I in ("%VIVADO%") do set "VBIN=%%~dpI"
if not exist sim\xsim mkdir sim\xsim
cd sim\xsim

> files.prj (
  for %%F in (components gates dff_en dff_en_p half_adder mux2_1 mux2_4 mux8_1 comp1 comp4 comp_ge4 compeqN counter4 counterN regN bin2bcd4 seg7_dec seg_display clk_div debouncer fsm_controller traffic_light baud_gen uart_tx uart_rx addr_decoder irq_gen uart char_rom uart_fsm debuggable_tlc top_level) do echo vhdl work "../../src/%%F.vhd"
  for %%T in (tb_char_rom tb_baud_gen tb_uart tb_seg_display tb_system) do echo vhdl work "../%%T.vhd"
)

> wave.tcl (
  echo add_wave [get_objects /%TB%/*]
  if /i "%TB%"=="tb_system" (
    echo add_wave [get_objects /tb_system/dut/state /tb_system/dut/count /tb_system/dut/irq /tb_system/dut/sel /tb_system/dut/rw /tb_system/dut/addr /tb_system/dut/bus_c2u /tb_system/dut/bus_u2c]
    echo add_wave [get_objects /tb_system/dut/u_cpu/q2 /tb_system/dut/u_cpu/q1 /tb_system/dut/u_cpu/q0 /tb_system/dut/u_cpu/idx /tb_system/dut/u_cpu/busy /tb_system/dut/u_cpu/i_inv]
  )
  if /i "%TB%"=="tb_uart" (
    echo add_wave [get_objects /tb_uart/dut/en_bclk /tb_uart/dut/tdre /tb_uart/dut/rdrf /tb_uart/dut/oe /tb_uart/dut/fe /tb_uart/dut/u_tx/tsr /tb_uart/dut/u_rx/rsr /tb_uart/dut/u_rx/rdr]
  )
  echo run all
)

echo === Compiling ===
call "%VBIN%xvhdl.bat" -prj files.prj || (echo COMPILE FAILED & pause & exit /b 1)
echo === Elaborating %TB% ===
call "%VBIN%xelab.bat" -debug typical work.%TB% -s %TB%_sim || (echo ELABORATE FAILED & pause & exit /b 1)
echo === Simulating (PASSED / FAILED appears in the Tcl console) ===
call "%VBIN%xsim.bat" %TB%_sim -gui -tclbatch wave.tcl
