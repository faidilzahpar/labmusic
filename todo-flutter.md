# To-Do List Pengerjaan — LabMusic Flutter App

Dokumen ini adalah daftar kerja bertahap untuk mengimplementasikan [prd-flutter.md](./prd-flutter.md) mulai **27 Desember 2026** hingga **Presentasi Akhir (5 Januari 2027)**, mengacu pada [Syarat Tugas Besar - 2026.pdf](./Syarat%20Tugas%20Besar%20-%202026.pdf).

> **Catatan Kontribusi GitHub (Syarat Wajib TB Bagian D & J):**
> Pastikan **kedua anggota kelompok** melakukan commit secara berkala pada repository GitHub (lihat rekomendasi pembagian tugas di bagian akhir dokumen ini).

---

## Fase 1 — Setup Proyek, Core Network & Autentikasi *(Target: 27 Des 2026)*
- [x] Inisialisasi project Flutter (`labmusic`).
- [x] Tambahkan seluruh dependencies di `pubspec.yaml` (`flutter_riverpod`, `dio`, `shared_preferences`, `just_audio`, `audio_service`, `file_picker`, `audio_metadata_reader`, `cached_network_image`, `permission_handler`, `flutter_colorpicker`).
- [x] Inisialisasi & hubungkan folder `labmusic` ke repository GitHub (`https://github.com/faidilzahpar/labmusic.git`).
- [x] Konfigurasi Android native dasar: `AndroidManifest.xml` (`INTERNET`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, deklarasi `AudioService` & `MediaButtonReceiver`) dan `MainActivity.kt` mewarisi `AudioServiceActivity`.
- [x] Buat `AppTheme` Light & Dark Mode + aksen `#FF5500` (`lib/config/app_theme.dart`) dan `themeModeProvider` (`lib/providers/theme_provider.dart`).
- [x] Implementasikan `ApiConfig` (`lib/config/api_config.dart`), `SessionService` (`shared_preferences` + cek kedaluwarsa JWT `exp`), `ApiException`, dan `DioClient` di `lib/services/` (timeout 60s/120s + `AuthInterceptor` header `Authorization: Bearer <JWT>` + auto-logout bila `401`).
- [x] Implementasikan `UserModel` (`lib/models/user_model.dart`), `Validators` (`lib/utils/validators.dart`), `AuthService` (`/auth/login`, `/auth/register`, `/auth/me`), dan `authProvider` (`lib/providers/auth_provider.dart`).
- [x] Bangun `SplashView` (auto-login check), `LoginView` (validasi + 3 skenario login), `RegisterView`, dan dialog konfirmasi Logout.
- [x] **Verifikasi Fase 1:** Login, Register, sesi `shared_preferences`, tema Light/Dark, dan Logout sudah berhasil diuji di emulator.

---

## Fase 2 — Bottom Navbar, Reusable Widgets, CRUD Tracks & CRUD Playlists Cloud *(Target: 28 Des 2026)*
- [x] Buat `Formatters` (`lib/utils/formatters.dart`) dan komponen reusable di `lib/views/widget/` (`AppCoverImage`, `AppShimmerList`, `AppErrorView`, `AppEmptyView`, `TrackTile`, `TechnicalMetadataSheet`).
- [x] Bangun `DynamicBottomNavBar` (`lib/views/screen/botnav.dart`) dengan `BottomNavigationBar` 4 tab (`Home`, `Upload`, `Library`, `Profile`) & `IndexedStack`.
- [x] Implementasikan `TrackModel`, `PaginationMeta`, `TrackService` (`GET/POST/PUT/DELETE /tracks`), dan `trackProvider`.
- [x] Bangun **Tab 1 — `HomeView`**: feed publik, genre filter chips, pull-to-refresh, *infinite scroll pagination*, *shimmer / error / empty state*, detail lagu, dan hapus track milik sendiri.
- [x] Tambahkan **Search Bar (*debounce 400ms*)** ke dalam `HomeView` + rapikan `botnav.dart` menjadi 4 tab (`Home`, `Upload`, `Library`, `Profile`).
- [x] Bangun **Tab 2 — `UploadView`**: `file_picker` audio (`mp3/m4a/flac/wav`, validasi ≤ 50 MB) + ekstraksi otomatis `audio_metadata_reader` (*auto-fill* form, pratinjau metadata teknis, & **cover art bawaan file audio**) + pilih cover opsional (≤ 5 MB) + progress bar upload (`onSendProgress`) + `ref.invalidate` setelah sukses.
- [x] Bangun **Tab 3 — `LibraryView` (Sub-tab `Lagu Saya` / `MyTracksTab`) & `EditTrackView` (CRUD Tracks lengkap)**: daftar track `mine=true`, Edit 5 field + ganti/hapus cover (`PUT /api/tracks/:id`), Hapus (dialog konfirmasi), sinkronisasi otomatis ke Home & Profil, serta empty state CTA *"Upload Lagu Pertama"*.
- [x] Implementasikan `PlaylistModel`, `PlaylistDetailModel`, `PlaylistService` (CRUD `/playlists` + multipart cover + `/tracks` relasi), dan `playlistProvider`.
- [x] Bangun **Sub-tab B Library — `PlaylistsTab`**, **`PlaylistFormView`** (4 field: `name`, `description`, `cover_color` via `flutter_colorpicker`, upload/hapus `cover`), **`PlaylistDetailView`** (daftar track berurutan + keluarkan track), dan **`AddToPlaylistSheet`** (tangani `201` & duplikat `409`).
- [x] **Verifikasi Fase 2:** Seluruh operasi Create, Read, Update, Delete untuk `tracks` dan `playlists` berjalan end-to-end dengan auto-refresh tanpa restart aplikasi.

