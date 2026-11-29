# Audit Bug ExamLAN Pro

Tanggal audit: 29 November 2026  
Cara audit: membaca kode backend dan frontend, memeriksa konfigurasi, data JSON, serta konsistensi alur API. Tidak ada data aplikasi yang diubah.

## Ringkasan singkat

Ditemukan **10 masalah** yang perlu ditangani. Empat di antaranya sangat mendesak karena dapat membuat ujian dimulai oleh identitas yang tidak sah, membuka paket yang seharusnya belum aktif, atau mengganggu sesi siswa lain.

Data yang terbaca saat audit: 2 paket soal, 471 siswa, 94 hasil ujian, dan 94 attempt tersimpan. Karena itu, perbaikan sebaiknya didahului backup database.

| Tingkat | Jumlah | Arti sederhana |
|---|---:|---|
| Mendesak | 4 | Dapat mengganggu keabsahan ujian atau membuka data penting. |
| Tinggi | 3 | Dapat merusak proses ujian atau data siswa pada kondisi tertentu. |
| Sedang | 3 | Membingungkan pengguna, tidak sesuai tampilan, atau berisiko pada data. |

## Temuan

### 1. API mulai ujian dapat dipanggil tanpa memastikan siswa benar-benar terdaftar

- Tingkat: **Mendesak**
- Lokasi: `backend/controllers/ExamAttemptController.php`, bagian `startAttempt()` sekitar baris 7-76.
- Masalah: API menerima NIS, nama, dan kelas dari browser. Saat password siswa diwajibkan, kode hanya memeriksa password bila NIS ditemukan di daftar siswa. Bila NIS tidak ada, proses tetap berjalan. Nama dan kelas yang disimpan juga berasal dari kiriman browser, bukan dari data siswa di server.
- Dampak: Orang yang membuka alamat API dapat membuat attempt memakai NIS yang tidak ada. Jika password siswa dimatikan, identitas siswa yang ada pun dapat ditiru. Hasil ujian dan monitoring menjadi tidak dapat dipercaya.
- Contoh kondisi: kirim `start_attempt` dengan paket yang diketahui, NIS baru, nama bebas, dan kelas bebas.
- Perbaikan yang disarankan: wajib cari siswa berdasarkan NIS, hentikan proses bila tidak ada, validasi password terhadap siswa tersebut, lalu selalu ambil nama dan kelas dari data server. Jangan percaya nama/kelas dari browser.

### 2. Paket draft, nonaktif, atau di luar jadwal masih bisa dimulai lewat API

- Tingkat: **Mendesak**
- Lokasi: `backend/controllers/ExamAttemptController.php`, `startAttempt()`; pembacaan paket sekitar baris 17-58.
- Masalah: fungsi `ScoringEngine::quizAvailableNow()` sudah ada untuk memeriksa status ACTIVE dan jadwal mulai/selesai, tetapi tidak dipanggil oleh `startAttempt()`. Kode ini bahkan mencari paket pada trash dan backup bila paket tidak ditemukan di daftar utama.
- Dampak: Pembatasan tombol di halaman bukan perlindungan. Paket draft, paket belum waktunya, sudah berakhir, atau paket yang pernah dihapus dapat tetap dibuka bila ID paket diketahui.
- Perbaikan yang disarankan: setelah paket ditemukan, panggil `quizAvailableNow()` dan tolak request bila ada alasan penolakan. Jangan gunakan trash maupun backup sebagai sumber paket ujian yang dapat dimulai.

### 3. Sesi siswa lain dapat dihapus hanya dengan mengetahui NIS

- Tingkat: **Mendesak**
- Lokasi: `backend/controllers/StudentAuthController.php`, `logout()` baris 7-32.
- Masalah: saat `attempt_token` kosong, kondisi pada kode tetap menghapus `student_sessions[$nis]`. Tidak ada bukti bahwa pengirim request adalah pemilik sesi tersebut.
- Dampak: Siswa lain dapat terpaksa keluar/kehilangan status sesi monitoring hanya dengan mengirim NIS korban ke API logout.
- Perbaikan yang disarankan: token attempt harus wajib untuk logout sesi yang sedang aktif dan harus cocok dengan hash token pada sesi. Bila token tidak ada atau tidak cocok, tolak request.

