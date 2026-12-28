@echo off
setlocal
title CIA Services - Setup
chcp 65001 >nul
if "%~1"=="" (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0support\CIA-Services-Installer.ps1" -Action Menu
) else (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0support\CIA-Services-Installer.ps1" -Action Menu -Target "%~1"
)
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" pause
exit /b %RC%
