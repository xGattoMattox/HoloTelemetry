@echo off
rem HoloTelemetry - mostra nome e risoluzione dei monitor collegati (EDID), vedi xeneon_edid.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0xeneon_edid.ps1"
pause
