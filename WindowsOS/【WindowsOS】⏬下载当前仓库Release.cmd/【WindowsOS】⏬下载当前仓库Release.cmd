@echo off
setlocal DisableDelayedExpansion
rem Run the reviewed local companion under process-only RemoteSigned.
set "jobs_script=%~dpn0.ps1"
if not exist "%jobs_script%" goto missing_script
if exist "%jobs_script%\" goto missing_script
set "jobs_engine=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if defined PROCESSOR_ARCHITEW6432 if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "jobs_engine=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%jobs_engine%" goto missing_engine
if not "%~1"=="" goto run_parameters
"%jobs_engine%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%jobs_script%" -PauseOnExit %*
set "jobs_exit=%errorlevel%"
goto report
:run_parameters
"%jobs_engine%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%jobs_script%" %*
set "jobs_exit=%errorlevel%"
:report
if not "%jobs_exit%"=="0" >&2 echo Windows PowerShell exited with code %jobs_exit%.
endlocal & exit /b %jobs_exit%
:missing_script
>&2 echo Missing packaged PowerShell script: "%jobs_script%"
endlocal & exit /b 1
:missing_engine
>&2 echo Windows PowerShell was not found: "%jobs_engine%"
endlocal & exit /b 1
