@echo off
rem Xoa du lieu demo cu, tao lai theo ngay hom nay roi mo app. Khong dung toi du lieu nao khac.
chcp 65001 >nul
title Di cho thong minh
cd /d "%~dp0backend"
where node >nul 2>nul || (echo Chua cai Node.js 22 tro len: https://nodejs.org & pause & exit /b 1)
if not exist node_modules call npm ci || (pause & exit /b 1)
node scripts\demo.js --moi %*
if errorlevel 1 pause
