# Hasil audit lanjutan ExamLAN Pro

Tanggal: 29 November 2026

Laporan ini memeriksa kondisi kode saat ini, termasuk perubahan setelah laporan sebelumnya. Saya hanya mencatat masalah yang terlihat jelas dari kode. Nomor di bawah adalah nomor temuan baru, bukan nomor pada laporan lama.

## 1. Logout saat ujian menghapus pengerjaan yang sedang berlangsung

**Dampak: tinggi.** Pesan logout menyatakan jawaban tetap tersimpan dan waktu tetap berjalan. Namun, saat siswa logout dengan token yang cocok, server menghapus pengerjaan yang belum selesai beserta jawaban yang tersimpan di dalamnya. Saat masuk kembali, siswa tidak dapat melanjutkan pengerjaan yang sama.

**Kondisi:** siswa menekan logout ketika sedang mengerjakan ujian dan server berhasil menerima permintaan logout.

**Bukti:** `frontend/src/app/app.js:120` menampilkan pesan tersebut; `backend/controllers/StudentAuthController.php:27` sampai baris 30 menghapus attempt yang belum selesai.

**Saran:** tutup sesi perangkat tanpa menghapus pengerjaan dan jawabannya, agar siswa dapat melanjutkan sesuai aturan pengawas.

## 2. Nilai paket yang mencampur soal skala dan soal biasa bisa salah

**Dampak: tinggi.** Jika paket berisi soal skala dan soal biasa, nilai akhir dihitung hanya dari poin soal skala. Jawaban benar pada soal biasa tidak masuk ke perhitungan nilai. Bahkan bila soal skala ada di paket tetapi tidak terpilih dalam soal acak, nilai dapat menjadi nol karena tidak ada poin skala yang dihitung.

**Kondisi:** paket mencampur tipe `scaled` dengan pilihan ganda atau tipe lain, terutama saat jumlah soal dibatasi secara acak.

**Bukti:** `backend/services/ScoringEngine.php:175` sampai baris 186 menghitung poin skala; baris 205–215 memilih rumus skala berdasarkan seluruh isi paket.

**Saran:** tentukan cara menghitung nilai paket campuran dan hitung berdasarkan soal yang benar-benar dikerjakan siswa.

## 3. Jawaban masih dapat diubah setelah waktu ujian habis

**Dampak: tinggi.** Server masih menerima penyimpanan jawaban setelah batas waktu selama hasil belum dikumpulkan. Pengumpulan juga menerima jawaban yang dikirim pada saat itu. Akibatnya, batas waktu dapat dilewati melalui permintaan langsung ke server.

**Kondisi:** waktu attempt sudah lewat, tetapi attempt belum berstatus selesai dan tokennya masih tersedia.

**Bukti:** `backend/controllers/ExamAttemptController.php:277` sampai sekitar baris 304 menerima penyimpanan tanpa menolak waktu yang lewat; sekitar baris 374–379 pengumpulan menerima jawaban dari permintaan.

**Saran:** tetapkan aturan server yang jelas untuk jawaban terakhir saat waktu habis, termasuk kondisi jaringan terputus, lalu cegah perubahan yang melewati aturan tersebut.

## 4. Pengumpulan dengan jawaban kosong dapat dipaksa sebelum waktu habis

**Dampak: sedang.** Server memperlakukan kiriman dengan `force_submit` sebagai waktu habis, walaupun waktu sebenarnya masih tersedia. Dengan begitu, pemeriksaan bahwa semua soal harus dijawab dapat dilewati melalui permintaan langsung.

**Bukti:** `backend/controllers/ExamAttemptController.php:405` memakai `force_submit` dari permintaan untuk melewati pemeriksaan jawaban kosong.

**Saran:** server memeriksa waktu yang sebenarnya; pengumpulan paksa oleh guru tetap memakai jalur guru yang terpisah.

## 5. Pesan berhasil menyimpan data dapat muncul ketika penyimpanan gagal

**Dampak: tinggi saat terjadi masalah penyimpanan.** Bila server gagal menulis file sementara atau gagal mengganti database, fungsi penyimpanan tidak meneruskan kegagalan kepada pemanggil. Beberapa tindakan dapat tetap memberi pesan berhasil walaupun perubahan belum tersimpan.

**Kondisi:** misalnya folder tidak bisa ditulis, ruang penyimpanan habis, atau penggantian file gagal.

**Bukti:** `backend/services/Database.php:264` sampai baris 289 mencatat atau mengabaikan kegagalan lalu kembali tanpa status gagal; fungsi `save()` dan `modify()` tidak memeriksa hasilnya.

**Saran:** teruskan kesalahan penyimpanan ke API dan tampilkan pesan gagal agar guru atau siswa dapat mencoba lagi.

## 6. Tombol tertentu dapat bermasalah jika nama siswa mengandung tanda petik

**Dampak: sedang.** Beberapa tombol menaruh nama siswa langsung di dalam perintah tombol. Tanda petik pada nama memang diubah untuk HTML, tetapi browser membacanya kembali sebelum menjalankan perintah. Nama seperti `O'Neil` dapat membuat perintah tombol tidak terbaca dengan benar. Pada data yang sengaja disusun khusus, pola yang sama juga berisiko menjalankan perintah yang tidak diinginkan.

**Kondisi:** nama dengan tanda petik muncul pada tombol hapus siswa, detail siswa belum ujian, atau detail pelanggaran.

**Bukti:** `frontend/admin/data-siswa/index.html:599`, `frontend/admin/hasil-ujian/index.html:1222`, dan `frontend/admin/monitoring/index.html:970`.

**Saran:** simpan identitas sebagai data pada elemen dan pasang aksi tombol tanpa menyisipkan nama ke dalam kode `onclick`.

## 7. Tampilan jawaban pada hasil lama masih dapat membawa HTML dari data lama

**Dampak: sedang.** Perbaikan sebelumnya mengamankan teks jawaban ketika hasil baru dibuat. Namun, teks jawaban yang sudah tersimpan sebelum perbaikan tetap ditampilkan sebagai HTML oleh halaman hasil. Jadi perlindungan tersebut belum otomatis membersihkan hasil lama.

**Bukti:** `backend/helpers/Utils.php:112` membentuk teks jawaban saat hasil dibuat; `frontend/admin/hasil-ujian/index.html:2121` dan bagian tampilan di bawahnya menggunakan teks yang telah tersimpan. Halaman pembahasan siswa juga menampilkan `studentAnswerText` dan `correctAnswerText` sebagai HTML di `frontend/src/components/result/QuestionBreakdown.js:86`.

**Saran:** amankan teks saat ditampilkan, termasuk hasil yang sudah ada, sambil mempertahankan format jawaban yang dibutuhkan.

## Batas pemeriksaan

- Semua file PHP di folder `backend` lolos pemeriksaan sintaks menggunakan PHP XAMPP.
- Pemeriksaan ini terutama berdasarkan pembacaan kode. Uji lengkap melalui browser, dua perangkat, jaringan terputus, dan berkas Word asli belum dilakukan; karena itu laporan ini tidak menyatakan bagian lain pasti bebas bug.
- Data siswa dan hasil ujian tidak diubah selama audit. Perubahan lokal yang sudah ada sebelum audit tetap dipertahankan.
- Perbaikan sebelumnya untuk nomor 5 dan 10 memang belum sepenuhnya selesai: pembatasan daftar paket menurut kelas belum diterapkan, dan sebagian tampilan HTML lama masih perlu diamankan. Keduanya tidak dihitung ulang sebagai temuan baru terpisah selain masalah tampilan yang dijelaskan di atas.
