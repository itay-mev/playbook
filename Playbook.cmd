@echo off
setlocal
cd /d "%~dp0engine"
if not exist node_modules\.package-lock.json (
  call npm ci
  if errorlevel 1 goto fail
)
call npm run build
if errorlevel 1 goto fail
start "" "%~dp0build\sprint\Playbook.html"
exit /b 0
:fail
echo Install Node.js 22.12 or newer and try again.
pause
exit /b 1
