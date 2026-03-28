@echo off
setlocal

set "SERVER_NAME=NGX Deathrun LAN"
set "RCON_PASSWORD=codex_rcon"

echo Nom du serveur [NGX Deathrun LAN]
set /p INPUT_NAME=
if not "%INPUT_NAME%"=="" set "SERVER_NAME=%INPUT_NAME%"

echo Mot de passe RCON [codex_rcon]
set /p INPUT_RCON=
if not "%INPUT_RCON%"=="" set "RCON_PASSWORD=%INPUT_RCON%"

powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0start-server.ps1" -ServerName "%SERVER_NAME%" -RconPassword "%RCON_PASSWORD%" -LanMode

pause
