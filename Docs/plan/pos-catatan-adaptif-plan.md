# Plan: Catatan Item Adaptif di POS

**Dibuat:** Minggu, 20 Desember 2026
**Status:** **Sudah dieksekusi** (fase 1 sampai 6 selesai, lihat §12)
**Repo:** `tiknol-mobile-flutter` saja, tanpa perubahan backend
**Commit acuan:** `de17b0f feat(pos): catatan per item di keranjang dan riwayat`

---

## 1. Ringkasan

Catatan item saat ini berupa teks bebas di dialog `ItemNoteDialog` dan tersimpan per baris keranjang. Kasir harus mengetik ulang frasa yang sama (`less ice`, `tanpa gula`, dan sejenisnya) pada setiap transaksi. Untuk transaksi cepat, ini memperlambat alur.

Yang dibangun: **template catatan yang tumbuh dari pemakaian**.

1. Memori mulai kosong, tidak ada preset bawaan.
2. Setiap order yang benar-benar berhasil mencatat catatan item sebagai pemakaian.
3. Frasa yang sering dipakai muncul sebagai chip di dialog catatan.
4. Chip diurutkan berdasarkan frekuensi lalu waktu pemakaian terakhir.
5. Memori bertahan lintas restart aplikasi.

Tidak ada perubahan pada payload order, struk, riwayat, kitchen, atau server. Fitur ini murni membantu pengisian catatan di sisi APK.

---

## 2. Keputusan Desain

| Topik | Keputusan | Alasan |
|---|---|---|
| Cakupan memori | Per perangkat (`SharedPreferences`) | Mengikuti pola `QrisConfigService` dan `ReceiptConfigService`. Tanpa endpoint baru, tanpa deploy backend. |
| Bentuk template | Chip teks datar, bukan grup kategori | Paling cepat dipakai. Pengelompokan kategori bisa ditambah nanti tanpa membongkar UI. |
| Sumber pemakaian | Hanya order yang sukses (CASH, QRIS statis, GRAB, QRIS dinamis terverifikasi PAID) | Catatan yang dibatalkan atau gagal bayar tidak boleh mengotori memori. |
| Ambang tampil | `count >= 1` | Memori mulai kosong dan langsung berguna setelah pemakaian pertama. |
| Jumlah chip | Maksimal 6 | Cukup untuk frasa umum, tidak memenuhi dialog. |
| Deduplikasi | Case-insensitive, teks asli dari pemakaian terakhir | `Less Ice` dan `less ice` dihitung satu template. |
| Normalisasi | `CartItem.normalizeNote` (buang karakter kontrol, rapikan spasi, maksimal 120 karakter) | Konsisten dengan catatan yang tersimpan di order. |
| Batas memori | 50 entri | Menjaga ukuran `SharedPreferences` dan relevansi. Entri terlemah dipangkas otomatis. |
| Hapus template | Long-press chip untuk menghapus | Template usang bisa dibuang tanpa membuka layar pengaturan baru. |

---

## 3. Model Data

Disimpan di `SharedPreferences` dengan satu kunci JSON:

```json
[
  { "text": "less ice", "count": 12, "lastUsedAt": 1766240000000 },
  { "text": "tanpa gula", "count": 3, "lastUsedAt": 1766230000000 }
]
```

Aturan:

- `text`: hasil normalisasi, disimpan dengan ejaan pemakaian terakhir.
- `count`: jumlah order sukses yang memakai catatan tersebut. Beberapa baris dengan catatan sama dalam satu order dihitung satu kali.
- `lastUsedAt`: milidetik sejak epoch.
- Kunci deduplikasi internal: `text.toLowerCase()`.
- Saat entri melebihi 50, buang `count` terkecil, lalu `lastUsedAt` paling lama.
- JSON rusak atau tipe tidak sesuai dianggap memori kosong, tidak melempar error ke UI.

Kelas baru:

```dart
class NoteTemplate {
  final String text;
  final int count;
  final DateTime lastUsedAt;
}
```

---

## 4. Service dan Provider

### 4.1 `lib/services/note_template_service.dart`

Mengikuti pola service konfigurasi yang sudah ada (cache statis, `load` dipanggil saat startup).

```dart
class NoteTemplateService {
  static const _key = 'item_note_templates_v1';
  static const maxEntries = 50;
  static const maxSuggestions = 6;

  static List<NoteTemplate> get templates;
  static Future<void> load();

  /// Catat catatan dari order yang berhasil. Duplikat dalam satu panggilan
  /// dihitung sekali. Mengembalikan daftar terbaru.
  static Future<List<NoteTemplate>> recordAll(Iterable<String?> notes);

  /// Hapus satu template berdasarkan teks (case-insensitive).
  static Future<List<NoteTemplate>> remove(String text);

  /// Enam template teratas untuk chip.
  static List<NoteTemplate> suggestions({int limit = maxSuggestions});
}
```

