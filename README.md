# LabMusic (Flutter Mobile App)

Aplikasi pemutar musik berbasis **100% Cloud Streaming Publik** untuk Tugas Besar mata kuliah **Pemrograman IV (Pemrograman Mobile)** — Program Studi **D4 Teknik Informatika, ULBI**.

## Tim Pengembang

| No | Nama Lengkap | NPM | Peran |
| :--- | :--- | :--- | :--- |
| 1 | Faidil Zahpar | 714240007 | UI/UX, CRUD Tracks & Playlist, Backend API, Auth |
| 2 | Mohammad Isa Widianto | 714240013 | UI/UX, Audio Engine & Equalizer, Re-enrich Metadata |

## Fitur Utama

- **Autentikasi & Sesi (`dio` + JWT + `shared_preferences`):** Register, Login (penanganan 3 skenario: berhasil, `401` kredensial salah, offline/timeout), auto-login dengan pengecekan klaim `exp` JWT, auto-logout pada `401`, dan Logout dengan dialog konfirmasi + penghentian player.
- **Feed Publik, Pencarian & Filter Genre (`HomeView`):** Pencarian dengan *debounce* 400 ms, filter genre horizontal, *pull-to-refresh*, *infinite scroll pagination*, *shimmer loading*, *error view* + *Coba Lagi*, dan *empty state*.
- **CRUD Tracks Cloud (`UploadView`, `MyTracksTab`, `EditTrackView`):**
  - Upload audio `MP3`, `M4A`, `FLAC`, atau `WAV` (maks. 50 MB) dengan *progress bar* (`onSendProgress`).
  - Ekstraksi otomatis metadata teknis, **cover art bawaan**, dan **lirik bawaan** file audio menggunakan `audio_metadata_reader` (lengkap dengan preview).
  - Edit & hapus lagu (khusus pemilik track) dengan auto-refresh Riverpod (`ref.invalidate`).
- **Re-enrich Metadata & Lirik Multi-Sumber (Tanpa API Key):**
  - Mengambil kandidat secara paralel dari **iTunes Search API**, **Deezer Public API**, dan **MusicBrainz + Cover Art Archive**, lengkap dengan pencarian manual, filter sumber, dan normalisasi query otomatis.
  - Checklist perbandingan **`Saat ini → Menjadi`** per-field (`EnrichApplySheet`) untuk mengisi field kosong otomatis atau menimpa metadata lama yang tidak sesuai.
  - Pencarian lirik otomatis dari **LRCLIB** (`Synced LRC` & `Plain`), termasuk *auto-save* ke database untuk pemilik lagu.
- **CRUD Playlists Cloud (`PlaylistsTab`, `PlaylistFormView`, `PlaylistDetailView`, `AddToPlaylistSheet`):** Kelola playlist (4 field + upload/hapus cover + `ColorPicker`), tambah lagu (menangani duplikat `409`), keluarkan lagu, dan tombol **Putar Semua**. Navigasi nested menjaga `BottomNavigationBar` dan `PersistentMiniPlayer` tetap tampil di detail playlist.
- **Cloud Streaming Player, Live Lyrics, Antrian & Equalizer:**
  - Streaming cloud dengan `just_audio` + `audio_service` (notifikasi media, *lockscreen*, background playback, shuffle, repeat, dan *buffer tuning*).
  - `PersistentMiniPlayer` & `NowPlayingView` dengan gradasi dinamis `palette_generator`.
  - **Antrian Putar (`QueueSheet`):** lihat daftar antrian, tap lompat lagu, *drag & drop* reorder, hapus lagu, kosongkan antrian, serta aksi cepat **Putar Berikutnya** dan **Tambahkan ke Antrian**.
  - **Live Synced Lyrics (`LyricsView`):** highlight baris aktif yang otomatis terpusat di tengah layar, *fade* atas/bawah, tap baris untuk *seek*, fallback *Plain Lyrics*, dan tombol cari di LRCLIB.
  - **Equalizer Level 1 (`EqualizerSheet`):** switch aktif/nonaktif, 6 preset, slider dinamis per band, `AndroidLoudnessEnhancer`, serta `BassBoost` & `Virtualizer` melalui Kotlin `MethodChannel` (*lazy-attach* untuk mencegah *pop/click*).
- **Tema, Profil & Tentang Aplikasi:** Material 3 dengan **Switch Light ↔ Dark Mode** (aksen `#FF5500`, tersimpan di `shared_preferences`), `ProfileView` 2 bagian (akun aktif + statistik + data anggota kelompok), dan `AboutView`.

## Backend & API

- **Base URL Production:** `https://labmusic-backend-production.up.railway.app` (prefix `/api`)
- **Stack Backend:** Go Fiber v2 + PostgreSQL (Supabase) + Supabase Storage (S3)
- **API Publik Eksternal (Tanpa API Key):**
  - Lirik: `https://lrclib.net/api`
  - Metadata & Cover: `https://itunes.apple.com/search`, `https://api.deezer.com`, `https://musicbrainz.org/ws/2/recording`, `https://coverartarchive.org`
- **Repository Flutter:** `https://github.com/faidilzahpar/labmusic`
- **Akun Demo:** `demo@labmusic.app` / `password123` *(akun ke-2 untuk uji kepemilikan: `creator@labmusic.app`)*
- **Video Demo:** *(tambahkan link YouTube/Google Drive maks. 7 menit sebelum pengumpulan)*

## Cara Menjalankan

1. Pastikan Flutter SDK & Android SDK (minSdk 23, targetSdk 35) sudah terpasang.
2. Pasang dependencies:
   ```bash
   flutter pub get
   ```
3. Jalankan ke backend live Railway:
   ```bash
   flutter run
   ```
4. Jika ingin menguji ke backend lokal:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
   ```
5. Build APK release:
   ```bash
   flutter build apk --release
   ```

## Verifikasi & Testing

```bash
flutter analyze --no-pub
flutter test --no-pub
```

> **Catatan Windows:** Apabila path folder project mengandung tanda petik (`'`), jalankan `flutter test` melalui drive virtual sementara:
> ```powershell
> subst L: "path\ke\folder\labmusic"
> cd L:\
> flutter test --no-pub
> subst L: /d
> ```

## Struktur Folder Utama

```text
lib/
├── main.dart
├── config/       # api_config.dart, app_theme.dart, team_members.dart
├── models/       # user_model.dart, track_model.dart, playlist_model.dart, lrc_line.dart
├── services/     # dio_client, api_exception, session, auth, track, playlist, lrclib, metadata_enrich, audio_handler, audio_effects_channel
├── providers/    # theme, auth, track, playlist, player
├── utils/        # validators, formatters, file_picker_helper, lrc_parser
└── views/
    ├── screen/   # splash, login, register, botnav, home, upload, library, edit_track, playlist_form, playlist_detail, now_playing, profile, about
    └── widget/   # app_cover_image, quality_badge, app_shimmer_list, app_error_view, app_empty_view, track_tile, my_tracks_tab, playlists_tab, mini_player, queue_sheet, add_to_playlist_sheet, technical_metadata_sheet, lyrics_view, enrich_picker_sheet, enrich_apply_sheet, equalizer_sheet
```
