@echo off
rem ONE-CLICK DEMO: build (only if no bitstream yet) -> program board -> open terminal.
rem   usage: demo.bat [COMx]          (default COM6)
rem   force a rebuild: delete the "bitstream" folder or run build.bat
setlocal
cd /d "%~dp0"
if not exist bitstream\top_level.bit (
  echo === Building bitstream ^(first time only, ~5-10 min^) ===
  call build.bat || exit /b 1
)
echo === Programming the board ===
call program.bat || exit /b 1
echo === Opening the serial terminal ===
call terminal.bat %1
echo.
echo Now press CPU_RESET on the board: "Mg_Sr" appears in PuTTY.
echo Hold BTNC ~1 s for a car, type any key in PuTTY to swap the message case.
pause
