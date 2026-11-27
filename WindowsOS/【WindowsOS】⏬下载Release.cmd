@echo off
setlocal DisableDelayedExpansion
rem Only transfer to the unique matching packaged launcher.
set "jobs_target="
for /d %%D in ("%~dp0*Release.cmd") do (
    if exist "%%~fD\%%~nxD" if not exist "%%~fD\%%~nxD\" if exist "%%~fD\%%~nD.ps1" (
        if defined jobs_target goto ambiguous
        set "jobs_target=%%~fD\%%~nxD"
    )
)
if not defined jobs_target goto missing
"%jobs_target%" %*
:missing
>&2 echo Packaged Release launcher was not found.
endlocal & exit /b 1
:ambiguous
>&2 echo Multiple packaged Release launchers were found.
endlocal & exit /b 1
