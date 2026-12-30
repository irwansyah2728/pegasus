# Pegasus: build APK + aplikasi Windows, lalu rilis ke GitHub.
Set-Location $PSScriptRoot
$repo = "irwansyah2728/pegasus"

function Cek($pesan) {
    if ($LASTEXITCODE -ne 0) { Write-Host "GAGAL: $pesan" -ForegroundColor Red; exit 1 }
}

foreach ($alat in "git", "flutter", "gh") {
    if (-not (Get-Command $alat -ErrorAction SilentlyContinue)) {
        Write-Host "$alat belum terpasang. Lihat README.md" -ForegroundColor Red; exit 1
    }
}
gh auth status; Cek "jalankan dulu: gh auth login"
gh auth setup-git

if (-not (Test-Path "android") -or -not (Test-Path "windows")) {
    flutter create --platforms=windows,android --project-name pegasus .; Cek "flutter create"
}
flutter pub add flutter_webrtc crypto ffi shared_preferences path_provider open_filex; Cek "pub add"

$manifest = Join-Path $PSScriptRoot "android\app\src\main\AndroidManifest.xml"
$isi = [IO.File]::ReadAllText($manifest)
foreach ($nama in "INTERNET", "ACCESS_NETWORK_STATE", "CHANGE_NETWORK_STATE", "FOREGROUND_SERVICE", "FOREGROUND_SERVICE_MEDIA_PROJECTION", "REQUEST_INSTALL_PACKAGES") {
    if ($isi -notmatch "android.permission.$nama`"") {
        $izin = "<uses-permission android:name=`"android.permission.$nama`"/>"
        $isi = $isi.Replace("<application", "$izin`n    <application")
    }
}
if ($isi -notmatch "ShareService") {
    $service = '<service android:name=".ShareService" android:foregroundServiceType="mediaProjection" android:exported="false"/>'
    $isi = $isi.Replace("</application>", "    $service`n    </application>")
}
if ($isi -notmatch "RemoteService") {
    $remote = '<service android:name=".RemoteService" android:label="Pegasus" android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE" android:exported="true"><intent-filter><action android:name="android.accessibilityservice.AccessibilityService"/></intent-filter><meta-data android:name="android.accessibilityservice" android:resource="@xml/remote_service"/></service>'
    $isi = $isi.Replace("</application>", "    $remote`n    </application>")
}
[IO.File]::WriteAllText($manifest, $isi)
New-Item -ItemType Directory -Force "android\app\src\main\res\xml" | Out-Null
Copy-Item "native\remote_service.xml" "android\app\src\main\res\xml\" -Force

# Kode Android untuk berbagi layar HP.
Copy-Item "native\*.kt" "android\app\src\main\kotlin\com\example\pegasus\" -Force

# Jangan sampai kode WebRTC dibuang saat build release (bikin crash).
[IO.File]::WriteAllText((Join-Path $PSScriptRoot "android\app\proguard-rules.pro"), "-keep class org.webrtc.** { *; }`n-keep class com.cloudwebrtc.webrtc.** { *; }`n")

# Batasi memori Gradle supaya tidak crash di RAM kecil.
$prop = Join-Path $PSScriptRoot "android\gradle.properties"
$baris = (Get-Content $prop) -replace '^org\.gradle\.jvmargs=.*', 'org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=256m'
[IO.File]::WriteAllLines($prop, [string[]]$baris)

# Tutup Pegasus yang masih jalan supaya bisa ditimpa.
Get-Process pegasus -ErrorAction SilentlyContinue | Stop-Process -Force

# Nomor build naik otomatis (menit sejak 2026).
$n = [int]((Get-Date).ToUniversalTime() - [datetime]"2026-01-01").TotalMinutes

flutter build apk --release --build-name="1.0.$n" --build-number=$n --dart-define=BUILD=$n; Cek "build APK"
New-Item -ItemType Directory -Force dist | Out-Null
Copy-Item "build\app\outputs\flutter-apk\app-release.apk" "dist\pegasus.apk" -Force
$file = @("dist\pegasus.apk")

flutter build windows --release --dart-define=BUILD=$n
if ($LASTEXITCODE -eq 0) {
    Compress-Archive "build\windows\x64\runner\Release\*" "dist\pegasus-windows.zip" -Force
    $file += "dist\pegasus-windows.zip"
} else {
    Write-Host "Build Windows gagal (cek Visual Studio C++). APK tetap dirilis." -ForegroundColor Yellow
}

if (-not (Test-Path ".git")) {
    git init -b main; Cek "git init"
    git remote add origin "https://github.com/$repo.git"
    gh repo view $repo *> $null
    if ($LASTEXITCODE -ne 0) {
        gh repo create $repo --public; Cek "buat repo"
    } else {
        git fetch origin
        git rev-parse --verify -q origin/main *> $null
        if ($LASTEXITCODE -eq 0) { git reset -q origin/main }
    }
}
git add .
git commit -m "Build $n"
git push -u origin main; Cek "git push"
gh release create "build-$n" $file --repo $repo --title "Pegasus build $n" --notes "Update Pegasus" --latest; Cek "rilis"

Write-Host "SELESAI. APK ada di dist\pegasus.apk" -ForegroundColor Green
