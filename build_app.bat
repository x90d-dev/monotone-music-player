@echo off
title Monoton - Build Aplikasi
cd /d "%~dp0"

echo ============================================================
echo   MONOTON - Pembuat Aplikasi (Build Installer / Release)
echo ============================================================
echo.

where flutter >nul 2>nul
if errorlevel 1 goto NO_FLUTTER

if not exist ".metadata" goto INIT_FLUTTER
if not exist "android\app\src\main\AndroidManifest.xml" goto INIT_FLUTTER
goto AFTER_INIT

:INIT_FLUTTER
echo [INFO] Menginisialisasi file runner platform Flutter...
call flutter create --platforms=web,windows,android --project-name=monoton .
if errorlevel 1 goto BUILD_ERR

:AFTER_INIT
if exist "logo.png" (
    if not exist "assets\images" mkdir "assets\images"
    copy /Y "logo.png" "assets\images\logo.png" >nul
)

echo [INFO] Mengambil paket Flutter...
call flutter pub get
if errorlevel 1 goto BUILD_ERR

if exist "scripts\patch_android.ps1" (
    echo [INFO] Menyesuaikan konfigurasi Gradle, Manifest, dan Ikon Android...
    powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\patch_android.ps1"
    if errorlevel 1 goto BUILD_ERR
)

echo [INFO] Menerapkan logo.png terbaru ke Android, Web, dan Windows...
call dart run flutter_launcher_icons
if errorlevel 1 (
    echo [PERINGATAN] flutter_launcher_icons gagal, menggunakan ikon cadangan di scripts\android_icons.
)

if exist "android\app\src\main\res\mipmap-anydpi-v26" rmdir /s /q "android\app\src\main\res\mipmap-anydpi-v26" >nul 2>nul
if exist "android\app\src\main\res\mipmap-anydpi" rmdir /s /q "android\app\src\main\res\mipmap-anydpi" >nul 2>nul

echo.
echo Pilih target build aplikasi Monoton:
echo   [1] Aplikasi Windows Desktop (.exe)
echo   [2] Aplikasi Android (.apk)
echo   [3] Aplikasi Web / PWA (build\web)
echo   [4] Build Semua (Windows + Android APK + Web)
echo.
set /p CHOICE="Masukkan pilihan (1-4) [Default: 1]: "
if "%CHOICE%"=="" set CHOICE=1

if "%CHOICE%"=="1" goto BUILD_WIN
if "%CHOICE%"=="2" goto BUILD_APK
if "%CHOICE%"=="3" goto BUILD_WEB
if "%CHOICE%"=="4" goto BUILD_ALL
goto BUILD_WIN

:NO_FLUTTER
echo [ERROR] Flutter SDK tidak ditemukan di PATH!
echo Silakan instal Flutter SDK dan tambahkan ke PATH.
pause
exit /b 1

:BUILD_WIN
echo.
echo [BUILD] Membangun Monoton untuk Windows Desktop (Release)...
call flutter build windows --release
if errorlevel 1 goto BUILD_ERR
if exist "build\windows\x64\runner\Release" xcopy /E /I /Y "backend" "build\windows\x64\runner\Release\backend\" >nul
if exist "build\windows\x64\runner\Release" copy /Y "logo.png" "build\windows\x64\runner\Release\logo.png" >nul
echo [SUKSES] Aplikasi Windows siap di: build\windows\x64\runner\Release\monoton.exe
if exist "build\windows\x64\runner\Release" explorer "build\windows\x64\runner\Release"
goto END

:BUILD_APK
echo.
echo [BUILD] Membersihkan cache resource, manifest, dan Kotlin/Gradle lama...
if exist "android\gradlew.bat" (
    pushd android
    call gradlew.bat --stop >nul 2>nul
    popd
)
if exist "build\app" rmdir /s /q "build\app" >nul 2>nul
if exist "android\app\build" rmdir /s /q "android\app\build" >nul 2>nul
for /d %%d in ("build\*") do if exist "%%d\kotlin" rmdir /s /q "%%d\kotlin" >nul 2>nul
if exist "build\app\outputs\flutter-apk\app-release.apk" del /f /q "build\app\outputs\flutter-apk\app-release.apk"

call flutter build apk --release
if errorlevel 1 goto BUILD_ERR

set "MERGED_MANIFEST=build\app\intermediates\merged_manifest\release\processReleaseMainManifest\AndroidManifest.xml"
if not exist "%MERGED_MANIFEST%" set "MERGED_MANIFEST=build\app\intermediates\merged_manifest\release\AndroidManifest.xml"
if exist "%MERGED_MANIFEST%" (
    echo [VERIFIKASI MANIFEST APK]
    findstr /C:"android.intent.action.MAIN" "%MERGED_MANIFEST%" >nul
    if errorlevel 1 (
        echo [ERROR] android.intent.action.MAIN tidak ditemukan di APK!
        goto BUILD_ERR
    )
    findstr /C:"android.intent.category.LAUNCHER" "%MERGED_MANIFEST%" >nul
    if errorlevel 1 (
        echo [ERROR] android.intent.category.LAUNCHER tidak ditemukan di APK!
        goto BUILD_ERR
    )
    echo [OK] Launcher Activity MAIN + LAUNCHER terverifikasi. Tombol Buka siap aktif!
)
echo [SUKSES] APK siap di: build\app\outputs\flutter-apk\app-release.apk
if exist "build\app\outputs\flutter-apk" explorer "build\app\outputs\flutter-apk"
goto END

:BUILD_WEB
echo.
echo [BUILD] Membangun Monoton Web Release...
call flutter build web --release
if errorlevel 1 goto BUILD_ERR
echo [SUKSES] Web build siap di: build\web
explorer "build\web"
goto END

:BUILD_ALL
call flutter build windows --release
if errorlevel 1 goto BUILD_ERR
if exist "build\windows\x64\runner\Release" xcopy /E /I /Y "backend" "build\windows\x64\runner\Release\backend\" >nul
if exist "build\windows\x64\runner\Release" copy /Y "logo.png" "build\windows\x64\runner\Release\logo.png" >nul
if exist "android\gradlew.bat" (
    pushd android
    call gradlew.bat --stop >nul 2>nul
    popd
)
if exist "build\app" rmdir /s /q "build\app" >nul 2>nul
if exist "android\app\build" rmdir /s /q "android\app\build" >nul 2>nul
for /d %%d in ("build\*") do if exist "%%d\kotlin" rmdir /s /q "%%d\kotlin" >nul 2>nul
if exist "build\app\outputs\flutter-apk\app-release.apk" del /f /q "build\app\outputs\flutter-apk\app-release.apk"
call flutter build apk --release
if errorlevel 1 goto BUILD_ERR
call flutter build web --release
if errorlevel 1 goto BUILD_ERR
goto END

:BUILD_ERR
echo.
echo [ERROR] Proses build gagal. Periksa pesan error di atas.
pause
exit /b 1

:END
echo.
echo Proses build Monoton selesai.
pause
