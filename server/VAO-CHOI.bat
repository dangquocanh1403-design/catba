@echo off
rem Vao may chu cua ban be qua Tailscale. Khong can Node.js. Xem server/README.md
cd /d "%~dp0.."
set NHO=server\du-lieu\godot-o-dau.txt
if not exist server\du-lieu mkdir server\du-lieu
if "%GODOT%"=="" if exist %NHO% set /p GODOT=<%NHO%
if "%GODOT%"=="" set /p GODOT=Keo tha tep Godot 4.7.2 (.exe) vao day roi bam Enter: 
set GODOT=%GODOT:"=%
if not exist "%GODOT%" (echo Khong thay tep Godot & del %NHO% 2>nul & pause & exit /b 1)
>%NHO% echo %GODOT%
if not exist godot\.godot\imported (echo Lan dau: dang chuan bi game, mat vai phut... & start "" /wait "%GODOT%" --headless --path godot --import)
set CU=
if exist server\du-lieu\dia-chi.txt set /p CU=<server\du-lieu\dia-chi.txt
set IP=
if "%CU%"=="" (set /p IP=Nhap dia chi may chu, vi du 100.64.1.2: ) else (set /p IP=Dia chi may chu, bam Enter de dung %CU%: )
if "%IP%"=="" set IP=%CU%
if "%IP%"=="" (echo Chua co dia chi may chu & pause & exit /b 1)
>server\du-lieu\dia-chi.txt echo %IP%
set CATBA_BACKEND=http://%IP%:8787
start "Game" "%GODOT%" --path godot
