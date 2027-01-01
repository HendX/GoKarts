@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist "Smoke.ps1" cd /d "..\.."
echo Emu Karts - Building the indoor 3D development kit
echo OpenGL 3.3 driver required. C or Xbox Y changes camera.
echo Arrows or WASD to drive. Enter to start or pause. R to reset. Esc to go back or pause.
echo Xbox controller: A to start or pause, left stick to steer, triggers for pedals, B to go back.
powershell.exe -NoProfile -File "Tools\Windows\Smoke.ps1" -Play
if errorlevel 1 (
  echo Build or launch failed. Check Swift and the Windows SDK.
  pause
  popd
  exit /b 1
)
popd
