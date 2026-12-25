# Vital-records-management-app-built-with-Flutter
A Flutter app for organizing vital records into folders, with document search and PIN lock.
# Arsip Vital

Aplikasi Android berbasis Flutter untuk mengelola arsip vital dalam folder, dilengkapi pencarian dokumen dan kunci PIN.

## Cara Instal di Android

Pasang hanya file APK yang didapat dari sumber resmi proyek ini.

1. Unduh file APK ke HP.
2. Buka file tersebut lewat aplikasi **File** atau **Download**.
3. Jika muncul peringatan sumber tidak dikenal, ketuk **Setelan**, lalu aktifkan **Izinkan dari sumber ini**.
4. Kembali, lalu ketuk **Instal**.
5. Setelah terpasang, matikan lagi izin tadi.

Nama menu bisa sedikit berbeda di tiap merek HP.

## Jika Instalasi Diblokir

### Peringatan Google Play Protect
Ketuk **Detail lainnya**, lalu **Tetap instal**, hanya jika Anda yakin APK berasal dari proyek ini. Play Protect tidak perlu dimatikan.

### HP Samsung (Auto Blocker / Pemblokir Otomatis)
Buka **Setelan > Keamanan dan privasi > Pemblokir Otomatis**, matikan sementara, instal aplikasi, lalu **aktifkan kembali**.

### Pesan "developer belum terverifikasi"
Sejak 30 September 2026, Google mulai menerapkan verifikasi developer Android di Indonesia. Jika HP menolak aplikasi karena developernya belum terverifikasi, gunakan **alur lanjutan (advanced flow)**:

1. Aktifkan **Opsi developer**: buka **Setelan > Tentang ponsel**, ketuk **Nomor bentukan (Build number)** 7 kali.
2. Buka **Opsi developer**, cari menu **Aplikasi dari developer yang belum diverifikasi**, lalu aktifkan izinnya.
3. Ikuti petunjuk di layar, termasuk restart HP.
4. Tunggu **24 jam**, lalu verifikasi dengan PIN atau sidik jari.
5. Instal ulang APK.

**Peringatan:** jangan lakukan langkah ini jika ada orang yang mendesak Anda lewat telepon atau chat untuk memasang aplikasi.

### HP kantor atau kampus
Jika HP dikelola instansi, instalasi mungkin dikunci oleh admin. Hubungi admin IT.

## Menjalankan dari Kode Sumber

```bash
flutter pub get
flutter run
```

Membuat APK:

```bash
flutter build apk --release
```

Hasilnya ada di `build/app/outputs/flutter-apk/`.
