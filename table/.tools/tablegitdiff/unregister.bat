@chcp 65001
@echo off
echo 注销表格打开工具

%1 %2
ver|find "5.">nul&&goto :st
mshta vbscript:createobject("shell.application").shellexecute("%~s0","goto :st","","runas",1)(window.close)&goto :eof
:st
copy "%~0" "%windir%\system32\"
echo 获得管理员权限 %~dp0

assoc .jztb=  && ftype jztablefile=