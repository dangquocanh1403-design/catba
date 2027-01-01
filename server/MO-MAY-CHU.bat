@echo off
rem Mo may chu cho ban be vao qua Tailscale, roi mo game cua ban. Xem server/README.md
cd /d "%~dp0.."
where node >nul 2>nul || (echo Can cai Node.js 22.13 tro len: https://nodejs.org & pause & exit /b 1)
set TS=tailscale
where tailscale >nul 2>nul || set TS=%ProgramFiles%\Tailscale\tailscale.exe
set IP=
for /f "delims=" %%i in ('call "%TS%" ip -4 2^>nul') do set IP=%%i
if "%IP%"=="" (echo Chua thay Tailscale. Cai o https://tailscale.com/download roi dang nhap, sau do chay lai tep nay. & pause & exit /b 1)
set NHO=server\du-lieu\godot-o-dau.txt
if not exist server\du-lieu mkdir server\du-lieu
if "%GODOT%"=="" if exist %NHO% set /p GODOT=<%NHO%
if "%GODOT%"=="" set /p GODOT=Keo tha tep Godot 4.7.2 (.exe) vao day roi bam Enter: 
set GODOT=%GODOT:"=%
if not exist "%GODOT%" (echo Khong thay tep Godot & del %NHO% 2>nul & pause & exit /b 1)
>%NHO% echo %GODOT%
if not exist godot\.godot\imported (echo Lan dau: dang chuan bi game, mat vai phut... & start "" /wait "%GODOT%" --headless --path godot --import)
if not exist server\may-chu.cfg copy server\may-chu.mau.cfg server\may-chu.cfg >nul
set CATBA_API_HOST=%IP%
set CATBA_BACKEND=http://%IP%:8787
start "Backend" cmd /k node --no-warnings server\backend\may-chu.mjs
timeout /t 3 >nul
rem May chu mo duoc thi tu xoa tep nay
type nul > server\du-lieu\dung-lai
start "May chu game" "%GODOT%" --headless --path godot res://scenes/server.tscn -- --config=server/may-chu.cfg
timeout /t 10 >nul
if exist server\du-lieu\dung-lai echo LOI: may chu game chua mo duoc. Chup man hinh cua so nay gui lai cho Claude.
start "Game" "%GODOT%" --path godot
echo.
echo   DIA CHI MAY CHU: %IP%
echo   Gui dia chi nay cho ban be. Ho chay server\VAO-CHOI.bat roi nhap vao.
echo   Windows hoi cho phep qua tuong lua thi bam Allow / Cho phep.
echo.
echo Xong choi thi bam phim bat ky de tat may chu (co luu nhan vat).
pause >nul
type nul > server\du-lieu\dung-lai
