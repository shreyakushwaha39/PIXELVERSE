@echo off
title ASCII.REST - Apply Animated Desktop Wallpaper
if "%~1"=="" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0apply-desktop-wallpaper.ps1"
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0apply-desktop-wallpaper.ps1" -FilePath "%~1"
)
pause