---

## Fase 3 — Cloud Streaming Player, Live Lyrics LRCLIB & Equalizer *(Target: 28–29 Des 2026 — Siap Progress 2)*
- [x] Implementasikan `LabMusicAudioHandler` (`just_audio` + `audio_service`: streaming URL cloud, queue management, shuffle, repeat, notifikasi media & *lockscreen*) dan `playerProvider` (termasuk `stop()` otomatis saat logout).
- [x] Bangun **`PersistentMiniPlayer`** di atas `BottomNavigationBar` dan **`NowPlayingView`** (cover art besar, gradasi dinamis `palette_generator`, seekbar dengan *buffered progress*, kontrol lengkap, pintasan Detail Lagu & Tambah ke Playlist).
- [x] Hubungkan aksi Play di `HomeView`, `MyTracksTab`, dan tombol **"Putar Semua"** di `PlaylistDetailView` ke `LabMusicAudioHandler`.
- [x] *(Opsional / jika waktu cukup)* Implementasikan `LrclibService` (`GET /get` fallback `GET /search` dengan header `User-Agent`), `LrcParser` (`[mm:ss.xx]`), tombol **"Cari Lirik Otomatis (LRCLIB)"** pada `EditTrackView`, dan **`LyricsView`** (*Live Synced* + *Plain fallback*).
- [x] *(Opsional / jika waktu cukup)* Implementasikan **Equalizer Level 1**: `AndroidEqualizer` + `AndroidLoudnessEnhancer`, izin `MODIFY_AUDIO_SETTINGS`, `MainActivity.kt` `MethodChannel` (`BassBoost` & `Virtualizer`), dan **`EqualizerSheet`**.
- [ ] **Verifikasi Fase 3 (Milestone Progress 2 — 29 Des 2026):** Isi **Lembar Progress TB** dan demokan streaming audio + background playback / notifikasi media (serta lirik & equalizer jika selesai).

---

## Fase 4 — Profil (2 Bagian), Tentang Aplikasi, Testing & Polish *(Target: 30–31 Des 2026)*
- [x] Bangun **Tab 4 — `ProfileView`** (Layout 2 Bagian):
  - Bagian 1: Profil akun aktif (`GET /api/auth/me` + statistik track & playlist), Switch Light/Dark Mode, menu ke Tentang Aplikasi, dan tombol **Logout** berdialog konfirmasi (`AlertDialog` → stop player → hapus `SharedPreferences` → kembali ke Login).
  - Bagian 2: Kartu Data Diri Anggota Kelompok dari `lib/config/team_members.dart` (**Nama Lengkap**, **NPM**, peran, dan **foto profil asli** di `assets/images/` sudah terpasang).
- [x] Bangun **`AboutView`**: deskripsi LabMusic, tujuan pengembangan, versi `v1.0.0`, daftar teknologi, dan informasi tim pembuat.
- [x] Tambahan **Queue / Antrian Putar (`QueueSheet`)**: kelola antrian aktif (tap lompat, *drag & drop* reorder, hapus item, kosongkan), tombol **Antrian** di footer `NowPlayingView` (ikon **Tambah ke Playlist** pindah ke header kanan atas), aksi **Putar Berikutnya** & **Tambahkan ke Antrian** di menu `⋮`, serta nested `Navigator` pada tab Library agar `BottomNavigationBar` & `PersistentMiniPlayer` tetap tampil di `PlaylistDetailView`.
- [x] Tulis dan jalankan unit test (`lrc_parser_test.dart`, `validators_test.dart`, `formatters_test.dart`, `models_parsing_test.dart`, `widget_test.dart`) — **19/19 lulus** via drive virtual sementara (`subst`).
- [x] Jalankan `flutter analyze` dan pastikan 0 error/warning.
- [ ] Uji menyeluruh di perangkat Android fisik: skenario error offline/timeout, uji 2 akun (`demo@labmusic.app` vs `creator@labmusic.app` untuk pastikan tombol Edit/Hapus hanya muncul pada pemilik), upload FLAC/MP3, empty state, dan responsivitas layar.
- [ ] *(Opsional — hanya jika semua poin di atas sudah 100% beres)* Upgrade Equalizer Level 2 (`DynamicsProcessing` 10-band EQ + `CustomPainter`).

