@chcp 65001
@echo off
echo 注册表格打开工具

%1 %2
REM 获得管理员权限
ver|find "5.">nul&&goto :st
mshta vbscript:createobject("shell.application").shellexecute("%~s0","goto :st","","runas",1)(window.close)&goto :eof
:st
copy "%~0" "%windir%\system32\"
echo 获得管理员权限 %~dp0

::下面这段代码只为了删除 .jztb\UserChoice。正常无权限删除
::create 'empty.hiv'
REG ADD "HKCU\emptyKey" /f
REG SAVE "HKCU\emptyKey" empty.hiv /y
@REG DELETE "HKCU\emptyKey" /f >nul
::^-note you can add @[...] >nul to the other entries as well to run them quite
:: Delete Reg key by replacing it with an empty hiv
REG RESTORE "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.jztb" empty.hiv
del empty.hiv
:: end

assoc .jztb=jztablefile
ftype jztablefile=%~dp0node16.exe "%~dp0script\open.js" "%%1"