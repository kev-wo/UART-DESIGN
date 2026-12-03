@echo off
rem Runs a ModelSim/Questa simulation with waveforms.
rem   usage: modelsim.bat [testbench]     default tb_system
rem   testbenches: tb_system tb_uart tb_baud_gen tb_char_rom tb_seg_display
setlocal
cd /d "%~dp0"
set TB=%1
if "%TB%"=="" set TB=tb_system
call :findvsim || (pause & exit /b 1)
echo Using %VSIM%   testbench %TB%
start "" "%VSIM%" -do "do sim/modelsim/run_sim.do %TB%"
exit /b 0

:findvsim
if defined VSIM if exist "%VSIM%" exit /b 0
set "VSIM="
if exist "%~dp0sim\modelsim\vsim_path.txt" set /p VSIM=<"%~dp0sim\modelsim\vsim_path.txt"
if defined VSIM if exist "%VSIM%" exit /b 0
set "VSIM="
for /f "delims=" %%V in ('where vsim.exe 2^>nul') do if not defined VSIM set "VSIM=%%V"
if defined VSIM exit /b 0
for %%R in (C D E N) do (
  for /d %%D in ("%%R:\modeltech*" "%%R:\intelFPGA\*" "%%R:\intelFPGA_lite\*" "%%R:\intelFPGA_pro\*" "%%R:\questasim*" "%%R:\Mentor\*" "%%R:\Xilinx\*") do (
    if exist "%%~D\win64\vsim.exe" set "VSIM=%%~D\win64\vsim.exe"
    if exist "%%~D\win32aloem\vsim.exe" set "VSIM=%%~D\win32aloem\vsim.exe"
    if exist "%%~D\modelsim_ase\win32aloem\vsim.exe" set "VSIM=%%~D\modelsim_ase\win32aloem\vsim.exe"
    if exist "%%~D\questa_fse\win64\vsim.exe" set "VSIM=%%~D\questa_fse\win64\vsim.exe"
  )
)
if defined VSIM exit /b 0
echo.
echo ModelSim was not found automatically.
echo Paste the full path of vsim.exe (e.g. C:\intelFPGA\20.1\modelsim_ase\win32aloem\vsim.exe)
set "VSIM="
set /p VSIM=vsim.exe path: 
if not defined VSIM exit /b 1
set "VSIM=%VSIM:"=%"
set "VSIM=%VSIM:/=\%"
if not exist "%VSIM%" (echo ERROR: "%VSIM%" not found & exit /b 1)
>"%~dp0sim\modelsim\vsim_path.txt" echo %VSIM%
exit /b 0
