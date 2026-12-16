@echo off
rem Temporary: build checks after syncing with the sample. Claude deletes this file afterwards.
cd /d "%~dp0"
set F=%~dp0.fvm\flutter_sdk\bin\flutter.bat
set LOG=%~dp0run-checks.log
echo ===== START %date% %time% > "%LOG%"
type nul >> pubspec.lock 2>nul && echo WRITE_TEST ok >> "%LOG%" || echo WRITE_TEST failed >> "%LOG%"
echo ===== pub get >> "%LOG%"
call "%F%" pub get >> "%LOG%" 2>&1
echo EXIT pub_get %errorlevel% >> "%LOG%"
echo ===== gen-l10n >> "%LOG%"
call "%F%" gen-l10n >> "%LOG%" 2>&1
echo EXIT gen_l10n %errorlevel% >> "%LOG%"
echo ===== analyze >> "%LOG%"
call "%F%" analyze lib test >> "%LOG%" 2>&1
echo EXIT analyze %errorlevel% >> "%LOG%"
echo ===== test >> "%LOG%"
call "%F%" test >> "%LOG%" 2>&1
echo EXIT test %errorlevel% >> "%LOG%"
echo ===== DONE %date% %time% >> "%LOG%"
echo Checks finished. You can close this window.
pause
