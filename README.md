<p align="center">
  <img src="logo.png" alt="MONOTONE Logo" width="96" />
</p>

<h1 align="center">MONOTONE</h1>

<p align="center">
  Pemutar musik lokal lintas platform berbasis Flutter dengan lirik tersinkronisasi, pemrosesan efek audio real-time, asisten suara, dan backend pengunduh opsional.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-161B26?style=flat-square&logo=flutter&logoColor=F0A840" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-%3E%3D3.3.0-161B26?style=flat-square&logo=dart&logoColor=F0A840" alt="Dart" />
  <img src="https://img.shields.io/badge/Python-Backend%20Optional-161B26?style=flat-square&logo=python&logoColor=F0A840" alt="Python" />
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20Windows%20%7C%20Web-161B26?style=flat-square" alt="Platforms" />
  <img src="https://img.shields.io/badge/License-MIT-161B26?style=flat-square" alt="MIT License" />
</p>

  # MONOTONE
  Pemutar musik lokal lintas platform berbasis Flutter dengan lirik tersinkronisasi, pemrosesan efek audio real-time, asisten suara, dan backend pengunduh opsional.

  
  
  
  
&lt;/div&gt;

---

## Ringkasan

Monoton dirancang untuk pemutaran audio lokal yang rapi dan fleksibel di Android, Windows, dan Web (Edge/PWA). Antarmuka mengusung palet *obsidian* gelap dengan aksen *amber gold*, dilengkapi kontrol DSP native per platform, ekstraksi metadata tanpa dependensi native, serta integrasi lirik tersinkronisasi dari LRCLIB.

---

## Fitur Utama

### Pemutaran & Efek Audio Real-Time
- Kontrol kecepatan pemutaran dari `0.25x` hingga `1.50x` dengan preset `Normal`, `Slowed`, `Sped Up`, dan `Custom`.
- Efek `Bass Boost`, `Reverb`, dan **5-Band Equalizer** (`60 Hz`, `230 Hz`, `910 Hz`, `3.6 kHz`, `14 kHz`).
- Bridge efek audio khusus per platform:
  - **Android**: `MethodChannel('monoton/audiofx')` terhubung ke `BassBoost` dan `Equalizer` native Android (`scripts/MainActivity.kt`).
  - **Web**: Web Audio API (`web/audio_fx.js`) dengan `BiquadFilter`, `ConvolverNode` (*warm hall impulse*), dan kontrol pitch.
- `Sleep Timer` bawaan untuk menjeda pemutaran secara otomatis.

### Lirik Tersinkronisasi
- Pengambilan lirik otomatis melalui API `lrclib.net` (`/api/get` dan `/api/search`) dengan dukungan lirik ber-timestamp (*synced*) maupun teks biasa.
- Penyimpanan cache lokal melalui `shared_preferences`.
- Layar lirik penuh (`LyricsScreen`) dan pratinjau baris aktif (`LiveLyricPreview`) di layar pemutar.

### Manajemen Pustaka, Antrean & Visualisasi
- Pemindaian file audio lokal serta impor manual menggunakan `file_picker`.
- Ekstraksi metadata dan sampul album murni Dart (`MetadataExtractor`) untuk format **ID3v2.2 / v2.3 / v2.4** (`APIC`/`PIC`), **FLAC** (`PICTURE`), dan **M4A/MP4** (`covr`).
- Playlist kustom, pengaturan ulang urutan lagu (*drag-and-drop* serta tombol pindah posisi), dan mode acak dinamis dengan riwayat agar lagu yang sama tidak berulang berurutan.
- Komponen visualisasi interaktif: `WaveformSeekbar`, `RadialSpectrumRing`, `SpectrumBarsVisualizer`, `PlayingBars`, dan `RotaryKnob`.

### Asisten Suara & Pengunduh Musik
- **Voice Agent** (`VoiceAgentScreen`) berbasis `speech_to_text` (`id-ID` dan `en-US`) dengan respons audio lokal di `assets/audio/`.
- **Backend pengunduh lokal** (`backend/monoton_server.py`) menggunakan `yt-dlp`, `mutagen`, dan iTunes API untuk mengambil metadata serta menyematkan *cover art* ke tag ID3 MP3.
- Dukungan pencarian langsung sisi klien menggunakan `youtube_explode_dart`.

---

## Teknologi

| Lapisan | Teknologi |
| :--- | :--- |
| Framework & State | Flutter (`sdk >= 3.3.0 < 4.0.0`), `provider` |
| Audio & Suara | `audioplayers`, `speech_to_text`, Android `audiofx`, Web Audio API |
| Metadata & Jaringan | Pure-Dart `MetadataExtractor`, `http`, `lrclib.net`, `youtube_explode_dart` |
| Penyimpanan Lokal | `shared_preferences`, `path_provider`, `file_picker` |
| Backend Opsional | Python HTTP (`ThreadingHTTPServer`), `yt-dlp`, `mutagen`, `requests` |
| Build & Ikon | `flutter_launcher_icons`, PowerShell Android patcher |

---

## Struktur Proyek

