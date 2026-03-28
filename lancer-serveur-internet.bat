@echo off
setlocal

set "SERVER_NAME=NGX Deathrun"
set "RCON_PASSWORD=codex_rcon"
set "FASTDL_BASE="
set "FASTDL_LOCAL_PORT=8000"
set "FASTDL_PUBLIC_PORT=40080"
set "GAME_PORT=28961"
set "PUBLIC_GAME_PORT=40061"
set "PUBLIC_IP="
set "LOCAL_IP="
set "VALIDATED_SWITCH=-UseValidatedMaps"

for /f "usebackq delims=" %%i in (`powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0detect-fastdl-url.ps1" -Port %FASTDL_PUBLIC_PORT% -QuietPublicUrl`) do set "FASTDL_BASE=%%i"
for /f "usebackq delims=" %%i in (`powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0detect-fastdl-url.ps1" -QuietPublicIp`) do set "PUBLIC_IP=%%i"
for /f "usebackq delims=" %%i in (`powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0detect-fastdl-url.ps1" -QuietLocalIp`) do set "LOCAL_IP=%%i"

echo Nom du serveur : [%SERVER_NAME%]
if not "%FASTDL_BASE%"=="" (
    echo URL FastDL     : [%FASTDL_BASE%]
) else (
    echo URL FastDL     : [desactivee - IP publique non detectee]
)
echo Mot de passe RCON: [%RCON_PASSWORD%]

echo.
echo Connexions conseillees :
if not "%PUBLIC_IP%"=="" (
    echo   Internet : /connect %PUBLIC_IP%:%PUBLIC_GAME_PORT%
) else (
    echo   Internet : IP publique non detectee automatiquement
)
if not "%LOCAL_IP%"=="" (
    echo   LAN      : /connect %LOCAL_IP%:%GAME_PORT%
)
echo   Le serveur ecoute sur le port UDP local %GAME_PORT%
echo   Port public WAN Freebox : %PUBLIC_GAME_PORT%
echo   Port choisi pour eviter le conflit avec ton client Steam local (qui garde souvent 28960)
if not "%FASTDL_BASE%"=="" (
    echo   FastDL Internet : %FASTDL_BASE%
    echo   Redirection Freebox a faire : TCP %FASTDL_PUBLIC_PORT% ^> 8000
)
echo   La rotation utilisera d'abord les maps validees pour eviter les crashs d'assets.
echo   Si le dedie crash, cette fenetre le relancera automatiquement.
echo   Ferme cette fenetre pour arreter la relance automatique.
echo.

start "CoD4 FastDL" powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0fastdl-server.ps1" -Port %FASTDL_LOCAL_PORT%
powershell -NoLogo -ExecutionPolicy Bypass -Command "$deadline=(Get-Date).AddSeconds(8); while((Get-Date) -lt $deadline){ if(Get-NetTCPConnection -State Listen -LocalPort %FASTDL_LOCAL_PORT% -ErrorAction SilentlyContinue){ exit 0 }; Start-Sleep -Milliseconds 250 }; exit 0" >nul

if not "%FASTDL_BASE%"=="" (
    powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0watch-server.ps1" -ServerName "%SERVER_NAME%" -FastDlBaseUrl "%FASTDL_BASE%" -AdvertisedPublicPort %PUBLIC_GAME_PORT% -RconPassword "%RCON_PASSWORD%" -GamePort %GAME_PORT% %VALIDATED_SWITCH%
) else (
    powershell -NoLogo -ExecutionPolicy Bypass -File "%~dp0watch-server.ps1" -ServerName "%SERVER_NAME%" -AdvertisedPublicPort %PUBLIC_GAME_PORT% -RconPassword "%RCON_PASSWORD%" -GamePort %GAME_PORT% %VALIDATED_SWITCH%
)

echo.
echo Les infos de connexion sont aussi ecrites dans "%~dp0server_connect.txt"
echo Si tu veux etendre la rotation avec d'autres maps stables, lance "%~dp0validate-server-maps.ps1"

pause
