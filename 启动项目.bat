@echo off
title AuPet Launcher

:: Check for admin privileges (starting the MySQL service requires admin)
net session >nul 2>&1
if %errorlevel% equ 0 goto :elevated

echo Requesting administrator privileges...
powershell -NoProfile -Command "try { Start-Process -FilePath '%~f0' -Verb RunAs -ErrorAction Stop } catch { Write-Host '[ERROR] Elevation was cancelled. Please right-click this file and choose Run as administrator.' -ForegroundColor Red; Start-Sleep -Seconds 8 }"
exit /b

:elevated
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0start.ps1"
