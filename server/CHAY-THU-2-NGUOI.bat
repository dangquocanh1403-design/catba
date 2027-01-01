@echo off
rem Mo Backend, may chu game va 2 cua so game tren cung may nay, de thu choi chung.
cd /d "%~dp0.."
where node >nul 2>nul || (echo Can cai Node.js 22.13 tro len: https://nodejs.org & pause & exit /b 1)
if "%GODOT%"=="" set /p GODOT=Keo tha tep Godot 4.7.2 (.exe) vao day roi bam Enter: 
set GODOT=%GODOT:"=%
if not exist "%GODOT%" (echo Khong thay tep Godot & pause & exit /b 1)
if not exist server\may-chu.cfg copy server\may-chu.mau.cfg server\may-chu.cfg >nul
start "Backend" cmd /k node --no-warnings server\backend\may-chu.mjs
timeout /t 3 >nul
rem May chu mo duoc thi tu xoa tep nay
type nul > server\du-lieu\dung-lai
start "May chu game" "%GODOT%" --headless --path godot res://scenes/server.tscn -- --config=server/may-chu.cfg
timeout /t 10 >nul
if exist server\du-lieu\dung-lai echo LOI: may chu game chua mo duoc. Chup man hinh cua so nay gui lai cho Claude.
set CATBA_BACKEND=http://127.0.0.1:8787
set CATBA_PASS=choithu_2027
set CATBA_USER=nguoi_mot
set CATBA_NAME=Nguoi Mot
start "Nguoi 1" "%GODOT%" --path godot --resolution 960x540 -- --new-bag
set CATBA_USER=nguoi_hai
set CATBA_NAME=Nguoi Hai
start "Nguoi 2" "%GODOT%" --path godot --resolution 960x540 -- --new-bag
echo Xong choi thi bam phim bat ky de tat may chu (co luu nhan vat).
pause >nul
type nul > server\du-lieu\dung-lai
