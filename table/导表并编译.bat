@echo off
@chcp 65001
setlocal enabledelayedexpansion

set DIR=%cd%

echo ===========开始导表...
cd %DIR%\.tools
MgTool.exe -nosleep -nopause
if !errorlevel! neq 0 (
	pause
) else (
	powershell -command "(Get-Date).ToString('yyyyMMddHHmmss')" > ..\..\tools\last_db_run.time
	cd %DIR%\..\
	call rbsf_重编战斗服.bat reload
	cd %DIR%\..\
	call ms_编译服务端.bat nopause
	pause
)