---

## Fase 5 — Build Release, Dokumentasi & Pengumpulan Akhir *(Target: 1–3 Jan 2027, maks. 20.00 WIB)*
- [ ] Pastikan project **Supabase** tidak dalam status *paused* dan kredit **Railway** masih mencukupi (jalankan `go run ./cmd/seed` jika perlu mengisi 2–3 lagu sampel bebas royalti agar feed publik langsung berisi musik siap putar).
- [ ] Build APK release: `flutter build apk --release`, lalu instal & uji langsung `app-release.apk` di HP Android.
- [ ] Rekam **Video Demo Aplikasi (maksimal 7 menit)** menampilkan seluruh fitur wajib & nilai tambah (Login 3 skenario/auto-login, CRUD Tracks + Upload + *Re-enrich*, CRUD Playlists + Cover, Streaming + Notifikasi + Live Lyrics + Equalizer, Profil, Tentang Aplikasi, Logout), lalu unggah ke YouTube/Google Drive (akses publik/dosen).
- [ ] Susun **Dokumen PDF Tugas Besar** mengikuti `TEMPLATE DOKUMEN TB - PEMROGRAMAN IV` (10 bagian lengkap: Cover, Pendahuluan, Anggota & Pembagian Tugas, Teknologi, Rancangan/Wireframe, Dokumentasi API + contoh request/response, Output Program/Screenshot, Kendala & Solusi, Penutup, Lampiran link GitHub & video demo).
- [x] Lengkapi `README.md` utama (nama & NPM anggota, deskripsi, cara menjalankan, URL API `https://labmusic-backend-production.up.railway.app`, akun demo `demo@labmusic.app` / `password123`, link GitHub; *tinggal isi link video demo*).
- [ ] Jalankan `flutter clean` di folder Flutter, pastikan **tidak ada file `.env` / `kredensial.md`** di dalam folder Flutter maupun `labmusic-backend`, lalu kompresi menjadi 1 arsip:
  `TB_PemrogramanIV_NPM1_Nama1_NPM2_Nama2.zip` dan unggah ke **Edlink** sebelum **3 Januari 2027 pukul 20.00 WIB**.

---

## Fase 6 — Persiapan Presentasi Akhir *(Target: 4–5 Jan 2027)*
- [ ] Cek status **Supabase** (pastikan aktif) dan akses `https://labmusic-backend-production.up.railway.app/api/health` 1–2 menit sebelum presentasi agar container Railway sudah *awake*.
- [ ] Review bersama anggota tim pemahaman kode masing-masing bagian (alur `dio` + JWT Interceptor, Riverpod `ref.invalidate`, skema database & S3 Object Storage, `just_audio` + `audio_service`, serta LRCLIB & Equalizer) untuk sesi tanya jawab individu.

---

## Rekomendasi Pembagian Kerja Kelompok (2 Orang)

Agar pengerjaan cepat selesai dan riwayat commit kedua anggota terlihat jelas di GitHub:

| Anggota | Fokus Tanggung Jawab |
| :--- | :--- |
| **Anggota 1** | Backend Go + Railway/Supabase *(selesai)*, Core Networking (`DioClient`, `AuthInterceptor`, `ApiException`), Fitur **Auth** (Splash, Login, Register, Sesi), **Audio Engine** (`just_audio`, `audio_service`, `MainActivity.kt` Equalizer), **Now Playing**, **Live Lyrics (LRCLIB)**, dan **Equalizer Sheet**. |
| **Anggota 2** | Theme & Reusable Widgets, `DynamicBottomNavBar`, Fitur **Tracks** (`HomeView` + Search, `UploadView` + `audio_metadata_reader`, `MyTracks`, `EditTrackView`), Fitur **Playlists** (`PlaylistsTab`, `PlaylistFormView`, `PlaylistDetailView`, `AddToPlaylistSheet`), Halaman **Profil (2 Bagian)** & **Tentang Aplikasi**, serta penyusunan Dokumen PDF & Video Demo. |
