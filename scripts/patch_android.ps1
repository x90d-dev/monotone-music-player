$ErrorActionPreference = "Stop"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-NoBom($path, $text) {
    [System.IO.File]::WriteAllText((Resolve-Path $path).Path, $text, $utf8NoBom)
}

$gradleProps = "android\gradle.properties"
if (Test-Path $gradleProps) {
    $content = [System.IO.File]::ReadAllText((Resolve-Path $gradleProps).Path)
    $props = @(
        "kotlin.incremental=false",
        "kotlin.incremental.java=false",
        "kotlin.incremental.useClasspathSnapshot=false",
        "kotlin.compiler.runViaBuildToolsApi=false",
        "org.gradle.vfs.watch=false",
        "org.gradle.daemon=false"
    )
    foreach ($line in $props) {
        $key = $line.Split("=")[0]
        $pattern = "(?m)^" + [regex]::Escape($key) + "=.*$"
        if ($content -match $pattern) {
            $content = [regex]::Replace($content, $pattern, $line)
        } else {
            $content = $content.TrimEnd() + "`r`n" + $line + "`r`n"
        }
    }
    Write-NoBom $gradleProps $content
}

$appKts = "android\app\build.gradle.kts"
if (Test-Path $appKts) {
    $c = [System.IO.File]::ReadAllText((Resolve-Path $appKts).Path)
    $c = $c -replace 'compileSdk\s*=\s*flutter\.compileSdkVersion', 'compileSdk = 36'
    Write-NoBom $appKts $c
}

$appGroovy = "android\app\build.gradle"
if (Test-Path $appGroovy) {
    $c = [System.IO.File]::ReadAllText((Resolve-Path $appGroovy).Path)
    $c = $c -replace 'compileSdk\s*=?\s*flutter\.compileSdkVersion', 'compileSdk 36'
    $c = $c -replace 'compileSdkVersion\s+flutter\.compileSdkVersion', 'compileSdkVersion 36'
    Write-NoBom $appGroovy $c
}

$manifest = "android\app\src\main\AndroidManifest.xml"
$cleanManifest = @'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />
    <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" />
    <uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" />

    <application
        android:label="Monoton"
        android:name="${applicationName}"
        android:icon="@mipmap/ic_launcher"
        android:requestLegacyExternalStorage="true"
        android:usesCleartextTraffic="true">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:taskAffinity=""
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
            android:hardwareAccelerated="true"
            android:windowSoftInputMode="adjustResize">
            <meta-data
              android:name="io.flutter.embedding.android.NormalTheme"
              android:resource="@style/NormalTheme"
              />
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
        <meta-data
            android:name="flutterEmbedding"
            android:value="2" />
    </application>
    <queries>
        <intent>
            <action android:name="android.intent.action.PROCESS_TEXT"/>
            <data android:mimeType="text/plain"/>
        </intent>
        <intent>
            <action android:name="android.speech.RecognitionService" />
        </intent>
    </queries>
</manifest>
'@