### 4.2 `lib/providers/note_template_provider.dart`

```dart
final noteTemplateProvider =
    NotifierProvider<NoteTemplateNotifier, List<NoteTemplate>>(
      NoteTemplateNotifier.new,
    );
```

Method:

- `recordFromCart(List<CartItem> items)`: ambil `item.note`, panggil `recordAll`, set state.
- `remove(String text)`: hapus template, set state.

### 4.3 `lib/main.dart`

Tambahkan `await NoteTemplateService.load();` bersama service konfigurasi lain, sebelum `runApp`.

---

## 5. Perubahan UI

### 5.1 `lib/screens/widgets/item_note_dialog.dart`

- Ubah menjadi `ConsumerStatefulWidget` agar membaca `noteTemplateProvider`.
- Di atas `TextField`, bila `suggestions` tidak kosong, tampilkan:
  - label kecil `Sering dipakai`,
  - `Wrap` berisi `ActionChip` horizontal.
- Chip:
  - teks template, tanpa angka frekuensi agar tidak berisik,
  - latar `AppColors.posCardBg`, teks putih, border amber tipis saat terpilih,
  - tinggi sentuh minimal 40 px,
  - tap mengisi `TextField` dengan teks template dan kursor di akhir,
  - long-press menghapus template dari memori.
- Bila memori kosong, tidak ada bagian tambahan. Dialog tampil seperti sekarang.
- `TextField` tetap autofocus, `maxLength: 120`, dan tombol Batal/Simpan tidak berubah.

Kontras: teks putih di `posCardBg` (`#2C2C35`), chip terpilih memakai amber `#FBC02D` dengan teks hitam. Keduanya lolos WCAG AA untuk teks kecil.

### 5.2 Tidak ada perubahan di layar lain

Chip hanya muncul saat mengisi catatan. Struk, riwayat, kitchen, dan ringkasan keranjang tetap memakai catatan apa adanya.

---

## 6. Titik Pencatatan di Checkout

Pencatatan dilakukan **setelah server mengonfirmasi order berhasil**, sebelum atau sesudah `clear()` karena daftar `cart` sudah dipegang variabel lokal:

| Metode | Lokasi | Kondisi |
|---|---|---|
| `_processCashPayment` | setelah `createCashOrder` sukses | selalu |
| `_processStaticQrisPayment` | setelah `createCashOrder` sukses | selalu |
| `_processGrabOrder` | setelah `createGrabOrder` sukses | selalu |
| `_processOnlinePayment` | di cabang `verified == PaymentStatus.paid` | hanya PAID |

Pemanggilan:

```dart
await ref.read(noteTemplateProvider.notifier).recordFromCart(cart);
```

Yang **tidak** dicatat:

- catatan yang hanya diketik lalu dialog dibatalkan,
- catatan pada order yang gagal, ditunda, kedaluwarsa, atau dibatalkan,
- catatan pada item yang dihapus dari keranjang sebelum bayar,
- catatan yang sama berulang di beberapa baris dalam satu order (dihitung sekali).

---

## 7. File yang Berubah

Baru:

- `lib/services/note_template_service.dart`
- `lib/providers/note_template_provider.dart`
- `test/unit/cart/note_template_service_test.dart`
- `test/widget/cart/item_note_dialog_test.dart`

Diubah:

- `lib/screens/widgets/item_note_dialog.dart` (chip dan provider)
- `lib/screens/widgets/cart_panel.dart` (4 titik pencatatan)
- `lib/main.dart` (load service)
- `docs/plan/pos-catatan-adaptif-plan.md` (dokumen ini, status diperbarui saat eksekusi)

Tidak berubah: `order_service.dart`, backend, payload `notes`, struk, riwayat, kitchen.

---

## 8. Rencana Pengujian

### Unit, `note_template_service_test.dart` (SharedPreferences mock)

1. Memori awal kosong.
2. `recordAll` menambah entri baru dengan `count = 1`.
3. Pemakaian kedua frasa yang sama menaikkan `count` dan memperbarui `lastUsedAt`.
4. Beda kapitalisasi (`Less Ice` vs `less ice`) digabung, teks memakai ejaan terakhir.
5. Catatan kosong atau spasi diabaikan.
6. Duplikat dalam satu panggilan dihitung sekali.
7. `suggestions` mengurutkan `count` tertinggi lalu `lastUsedAt`, maksimal 6.
8. Batas 50 entri memangkas entri dengan `count` terendah.
9. JSON rusak tidak membuat aplikasi crash dan memori dianggap kosong.
10. `remove` menghapus entri secara case-insensitive.

### Unit provider

11. `recordFromCart` membaca `CartItem.note` dan memperbarui state.
12. `remove` memperbarui state.

### Widget, `item_note_dialog_test.dart`

