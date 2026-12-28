# Product Requirements Document (PRD) — LabMusic Mobile App (Flutter)

- **Nama Aplikasi:** LabMusic (`labmusic`)
- **Versi Target:** `v1.0.0`
- **Platform Target:** Android *(wajib berjalan lancar; minSdk 23, targetSdk 35)*
- **Mata Kuliah:** Pemrograman IV (Pemrograman Mobile) — D4 Teknik Informatika, ULBI
- **Backend Live (Production):** `https://labmusic-backend-production.up.railway.app` *(prefix `/api`, Go Fiber v2 + PostgreSQL Supabase + Supabase Storage S3)*
- **API Eksternal Lirik:** `https://lrclib.net/api` *(publik & gratis, tanpa API key)*
- **Konsep Utama:** *Cloud music streaming* publik (eksplorasi katalog, unggah audio mandiri, metadata teknis lengkap, playlist cloud, serta opsional lirik & equalizer)
- **Status Dokumen:** Final & Implementation-Ready (Seluruh arsitektur, kontrak API, spesifikasi layar, validasi, kode native Android, hingga kriteria selesai telah dikunci)

> **CATATAN BATASAN TUGAS (AI AGENT VS DEVELOPER):**
> - **AI Agent** membangun seluruh source code Flutter (UI, state management Riverpod, networking `dio`, audio streaming `just_audio` + `audio_service`, parser lirik LRCLIB, bridge Kotlin `MethodChannel` untuk Equalizer, unit test, `.gitignore`, dan `README.md`) serta memastikan `flutter analyze` dan `flutter test` lulus.
> - **Developer** mengisi data diri asli anggota kelompok (Nama, NPM, foto profil di `assets/images/`), melakukan pengujian langsung di perangkat Android fisik (notifikasi media, background playback, Equalizer), menjalankan `flutter build apk --release`, merekam video demo (≤ 7 menit), commit/push bersama anggota tim ke GitHub, dan mengunggah arsip ZIP pengumpulan ke Edlink paling lambat **3 Januari 2027 pukul 20.00 WIB**.

---

## 1. Tujuan Produk & Kepatuhan Syarat Tugas Besar 2026

Aplikasi **LabMusic** adalah pemutar musik berbasis **100% Cloud Streaming Publik** yang seluruh operasinya terhubung ke backend REST API mandiri (`labmusic-backend`) melalui `dio`.

