@echo off
@chcp 65001
cd .tools
MgTool.exe
if !errorlevel! neq 0 (
	pause
) else (
	powershell -command "(Get-Date).ToString('yyyyMMddHHmmss')" > ..\..\tools\last_db_run.time
	ping -n 3 127.0.0.1 > nul
)