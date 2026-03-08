@echo off
set PT=%CD%
if not exist \.webtool\names.js (call µ¼±í.bat)
start %PT%\.webtool\tools.htm