### 1.1 Pemetaan Kepatuhan terhadap `Syarat Tugas Besar - 2026.pdf`
| No | Syarat Wajib / Nilai Tambah TB | Implementasi di LabMusic Flutter |
| :--- | :--- | :--- |
| 1 | **CRUD API (`dio`) — min. 1 entitas, ≥ 4 field form, refresh otomatis, tanpa SDK BaaS langsung** | **2 Entitas CRUD Penuh** melalui `dio`: (1) **`tracks`** (5 field form: `title`, `artist`, `album`, `genre`, `release_year` + upload audio & cover + metadata teknis + lirik), (2) **`playlists`** (4 field form: `name`, `description`, `cover_color`, upload cover + kelola `playlist_tracks`). Auto-refresh otomatis lewat `ref.invalidate(...)`. **0 SDK Firebase/Supabase.** |
| 2 | **Fungsi Login & Sesi (`shared_preferences`, 3 skenario, logout berdialog konfirmasi, JWT)** | Form Login & Register **Email/Password** dengan validasi ketat, menangani 3 skenario (berhasil, kredensial salah `401`, server tidak terjangkau/timeout), auto-login lewat `shared_preferences`, header `Authorization: Bearer <JWT>` via `dio` Interceptor, dan Logout dengan `AlertDialog` konfirmasi + pembersihan sesi & stop player. |
| 3 | **Validasi Data** | Validasi client-side di seluruh form (Login, Register, Upload Track, Edit/*Re-enrich* Track, Tambah/Ubah Playlist) + pemetaan error field dari response `400 VALIDATION_ERROR` backend. |
| 4 | **Penanganan Kondisi Aplikasi** | Indikator *loading* (shimmer, spinner, progress bar persentase upload), pesan *error* jelas berbahasa Indonesia + tombol *"Coba Lagi"*, dan tampilan *empty state* khusus dengan tombol CTA (*"Upload Lagu Pertama"*, *"Buat Playlist Baru"*). |
| 5 | **UI Menarik & Responsif** | Material 3 dengan **Switch Light Mode ↔ Dark Mode** (palet netral bersih + aksen oranye `#FF5500`), *Persistent Mini Player*, *Now Playing*, navigasi terstruktur, dan transisi halaman halus. |
| 6 | **Halaman Profil Pengguna (Data Diri)** | **Layout 2 Bagian:** (1) Profil Akun Aktif + statistik track/playlist + **Switch Light/Dark Mode** + tombol Logout, (2) Kartu Data Diri Anggota Kelompok (Foto profil, Nama Lengkap, NPM, peran). |
| 7 | **Halaman Tentang Aplikasi** | Deskripsi aplikasi, tujuan pengembangan, versi (`v1.0.0`), daftar teknologi, dan informasi tim pembuat. |
| 8 | **Nilai Tambah** *(wajib dijelaskan saat presentasi)* | `flutter_riverpod`, **Switch Light/Dark Mode** (tersimpan di `shared_preferences`), pencarian (*debounce*) + filter genre, *infinite scroll pagination*, notifikasi media & *lockscreen* (`audio_service`), JWT + backend mandiri, ekstraksi metadata teknis FLAC/MP3, *Re-enrich* & *Live Synced Lyrics* (LRCLIB), dan Equalizer Android (`just_audio` + Kotlin `MethodChannel`). |
| 9 | **Keamanan & Repository** | Tidak ada secret key & tanpa file `.env` di Flutter (syarat `.env.example` terpenuhi di `labmusic-backend`), kontribusi commit semua anggota tim di GitHub, dan `flutter clean` sebelum push/kompresi ZIP. |

### 1.2 Di Luar Ruang Lingkup (*Out of Scope*)
- Pemindaian file audio lokal perangkat (`on_audio_query` **tidak** dipakai).
- Google Sign-In / OAuth.
- Fitur sosial lanjutan (like, komentar, follow, play count).
- Mode offline download / caching file audio permanen.

---

## 2. Design System & Panduan UI/UX

### 2.1 Palet Warna (Light Mode & Dark Mode + Aksen Oranye)
Aplikasi mendukung **Switch Light Mode ↔ Dark Mode** yang disimpan di `SharedPreferences` melalui `themeModeProvider` (Riverpod `Notifier`). Seluruh widget wajib membaca warna permukaan/teks melalui `Theme.of(context).colorScheme` agar otomatis beradaptasi saat tema diganti.

| Peran Warna | Light Mode | Dark Mode | Penggunaan |
| :--- | :--- | :--- | :--- |
| **Background Utama** | `#FFFFFF` | `#000000` | Latar dasar seluruh layar (`scaffoldBackgroundColor` & `AppBar`) |
| **Surface / Kartu** | `#FAFAFA` | `#121212` | Kartu track, kartu playlist, Bottom Navigation, dialog, bottom sheet |
| **Elevated / Input** | `#EFEFEF` | `#262626` | Kolom input/search, chip tidak aktif, Mini Player |
| **Border / Divider** | `#DBDBDB` | `#363636` | Garis pemisah tipis, outline kartu & input, track slider |
| **Text Primary** | `#262626` | `#FAFAFA` | Judul lagu, heading, label utama |
| **Text Secondary** | `#737373` | `#A8A8A8` | Nama artis, album, metadata sekunder, hint, tab tidak aktif |
| **Accent Primary** | `#FF5500` | `#FF5500` | Tombol utama, seekbar aktif, tab aktif, chip terpilih, FAB |
| **Accent Secondary** | `#FF7A33` | `#FF7A33` | Highlight sekunder, badge kualitas lossless (`FLAC`/`WAV`) |
| **Success / Warning / Error** | `#22C55E` / `#F59E0B` / `#EF4444` | `#22C55E` / `#F59E0B` / `#EF4444` | Snackbar sukses, peringatan, error validasi, tombol Hapus & Logout |

### 2.2 Komponen UI Reusable Wajib
1. **`AppCoverImage`:** Menampilkan `CachedNetworkImage` bila `coverUrl` tersedia; jika `null`/error menampilkan fallback kotak warna (`coverColor` atau `colorScheme.surfaceContainerHighest`) dengan ikon musik.
2. **`QualityBadge` (Opsional):** Pill kecil menampilkan codec & kualitas audio, mis. `FLAC` (warna oranye untuk lossless `FLAC`/`WAV`) atau `MP3 • 320 kbps` (warna netral untuk lossy).
3. **`AppShimmerList`:** Placeholder *loading* berbentuk kartu track/playlist yang seragam (menghindari layar kosong saat menunggu respon Railway).
4. **`AppErrorView`:** Ikon error, pesan error jelas berbahasa Indonesia, dan tombol **"Coba Lagi"**.
5. **`AppEmptyView`:** Ilustrasi ikon, judul & subjudul informatif, dan tombol CTA opsional (mis. *"Upload Lagu Pertama"*).

---

## 3. Tech Stack, `pubspec.yaml` & Konfigurasi Android Native

### 3.1 Daftar Package Flutter (`labmusic/pubspec.yaml` — Sudah Terpasang)
```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  flutter_riverpod: ^3.5.0
  dio: ^5.11.1
  shared_preferences: ^2.5.6
  just_audio: ^0.10.6
  audio_service: ^0.18.19
  file_picker: ^13.6.3
  audio_metadata_reader: ^1.8.1
  cached_network_image: ^4.1.2
  permission_handler: ^12.0.1
  flutter_colorpicker: ^1.1.0
  palette_generator: ^0.3.3+7

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
```
*(Catatan: seluruh package di atas sudah terpasang di `labmusic/pubspec.yaml` tanpa SDK BaaS. `palette_generator` dipakai pada `NowPlayingView` untuk gradasi warna dominan cover art dengan fallback `#241712` → `#0E0E12`.)*

### 3.2 Konfigurasi Base URL
Konfigurasi URL API menggunakan `String.fromEnvironment` bawaan Dart pada `lib/config/api_config.dart`:
```dart
class ApiConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://labmusic-backend-production.up.railway.app',
  );
  static const String lrclibBaseUrl = 'https://lrclib.net/api';
}
```
- Aplikasi langsung berjalan dengan backend live Railway.
- Jika ingin menguji ke server lokal, jalankan: `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080`.

### 3.3 Konfigurasi Android Native (Login, CRUD & Background Playback)

#### A. `android/app/build.gradle.kts`
- `applicationId = "com.ulbi.labmusic"`
- `minSdk = 23` *(wajib minimal 23 untuk `just_audio`, `audio_service`, dan `file_picker`)*
- `compileSdk = flutter.compileSdkVersion`, `targetSdk = flutter.targetSdkVersion`

#### B. `android/app/src/main/AndroidManifest.xml`
Izin utama untuk REST API, streaming audio, dan background playback (`audio_service`):
```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
```
*(Izin `MODIFY_AUDIO_SETTINGS` digunakan untuk efek audio Android `BassBoost` & `Virtualizer` pada Equalizer Level 1.)*

Di dalam `<application>`:
- `<activity android:name=".MainActivity" ...>` *(dengan `MainActivity` mewarisi `AudioServiceActivity`)*
- `<service android:name="com.ryanheise.audioservice.AudioService" android:foregroundServiceType="mediaPlayback" android:exported="true" tools:ignore="Instantiatable">` dengan intent-filter `android.media.browse.MediaBrowserService`
- `<receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true" tools:ignore="Instantiatable">` dengan intent-filter `android.intent.action.MEDIA_BUTTON`

#### C. `MainActivity.kt` (`android/app/src/main/kotlin/com/ulbi/labmusic/MainActivity.kt`)
- **Konfigurasi Utama (Wajib untuk `audio_service`):** Cukup 5 baris mewarisi `AudioServiceActivity()`:
  ```kotlin
  package com.ulbi.labmusic

  import com.ryanheise.audioservice.AudioServiceActivity

  class MainActivity : AudioServiceActivity()
  ```
- **Equalizer Native Bridge (Sudah Diimplementasikan):** `MainActivity.kt` menyediakan `MethodChannel("com.labmusic.app/audio_effects")` (`initEffects`, `setBassBoost`, `setVirtualizer`, `releaseEffects`) untuk `BassBoost` & `Virtualizer` dengan `try/catch` aman serta *lazy-attach* (hanya menginisialisasi/memperbarui efek saat `sessionId` baru & Equalizer diaktifkan untuk mencegah bunyi *pop/click*).

---

## 4. Arsitektur & Struktur Folder Flutter (`labmusic/`)

Gunakan struktur **Layer-First** yang datar, ringkas, dan mudah dijelaskan saat sesi tanya jawab presentasi:

```text
labmusic/
├── assets/
│   └── images/
│       ├── app_logo.png                     # Logo LabMusic (opsional, ada fallback ikon)
│       ├── member_1.jpg                     # Foto profil anggota 1 (diisi developer)
│       └── member_2.jpg                     # Foto profil anggota 2 (diisi developer)
├── lib/
│   ├── main.dart                            # Entry point, ProviderScope, & init AudioService
│   ├── config/
│   │   ├── api_config.dart                  # API_BASE_URL (String.fromEnvironment) & LRCLIB_BASE_URL
│   │   ├── app_theme.dart                   # ThemeData Material 3 (lightTheme & darkTheme)
│   │   └── team_members.dart                # Data anggota kelompok (Nama, NPM, Foto, Peran)
│   ├── models/
│   │   ├── user_model.dart                  # UserModel, UserStats, UserProfileModel, AuthResult
│   │   ├── track_model.dart                 # TrackModel, UploaderModel, PaginationMeta, ExtractedMetadata
│   │   ├── playlist_model.dart              # PlaylistModel, PlaylistDetailModel, PlaylistTrackItem
│   │   └── lrc_line.dart                    # Model baris lirik (Duration timestamp, String text)
│   ├── services/
│   │   ├── dio_client.dart                  # Instance Dio + AuthInterceptor + Timeout 60s/120s
│   │   ├── api_exception.dart               # Parsing error Dio & ErrorResponse backend → pesan ID
│   │   ├── session_service.dart             # Wrapper SharedPreferences (token, id, name, email) + cek JWT exp
│   │   ├── auth_service.dart                # POST /auth/login, /auth/register, GET /auth/me
│   │   ├── track_service.dart               # GET/POST/PUT/DELETE /tracks + Multipart upload progress
│   │   ├── playlist_service.dart            # CRUD /playlists + Multipart cover + /tracks relasi
│   │   ├── lrclib_service.dart              # Dio client khusus https://lrclib.net/api (lirik synced/plain)
│   │   ├── metadata_enrich_service.dart     # Multi-sumber tanpa API key (iTunes, Deezer, MusicBrainz + CAA)
│   │   ├── audio_handler.dart               # BaseAudioHandler + just_audio + AndroidEqualizer
│   │   └── audio_effects_channel.dart       # MethodChannel BassBoost & Virtualizer (lazy-attach)
│   ├── providers/
│   │   ├── theme_provider.dart              # Riverpod Notifier ThemeMode (Light/Dark + SharedPreferences)
│   │   ├── auth_provider.dart               # Riverpod state sesi aktif (login/register/logout)
│   │   ├── track_provider.dart              # Provider feed (paginated + search/filter), myTracks, detail
│   │   ├── playlist_provider.dart           # Provider daftar playlist & detail playlist
│   │   └── player_provider.dart             # Stream posisi, durasi, track aktif, shuffle/repeat
│   ├── utils/
│   │   ├── validators.dart                  # Validasi email, password, nama, track, playlist
│   │   ├── formatters.dart                  # Format durasi (mm:ss), ukuran file (MB), bitrate, sampleRate
│   │   ├── file_picker_helper.dart          # Helper terpusat pilih & validasi gambar cover (FileType.custom)
│   │   └── lrc_parser.dart                  # (Opsional) Parser [mm:ss.xx] → List<LrcLine> + baris aktif
│   └── views/
│       ├── widget/
│       │   ├── app_cover_image.dart
│       │   ├── quality_badge.dart
│       │   ├── app_shimmer_list.dart
│       │   ├── app_error_view.dart
│       │   ├── app_empty_view.dart
│       │   ├── track_tile.dart              # Kartu lagu minimalis (cover, judul, artis, menu)
│       │   ├── my_tracks_tab.dart           # Sub-tab Lagu Saya di LibraryView
│       │   ├── playlists_tab.dart           # Sub-tab Playlist Cloud di LibraryView
│       │   ├── mini_player.dart             # Persistent mini player di atas BottomNav
│       │   ├── add_to_playlist_sheet.dart   # Bottom sheet pilih playlist untuk tambah track
│       │   ├── technical_metadata_sheet.dart# Info teknis & detail lengkap lagu
│       │   ├── lyrics_view.dart             # Live Synced Lyrics + Plain fallback + LRCLIB auto-save
│       │   ├── queue_sheet.dart             # Bottom sheet antrian putar (reorder, tap, hapus, kosongkan)
│       │   ├── enrich_picker_sheet.dart     # Bottom sheet cari & filter kandidat metadata multi-sumber
│       │   ├── enrich_apply_sheet.dart      # Checklist per-field (isi kosong / timpa nilai lama)
│       │   └── equalizer_sheet.dart         # EQ Level 1
│       └── screen/
│           ├── splash_view.dart             # Session gate auto-login
│           ├── login_view.dart              # Form login + 3 skenario + validasi
│           ├── register_view.dart           # Form register + validasi
│           ├── botnav.dart                  # Main shell: 4 Tab BottomNav + PersistentMiniPlayer
│           ├── home_view.dart               # Tab 1: Feed Publik + search bar (debounce 400ms) + filter genre + infinite scroll
│           ├── upload_view.dart             # Tab 2: Pilih audio/cover + auto-fill metadata + progress
│           ├── library_view.dart            # Tab 3: TabBar (Lagu Saya | Playlist Cloud)
│           ├── edit_track_view.dart         # Form Edit & Re-enrich Metadata + Cari Lirik LRCLIB
│           ├── playlist_form_view.dart      # Form Create/Edit playlist (4 field + upload/hapus cover)
│           ├── playlist_detail_view.dart    # Detail playlist + Putar Semua + keluarkan track
│           ├── now_playing_view.dart        # Fullscreen player + kontrol + lirik + metadata
│           ├── profile_view.dart            # Tab 4: Layout 2 Bagian (Akun Aktif + Data Kelompok)
│           └── about_view.dart              # Halaman Tentang Aplikasi
├── test/
│   ├── lrc_parser_test.dart
│   ├── validators_test.dart
│   ├── formatters_test.dart
│   └── models_parsing_test.dart
├── .gitignore
├── pubspec.yaml
└── README.md
```

---

## 5. Kontrak Integrasi API (100% Sinkron dengan `labmusic-backend`)

### 5.1 Konfigurasi `DioClient`
- `baseUrl`: `"${ApiConfig.apiBaseUrl}/api"`
- `connectTimeout`: `Duration(seconds: 60)` *(mengantisipasi cold start Railway 5–20 detik)*
- `receiveTimeout`: `Duration(seconds: 60)`
- `sendTimeout`: `Duration(seconds: 120)` *(untuk upload file audio FLAC/WAV hingga 50 MB)*
- **Interceptor JWT:**
  - `onRequest`: Jika token tersimpan di `SessionService` dan bukan endpoint `/auth/login` atau `/auth/register`, sisipkan header `Authorization: Bearer <token>`.
  - `onError`: Jika status `401` pada endpoint **selain** `/auth/login` → trigger callback `onUnauthorized` untuk menghapus sesi, menghentikan audio player, dan kembali ke halaman Login dengan pesan *"Sesi login telah berakhir, silakan login kembali."*

### 5.2 Pemetaan Error Backend & Jaringan (`ApiException`)
Backend selalu mengembalikan envelope JSON:
```json
{
  "success": false,
  "message": "Pesan error",
  "error_code": "VALIDATION_ERROR",
  "errors": { "field": "Pesan field" }
}
```
Aturan pemetaan di `api_exception.dart`:
- `DioExceptionType.connectionTimeout` / `receiveTimeout` / `sendTimeout` → *"Server membutuhkan waktu terlalu lama merespons. Coba lagi beberapa saat."*
- `DioExceptionType.connectionError` / `SocketException` → *"Tidak dapat terhubung ke server. Periksa koneksi internet Anda."* *(Memenuhi Skenario Login #3 Syarat TB!)*
- HTTP `401` pada Login → tampilkan `message` dari server (*"Email atau password salah"* — *Memenuhi Skenario Login #2 Syarat TB!*).
- HTTP `400` dengan `errors` map → ekspos `fieldErrors` agar bisa ditampilkan di bawah field form atau snackbar.
- HTTP `403` → *"Anda tidak memiliki izin untuk aksi ini."*
- HTTP `409` → tampilkan `message` dari server (*"Email sudah terdaftar"* / *"Track sudah ada di dalam playlist ini"*).
- HTTP `413` → *"Ukuran file terlalu besar (maks. 50 MB audio / 5 MB cover)."*
- HTTP `415` → *"Format file tidak didukung."*

### 5.3 Exact Endpoint & Payload Mapping
| Fitur | Method & Path | Tipe Body / Query | Field Penting di Response `data` |
| :--- | :--- | :--- | :--- |
| Health | `GET /health` | — | `status`, `database` |
| Register | `POST /auth/register` | JSON `{name, email, password}` | `token`, `user {id, name, email, created_at}` |
| Login | `POST /auth/login` | JSON `{email, password}` | `token`, `user {id, name, email, created_at}` |
| Profil & Stats | `GET /auth/me` | — | `id, name, email, created_at, stats {uploaded_tracks_count, playlists_count}` |
| Feed / Search / Mine | `GET /tracks` | Query `search`, `genre`, `mine`, `page`, `limit` | Array `TrackSummary` + `meta {page, limit, total_items, total_pages, has_next, has_prev}` |
| Detail Track | `GET /tracks/:id` | — | `TrackDetail` (+ `lyrics_synced`, `lyrics_plain`) |
| Upload Track | `POST /tracks` | `FormData`: `audio` (file wajib), `cover` (file manual **atau** *bytes* cover bawaan file audio via `MultipartFile.fromBytes`, opsional), `title`, `artist`, `album`, `genre`, `release_year`, `codec`, `bitrate`, `sample_rate`, `duration_sec`, `lyrics_synced`, `lyrics_plain` | `TrackDetail` (`201`) |
| Edit / Re-enrich | `PUT /tracks/:id` | JSON (metadata + lirik) **atau** `FormData` (jika ganti `cover` dari file atau `coverBytes` hasil Re-enrich / `remove_cover=true`) | `TrackDetail` (`200`) |
| Hapus Track | `DELETE /tracks/:id` | — | `{id}` (`200`) |
| List Playlists | `GET /playlists` | — | Array `Playlist {id, user_id, name, description, cover_url, cover_color, track_count, created_at, updated_at}` |
| Detail Playlist | `GET /playlists/:id` | — | `Playlist` + `tracks: [{playlist_track_id, position, added_at, track: TrackSummary}]` |
| Buat Playlist | `POST /playlists` | `FormData` (`name`, `description`, `cover_color`, opsional `cover` file) atau JSON | `Playlist` (`201`) |
| Ubah Playlist | `PUT /playlists/:id` | `FormData` (`name`, `description`, `cover_color`, opsional `cover` file, opsional `remove_cover`) atau JSON | `Playlist` (`200`) |
| Hapus Playlist | `DELETE /playlists/:id` | — | `{id}` (`200`) |
| Tambah ke Playlist | `POST /playlists/:id/tracks` | JSON `{track_id}` | `{id, playlist_id, track_id, position, added_at}` (`201` / `409`) |
| Keluarkan Track | `DELETE /playlists/:id/tracks/:trackId` | — | `{playlist_id, track_id}` (`200`) |

### 5.4 Integrasi LRCLIB (`lib/services/lrclib_service.dart`)
- Gunakan instance `Dio` terpisah (tanpa JWT header LabMusic!) dengan `baseUrl: "https://lrclib.net/api"`, `connectTimeout: 15s`, `receiveTimeout: 15s`, dan **wajib** header:
  ```dart
  headers: {'User-Agent': 'LabMusic/1.0.0 (https://github.com/faidilzahpar/labmusic-backend)'}
  ```
- **Algoritma Pencarian 2 Tahap:**
  1. **Tahap 1 (Exact Match):** `GET /get?track_name={title}&artist_name={artist}&album_name={album}&duration={durationSec}` (jika `durationSec > 0`). Bila status `200` dan memiliki `syncedLyrics` atau `plainLyrics` → kembalikan hasil ini.
  2. **Tahap 2 (Fallback Search):** Jika Tahap 1 mengembalikan `404` atau kosong → panggil `GET /search?track_name={title}&artist_name={artist}` (dan jika masih kosong, coba `GET /search?q={title} {artist}`). Dari array JSON hasil pencarian:
     - **Prioritas 1:** Pilih item pertama yang memiliki `syncedLyrics` tidak kosong.
     - **Prioritas 2:** Jika tidak ada yang punya `syncedLyrics`, pilih item pertama yang memiliki `plainLyrics` tidak kosong.
     - Jika tetap kosong → kembalikan hasil kosong agar UI menampilkan pesan *"Lirik tidak ditemukan di LRCLIB"*.

### 5.5 Integrasi Re-enrich Metadata Publik Multi-Sumber (`lib/services/metadata_enrich_service.dart`)
- Menggunakan instance `Dio` terpisah (tanpa JWT LabMusic & **tanpa API key**) yang memanggil **3 sumber gratis secara paralel**:
  1. **iTunes Search API** (`https://itunes.apple.com/search?term=...&entity=song&media=music`, `ResponseType.plain` mengantisipasi `text/javascript`) — cakupan global, genre, album, tahun rilis, dan cover HD `600x600bb`.
  2. **Deezer Public API** (`https://api.deezer.com/search?q=...`) — cakupan Indonesia/Asia/global, cover `cover_xl`/`cover_big`, serta `hydrateCandidate()` ke `GET /album/{id}` untuk mengambil `genre` & `release_date`.
  3. **MusicBrainz API + Cover Art Archive** (`https://musicbrainz.org/ws/2/recording` dengan `User-Agent`, plus `https://coverartarchive.org/release/{id}/front-500`) — kuat untuk lagu Jepang/idol (JKT48/AKB48), rilisan fisik, dan indie.
- **Normalisasi Query & Pencarian Manual:** Jika query utama tidak menghasilkan kandidat, otomatis mencoba ulang tanpa subjudul setelah ` - `, isi `(...)`/`[...]`, atau `feat.`. `EnrichPickerSheet` juga menyediakan **kotak pencarian manual**, badge sumber (`iTunes` / `Deezer` / `MusicBrainz`), dan **filter chip sumber**.
- **Aturan *Selective Overwrite* (`EnrichApplySheet`):** Setelah memilih kandidat, aplikasi mengambil detail album (jika Deezer) + lirik **LRCLIB**, lalu menampilkan perbandingan **`Saat ini → Hasil baru`** per field (`Judul`, `Artis`, `Album`, `Genre`, `Tahun Rilis`, `Cover`, `Lirik`) dengan checkbox:
  - Field yang masih **kosong/default** (`album == "Single"`, tahun bukan dari file, belum ada cover/lirik) → **otomatis tercentang**.
  - Field yang **sudah terisi tapi berbeda** → **tidak dicentang secara default**, namun user bebas mencentangnya (atau tekan **"Pilih Semua"**) untuk menimpa nilai lama.
- Gambar cover kandidat yang dipilih diunduh sebagai bytes (`downloadCoverBytes`, validasi ≤ 5 MB) lalu dipreview via `Image.memory` dan dikirim melalui `MultipartFile.fromBytes`.

---

## 6. Spesifikasi Detail Setiap Halaman & Interaksi

### 6.1 Auth Flow
1. **`SplashView` (Session Gate):**
   - Membaca token dari `SessionService` (`SharedPreferences`) dan memverifikasi klaim kedaluwarsa `exp` JWT secara lokal sebelum masuk Home (jika token rusak atau kedaluwarsa, sesi langsung dibersihkan dan diarahkan ke `LoginView`).
   - Jika token valid → masuk ke `DynamicBottomNavBar` dan di latar belakang memanggil `GET /api/auth/me` untuk menyegarkan profil (jika gagal karena offline, tetap gunakan cache profil lokal agar tidak memaksa logout saat sinyal lemah; hanya logout otomatis jika server mengembalikan `401`).
   - Jika token tidak ada → arahkan ke `LoginView`.
2. **`LoginView`:**
   - Logo & nama LabMusic, input **Email** (validasi format email wajib), input **Password** (wajib diisi + tombol show/hide), tombol **Masuk** (berubah jadi `CircularProgressIndicator` saat loading & disable klik ganda), dan tautan ke `RegisterView`.
   - Menampilkan pesan jelas untuk **3 skenario wajib TB**:
     1. Login berhasil → simpan token + user ke `SharedPreferences`, pindah ke `DynamicBottomNavBar`.
     2. Kredensial salah (`401`) → banner merah *"Email atau password salah"*.
     3. Server tidak terjangkau / tanpa internet → banner error koneksi yang jelas.
3. **`RegisterView`:**
   - Input **Nama Lengkap** (3–100 karakter), **Email** (valid), **Password** (6–72 karakter), **Konfirmasi Password** (harus cocok dengan Password).
   - Sukses (`201`) → otomatis menyimpan JWT & profil lalu masuk ke `DynamicBottomNavBar`.

### 6.2 Main Shell (`DynamicBottomNavBar` — 4 Tab + `PersistentMiniPlayer`)
Struktur `Scaffold`:
- `body`: `IndexedStack` (menjaga posisi scroll tiap tab tetap awet) berisi **4 tab**:
  1. **Home** (`Icons.home_rounded`) — `HomeView` *(Feed Publik + Pencarian + Filter Genre)*
  2. **Upload** (`Icons.cloud_upload_rounded`) — `UploadView`
  3. **Library** (`Icons.library_music_rounded`) — `LibraryView`
  4. **Profile** (`Icons.person_rounded`) — `ProfileView`
- `bottomNavigationBar`: `Column(mainAxisSize: MainAxisSize.min)` berisi `PersistentMiniPlayer` (muncul otomatis saat `currentTrack != null`) di atas `BottomNavigationBar` (`type: BottomNavigationBarType.fixed`).

### 6.3 Tab 1 — `HomeView` (Feed Publik, Pencarian & Filter Genre)
- **Header:** Judul `LabMusic` + tombol refresh manual + tombol toggle Light/Dark Mode.
- **Search Bar:** Input teks pencarian (`Cari lagu, artis, atau album...`) dengan ikon hapus (`X`) dan **debounce 400 ms** agar tidak menembak API setiap satu huruf diketik.
- **Genre Filter Chips (Horizontal Scroll):** `Semua`, `Pop`, `Lo-Fi`, `Rock`, `Indie`, `Electronic`, `Acoustic`, `Jazz`, `Hip-Hop`. Dapat dikombinasikan bersama kata kunci pencarian (`GET /api/tracks?search=...&genre=...&page=1`).
- **Daftar Track (`RefreshIndicator` + `ScrollController` Infinite Scroll):**
  - Memuat halaman berikutnya (`page + 1`) otomatis saat mendekati bawah scroll jika `meta.hasNext == true`.
  - Kartu lagu (`TrackTile`) minimalis: cover, judul, artis, dan tombol `⋮`.
  - Tap kartu track → mulai memutar daftar feed dari indeks track tersebut (`playQueue(tracks, index)`).
  - Ikon menu (`⋮`) pada tiap kartu membuka `BottomSheet` aksi:
    - **Detail Lagu** → buka `TechnicalMetadataSheet`.
    - **Tambahkan ke Playlist** → buka `AddToPlaylistSheet`.
    - *(Khusus `track.isOwner == true`)* **Edit / Re-enrich Lagu** → buka `EditTrackView`.
    - *(Khusus `track.isOwner == true`)* **Hapus Lagu** → tampilkan `AlertDialog` konfirmasi → panggil `DELETE /api/tracks/:id` → `ref.invalidate` feed & lagu saya.
- **Kondisi:** Shimmer saat loading awal, `AppErrorView` + tombol *"Coba Lagi"* jika gagal, `AppEmptyView` dengan CTA *"Reset Filter"* (saat pencarian/filter aktif) atau *"Upload Lagu Pertama"* (saat feed benar-benar kosong).

### 6.4 Tab 2 — `UploadView` (Unggah Track Cloud)
- **Pemilih File Audio (Wajib):**
  - Kartu pemilih *"Pilih File Audio (MP3, M4A, FLAC, WAV — Maks. 50 MB)"* menggunakan `FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['mp3', 'm4a', 'flac', 'wav'])`.
  - Validasi client-side ukuran file ≤ 50 MB sebelum upload.
  - Begitu file dipilih, jalankan `audio_metadata_reader` (`readMetadata(file, getImage: true)`) dalam blok `try/catch`:
    - *Auto-fill* field `title` (fallback nama file tanpa ekstensi), `artist`, `album` (fallback `"Single"`), `genre`, `release_year`.
    - **Ekstraksi Cover Bawaan:** Jika file audio memiliki *embedded picture* (`meta.pictures`, prioritas `PictureType.coverFront`), deteksi format (MIME + fallback *magic bytes* `JPG`/`PNG`/`WEBP`), validasi ukuran ≤ 5 MB, tampilkan **preview kotak 1:1 (`Image.memory`)** dengan badge *"Otomatis dari metadata"*, serta ikut kirim saat upload (`MultipartFile.fromBytes`).
    - **Ekstraksi Lirik Bawaan:** Jika `meta.lyrics` tersedia, deteksi otomatis apakah berformat LRC (`syncedLyrics`) atau teks biasa (`plainLyrics`), tampilkan preview + tombol hapus, dan ikut kirim `lyrics_synced` / `lyrics_plain` pada `POST /api/tracks`.
    - Tampilkan **Kartu Detail File** (*Format*, *Bitrate*, *Sample Rate*, *Durasi*, *Ukuran File*) yang akan dikirim ke server.
- **Pemilih Cover Art (Opsional):**
  - Menggunakan `FilePickerHelper.pickCoverImage()` (`FileType.custom` untuk `jpg, jpeg, png, webp`, maks. 5 MB) dengan preview kotak 1:1 dan tombol hapus pilihan (menggantikan cover bawaan jika user memilih gambar manual).
- **Re-enrich Metadata & Lirik (Opsional):**
  - Tombol **"Re-enrich Metadata & Lirik"** mencari kandidat secara paralel dari **iTunes, Deezer, dan MusicBrainz + Cover Art Archive** (`EnrichPickerSheet` dengan pencarian manual & filter sumber), lalu membuka `EnrichApplySheet` agar user dapat mengisi field kosong secara otomatis **maupun menimpa metadata lama yang tidak sesuai** (termasuk `Judul`, `Artis`, `Album`, `Genre`, `Tahun Rilis`, `Cover` HD, dan `Lirik` dari **LRCLIB**).
- **Lirik Lagu Sebelum Upload (Opsional):**
  - Jika file audio tidak memiliki lirik bawaan, tampilkan tombol **"Cari Lirik Otomatis (LRCLIB)"** untuk mengambil lirik dan langsung menyimpannya ke database cloud saat lagu diunggah. *(File audio lokal asli tidak dimutasi sebelum upload untuk menjaga integritas file & kompatibilitas Scoped Storage Android.)*
- **5 Field Form dengan Validasi Ketat:**
  1. `title` (wajib, 2–150 karakter)
  2. `artist` (wajib, 2–120 karakter)
  3. `album` (opsional, default `"Single"`, maks. 120 karakter)
  4. `genre` (wajib — dropdown/autocomplete dengan opsi standar + boleh ketik custom, 2–60 karakter)
  5. `release_year` (wajib, angka `1900` s/d `tahun_sekarang + 1`)
- **Proses Upload:**
  - Tampilkan `LinearProgressIndicator` dengan teks persentase `"Mengunggah... 64%"` menggunakan callback `onSendProgress` dari `dio` (tombol submit dinonaktifkan selama upload).
  - Jika sukses (`201`): tampilkan snackbar hijau *"Lagu berhasil diunggah!"*, reset form, dan panggil `ref.invalidate` untuk menyegarkan `HomeFeed`, `MyTracks`, dan `Profile` stats!

### 6.5 Tab 3 — `LibraryView` (Koleksi Saya: Lagu Saya & Playlist Cloud)
Menggunakan `DefaultTabController(length: 2)` dengan 2 sub-tab:
1. **Sub-tab 1 — Lagu Saya (`MyTracksTab`):**
   - Mengambil `GET /api/tracks?mine=true`.
   - Menampilkan tombol aksi cepat **Edit / Re-enrich** dan **Hapus** (dialog konfirmasi) pada tiap track.
   - *Empty State:* Ikon musik + teks *"Belum ada lagu yang kamu unggah"* + tombol CTA *"Upload Lagu Pertama"* (berpindah ke Tab 2).
2. **Sub-tab 2 — Playlist Cloud (`PlaylistsTab`):**
   - Mengambil `GET /api/playlists`.
   - Menampilkan kartu playlist minimalis (gambar `cover_url` atau kotak warna `cover_color` + ikon musik, nama playlist, jumlah `X lagu`, serta menu Edit & Hapus berdialog konfirmasi).
   - Tombol **FAB `+ Buat Playlist`** membuka `PlaylistFormView`.
   - *Empty State:* Ikon playlist + tombol CTA *"Buat Playlist Baru"*.
3. **`PlaylistFormView` (Create & Edit Playlist — 4 Field Form):**
   - `name` (wajib, 3–120 karakter)
   - `description` (wajib, 1–500 karakter, multiline)
   - `cover_color` (wajib — pemilih warna bebas menggunakan `ColorPicker` dari `flutter_colorpicker` dengan `colorToHex(..., includeHashSign: true, enableAlpha: false)` dan live preview)
   - `cover` (upload gambar opsional `jpg/png/webp`, maks. 5 MB lewat `FilePickerHelper.pickCoverImage()` + tombol *"Hapus Cover"* pada mode Edit yang mengirim `remove_cover=true`)
   - Setelah sukses Create/Update → `ref.invalidate(playlistsProvider)` (dan `playlistDetailProvider(id)` pada mode edit) lalu kembali ke halaman sebelumnya dengan snackbar sukses.
4. **`PlaylistDetailView` (`GET /api/playlists/:id`):**
   - Header besar menampilkan cover/warna playlist, nama, deskripsi, jumlah lagu, tombol Edit, dan tombol **"Putar Semua"** (memutar seluruh antrean track di playlist).
   - Daftar track berurutan sesuai `position`, lengkap dengan tombol **"Keluarkan dari Playlist"** (`DELETE /api/playlists/:id/tracks/:trackId` → auto-refresh detail & daftar playlist).
   - *Empty State:* *"Playlist ini masih kosong. Tambahkan lagu dari menu titik tiga pada lagu mana pun di Home."*

### 6.6 `EditTrackView` (Edit & *Re-enrich* Metadata + Lirik LRCLIB)
- Hanya bisa dibuka oleh pemilik track (`isOwner == true`).
- Mengambil detail lengkap `GET /api/tracks/:id` agar `lyrics_synced` dan `lyrics_plain` terbaru termuat.
- Form meliputi:
  - Ganti / hapus gambar `cover` (`cover` baru dari file atau `coverBytes` hasil Re-enrich, atau `remove_cover=true`).
  - Tombol **"Re-enrich Metadata & Lirik"** mencari kandidat multi-sumber (**iTunes, Deezer, MusicBrainz + Cover Art Archive**) lewat `EnrichPickerSheet` (dengan pencarian manual & filter sumber), lalu membuka `EnrichApplySheet` untuk mengisi field kosong atau menimpa field yang sudah terisi (termasuk `Cover` HD & `Lirik` dari **LRCLIB**).
  - 5 field metadata (`title`, `artist`, `album`, `genre`, `release_year`) dengan validasi yang sama seperti halaman Upload.
  - **Bagian *Re-enrich* Lirik Otomatis:**
    - Tombol **"Cari Lirik Otomatis (LRCLIB)"** dengan indikator loading.
    - Otomatis mengisi field **`Synced Lyrics (LRC)`** (jika tersedia) dan **`Plain Lyrics`** (fallback) + menampilkan status pill (*"Synced Lyrics ditemukan!"* / *"Hanya Plain Lyrics tersedia"* / *"Lirik tidak ditemukan"*).
    - Pengguna tetap bisa menyunting teks lirik secara manual sebelum menyimpan.
- Tombol **"Simpan Perubahan"**:
  - Jika user mengganti/menghapus cover → kirim `PUT /api/tracks/:id` sebagai `FormData`.
  - Jika hanya metadata & lirik → kirim `PUT /api/tracks/:id` sebagai JSON.
  - Sukses → `ref.invalidate` feed, myTracks, trackDetail, dan update track aktif di player bila track yang diedit sedang diputar!

### 6.7 Audio Player, Live Lyrics & Equalizer
1. **`LabMusicAudioHandler`:**
   - Dibangun di atas `BaseAudioHandler with QueueHandler, SeekHandler` (`audio_service`).
   - Menginisialisasi `just_audio` dengan pipeline efek Android:
     ```dart
     final AndroidEqualizer equalizer = AndroidEqualizer();
     final AndroidLoudnessEnhancer loudnessEnhancer = AndroidLoudnessEnhancer();
     late final AudioPlayer player = AudioPlayer(
       audioPipeline: AudioPipeline(
         androidAudioEffects: [equalizer, loudnessEnhancer],
       ),
     );
     ```
   - Menggunakan `AudioLoadConfiguration` (`AndroidLoadControl`: `minBufferDuration: 30s`, `maxBufferDuration: 60s`, `bufferForPlaybackDuration: 2.5s`, `bufferForPlaybackAfterRebufferDuration: 5s`, `backBufferDuration: 15s`) dan `player.setAudioSources(...)` (API modern `just_audio` v0.10.6) untuk meminimalkan *buffer underrun* saat streaming FLAC/MP3.
   - *Lazy-attach* `BassBoost` & `Virtualizer` melalui `AudioEffectsChannel.initEffects(sessionId)` hanya ketika Equalizer diaktifkan (tidak melepas/membuat ulang efek untuk `sessionId` yang sama atau saat `stop()`), serta peredaman singkat (`volume = 0` + `pause`) sebelum mengganti antrean lagu agar mencegah bunyi *pop/click*.
   - Mendukung streaming langsung dari `track.audioUrl`, buffering state, seek, shuffle, repeat (`off`, `all`, `one`), memperbarui `mediaItem` serta `playbackState` untuk notifikasi & lockscreen Android, sinkronisasi metadata saat track diedit (`updateTrackMetadata`), dan otomatis `stop()` saat logout / `forceLogout`.
2. **`PersistentMiniPlayer`:**
   - Bar kompak di atas Bottom Navigation: garis progress tipis di sisi atas, thumbnail cover 44×44, judul & artis (1 baris ellipsis), tombol Play/Pause (atau spinner kecil saat buffering), tombol Next. Tap membuka `NowPlayingView` dengan transisi slide-up halus.
3. **`NowPlayingView`:**
   - Latar gradasi halus (ekstraksi warna dominan `coverUrl` via `palette_generator` dengan fallback `#241712` → `#0E0E12`).
   - Bar aksi kanan atas pada `AppBar`: tombol **Tambah ke Playlist (`AddToPlaylistSheet`)**.
   - *Cover art* besar persegi ber-radius, judul, artis, nama pengunggah, **`QualityBadge`** (mis. `FLAC • 1411 kbps • 44.1 kHz`), seekbar interaktif (`position`, `bufferedPosition`, `duration`), tombol kontrol (`Shuffle`, `Previous`, `Play/Pause`, `Next`, `Repeat`), serta bar aksi bawah:
     - **Lirik (`LyricsView`)**
     - **Info Teknis (`TechnicalMetadataSheet`)**
     - **Equalizer (`EqualizerSheet`)**
     - **Antrian (`QueueSheet`)** — daftar antrian putar interaktif (tap untuk lompat, *drag & drop* ubah urutan, hapus item, kosongkan antrian). Ditambah aksi cepat **Putar Berikutnya** & **Tambahkan ke Antrian** di menu `⋮` setiap lagu.
4. **`LyricsView` (Live Synced & Plain Fallback):**
   - Parsing `lyricsSynced` dengan `LrcParser` (`RegExp(r'\[(\d{2}):(\d{2})(?:\.(\d{2,3}))?\](.*)')`).
   - **Mode Synced:** Menampilkan baris lirik dengan highlight putih tebal + ukuran lebih besar pada baris aktif dan *auto-scroll* halus mengikuti `positionStream`; tap pada baris lirik dapat melakukan `seek(line.timestamp)`!
   - **Mode Plain (Fallback):** Teks lirik biasa yang dapat di-scroll rapi jika hanya `lyricsPlain` tersedia.
   - **Mode On-Demand Fallback + Auto-Save:** Jika track belum memiliki lirik tersimpan di database, tampilkan tombol **"Cari Lirik di LRCLIB"** untuk mengambil dan menampilkannya langsung saat mendengarkan. Jika pengguna adalah **pemilik track (`track.isOwner == true`)**, hasil lirik LRCLIB **langsung disimpan otomatis ke database backend (`PUT /api/tracks/:id`)** dan disinkronkan ke queue player agar tidak perlu mencari ulang. *(Karena aplikasi 100% Cloud Streaming, lirik disimpan di PostgreSQL; file audio fisik di Supabase Storage tidak ditulis ulang.)*
5. **`TechnicalMetadataSheet` (Detail Lagu):**
   - Bottom sheet menampilkan kartu spesifikasi lengkap: Judul, Artis, Album, Tahun Rilis, Genre, Diunggah Oleh, Format/Codec, Bitrate (`kbps`), Sample Rate (`kHz`), Durasi (`mm:ss`), dan Ukuran File (`MB`).
6. **`EqualizerSheet` (Level 1 — MVP + Opsional Level 2):**
   - Switch **Aktifkan Equalizer** + baris chip **6 Preset** (`Normal`, `Pop`, `Rock`, `Jazz`, `Classical`, `Bass Boost`).
   - Slider vertikal/horizontal dinamis untuk setiap band dari `equalizer.parameters` (menampilkan frekuensi Hz/kHz & nilai dB).
   - Slider **Loudness Enhancer** (`0.0` s/d `15.0` dB sesuai satuan API `just_audio` v0.10.6, setara `0–1500` mB) dengan peringatan halus bila gain `> 6 dB` dan headroom preset konservatif untuk mencegah *clipping*.
   - Slider **Bass Boost** (`0..1000`) dan **Virtualizer** (`0..1000`) via `AudioEffectsChannel` (`MethodChannel` Kotlin).
   - *(Target Opsional Level 2 — hanya dikerjakan jika seluruh fitur wajib & Level 1 selesai lebih cepat: upgrade ke Android `DynamicsProcessing` 10-band EQ + grafik kurva `CustomPainter`.)*

### 6.8 Tab 4 — `ProfileView` & `AboutView`
1. **`ProfileView` (Layout 2 Bagian — Syarat Wajib TB #6):**
   - **Bagian 1 — Profil Akun Aktif:** Avatar inisial, Nama & Email akun aktif, 2 kartu mini statistik (`Lagu Diunggah`, `Playlist Cloud`), **Switch Mode Gelap / Terang** (tersimpan ke `SharedPreferences`), tombol menu **Tentang Aplikasi**, dan tombol **Logout** berwarna merah.
   - **Dialog Konfirmasi Logout (Wajib):** Memunculkan `AlertDialog` (*"Keluar dari LabMusic?"* → tombol *Batal* & *Keluar*). Saat dikonfirmasi: hentikan audio player (`audioHandler.stop()`), hapus `SharedPreferences`, reset state auth, dan navigasi bersih ke `LoginView`.
   - **Bagian 2 — Data Diri Anggota Kelompok:** Daftar kartu menarik (dibaca dari `lib/config/team_members.dart`) berisi Foto Profil (`CircleAvatar` dengan fallback inisial jika gambar belum diisi), Nama Lengkap, NPM, Prodi (`D4 Teknik Informatika — ULBI`), dan Peran dalam proyek.
2. **`AboutView` (Syarat Wajib TB #7):**
   - Logo & nama **LabMusic**, versi `v1.0.0`, deskripsi aplikasi, tujuan pengembangan (Tugas Besar Pemrograman IV), daftar teknologi yang digunakan (Flutter, Riverpod, Dio, just_audio, audio_service, Go Fiber, PostgreSQL, Supabase Storage, LRCLIB), dan daftar tim pembuat.

---

## 7. Pengujian, Kriteria Selesai (*Definition of Done*) & Pengumpulan TB

### 7.1 Verifikasi Kode & Automated Test
- `flutter analyze` → 0 error.
- `flutter test` lulus mencakup minimal:
  1. `lrc_parser_test.dart` (parsing `[mm:ss.xx]`, `[mm:ss.xxx]`, multi-baris, penentuan indeks baris aktif pada berbagai timestamp).
  2. `validators_test.dart` (email, password, nama, tahun rilis, hex color).
  3. `formatters_test.dart` (durasi `mm:ss`, ukuran file `MB`, sample rate `kHz`).
  4. `models_parsing_test.dart` (deserialisasi JSON `TrackModel`, `PlaylistModel`, `PlaylistDetailModel`, dan `PaginationMeta` sesuai kontrak `labmusic-backend`).

### 7.2 Checklist Uji Manual Wajib di Perangkat/Emulator Android
- [ ] **Login 3 skenario:** berhasil masuk, kredensial salah tampil pesan jelas, mode pesawat/tanpa internet tampil error koneksi jelas.
- [ ] **Sesi & Logout:** tutup aplikasi lalu buka kembali langsung masuk ke Home; klik Logout → muncul dialog konfirmasi → sesi terhapus & kembali ke Login.
- [ ] **CRUD Tracks:** upload audio (MP3/FLAC) + cover (progress bar tampil, auto-fill metadata bekerja) → langsung muncul di Home & Lagu Saya; Edit / *Re-enrich* lirik LRCLIB → tersimpan & langsung ter-refresh; Hapus track → hilang dari daftar; uji akun ke-2 (`creator@labmusic.app`) tidak melihat menu Edit/Hapus pada track milik `demo@labmusic.app`.
- [ ] **CRUD Playlists:** buat playlist dengan warna + upload cover → langsung muncul; ubah playlist & ganti/hapus cover; tambah track ke playlist (+ uji duplikat `409`); keluarkan track; hapus playlist.
- [ ] **Cloud Streaming & Fitur Unggulan:** putar lagu dari feed & dari playlist, geser *seek bar*, minimalkan aplikasi (musik tetap jalan + kontrol notifikasi muncul), buka *Live Lyrics* (*synced* & *plain*), buka *Technical Metadata*, ubah preset & slider **Equalizer Level 1**.
- [ ] **Halaman Wajib & Tema:** Profil 2 bagian (akun aktif + data anggota kelompok), **Switch Light ↔ Dark Mode** (tetap tersimpan setelah aplikasi ditutup & dibuka kembali), serta Tentang Aplikasi tampil rapi di berbagai ukuran layar.

### 7.3 Checklist Build & Pengumpulan Akhir (3 Januari 2027, 20.00 WIB)
1. Build APK release: `flutter build apk --release` (ambil `build/app/outputs/flutter-apk/app-release.apk`).
2. Pastikan file `.env` pada `labmusic-backend` **tidak** ter-commit dan **tidak** ikut masuk ZIP (`labmusic-backend/.env.example` wajib ada).
3. Jalankan `flutter clean` pada folder project Flutter sebelum dikompresi agar ukuran ZIP kecil.
4. Siapkan 1 arsip `TB_PemrogramanIV_NPM1_Nama1_NPM2_Nama2.zip` berisi:
   - Folder Project Flutter (setelah `flutter clean`)
   - Folder Project Backend `labmusic-backend` (tanpa `.env`)
   - `README.md` utama (nama & NPM anggota, deskripsi, cara menjalankan, URL API Railway, akun demo `demo@labmusic.app` / `password123`, link GitHub, dan link video demo ≤ 7 menit)
   - File `app-release.apk`
   - Dokumen PDF Tugas Besar (10 bagian sesuai template ULBI)