### 4. Permintaan tambahan waktu dapat dibuat atas nama siswa lain

- Tingkat: **Mendesak**
- Lokasi: `backend/controllers/TimeExtensionController.php`, `request()` baris 12-45.
- Masalah: bila token tidak tersedia, kode mencari attempt aktif hanya memakai NIS. NIS mudah didapat dari tampilan login atau data siswa yang dikirim API.
- Dampak: Siswa lain dapat membuat notifikasi atau permintaan tambahan waktu palsu atas nama peserta yang sedang ujian. Ini membebani pengawas dan mengacaukan catatan ujian.
- Perbaikan yang disarankan: hilangkan fallback berdasarkan NIS untuk aksi tulis ini. Permintaan harus memakai token attempt yang cocok.

### 5. Daftar NIS, nama, kelas, dan seluruh soal aktif dapat dibaca tanpa login

- Tingkat: **Tinggi**
- Lokasi: `backend/controllers/StudentAuthController.php`, `getStudentData()` baris 310-350.
- Masalah: endpoint publik mengirim seluruh daftar siswa (`nis`, nama, kelas) dan isi semua paket aktif kepada siapa pun yang membuka aplikasi. Kunci jawaban memang dihapus, tetapi data pribadi dan materi ujian tetap tersebar ke semua perangkat di jaringan.
- Dampak: Data siswa dapat disalin; siswa dapat mengambil soal sebelum login atau mencoba paket dari kelas lain.
- Perbaikan yang disarankan: kirim hanya data minimum yang diperlukan. Sebaiknya autentikasi siswa dilakukan lebih dulu, lalu server hanya mengirim paket yang sesuai kelas dan paket yang dipilih. Hindari mengirim daftar seluruh siswa ke browser.

### 6. Peringatan anti-kecurangan dapat ditambahkan untuk korban hanya dengan NIS

- Tingkat: **Tinggi**
- Lokasi: `backend/controllers/MonitoringController.php`, `reportViolation()` sekitar baris 305-390.
- Masalah: jika token tidak cocok/tidak ada, kode menggunakan NIS untuk menemukan attempt aktif dan menambah hitungan pelanggaran.
- Dampak: Catatan kecurangan seorang siswa dapat dipalsukan dari perangkat lain. Ini serius karena data tersebut dipakai pengawas saat mengambil keputusan.
- Perbaikan yang disarankan: hanya terima laporan yang memiliki token attempt valid; batasi jenis dan panjang `details`; simpan sumber pelapor secara jelas.

### 7. Password awal guru yang diketahui tidak benar-benar dipaksa diganti

- Tingkat: **Tinggi**
- Lokasi: `backend/config/app.php` baris 15 dan `backend/controllers/TeacherAuthController.php` baris 22-34.
- Masalah: password awal adalah `admin123`. Respons login hanya memberi tanda `must_change_password`; middleware guru tetap mengizinkan semua API guru setelah login. Pengguna dapat menutup modal ganti password dan tetap mengakses data/backup/pengaturan.
- Dampak: Pada instalasi baru atau database yang kembali ke default, siapa pun yang tahu password umum dapat menjadi guru sepenuhnya.
- Perbaikan yang disarankan: simpan status wajib ganti password di sesi dan pada middleware hanya izinkan `change_teacher_password` serta logout sampai penggantian selesai. Tampilkan langkah instalasi yang mewajibkan set password sebelum aplikasi dibuka ke jaringan.

### 8. Tampilan impor hanya menawarkan Word, sedangkan server menerima format lain

