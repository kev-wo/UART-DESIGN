@echo off
rem Opens PuTTY on the board's COM port: 38400 8N1, no flow control, CR -> new line.
rem   usage: terminal.bat [COMx]      (default COM6)
setlocal
set COM=%1
if "%COM%"=="" set COM=COM6
set PUTTY=
for /f "delims=" %%P in ('where putty.exe 2^>nul') do set "PUTTY=%%P"
if not defined PUTTY if exist "C:\Program Files\PuTTY\putty.exe" set "PUTTY=C:\Program Files\PuTTY\putty.exe"
if not defined PUTTY if exist "C:\Program Files (x86)\PuTTY\putty.exe" set "PUTTY=C:\Program Files (x86)\PuTTY\putty.exe"
if not defined PUTTY (echo PuTTY not found - open it manually: Serial, %COM%, 38400 & pause & exit /b 1)
set K=HKCU\Software\SimonTatham\PuTTY\Sessions\UART_DEMO
reg add "%K%" /v Protocol          /t REG_SZ    /d serial /f >nul
reg add "%K%" /v SerialLine        /t REG_SZ    /d %COM%  /f >nul
reg add "%K%" /v SerialSpeed       /t REG_DWORD /d 38400  /f >nul
reg add "%K%" /v SerialDataBits    /t REG_DWORD /d 8      /f >nul
reg add "%K%" /v SerialStopHalfbits /t REG_DWORD /d 2     /f >nul
reg add "%K%" /v SerialParity      /t REG_DWORD /d 0      /f >nul
reg add "%K%" /v SerialFlowControl /t REG_DWORD /d 0      /f >nul
reg add "%K%" /v CRImpliesLF       /t REG_DWORD /d 1      /f >nul
start "" "%PUTTY%" -load UART_DEMO
echo PuTTY opened on %COM% at 38400 8N1.
exit /b 0