if (Test-Path $manifest) {
    $m = [System.IO.File]::ReadAllText((Resolve-Path $manifest).Path)
    $hasMain = $m -match 'android\.intent\.action\.MAIN'
    $hasLauncher = $m -match 'android\.intent\.category\.LAUNCHER'
    $hasActivity = $m -match 'android:name="\.MainActivity"'
    if (-not ($hasMain -and $hasLauncher -and $hasActivity)) {
        Write-Host "[PATCH] AndroidManifest.xml rusak/tidak lengkap -> memulihkan MAIN/LAUNCHER..."
        Write-NoBom $manifest $cleanManifest
    } else {
        $m = $m -replace 'android:label="[^"]*"', 'android:label="Monoton"'
        $m = $m -replace 'android:icon="[^"]*"', 'android:icon="@mipmap/ic_launcher"'
        $m = $m -replace '\s+android:roundIcon="[^"]*"', ''
        if ($m -notmatch 'android:exported=') {
            $m = $m -replace '(<activity\b[^>]*android:name="\.MainActivity")', '$1 android:exported="true"'
        }
        if ($m -notmatch 'android:usesCleartextTraffic=') {
            $m = $m -replace '(<application\b)', '$1 android:usesCleartextTraffic="true"'
        }
        if ($m -notmatch 'android:requestLegacyExternalStorage=') {
            $m = $m -replace '(<application\b)', '$1 android:requestLegacyExternalStorage="true"'
        }
        $perms = @(
            '<uses-permission android:name="android.permission.INTERNET" />',
            '<uses-permission android:name="android.permission.RECORD_AUDIO" />',
            '<uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />',
            '<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />',
            '<uses-permission android:name="android.permission.WAKE_LOCK" />',
            '<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />',
            '<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />',
            '<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" />',
            '<uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" />'
        )
        $permBlock = ""
        foreach ($p in $perms) {
            $permName = ([regex]::Match($p, 'android:name="([^"]+)"')).Groups[1].Value
            if ($m -notmatch [regex]::Escape($permName)) {
                $permBlock += "    $p`r`n"
            }
        }
        if ($permBlock -ne "") {
            $m = $m -replace '(<application\b)', ($permBlock + '$1')
        }
        if ($m -notmatch 'android\.speech\.RecognitionService') {
            if ($m -match '<queries>') {
                $m = $m -replace '(<queries>)', "`$1`r`n        <intent>`r`n            <action android:name=`"android.speech.RecognitionService`" />`r`n        </intent>"
            } else {
                $qBlock = "    <queries>`r`n        <intent>`r`n            <action android:name=`"android.speech.RecognitionService`" />`r`n        </intent>`r`n    </queries>`r`n"
                $m = $m -replace '(</manifest>)', ($qBlock + '$1')
            }
        }
        Write-NoBom $manifest $m
    }
} else {
    Write-Host "[PATCH] AndroidManifest.xml tidak ditemukan, membuat baru..."
    $manifestDir = Split-Path $manifest -Parent
    if (!(Test-Path $manifestDir)) { New-Item -ItemType Directory -Path $manifestDir -Force | Out-Null }
    [System.IO.File]::WriteAllText((Join-Path (Get-Location) $manifest), $cleanManifest, $utf8NoBom)
}

$srcMain = "scripts\MainActivity.kt"
if (Test-Path $srcMain) {
    $targetMa = Get-ChildItem -Path "android\app\src\main" -Recurse -Filter "MainActivity.kt" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($targetMa) {
        $orig = [System.IO.File]::ReadAllText($targetMa.FullName)
        $pkgMatch = [regex]::Match($orig, '(?m)^package\s+.+$')
        $maContent = [System.IO.File]::ReadAllText((Resolve-Path $srcMain).Path)
        if ($pkgMatch.Success) {
            $maContent = [regex]::Replace($maContent, '(?m)^package\s+.+$', $pkgMatch.Value.Trim())
        }
        [System.IO.File]::WriteAllText($targetMa.FullName, $maContent, $utf8NoBom)
    }
}

$staleDirs = @(
    "android\app\src\main\res\mipmap-anydpi-v26",
    "android\app\src\main\res\mipmap-anydpi"
)
foreach ($sd in $staleDirs) {
    if (Test-Path $sd) {
        Remove-Item -Path $sd -Recurse -Force -ErrorAction SilentlyContinue
    }
}
Get-ChildItem -Path "android\app\src\main\res" -Recurse -Include "ic_launcher_foreground*","ic_launcher_background*","ic_launcher_round*" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue

$iconsSrc = "scripts\android_icons"
if (Test-Path $iconsSrc) {
    Get-ChildItem -Path $iconsSrc -Directory | ForEach-Object {
        $destDir = Join-Path "android\app\src\main\res" $_.Name
        if (!(Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
        Copy-Item -Path (Join-Path $_.FullName "*") -Destination $destDir -Force
    }
}
