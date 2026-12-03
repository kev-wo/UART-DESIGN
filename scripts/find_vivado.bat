@echo off
rem Sets VIVADO to vivado.bat (uses %VIVADO% if already set, else PATH, else C:\Xilinx\Vivado\*)
if defined VIVADO if exist "%VIVADO%" exit /b 0
for /f "delims=" %%V in ('where vivado.bat 2^>nul') do (set "VIVADO=%%V" & exit /b 0)
for /d %%D in ("C:\Xilinx\Vivado\*" "D:\Xilinx\Vivado\*" "C:\AMD\Vivado\*") do if exist "%%~D\bin\vivado.bat" set "VIVADO=%%~D\bin\vivado.bat"
if defined VIVADO exit /b 0
echo ERROR: Vivado not found. Set it first, e.g.:
echo     set VIVADO=C:\Xilinx\Vivado\2022.1\bin\vivado.bat
exit /b 1
