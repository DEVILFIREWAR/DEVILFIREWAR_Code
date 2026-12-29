@echo off
setlocal
cd /d "%~dp0"
dart run tool/dfw_menu.dart
set RC=%ERRORLEVEL%
if not "%RC%"=="0" pause
exit /b %RC%
