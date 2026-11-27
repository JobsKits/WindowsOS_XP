@echo off
setlocal DisableDelayedExpansion
rem Resolve the packaged launcher beside this shortcut, independent of the current directory.
set "jobs_target=%~dp0%~n0\%~nx0"
if not exist "%jobs_target%" (
    >&2 echo Launcher missing: "%jobs_target%"
    exit /b 1
)
rem Tail-call the implementation to preserve arguments and its exit code.
"%jobs_target%" %*
