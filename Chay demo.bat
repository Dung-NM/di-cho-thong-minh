@echo off
rem Bam dup de mo ban demo tren trinh duyet. Phan viec nam o backend\scripts\demo.js
chcp 65001 >nul
title Di cho thong minh
cd /d "%~dp0backend"
where node >nul 2>nul || (echo Chua cai Node.js 22 tro len: https://nodejs.org & pause & exit /b 1)
if not exist node_modules call npm ci || (pause & exit /b 1)
node scripts\demo.js %*
if errorlevel 1 pause
