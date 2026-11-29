# Hasil audit terbaru ExamLAN Pro

Tanggal: 30 November 2026

Audit ini memeriksa kode aplikasi yang ada saat ini dan mengulang pengujian yang telah tersedia. Hanya masalah yang memiliki bukti kode dicatat di bawah. Pemeriksaan ini tidak mengubah kode aplikasi atau data ujian.

## Ringkasan

Masih ditemukan **5 masalah**. Dua masalah pertama diperiksa dengan contoh data uji langsung. Tiga masalah lainnya ditemukan melalui alur kode dan belum diuji melalui simulasi lengkap pada browser atau beberapa perangkat.

### 1. Kunci soal menjodohkan ikut dikirim ke siswa

**Dampak:** siswa dapat mengetahui pasangan jawaban yang benar dari data yang dikirim server, walaupun pembahasan belum dibuka.

**Kondisi:** paket berisi soal jenis menjodohkan dan siswa memulai atau melanjutkan ujian.

**Bukti:** `backend/services/ScoringEngine.php:93–97` menghapus `answer`, `answers`, dan `explanation`, tetapi tidak menghapus `pairs`. Sementara itu, baris 154–155 memakai `pairs` sebagai kunci penilaian.

**Hasil pemeriksaan:** contoh soal uji dengan kunci pasangan `[1,0]` masih mengirim `[1,0]` dalam data soal untuk siswa.

**Saran:** jangan kirim `pairs` kepada siswa; server tetap menyimpan kuncinya untuk penilaian.

### 2. Soal skala yang tidak dijawab bisa memperoleh nilai penuh

**Dampak:** nilai dan jumlah jawaban benar dapat lebih tinggi dari yang seharusnya ketika waktu habis dan soal skala masih kosong.

**Kondisi:** soal skala tidak dijawab dan opsi pertama memiliki nilai tinggi. Saat kosong, kode membaca jawaban kosong sebagai nomor pilihan 0.

**Bukti:** `backend/services/ScoringEngine.php:177–188` mengambil pilihan dengan mengubah jawaban menjadi angka tanpa memeriksa apakah jawaban kosong.

**Hasil pemeriksaan:** pada contoh satu soal skala dengan nilai opsi pertama 4, jawaban kosong menghasilkan nilai **100**, dengan hitungan **1 benar dan 0 salah**.

**Saran:** tandai soal skala kosong sebagai tidak dijawab dan jangan berikan poin dari pilihan mana pun.

### 3. Pembahasan paket dapat tetap terbuka setelah guru menutupnya

**Dampak:** halaman guru dapat menunjukkan pembahasan paket tertentu sudah terkunci, tetapi siswa masih dapat membukanya.

**Kondisi:** guru membuka pembahasan untuk semua paket, kemudian memilih satu paket dan menutup pembahasannya saja.

**Bukti:** `backend/controllers/ReviewController.php:21` mengizinkan pembahasan jika pengaturan paket **atau** pengaturan `all` aktif. Menutup satu paket pada baris 44–45 tidak mematikan pengaturan `all`. Tombol guru membaca status paket tersendiri di `frontend/admin/hasil-ujian/index.html:2294`.

**Saran:** tetapkan aturan yang konsisten agar status paket yang ditutup benar-benar berlaku untuk siswa.

### 4. Jawaban terakhir yang tersimpan lokal bisa tidak masuk hasil ketika jaringan kembali setelah waktu habis

**Dampak:** jawaban yang sudah dipilih siswa sebelum waktu habis tetapi belum sempat sampai ke server dapat tidak dihitung. Ini berkaitan dengan perubahan batas waktu yang sebelumnya memang dibuat untuk menolak jawaban setelah ujian berakhir.

**Kondisi:** jaringan terputus sebelum jawaban terakhir terkirim dan baru kembali setelah batas waktu. Jawaban tersebut masih ada di perangkat siswa, tetapi server hanya menggunakan jawaban yang sudah diterimanya.

**Bukti:** `frontend/src/hooks/useAutoSave.js:29–45` menyimpan cadangan lokal saat pengiriman gagal; `backend/controllers/ExamAttemptController.php:281–284` menolak penyimpanan setelah batas waktu, dan bagian pengumpulan hanya menerima jawaban dari permintaan sebelum batas waktu.

**Saran:** tentukan cara yang aman untuk menangani jawaban yang tertunda karena jaringan tanpa membuka kesempatan mengubah jawaban setelah waktu habis. Penanganan ini memerlukan pengujian jaringan terputus sebelum dan sesudah batas waktu.

### 5. Perubahan bersamaan dapat saling menimpa

**Dampak:** pada waktu yang berdekatan, perubahan yang sudah tersimpan oleh satu siswa atau guru dapat tertimpa oleh data lama dari proses lain. Contohnya, saat beberapa siswa mulai ujian atau guru menyimpan paket bersamaan dengan aktivitas siswa.

**Kondisi:** dua permintaan membaca database yang sama sebelum salah satunya selesai menyimpan. Masing-masing kemudian menyimpan salinan database lengkapnya sendiri.

**Bukti:** `backend/services/Database.php:294–325` mengunci proses baca dan proses simpan secara terpisah. Contoh penggunaan ada pada `backend/controllers/ExamAttemptController.php:15` dan baris 162. Dengan urutan baca A, baca B, simpan A, simpan B, hasil simpan B dapat menimpa perubahan A. Pemeriksaan ini berdasarkan kode; benturan dengan banyak perangkat belum disimulasikan.

**Saran:** gunakan proses baca, ubah, dan simpan dalam satu penguncian untuk operasi yang mengubah database, lalu uji beberapa siswa secara bersamaan.

## Pengujian yang dilakukan dan batasnya

- Pemeriksaan sintaks seluruh file PHP backend lulus.
- Pengujian yang sudah tersedia untuk nilai campuran, kegagalan penyimpanan, logout dan lanjut ujian, pengumpulan paksa, serta batas waktu lulus pada data uji terpisah.
- Dua contoh pada temuan nomor 1 dan 2 dijalankan langsung dengan PHP dan menghasilkan keluaran yang dijelaskan di atas.
- Audit ini tidak mencakup pengujian seluruh halaman dan semua kemungkinan dengan banyak perangkat, jaringan terputus, atau berkas Word asli. Karena itu, hasil ini tidak menyatakan bagian lain pasti bebas masalah.
- Perubahan lokal yang sudah ada tetap dipertahankan. Laporan ini tidak memperbaiki kode aplikasi.
