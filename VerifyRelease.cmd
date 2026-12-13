@echo off
setlocal EnableExtensions
set "project=%~dp0"
set "editor=godot"
if not "%~1"=="" set "editor=%~f1"
set "pack=%~f2"
if defined pack if not exist "%pack%" (
    echo Exported game not found: "%pack%"
    exit /b 2
)
set "logs=%TEMP%\HsuRelease-%RANDOM%-%RANDOM%"
if exist "%logs%" exit /b 1
mkdir "%logs%\profile" || exit /b 1
set "APPDATA=%logs%\profile"
set "LOCALAPPDATA=%logs%\profile"
pushd "%logs%" || exit /b 1
echo Test logs: "%logs%"
if not defined pack (
    "%editor%" --headless --path "%project%." --log-file "%logs%\import.log" --import
    if errorlevel 1 goto failed
    call :check_log import
    if errorlevel 1 goto failed
)
for %%S in (campaign_flow stage_loading act_entrances paper_city boss_motion creature_motion stage_words boss_words wave_handoff typing_pace story_routes lexicon_balance hsu_coverage campaign_ground endless_horde horde_formation horde_stride horde_pace reading_rules horde_records horde_history horde_report horde_pressure campaign_records campaign_report_ui campaign_report_flow return_trip) do (
    call :suite %%S
    if errorlevel 1 goto failed
)
echo PASS: all 27 game test suites.
popd
exit /b 0

:suite
echo Testing %1 ...
if defined pack (
    "%editor%" --headless --main-pack "%pack%" --log-file "%logs%\%1.log" --script "%project%tests\%1.gd"
) else (
    "%editor%" --headless --path "%project%." --log-file "%logs%\%1.log" --script "res://tests/%1.gd"
)
if errorlevel 1 exit /b 1
:check_log
if not exist "%logs%\%1.log" exit /b 1
findstr /B /C:"SCRIPT ERROR:" /C:"ERROR:" "%logs%\%1.log"
if not errorlevel 1 exit /b 1
if errorlevel 2 exit /b 1
exit /b 0

:failed
echo Release verification failed. Logs: "%logs%"
popd
exit /b 1
