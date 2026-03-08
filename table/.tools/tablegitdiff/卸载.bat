@echo off
call unregister.bat

cd %~dp0
node16 script/uninstall_compare.js