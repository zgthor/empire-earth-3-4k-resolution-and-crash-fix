@echo off
rem Empire Earth III fix: 4K/1440p/ultrawide resolutions + no crash on skirmish load.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0EE3-Fix.ps1" %*