- Tingkat: **Sedang**
- Lokasi: `frontend/admin/bank-soal/index.html` baris 239-241 dan `backend/controllers/QuizManagementController.php` baris 163-170.
- Masalah: antarmuka hanya menerima `.docx` dan `.doc`, tetapi backend masih menerima `.xlsx`, `.xls`, `.csv`, dan `.txt`.
- Dampak: Perilaku aplikasi tidak konsisten. Pengguna tidak dapat memilih format yang sebenarnya didukung lewat tombol impor; bila request dibuat manual, format yang tersembunyi tetap masuk.
- Perbaikan yang disarankan: pilih satu aturan. Jika memang hanya Word yang didukung, tolak format lain di backend. Jika format lain tetap didukung, tampilkan seluruh format secara jujur di antarmuka dan dokumentasi.

### 9. Soal impor tanpa kunci dapat diam-diam diberi jawaban A

- Tingkat: **Sedang**
- Lokasi: `backend/services/QuestionParserService.php`, `parseQuestionBlocks()` bagian pilihan ganda.
- Masalah: untuk pilihan ganda, ketika tidak ada `KUNCI`, parser memakai nilai awal `0`, yaitu opsi pertama/A. Untuk soal kompleks juga ada nilai awal yang sejenis.
- Dampak: Guru dapat mengimpor dokumen yang belum lengkap tanpa sadar. Paket kemudian berisiko dinilai salah, karena banyak jawaban dianggap A.
- Perbaikan yang disarankan: tandai kunci sebagai kosong bila tidak ditemukan. Setelah impor, tampilkan daftar nomor soal yang belum memiliki kunci dan larang paket menjadi ACTIVE sebelum diperbaiki.

### 10. Banyak teks data ditaruh langsung sebagai HTML di halaman admin

- Tingkat: **Sedang**
- Lokasi: banyak berkas `frontend/admin/*.html`; audit menemukan 139 penggunaan `innerHTML` di kode aplikasi, misalnya tabel siswa, hasil ujian, monitoring, dan bank soal.
- Masalah: nama siswa, judul paket, teks soal, atau detail pelanggaran dapat masuk ke template HTML. Bila ada karakter HTML berbahaya pada data impor, tampilan dapat rusak atau menjalankan skrip pada browser guru.
- Dampak: Data impor yang tidak bersih dapat membuat dashboard berubah, tombol tidak bekerja, atau berisiko mengambil sesi guru pada perangkat yang sama.
- Perbaikan yang disarankan: gunakan fungsi escape HTML untuk setiap teks yang berasal dari data, atau gunakan `textContent` saat membuat elemen. Pertahankan `innerHTML` hanya untuk template yang seluruh isinya sudah aman/dibuat sendiri.

## Catatan pengujian

- File database JSON berhasil dibaca saat audit. Tidak dilakukan pengubahan data.
- `git diff --check` menemukan trailing whitespace pada `ctt aplikasi.txt`; ini tidak mengganggu fungsi aplikasi, tetapi menandakan ada perubahan lokal yang belum disimpan.
- Ada perubahan lokal sebelum audit pada `backend/storage/db_kuis.json`, `ctt aplikasi.txt`, dan `frontend/admin/bank-soal/index.html`. Laporan ini tidak mengubah ketiganya.
- Uji sintaks dan uji browser penuh belum dapat dilakukan karena `php.exe` tidak tersedia di PATH dan tidak ditemukan pada lokasi XAMPP yang diperiksa (`C:\xampp\php\php.exe`). Temuan di atas berasal dari bukti kode dan perlu diuji lagi setelah PHP/Apache aplikasi tersedia.

## Urutan perbaikan yang aman

1. Buat backup database dari halaman Pengaturan atau salin `backend/storage/db_kuis.json` saat server berhenti.
2. Perbaiki temuan 1 sampai 4 terlebih dahulu, lalu uji mulai ujian, lanjut ujian, logout, tambahan waktu, dan pelanggaran dari dua perangkat.
3. Perbaiki pembatasan data publik dan password guru (temuan 5 sampai 7).
4. Rapikan impor serta tampilan HTML (temuan 8 sampai 10), kemudian uji dengan berkas contoh yang aman dan berkas yang kuncinya sengaja dikosongkan.

