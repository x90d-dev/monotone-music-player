@echo off
title Monoton - Uji di Microsoft Edge
cd /d "%~dp0"

echo ============================================================
echo   MONOTON - Local and Voice Audio Player
echo   Mode Pengujian Browser Microsoft Edge
echo ============================================================
echo.

where flutter >nul 2>nul
if errorlevel 1 goto NO_FLUTTER

if not exist ".metadata" (
    echo [1/4] Menyiapkan konfigurasi platform Flutter...
    call flutter create --platforms=web,windows,android --project-name=monoton .
    if errorlevel 1 goto ERR_EXIT
)

where python >nul 2>nul
if errorlevel 1 goto SKIP_PY

echo [2/4] Menyiapkan Monoton Music Download Agent (Python)...
if not exist "backend\.venv" (
    python -m venv backend\.venv
    backend\.venv\Scripts\python.exe -m pip install --upgrade pip >nul 2>nul
    backend\.venv\Scripts\pip.exe install -r backend\requirements.txt
)
echo [2/4] Menjalankan Monoton Agent Server di http://127.0.0.1:8765 ...
start "Monoton Agent Server" /MIN cmd /c "backend\.venv\Scripts\python.exe backend\monoton_server.py"
goto AFTER_PY

:SKIP_PY
echo [INFO] Python tidak ditemukan. Aplikasi tetap berjalan di Edge dengan mode offline/lokal.

:AFTER_PY
echo [3/4] Mengunduh dependensi Flutter (flutter pub get)...
call flutter pub get
if errorlevel 1 goto ERR_EXIT

echo [4/4] Meluncurkan Monoton di Microsoft Edge...
echo Tekan Ctrl+C atau tutup jendela Edge untuk berhenti.
echo.
call flutter run -d edge --web-port=8080
echo.
echo Sesi pengujian Edge selesai.
pause
exit /b 0

:NO_FLUTTER
echo [ERROR] Flutter SDK tidak ditemukan di PATH!
pause
exit /b 1

:ERR_EXIT
echo [ERROR] Terjadi kesalahan saat menjalankan Monoton.
pause
exit /b 1
