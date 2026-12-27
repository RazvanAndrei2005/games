@echo off
title GridClash - Java Multiplayer Server
cd /d "%~dp0server"
if not exist bin mkdir bin
echo Compiling Java server...
javac -d bin src\main\java\com\game\*.java
if errorlevel 1 (
    echo Compilation failed! Make sure JDK is installed and in PATH.
    pause
    exit /b 1
)
echo Starting server on port 8090...
java -cp bin com.game.Main 8090
pause
