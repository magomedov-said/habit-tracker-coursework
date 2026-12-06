@echo off
setlocal
cd /d "%~dp0"
if not exist "target\habit-tracker-1.0.0.jar" (
    echo Executable JAR is missing. Run mvn package or download the complete release ZIP.
    pause
    exit /b 1
)
echo Habit Tracker API: http://127.0.0.1:8080/api/habits
echo Use the PowerShell examples in README.md. Press Ctrl+C to stop the server.
java -jar "target\habit-tracker-1.0.0.jar"
if errorlevel 1 pause
endlocal
