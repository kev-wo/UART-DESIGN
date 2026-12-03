@echo off
rem Builds bitstream\top_level.bit with Vivado in batch mode (no GUI). Takes ~5-10 min.
setlocal
cd /d "%~dp0"
call scripts\find_vivado.bat || (pause & exit /b 1)
echo Using %VIVADO%
if not exist bitstream mkdir bitstream
call "%VIVADO%" -mode batch -nojournal -log bitstream\build.log -source scripts\build_bitstream.tcl
if not exist bitstream\top_level.bit (
  echo.
  echo BUILD FAILED - see bitstream\build.log ^(search for ERROR^)
  pause & exit /b 1
)
echo.
echo BUILD OK: bitstream\top_level.bit
exit /b 0
