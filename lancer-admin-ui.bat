@echo off
setlocal

set "RCON_PASSWORD=codex_rcon"

echo Mot de passe RCON [codex_rcon]
set /p INPUT_RCON=
if not "%INPUT_RCON%"=="" set "RCON_PASSWORD=%INPUT_RCON%"

start "NGX Admin UI" powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0admin-ui.ps1" -RconPassword "%RCON_PASSWORD%" -ListenPort 8765
timeout /t 2 /nobreak >nul
start "" "http://127.0.0.1:8765/"
