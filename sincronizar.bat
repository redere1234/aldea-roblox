@echo off
rem Sincroniza el juego con Hark: trae los cambios de GitHub cada 5 s y los sirve a Studio con Rojo.
rem Requisitos: Git instalado y rojo.exe (7.8.1) en esta misma carpeta o en el PATH.
cd /d "%~dp0"
if not exist ".git" (
  echo Este .bat debe estar dentro de la carpeta clonada del repo aldea-roblox.
  pause
  exit /b
)
set ROJO=rojo
if exist "%~dp0rojo.exe" set ROJO="%~dp0rojo.exe"
start "Rojo" %ROJO% serve default.project.json --port 34872
echo Rojo encendido en el puerto 34872.
echo En Studio, plugin Rojo:
echo   Direccion: localhost   (solo eso: sin http://, sin :34872 y sin / al final)
echo   Puerto:    34872
echo   y pulsa Connect.
echo Si sale "Route not found: /:34872/api/rojo", el puerto quedo escrito dentro de la direccion.
:loop
git pull --quiet --ff-only
timeout /t 5 /nobreak >nul
goto loop
