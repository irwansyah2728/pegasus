# Pegasus

HP Android melihat dan mengontrol layar laptop Windows.
Layar HP juga bisa ditampilkan di laptop dan dikontrol
(aktifkan dulu lewat tombol "Izin kontrol dari laptop").

Geser = kursor, ketuk = klik kiri, tahan = klik kanan, dua jari = scroll.

## Sekali saja
- Flutter, Android SDK, Visual Studio "Desktop development with C++"
- Developer Mode Windows aktif
- GitHub CLI:

      winget install --id GitHub.cli

  Tutup PowerShell, buka lagi, lalu:

      gh auth login

## Build (juga untuk update)
Ekstrak zip ke tempat yang sama (timpa file lama), lalu di folder pegasus:

    powershell -ExecutionPolicy Bypass -File .\build.ps1

- APK: dist\pegasus.apk
- Laptop: ekstrak dist\pegasus-windows.zip, jalankan pegasus.exe

## Catatan
- Repo dibuat publik supaya HP bisa mengecek update.
- Selalu build di laptop yang sama. Beda laptop = tanda tangan APK beda,
  update tidak bisa dipasang menimpa.
- Dari luar rumah, pakai Tailscale. Jangan buka port 8765 di router.
