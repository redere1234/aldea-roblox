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
start "Rojo" %ROJO% serve
echo Rojo encendido. En Studio: plugin Rojo, localhost, puerto 34872, Connect.
:loop
git pull --quiet --ff-only
timeout /t 5 /nobreak >nul
goto loop
