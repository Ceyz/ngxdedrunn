@echo off
setlocal

set "MAXPAGES=15"
set "MAXDOWNLOADS="

echo Cette commande va synchroniser les maps BraXi Deathrun dans ton dossier usermaps.
echo Laisse vide pour tout telecharger.
set /p MAXDOWNLOADS=Limiter ce run a N maps (vide = tout) : 

if "%MAXDOWNLOADS%"=="" (
    powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0sync-deathrun-maps.ps1" -MaxPages %MAXPAGES%
) else (
    powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0sync-deathrun-maps.ps1" -MaxPages %MAXPAGES% -MaxDownloads %MAXDOWNLOADS%
)

pause
