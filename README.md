# Monoton — Local & Voice Audio Player (Flutter)

## Fitur Utama
- **Agen Suara Otomatis (`VoiceAgentScreen`)**: Menggunakan Speech-to-Text (`id-ID` / `en-US`) dan memutar 5 file MP3 suara agen (`wake_greeting.mp3`, `downloading.mp3`, `download_complete.mp3`, `not_found.mp3`, `mode_slowed.mp3`).
- **Pengunduh Musik Otomatis + Metadata Cover Art**: Backend lokal Python (`backend/monoton_server.py`) menggunakan `yt-dlp` + `mutagen` + iTunes API untuk menyematkan cover art resmi ke tag ID3 MP3, serta ekstraktor metadata murni Dart (`MetadataExtractor`) untuk file MP3/FLAC/M4A lokal.
- **Mode Slowed + Reverb, Sped Up, Bass Boost & 5-Band EQ**: Mendukung kecepatan `0.25x`–`1.50x`, preset `Normal`, `Slowed`, `Sped Up`, `Reverb`, `Bass Boost`, `5-Band Equalizer`, dan `Sleep Timer`.
- **Pindah Posisi Musik & Acak Dinamis**: Seret (*drag-and-drop*) atau gunakan tombol naik/turun/posisi #1 di Pustaka & Antrean. Setiap 1 lagu selesai diputar, mode acak otomatis memilih lagu acak berikutnya tanpa mengulang lagu yang sama.
- **Logo & Ikon Aplikasi**: `logo.png` digunakan pada Loading Screen awal, header aplikasi, fallback artwork, serta ikon Web/Edge, Windows (`.ico`), dan konfigurasi `flutter_launcher_icons`.

## Cara Menjalankan
1. **Uji di Browser Microsoft Edge**: Klik ganda `uji_edge.bat`
2. **Build Menjadi Aplikasi (Windows `.exe` / Android `.apk` / Web)**: Klik ganda `build_app.bat`
