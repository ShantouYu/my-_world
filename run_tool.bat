@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0network_adapter_tool.ps1"
if errorlevel 1 pause
