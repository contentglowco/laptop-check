@echo off
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0laptop-check.ps1"
if errorlevel 1 pause