```text
monoton/
├── assets/
│   ├── audio/                     # File MP3 respons suara agen (greeting, status, mode)
│   └── images/logo.png            # Logo aplikasi & sumber ikon multi-platform
├── backend/
│   ├── monoton_server.py          # Server lokal HTTP (127.0.0.1:8765) untuk unduh & stream
│   └── requirements.txt           # Dependensi Python (yt-dlp, mutagen, requests)
├── lib/
│   ├── main.dart                  # Entry point & konfigurasi MultiProvider
│   ├── models/track.dart          # Model data track & playlist
│   ├── screens/                   # Splash, MainShell, Library, NowPlaying, Lyrics, VoiceAgent, QueueSettings
│   ├── services/                  # AudioEngine, LyricsService, VoiceAgentService, MusicDownloadService,
│   │                              # MetadataExtractor, DeviceScanner, LocalSaver, WebFxBridge
│   ├── theme/monoton_theme.dart   # Palet warna & tipografi aplikasi
│   └── widgets/                   # MiniPlayer, EqualizerSheet, PlaylistSheets, visualizers & seekbar
├── scripts/
│   ├── MainActivity.kt            # Bridge native Android audiofx (BassBoost & Equalizer)
│   ├── patch_android.ps1          # Penyesuaian Gradle, Manifest, dan ikon cadangan Android
│   └── android_icons/             # Aset ikon mipmap cadangan
├── web/
│   ├── audio_fx.js                # Hook Web Audio API (EQ, Bass Boost, Reverb, Tape Pitch)
│   ├── index.html                 # Entry point Web
│   └── manifest.json              # Konfigurasi PWA
├── build_app.bat                  # Skrip build release interaktif (Windows / APK / Web)
├── uji_edge.bat                   # Skrip pengujian cepat di Microsoft Edge + backend lokal
└── pubspec.yaml                   # Konfigurasi paket dan flutter_launcher_icons
```

---

## Memulai

### Prasyarat
- **Flutter SDK** (Dart `>= 3.3.0 < 4.0.0`) terpasang di `PATH`
- **Python 3.10+** (opsional, hanya diperlukan jika menjalankan backend pengunduh lokal)
- **Microsoft Edge** (untuk pengujian cepat Web) atau **Android SDK / Visual Studio Build Tools** (untuk build APK / Windows `.exe`)

### Menjalankan Secara Cepat (Windows)

1. **Uji di Microsoft Edge (termasuk backend lokal):**
   ```bat
   uji_edge.bat
   ```
   Skrip ini akan menyiapkan environment virtual Python di `backend\.venv`, menjalankan `monoton_server.py` di `http://127.0.0.1:8765`, mengunduh paket Flutter, lalu membuka aplikasi di Edge pada port `8080`. Jika Python tidak ditemukan, aplikasi tetap berjalan dalam mode offline/lokal.

2. **Build Aplikasi Release:**
   ```bat
   build_app.bat
   ```
   Pilih target build:
   - `[1]` Windows Desktop (`build\windows\x64\runner\Release\monoton.exe`)
   - `[2]` Android APK (`build\app\outputs\flutter-apk\app-release.apk`)
   - `[3]` Web / PWA (`build\web`)
   - `[4]` Build semua platform sekaligus

   Untuk target Android, `build_app.bat` secara otomatis menjalankan `scripts/patch_android.ps1`, menerapkan `flutter_launcher_icons`, dan memverifikasi keberadaan launcher intent (`MAIN` + `LAUNCHER`) pada manifest hasil build.

### Menjalankan Manual via CLI

```bash
# 1. Unduh dependensi Flutter
flutter pub get

# 2. (Opsional) Terapkan ikon aplikasi lintas platform
dart run flutter_launcher_icons

# 3. (Opsional) Jalankan backend pengunduh lokal
python -m venv backend/.venv
# Windows: backend\.venv\Scripts\pip install -r backend/requirements.txt
# macOS/Linux: backend/.venv/bin/pip install -r backend/requirements.txt
python backend/monoton_server.py

# 4. Jalankan aplikasi Flutter
flutter run -d edge --web-port=8080
```

---

## Referensi API Backend Lokal

Backend berjalan secara default di `http://127.0.0.1:8765` dan mengaktifkan header CORS untuk integrasi dengan client Web.

| Method | Endpoint | Deskripsi |
| :--- | :--- | :--- |
| `GET` | `/api/health` | Status server, ketersediaan `yt-dlp` dan `mutagen`, serta direktori unduhan |
| `GET` | `/api/tracks` | Daftar maksimal 200 file `.mp3` terbaru dari folder unduhan dan folder musik pengguna beserta metadata ID3 |
| `POST` | `/api/download` | Memulai job unduhan asinkron (`{"query": "judul lagu"}`), mengembalikan `202` dengan `job_id` |
| `GET` | `/api/job?id=<job_id>` | Memeriksa progres dan status job unduhan |
| `GET` | `/files/<filename>` | Streaming file audio dari direktori unduhan (`Accept-Ranges: bytes`) |
| `GET` | `/music/<rel_path>` | Streaming file audio dari direktori musik lokal pengguna (`Accept-Ranges: bytes`) |

---

## Catatan

- Fitur pencarian dan pengunduhan audio melalui `yt-dlp` maupun `youtube_explode_dart` disediakan untuk keperluan penggunaan pribadi dan pengelolaan pustaka audio lokal. Pastikan penggunaan mematuhi ketentuan layanan platform sumber dan hak cipta yang berlaku.
- Aplikasi ini tidak menyertakan lisensi khusus pada arsip sumber; tambahkan file `LICENSE` sesuai kebutuhan sebelum distribusi publik.

---

## Pemelihara

Dikembangkan oleh [x90d](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2Fx90d).
