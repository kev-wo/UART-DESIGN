@echo off
rem Sets VIVADO to the full path of vivado.bat.
rem Order: %VIVADO% -> saved scripts\vivado_path.txt -> PATH -> %XILINX_VIVADO% ->
rem        common install folders on C:/D:/E: -> ask the user once (answer is saved).
if defined VIVADO if exist "%VIVADO%" exit /b 0
set "VIVADO="
if exist "%~dp0vivado_path.txt" set /p VIVADO=<"%~dp0vivado_path.txt"
if defined VIVADO if exist "%VIVADO%" exit /b 0
set "VIVADO="
for /f "delims=" %%V in ('where vivado.bat 2^>nul') do if not defined VIVADO set "VIVADO=%%V"
if defined VIVADO exit /b 0
if defined XILINX_VIVADO if exist "%XILINX_VIVADO%\bin\vivado.bat" set "VIVADO=%XILINX_VIVADO%\bin\vivado.bat"
if defined VIVADO exit /b 0
for %%R in (C D E) do (
  for /d %%D in ("%%R:\Xilinx\Vivado\*" "%%R:\Xilinx\*" "%%R:\AMD\Vivado\*" "%%R:\AMD\*" "%%R:\AMDDesignTools\*" "%%R:\Program Files\Xilinx\Vivado\*" "%%R:\Tools\Xilinx\Vivado\*") do (
    if exist "%%~D\bin\vivado.bat" set "VIVADO=%%~D\bin\vivado.bat"
    if exist "%%~D\Vivado\bin\vivado.bat" set "VIVADO=%%~D\Vivado\bin\vivado.bat"
  )
)
if defined VIVADO exit /b 0

echo.
echo Vivado was not found automatically.
echo In Vivado's Tcl Console type:   puts $env(XILINX_VIVADO)
echo and paste the folder it prints below (for example C:\Xilinx\Vivado\2022.1)
echo.
set "VDIR="
set /p VDIR=Vivado folder: 
if not defined VDIR goto :fail
set "VDIR=%VDIR:"=%"
set "VDIR=%VDIR:/=\%"
if exist "%VDIR%\bin\vivado.bat" set "VIVADO=%VDIR%\bin\vivado.bat"
if exist "%VDIR%\vivado.bat" set "VIVADO=%VDIR%\vivado.bat"
if /i "%VDIR:~-10%"=="vivado.bat" if exist "%VDIR%" set "VIVADO=%VDIR%"
if not defined VIVADO goto :fail
>"%~dp0vivado_path.txt" echo %VIVADO%
echo Saved: %VIVADO%
exit /b 0
:fail
echo ERROR: no vivado.bat found under "%VDIR%"
exit /b 1
