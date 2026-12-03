@echo off
rem Programs the board with bitstream\top_level.bit (board plugged in and switched on).
setlocal
cd /d "%~dp0"
call scripts\find_vivado.bat || (pause & exit /b 1)
if not exist bitstream\top_level.bit (echo No bitstream - run build.bat first & pause & exit /b 1)
call "%VIVADO%" -mode batch -nojournal -log bitstream\program.log -source scripts\program_board.tcl
findstr /c:"PROGRAM OK" bitstream\program.log >nul || (echo PROGRAMMING FAILED - see bitstream\program.log & pause & exit /b 1)
echo PROGRAM OK
exit /b 0
