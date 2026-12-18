# Tiknol Release Notes Skill

Gunakan skill ini ketika user meminta untuk membuat **Release Notes**, **Changelog**, atau **Deskripsi Release GitHub** untuk aplikasi Tiknol Mobile POS.

## Aturan Penggunaan (Rules)
1. Selalu gunakan template Markdown di bawah ini tanpa mengubah format dasarnya.
2. Ganti placeholder seperti `[VERSION]`, `[DATE]`, `[COMMIT]`, dan `[BRANCH]` dengan data asli. (Jika data tidak tersedia, instruksikan agen untuk mencarinya di `pubspec.yaml` atau via `git log`).
3. Bagian **✨ Fitur Tersedia / Changelog** bisa diisi dengan ringkasan commit terbaru ATAU menggunakan daftar fitur statis di bawah ini jika user meminta daftar fitur lengkap.
4. Gunakan bahasa Indonesia sesuai template.

---

## Template Release Notes

```markdown
## 📱 Nol Coffee Reserve POS App (Automated Build)

**Version:** v[VERSION]+[BUILD_NUMBER]
**Build Date:** [DATE] WIB
**Commit:** [COMMIT_HASH]
**Branch:** [BRANCH]

---

### ✨ Fitur Tersedia / Changelog

*(Ganti bagian ini dengan list changelog/commit terbaru, atau gunakan default list di bawah ini jika ini rilis utama)*

**🧾 Point of Sale**
- Grid produk dengan search, filter kategori & sort harga
- Kustomisasi produk: pilih suhu (ICE/HOT) dan ukuran (M/L)
- Keranjang belanja dengan nama pelanggan, tipe order (Dine In/Takeaway), dan kode voucher
- Pembayaran Cash, QRIS (Duitku), dan Grab/Online
- Cetak struk otomatis setelah transaksi

**📱 QRIS Payment**
- QR code dengan countdown timer 10 menit
- Auto-polling status pembayaran setiap 5 detik
- Opsi tunda — QR tersimpan, cart tidak hilang

**🍳 Kitchen Display System**
- Kanban board 4 status: Baru → Dimasak → Siap → Selesai
- Update status order langsung dari layar dapur

**📋 Riwayat Transaksi & Shift**
- Filter tanggal, status, dan search by Order ID / nama pelanggan
- Buka shift dengan input modal awal per denominasi
- Tutup shift dengan blind count fisik vs sistem

**🖨 Peralatan & Manajemen**
- Koneksi Printer Thermal (BLE & Classic) dengan editor template & live preview
- CRUD produk: nama, harga, kategori, foto, kustomisasi
- Edit stok dan toggle ketersediaan produk real-time

---

### 📦 How to Install
1. Download the APK file below
2. Enable "Install from Unknown Sources" in Android settings
3. Open the APK file to install
4. Launch app and login with your credentials
```
