@echo off
setlocal
pushd "%~dp0" || exit /b 1
echo Emu Karts - Windows simulation and Xbox controller check
echo Host %PROCESSOR_ARCHITECTURE% %PROCESSOR_ARCHITEW6432%
where swiftc >nul 2>&1
if errorlevel 1 (
  echo Install Swift and the Windows SDK from https://www.swift.org/install/windows/ first.
  goto failed
)
choice /M "Include a connected Xbox controller"
set "pad="
if errorlevel 2 goto run
set "pad=-Controller"
:run
powershell.exe -NoProfile -File "Tools\Windows\Smoke.ps1" -Reference "native.txt" %pad%
if errorlevel 1 goto failed
echo Checks passed. Graphics, audio and Steam still require separate tests.
popd
pause
exit /b 0
:failed
echo Windows check incomplete.
popd
pause
exit /b 1