13. Memori kosong: label `Sering dipakai` tidak tampil.
14. Ada template: chip tampil, maksimal 6.
15. Tap chip mengisi `TextField`.
16. Long-press chip menghapus template.

### Regresi

17. `test/widget/cart/cart_item_note_test.dart` tetap lulus (dialog masih mengembalikan teks dan menyimpan catatan).
18. `test/unit/payment/order_service_note_test.dart`, `receipt_note_test.dart`, dan `order_detail_note_test.dart` tetap lulus.
19. `flutter analyze` tidak menambah error baru (baseline 9 info).

### Verifikasi manual di tablet `25099RP13G`

1. Pasang APK, buka POS, tambah produk, buka dialog catatan. Pastikan belum ada chip.
2. Isi `less ice`, bayar CASH, selesaikan transaksi.
3. Transaksi baru, buka dialog catatan. Chip `less ice` muncul. Tap chip, teks terisi.
4. Ulangi dengan `tanpa gula`. Pastikan urutan chip mengikuti frekuensi.
5. Long-press chip untuk menghapus, lalu pastikan chip hilang setelah dialog dibuka ulang.
6. Restart aplikasi, pastikan chip yang tersisa masih ada.

---

## 9. Fase Eksekusi

1. **Fase 1:** service, model, provider, load di `main.dart`, unit test.
2. **Fase 2:** chip di `ItemNoteDialog`, widget test, cek kontras.
3. **Fase 3:** empat titik pencatatan di `cart_panel.dart` dan test regresi.
4. **Fase 4:** `flutter analyze`, targeted test, full suite (catat baseline 11 kegagalan timer printer dan 1 kegagalan kompilasi `revenue_screen_test.dart`).
5. **Fase 5:** build release, install ke tablet, verifikasi manual.
6. **Fase 6:** `graphify update .`, perbarui status dokumen, commit terpisah.

Commit yang diusulkan:

- `feat(pos): memori template catatan per perangkat`
- `feat(pos): chip catatan sering dipakai di dialog item`

Bila diminta, keduanya bisa digabung menjadi satu commit.

---

## 10. Risiko dan Batasan

- **Per perangkat, bukan per cabang.** Dua tablet di cabang yang sama punya memori berbeda. Bila nanti perlu berbagi, endpoint agregasi di server harus ditambahkan.
- **Tidak ada seed dari order lama.** Sesuai konsep "mulai kosong", memori hanya tumbuh dari transaksi setelah fitur terpasang.
- **Hapus data aplikasi mereset memori.** Sama seperti konfigurasi perangkat lain.
- **Frasa panjang.** Dibatasi 120 karakter, chip akan terpotong satu baris dengan ellipsis. Teks penuh tetap terlihat di `TextField` setelah dipilih.
- **Salah ketik permanen.** Bisa dihapus lewat long-press chip. Tanpa itu, entri salah akan turun sendiri karena jarang dipakai.
- **Order dari luar POS.** Order yang dibuat lewat kanal lain tidak masuk memori karena pencatatan hanya di alur checkout POS.

---

## 11. Yang Perlu Dikonfirmasi

1. Setuju memori **per perangkat** dulu, tanpa perubahan server?
2. Setuju template **teks datar** (bukan grup kategori) untuk fase ini?
3. Setuju ambang **1x order sukses** dan maksimal **6 chip**?
4. Perlu long-press untuk menghapus chip, atau cukup dibiarkan tanpa hapus manual?

Bila semua default di atas disetujui, eksekusi bisa langsung mengikuti fase 1 sampai 6.

---

## 12. Catatan Pelaksanaan

Dieksekusi 20 Desember 2026 dengan default yang disetujui: memori per perangkat, chip teks datar, ambang 1x order sukses, maksimal 6 chip, dan long-press untuk menghapus.

Hasil:

- 17 test baru lulus (12 service, 2 provider, 3 widget dialog).
- 30 test regresi terkait catatan lulus.
- Full suite tetap 11 kegagalan baseline timer printer ditambah 1 kegagalan kompilasi `revenue_screen_test.dart` dari commit `870e798`, tidak ada regresi baru.
- `flutter analyze` tetap 9 info lama.
- Dua penyesuaian saat eksekusi:
  1. Isi dialog dibungkus `SingleChildScrollView` agar chip tidak overflow di jendela pendek.
  2. `recordFromCart` menelan error penulisan `SharedPreferences` supaya memori template tidak pernah menggagalkan transaksi yang sudah sukses.
- Build release sukses **65,5 MB** dan terpasang di tablet `25099RP13G` (`192.168.1.59:5555`) pada `lastUpdateTime` **2026-12-20 12:49:57**. Aplikasi berjalan sebagai `ResumedActivity` tanpa `FATAL EXCEPTION`.
- Catatan: build pertama gagal sementara di Gradle, build ulang berikutnya sukses tanpa perubahan kode.
