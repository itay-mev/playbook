@echo off
setlocal
cd /d "%~dp0engine"
if not exist node_modules\.package-lock.json (
  call npm ci
  if errorlevel 1 goto fail
)
call npm run build
if errorlevel 1 goto fail
dotnet publish desktop\Playbook.csproj -c Release -o "..\build\sprint\desktop"
if errorlevel 1 goto fail
start "" "%~dp0build\sprint\desktop\Playbook.exe"
exit /b 0
:fail
echo Desktop build failed. Check Node.js and .NET 9 SDK.
echo The HTML fallback is in build\sprint after a successful npm build.
pause
exit /b 1
