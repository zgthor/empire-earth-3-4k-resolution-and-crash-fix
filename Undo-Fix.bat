@echo off
rem Puts back the original Empire Earth III files saved by the fix.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0EE3-Fix.ps1" -Restore
