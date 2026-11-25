# Plan — Harga Grab per Item & Checkout GRAB

**Dibuat:** Rabu, 25 November 2026
**Status:** **Sudah dieksekusi** (Fase 0–9 selesai; lihat §12 untuk catatan pelaksanaan)
**Repo terlibat:** `tiknol-mobile-flutter` (client) + `tiknol-reserve-web` (API/DB)
**Commit client saat perencanaan:** `b34988a`

---

## 1. Masalah yang Diselesaikan

Saat ini tombol **GRAB** hanya pencatatan: total order diambil dari **harga POS** (`item.product.price`), lalu dikirim apa adanya ke `POST /api/cash-order` dengan `paymentType: 'GRAB'`.

Kenyataan operasional: harga yang dibayar pelanggan di aplikasi Grab **berbeda** dari harga POS per item (platform menaikkan harga untuk menutup komisi). Akibat kondisi sekarang:

1. Omzet Grab tercatat memakai harga POS → **under-report** pendapatan platform.
2. Tidak ada tempat menyimpan harga Grab per menu.
3. Server menerima `totalAmount` dari client tanpa verifikasi (berbeda dari klaim PV-3 di dokumen keamanan).

Target: setiap produk punya **harga Grab** tersendiri; checkout GRAB memakai harga Grab; bila harga Grab belum diisi, transaksi tetap bisa jalan memakai **fallback harga POS** dengan penanda eksplisit di UI, di payload, dan di data order.

---

## 2. Keputusan Desain Inti

### 2.1 Lokasi penyimpanan harga Grab

**Per cabang**, di `ProductBranch` (bukan di `Product`).

```prisma
model ProductBranch {
  ...
  branchPrice Int? // harga POS per cabang (sudah ada)
  grabPrice   Int? // BARU: harga Grab per cabang; null = belum diatur
}
```

Alasan: arsitektur harga sudah per cabang (`branchPrice ?? price`), dan `ProductBranch` sudah satu baris per produk per cabang. Menaruh `grabPrice` di `Product` akan memaksa satu harga Grab untuk semua cabang.

### 2.2 Aturan resolusi harga Grab (satu-satunya sumber kebenaran)

```
grabUnitPrice =
    grabPrice          (jika grabPrice != null)
  : effectivePosPrice  (fallback)   → effectivePosPrice = branchPrice ?? price
```

- `null` = **belum diatur** → fallback. `0` **tidak diizinkan** (harga Grab harus ≥ 1 bila diisi), supaya "belum diatur" tidak ambigu dengan "gratis".
- `grabPrice` boleh **lebih mahal atau lebih murah** dari harga POS. Tidak ada validasi silang yang memblokir; hanya peringatan lunak di form bila `grabPrice < harga POS`.

### 2.3 Resolusi dilakukan di **server**

`/api/cash-order` untuk `paymentType = 'GRAB'` **tidak boleh** memakai `totalAmount` / `items[].price` dari client. Server me-resolve ulang semua harga dari DB, lalu:

- `items` yang disimpan = hasil resolve server, tiap baris diberi `priceSource: 'GRAB' | 'POS_FALLBACK'`;
- `totalAmount`, `subtotal`, `discountAmount` = hasil hitung server;
- respons mengembalikan nilai final → client **memakai nilai respons** untuk dialog sukses & struk, bukan hitungan lokal.

Ini menutup celah tampering dan menghilangkan selisih client/server saat data produk di client sudah usang.

### 2.4 Fallback bukan kegagalan diam-diam

Bila ada item tanpa harga Grab, checkout **tetap boleh** lanjut, tetapi:

- dialog konfirmasi menampilkan banner + daftar item yang memakai fallback;
- kasir harus mencentang **"Saya mengerti ada harga Grab yang belum diatur"** (default tidak tercentang);
- payload menyertakan `pricingMode: 'GRAB'`; server menandai tiap baris `priceSource`;
- dialog sukses menampilkan jumlah item fallback.

---

## 3. Fase Implementasi

### Fase 0 — Skema & migrasi (repo web)

| # | Aksi | File |
|---|---|---|
| 0.1 | Tambah `grabPrice Int?` pada `ProductBranch` | `prisma/schema.prisma` (blok `model ProductBranch`, setelah `branchPrice`) |
| 0.2 | Buat migrasi `npx prisma migrate dev --name add_grab_price` | `prisma/migrations/…_add_grab_price/` |
| 0.3 | Backfill tidak diperlukan — semua baris lama `NULL` = fallback | — |
| 0.4 | Verifikasi `prisma.productBranch` tetap `@@unique([productId, branchId])` (tidak berubah) | — |

Catatan: semua produk lama otomatis berperilaku "harga Grab = harga POS + penanda fallback" sampai admin mengisi. Ini kondisi awal yang aman.

### Fase 1 — API produk (repo web)

| # | Aksi | File | Titik |
|---|---|---|---|
| 1.1 | `GET` menyertakan `grabPrice` di `productBranches.select` dan mengangkatnya ke **top-level** respons | `app/api/admin/products/route.ts` | `includeConfig`, blok `mapped` |
| 1.2 | Sekaligus angkat `branchPrice` ke top-level | sama | `mapped` |
| 1.3 | `POST` menerima `productBranches[].grabPrice` saat `createMany` | sama | blok `POST` |
| 1.4 | `PUT`: dukung `grabPrice` pada upsert `productBranch` dengan semantik **"tidak dikirim = jangan ubah"** | sama | blok `PUT`, `productBranch.upsert` |
| 1.5 | Endpoint produk publik (`/api/products`) menyertakan `grabPrice` di `select` + mapping | `app/api/products/route.ts` | `include.productBranches.select`, blok `mappedProducts` |

**Wajib diperhatikan (bug yang sudah ada, jangan diulang):**

- Pola lama `pb.branchPrice ? Number(pb.branchPrice) : null` **salah** karena `0` dianggap kosong. Pakai `pb.grabPrice != null`.
- Pola lama `PUT` menganggap field absen sebagai `null`, sehingga `updateProduct` dari client yang tidak mengirim `branchPrice` **menghapus** harga cabang. Untuk `grabPrice`, wajib pakai pengecekan keberadaan field:
  ```ts
  const hasGrabPrice = Object.prototype.hasOwnProperty.call(body, 'grabPrice');
  ... ...(hasGrabPrice ? { grabPrice: grabPrice == null ? null : Number(grabPrice) } : {})
  ```
- `product_service.dart` saat ini hanya mengirim `branchPrice` bila tidak null → tidak bisa mengosongkan nilai. Perbaiki bersamaan untuk `grabPrice` (kirim `null` eksplisit bila dikosongkan).

### Fase 2 — Harga otoritatif untuk GRAB di `POST /api/cash-order` (repo web)

| # | Aksi | File |
|---|---|---|
| 2.1 | Tambah parameter `pricingMode?: 'POS' \| 'GRAB'` pada resolver harga | `lib/orderPricing.ts` (`priceItemsFromDb`, `calculateOrderPricing`) |
| 2.2 | Resolver mengembalikan `priceSource` per baris (`'GRAB'`, `'POS_FALLBACK'`, `'POS'`) | sama |
| 2.3 | Untuk `paymentType = 'GRAB'`: panggil resolver, abaikan `totalAmount`/`subtotal`/`discountAmount`/`items[].price` dari client | `app/api/cash-order/route.ts` |
| 2.4 | Simpan `items` hasil resolve (termasuk `priceSource`, `unitPrice`, `lineTotal`), bukan `JSON.stringify(items)` mentah | sama |
| 2.5 | Hitung voucher terhadap subtotal hasil resolve (persen/minimum purchase otomatis ikut harga Grab) | `lib/orderPricing.ts` → `computeVoucherDiscount` |
| 2.6 | Tetap: `uangDiterima = totalAmount`, `kembalian = 0`, **tanpa** `cash_ledger` untuk GRAB | sama |
| 2.7 | Tolak `totalAmount <= 0` dengan pesan jelas (mis. voucher 100%) | sama |
| 2.8 | Idempotensi GRAB: bila `clientTransactionId` sudah ada, kembalikan order lama (HTTP 200); tangkap `P2002` saat `create` dan kembalikan order existing | sama |

Catatan cakupan: penerapan harga otoritatif **hanya** untuk GRAB pada fase ini, agar perubahan tidak melebar ke CASH/QRIS. Celah CASH (client mengirim `totalAmount`) dicatat terpisah — test `__tests__/integration/pv3-pricing-tampering.test.ts` saat ini memang **3/3 gagal**, jadi baseline keamanan belum tegak.

### Fase 3 — Model & resolver di client

| # | Aksi | File |
|---|---|---|
| 3.1 | Tambah field `final int? grabPrice` + dukungan `fromJson`/`toJson` + `copyWith` dengan sentinel `_unset` | `lib/models/product.dart` |
| 3.2 | File baru `lib/core/pricing.dart`: `enum PriceMode { pos, grab }`, `enum PriceSource { grab, posFallback, pos }`, `class PriceResolution { int unitPrice; PriceSource source; }`, `PriceResolution resolveUnitPrice(Product, PriceMode)`, `int resolveSubtotal(List<CartItem>, PriceMode)` | baru |
| 3.3 | `CartItem` tetap memakai `product.price` (cart POS tidak diubah); harga Grab dihitung **hanya saat checkout** | `lib/models/cart_item.dart` (tanpa perubahan) |

Alasan tidak mengubah cart: cart dipakai grid POS, badge stok, dan total panel. Mengubahnya menjadi mode-aware berisiko regresi besar tanpa manfaat.

### Fase 4 — Checkout GRAB (client)

| # | Aksi | File | Titik |
|---|---|---|---|
| 4.1 | `_showConfirmDialog('GRAB')`: hitung `grabLines` (unit price + source + qty) dan `grabSubtotal` sebelum membuka dialog | `lib/screens/widgets/cart_panel.dart` | `_showConfirmDialog` |
| 4.2 | `_ConfirmDialogContent` menerima `lines` opsional (default = harga POS) dan menampilkan harga per baris dari `unitPrice`, bukan `item.product.price` | sama | kelas `_ConfirmDialogContent` |
| 4.3 | Baris fallback ditandai badge **"Harga Grab belum diatur"** + tooltip harga POS yang dipakai | sama | sama |
| 4.4 | Banner GRAB diperluas: jumlah item fallback + checkbox konfirmasi; tombol **"Catat Order"** disabled sampai checkbox dicentang bila ada fallback | sama | blok `isGrab` |
| 4.5 | TOTAL di dialog = `grabSubtotal - diskon` (diskon dihitung dari subtotal Grab) | sama | baris `TOTAL` |
| 4.6 | Validasi voucher memakai subtotal sesuai mode (`grabSubtotal`), agar `minPurchase`/persentase tidak salah | sama | `_validateVoucher` |
| 4.7 | `_processGrabOrder`: kirim `pricingMode: 'GRAB'` + item `{id, qty}`; **jangan** kirim `totalAmount` hasil hitung lokal sebagai otoritas; `clientTransactionId` dibuat sekali per dialog dan dipakai ulang saat retry | sama | `_processGrabOrder` |
| 4.8 | Setelah respons: pakai `totalAmount`/`subtotal`/`items` dari server untuk dialog sukses dan struk | sama | `_processGrabOrder` → `_showSuccessDialog` |
| 4.9 | `_showSuccessDialog` menerima `lines` (unit price) agar struk tidak memakai harga POS | sama | `_showSuccessDialog` |
| 4.10 | Copy khusus GRAB: judul **"Order Grab Tercatat"**, ikon non-centang pembayaran, tidak memakai kata "Pembayaran Berhasil" | sama | sama |
| 4.11 | Tombol GRAB diberi indikator kecil bila cart memuat item tanpa harga Grab (mis. titik kuning + teks "n item fallback") | sama | blok tombol GRAB |

### Fase 5 — Struk memakai harga per baris

| # | Aksi | File |
|---|---|---|
| 5.1 | `generateEscPosBytes` menerima `Map<String,int>? unitPrices` (key = `CartItem.key`), default ke `item.product.price` | `lib/services/receipt_service.dart` |
| 5.2 | Sama untuk `generateAsciiPreview` (preview di layar printer) | sama |
| 5.3 | Baris "Bayar: GRAB" tetap; tambahkan baris `Sumber harga: GRAB / fallback` bila ada fallback (opsional, mengikuti `showPaymentType`) | sama |

### Fase 6 — Field Harga Grab/Online di tab Produk, seksi "Informasi Produk"

**Lokasi UI yang sudah dikonfirmasi:** tab **Produk** (`/products`, `product_management_screen.dart`) → panel kanan → seksi **"Informasi Produk"** (`_buildInfoSection()`, baris `1026`). Field baru diletakkan tepat di bawah "Harga Cabang (opsional)" (baris `1055`), mengikuti gaya `_formField` yang sudah ada.

```
┌─ Informasi Produk ────────────────────────┐
│ Nama Produk        [ Americano          ] │
│ Harga (Rp)         [ Rp 25.000          ] │
│ Harga Cabang       [ Rp 27.000          ] │  ← sudah ada
│   (opsional)                              │
│ Harga Grab / Online[ Rp 30.000          ] │  ← BARU
│   Kosong = pakai harga POS (fallback)     │
│ Kategori           [COFFEE][NON-COFFEE]…  │
└───────────────────────────────────────────┘
```

| # | Aksi | File | Titik |
|---|---|---|---|
| 6.1 | Tambah `_grabPriceController`; `dispose()` ikut dibersihkan | `lib/screens/product_management_screen.dart` | deklarasi controller (baris ~39–42) & `dispose()` (~64) |
| 6.2 | Isi controller saat produk dipilih: `_grabPriceController.text = product.grabPrice?.toString() ?? ''` | sama | `_doSelect()` (~122) |
| 6.3 | Kosongkan controller saat produk baru | sama | `_doSelect()` blok `else` (~143) |
| 6.4 | Field **"Harga Grab / Online (opsional)"** di bawah field Harga Cabang, `isPrice: true`, helper text **"Kosong = pakai harga POS + penanda fallback"** | sama | `_buildInfoSection()` (~1055) |
| 6.5 | Parse di `_save()`: kosong → `null`, terisi → `int`; validasi ≥ 1 bila diisi; peringatan lunak (snackbar/dialog konfirmasi) bila `grabPrice < harga POS` — **tidak memblokir** | sama | `_save()` (~276–282) |
| 6.6 | Sertakan `grabPrice` pada `_selectedProduct!.copyWith(...)` saat edit | sama | `_save()` (~318) |
| 6.7 | Sertakan `grabPrice` pada `service.createProduct(...)` saat tambah baru | sama | `_save()` (~333) |
| 6.8 | Daftar produk (list item): tambahkan baris kecil di bawah `'${product.category} • Rp …'` — tampilkan `Grab Rp 30.000` bila terisi, atau `Grab belum diatur` dengan warna `AppColors.accent` bila null | sama | list item builder (~714–720) |
| 6.9 | Kirim/kosongkan `grabPrice` ke backend — **termasuk `null` eksplisit** saat dikosongkan, karena `updateProduct` sekarang hanya mengirim field yang tidak null | `lib/services/product_service.dart` | `createProduct` payload `productBranches[]` (~62), `updateProduct` body (~89) |

Catatan implementasi pada 6.9: memperbaiki ini sekaligus menutup bug lama di mana `branchPrice` yang dikosongkan kasir **tidak pernah terkirim** ke server (baris `89: if (product.branchPrice != null)`), sehingga nilai lama tetap tersimpan. Untuk `grabPrice` gunakan pengiriman eksplisit:

```dart
body['branchId'] = _branchId;
body['isAvailable'] = product.isAvailable;
body['branchPrice'] = product.branchPrice;   // kirim null bila dikosongkan
body['grabPrice']   = product.grabPrice;     // kirim null bila dikosongkan
```

Sisi server sudah diwajibkan memakai semantik "absen = jangan ubah" pada Fase 1.4, jadi `null` eksplisit = hapus nilai, absen = pertahankan nilai. Kedua sisi harus konsisten, kalau tidak pengosongan field akan diam-diam gagal.

Catatan: `lib/screens/product_form_screen.dart` **tidak direferensikan di mana pun** (dead code, dikonfirmasi lewat grep ke seluruh `lib/`). Jangan dijadikan target perubahan; sentuh hanya `product_management_screen.dart`.

### Fase 7 — Tampilan riwayat & shift

| # | Aksi | File |
|---|---|---|
| 7.1 | `order_detail_panel` & `history_screen` otomatis menampilkan harga Grab karena membaca `items[].price` dari order — verifikasi setelah Fase 2 | `lib/screens/widgets/order_detail_panel.dart`, `lib/screens/history_screen.dart` |
| 7.2 | `close_shift_screen` `totalGrab` kini berisi omzet harga Grab (bukan harga POS) — cukup verifikasi label, tidak perlu perubahan kode | `lib/screens/close_shift_screen.dart` |
| 7.3 | Opsional: label `totalGrab` diubah menjadi "Grab (bruto)" agar jelas tidak neto komisi | sama |

### Fase 8 — Test

**Web (Jest)**
- `lib/orderPricing` dengan `pricingMode: 'GRAB'`: harga dari `grabPrice`; fallback ke `branchPrice`; fallback ke `price`; `priceSource` benar.
- `POST /api/cash-order` GRAB: `totalAmount` client ditamper → tetap nilai server.
- Idempotensi: `clientTransactionId` sama → satu order.
- `PUT /api/admin/products`: body tanpa `grabPrice` **tidak** mengubah nilai; body `grabPrice: null` mengosongkan.
- `POST`/`PUT /api/admin/products`: `grabPrice` tersimpan dan terbaca kembali lewat GET.

**Client (Dart)**
- Unit: `resolveUnitPrice` (harga Grab ada / null / `branchPrice` null) dan `resolveSubtotal`.
- Unit: parse field Harga Grab — kosong → `null`, `"30000"` → `30000`, non-numerik → ditolak.
- Widget: field **"Harga Grab / Online"** tampil di seksi Informasi Produk, terisi saat produk punya `grabPrice`, kosong saat `null`.
- Widget: dialog GRAB menampilkan badge fallback, checkbox wajib, total memakai harga Grab.
- Widget: chip DINE IN / TAKE AWAY nonaktif selama dialog GRAB, dan nilai lama `_orderType` kembali setelah dialog dibatalkan.
- Regresi: alur CASH dan QRIS tidak berubah.

### Fase 9 — Dokumentasi & rollout

| # | Aksi |
|---|---|
| 9.1 | Tambah bagian "Harga Grab" di `Docs/` (alur, fallback, struktur payload) |
| 9.2 | Perbarui `Docs/ANALISA_CARA_KERJA_CLIENT_POS.md` §4.5 agar tidak lagi menyebut "uang diterima = total POS" |
| 9.3 | Catat celah CASH (client `totalAmount` dipercaya) sebagai risiko terpisah |
| 9.4 | Urutan deploy: migrasi DB → API web → client. Client versi lama tetap jalan (server menerima payload tanpa `pricingMode` sebagai GRAB harga POS) |

---

## 4. Ringkasan File yang Disentuh

### Client (`tiknol-mobile-flutter`)
- `lib/models/product.dart` — field `grabPrice`
- `lib/core/pricing.dart` — **baru**, resolver harga
- `lib/screens/widgets/cart_panel.dart` — dialog, checkout GRAB, sukses, indikator fallback
- `lib/services/order_service.dart` — `pricingMode`, payload GRAB
- `lib/services/receipt_service.dart` — harga per baris
- `lib/services/product_service.dart` — kirim/`null`-kan `grabPrice`
- `lib/screens/product_management_screen.dart` — field & badge harga Grab
- `test/…` — unit + widget test

### Web (`tiknol-reserve-web`)
- `prisma/schema.prisma` + migrasi baru
- `lib/orderPricing.ts` — `pricingMode` & `priceSource`
- `app/api/cash-order/route.ts` — harga otoritatif GRAB, items resolved, idempotensi
- `app/api/admin/products/route.ts` — `grabPrice` GET/POST/PUT
- `app/api/products/route.ts` — `grabPrice` publik
- `__tests__/…` — test baru

### Tidak disentuh
- `lib/models/cart_item.dart`, `lib/providers/cart_provider.dart` (cart tetap harga POS)
- `lib/screens/product_form_screen.dart` (dead code)
- `paymentType` tetap `'GRAB'` — tidak ada platform lain di fase ini

---

## 5. Perilaku Setelah Perubahan

| Kondisi | Harga dipakai | Penanda UI | Data order |
|---|---|---|---|
| `grabPrice` terisi | `grabPrice` | tidak ada peringatan | `priceSource: 'GRAB'` |
| `grabPrice` null, `branchPrice` ada | `branchPrice` | badge + checkbox wajib | `priceSource: 'POS_FALLBACK'` |
| `grabPrice` null, `branchPrice` null | `price` (base) | badge + checkbox wajib | `priceSource: 'POS_FALLBACK'` |
| `grabPrice` = 0 | **ditolak** di form & API | pesan validasi | — |
| Total setelah diskon = 0 | ditolak | pesan "Total tidak boleh 0" | — |

---

## 6. Risiko & Mitigasi

| # | Risiko | Mitigasi |
|---|---|---|
| G1 | Semua produk awal tanpa `grabPrice` → seluruh omzet Grab memakai harga POS | Badge "Grab −" di daftar produk + banner fallback di checkout + laporan audit item yang belum diisi |
| G2 | Harga Grab tidak sinkron setelah admin mengubah harga POS | `grabPrice` independen; perubahan harga POS tidak menyentuh `grabPrice` |
| G3 | Client usang menampilkan total berbeda dari server | Dialog sukses & struk memakai nilai respons server |
| G4 | `PUT` menghapus harga karena field absen (bug lama) | Semantik "absen = jangan ubah" + test regresi |
| G5 | Voucher persen dihitung dari subtotal POS | Voucher divalidasi & dihitung dari subtotal Grab di kedua sisi |
| G6 | Retry setelah timeout membuat order ganda | `clientTransactionId` per dialog + idempotensi di `/api/cash-order` |
| G7 | Harga Grab lebih murah dari harga POS tanpa sadar | Peringatan lunak di form (tidak memblokir) |
| G8 | Omzet Grab tercampur sebagai bruto pada laporan | Label "Grab (bruto)"; komisi platform di luar cakupan fase ini |

---

## 7. Kriteria Selesai

1. Admin dapat mengisi harga Grab per produk per cabang; nilai tersimpan dan terbaca kembali.
2. Checkout GRAB memakai harga Grab; total di dialog = total di struk = total di riwayat = total di DB.
3. Item tanpa harga Grab memakai fallback, terkunci di balik checkbox konfirmasi, dan tertandai `POS_FALLBACK` di `items` order.
4. Tampering `totalAmount`/`items[].price` dari client tidak berpengaruh pada order GRAB.
5. Retry dengan `clientTransactionId` sama tidak membuat order kedua.
6. Alur CASH dan QRIS tidak berubah perilakunya.
7. `flutter analyze` bersih; test baru & lama untuk area yang disentuh hijau.

---

## 8. Keputusan Final

Semua keputusan sudah diambil. Tidak ada lagi pertanyaan terbuka.

| # | Pertanyaan | Keputusan |
|---|---|---|
| 1 | Resolusi harga Grab | **`grabPrice ?? branchPrice ?? price`** — fallback ke harga POS cabang |
| 2 | Checkbox konfirmasi | **Wajib** saat ada minimal satu item memakai fallback. Tombol "Catat Order" nonaktif sampai dicentang |
| 3 | `orderType` untuk GRAB | **Dipaksa `TAKE_AWAY`** dan chip DINE IN / TAKE AWAY **dikunci** selama checkout GRAB |
| 4 | Auto-print struk GRAB | **Tetap otomatis** — tidak ada perubahan pada `_hasAutoPrinted` di `_showSuccessDialog` |
| 5 | Cakupan server otoritatif | **GRAB saja** pada fase ini. CASH/QRIS tidak disentuh; celah CASH dicatat terpisah |

Dampak keputusan ini ke fase kerja:

- **Keputusan 1** → `lib/core/pricing.dart` memakai rantai tiga tingkat; kolom `grabPrice` di `ProductBranch` boleh `null`.
- **Keputusan 2** → Fase 4.4 wajib: state checkbox di dalam dialog, `ElevatedButton.onPressed = null` selama `hasFallback && !acknowledged`.
- **Keputusan 3** → Fase 4 tambahan: `_orderType` di-set `'TAKE_AWAY'` saat tombol GRAB ditekan; `_orderTypeChip` menerima flag `enabled` sehingga chip nonaktif selama dialog GRAB terbuka. Perlu diperhatikan: `_orderType` adalah state milik `_CartPanelState`, jadi penguncian harus menyimpan nilai lama dan merestorenya bila kasir membatalkan dialog.
- **Keputusan 4** → tidak ada perubahan pada Fase 5 bagian auto-print; struk GRAB tetap tercetak otomatis.
- **Keputusan 5** → `lib/orderPricing.ts` menerima `pricingMode` opsional; bila bukan `'GRAB'`, perilaku lama dipertahankan persis.

---

## 9. Glosarium

Istilah-istilah yang dipakai di dokumen ini, dengan contoh konkret.

### 9.1 Fallback

Harga cadangan yang dipakai bila `grabPrice` belum diisi. Bukan error, bukan nol.

| Kondisi produk | Harga dipakai |
|---|---|
| `grabPrice` = 30.000 | **30.000** (harga Grab asli) |
| `grabPrice` = null, `branchPrice` = 27.000 | **27.000** ← fallback |
| `grabPrice` = null, `branchPrice` = null, `price` = 25.000 | **25.000** ← fallback |

Rantai lengkap: `grabPrice ?? branchPrice ?? price`.

Tujuan: transaksi tetap bisa dicatat walau admin belum mengisi harga Grab, tanpa diam-diam mencatat 0 rupiah.

### 9.2 Checkbox konfirmasi

Kotak centang di dialog GRAB yang **hanya muncul bila ada minimal satu item memakai fallback**.

- Tombol "Catat Order" **nonaktif** selama kotak belum dicentang.
- Tujuannya: kasir sadar harga item tersebut bukan harga Grab, dan kejadiannya tercatat (server menandai `priceSource: 'POS_FALLBACK'`).
- Bila semua item punya `grabPrice`, checkbox **tidak muncul** dan tombol langsung aktif.

### 9.3 Dikunci (orderType)

Chip **DINE IN / TAKE AWAY** saat ini bisa dipilih bebas. "Dikunci" berarti: begitu checkout GRAB dimulai, `orderType` di-set otomatis (`TAKE_AWAY`) dan kedua chip dibuat **tidak bisa diklik** selama proses itu, supaya order platform tidak tersimpan sebagai `DINE_IN`.

Alternatifnya: tetap bebas (perilaku sekarang), dengan konsekuensi data tipe order bisa kotor.

### 9.4 Harga otoritatif

Server yang menentukan harga, bukan client.

```
Sekarang  : client kirim { totalAmount: 25000, items: [{price: 25000}] }
            server percaya begitu saja

Otoritatif: client kirim { items: [{id, qty}], pricingMode: 'GRAB' }
            server ambil harga dari DB, hitung sendiri, simpan, kembalikan
            client memakai angka server untuk dialog & struk
```

Tujuan: harga di dialog = struk = riwayat = database, dan harga palsu dari client tidak berpengaruh.

### 9.5 Bruto vs neto (konteks laporan)

- **Bruto** = harga yang dibayar pelanggan di aplikasi Grab (yang dicatat sistem ini).
- **Neto** = uang yang benar-benar cair ke resto setelah komisi platform dipotong — **di luar cakupan** rencana ini, karena tidak ada data komisi di sistem.

---

## 10. Ringkasan Keputusan

| # | Pertanyaan | Status |
|---|---|---|
| 1 | Fallback = `grabPrice ?? branchPrice ?? price` | **DIPUTUSKAN: ya** |
| 2 | Checkbox wajib saat ada fallback | **DIPUTUSKAN: ya, wajib** |
| 3 | `orderType` GRAB dipaksa `TAKE_AWAY` + chip dikunci | **DIPUTUSKAN: ya** |
| 4 | Auto-print struk GRAB | **DIPUTUSKAN: tetap otomatis** |
| 5 | Cakupan server: GRAB saja | **DIPUTUSKAN: GRAB saja** |

Semua keputusan final. Rencana siap dieksekusi tanpa pertanyaan terbuka.

---

## 11. Lokasi Backend

Backend aplikasi ini berada di **repo terpisah**, bukan di dalam `tiknol-mobile-flutter`.

| Item | Nilai |
|---|---|
| Path | `/Users/macbooksale/Work/Projects/tiknol-reserve-web` |
| Sibling dari | `tiknol-mobile-flutter` (keduanya di bawah `~/Work/Projects/`) |
| Framework | Next.js (App Router) + Prisma ORM |
| Database | PostgreSQL (`prisma/schema.prisma`) |
| Branch | `main` |
| Commit saat perencanaan | `4e22737` — `fix(api): fix product update image handling and prevent GET cache` |
| Test runner | Jest (`npm test` → `jest --coverage --forceExit`) |

### 11.1 File backend yang disentuh rencana ini

| File | Peran | Fase |
|---|---|---|
| `prisma/schema.prisma` | Tambah `grabPrice Int?` pada `model ProductBranch` (baris ~65–80) | 0 |
| `prisma/migrations/<ts>_add_grab_price/` | Migrasi baru | 0 |
| `app/api/admin/products/route.ts` | GET/POST/PUT `grabPrice` (admin menu) | 1 |
| `app/api/products/route.ts` | GET publik, sertakan `grabPrice` | 1 |
| `lib/orderPricing.ts` | `pricingMode` + `priceSource` per baris | 2 |
| `app/api/cash-order/route.ts` | Harga otoritatif GRAB + idempotensi | 2 |
| `__tests__/integration/` | Test GRAB pricing | 8 |

### 11.2 File backend yang **tidak** disentuh

| File | Alasan |
|---|---|
| `app/api/tokenizer/route.ts` | Alur QRIS, di luar cakupan (keputusan 5) |
| `app/api/shift/[id]/summary/route.ts` | Sudah mengagregasi `totalGrab` dari `totalAmount` — otomatis ikut benar |
| `lib/fees.ts` | Fee hanya untuk QRIS/GOPAY; GRAB tidak dikenakan fee |
| `app/api/admin/pos-history/route.ts` | Hanya membaca; filter `paymentType` sudah mendukung `GRAB` |

### 11.3 Cara menjalankan

```bash
# Backend
cd ~/Work/Projects/tiknol-reserve-web
npx prisma migrate dev --name add_grab_price   # Fase 0
npx prisma generate
npm test                                        # test spesifik:
npx jest __tests__/integration/grab-pricing.test.ts
npm run dev                                     # dev server :3000

# Client
cd ~/Work/Projects/tiknol-mobile-flutter
flutter analyze
flutter test
```

### 11.4 Catatan kondisi backend saat perencanaan

- `git status` kotor pada 8 file (mayoritas `graphify-out/`, `Caddyfile`, `public/sw.js`) — **bukan** perubahan dari analisa ini.
- `__tests__/integration/pv3-pricing-tampering.test.ts` **3/3 gagal** saat dijalankan. Artinya klaim harga otoritatif di dokumen keamanan belum tegak untuk CASH maupun QRIS. Rencana ini **tidak** memperbaikinya (keputusan 5), tetapi test tersebut akan tetap merah setelah implementasi — jangan dianggap regresi dari pekerjaan ini.
- `lib/orderPricing.ts` sudah ada tetapi **hanya dipakai `app/api/vouchers/validate/route.ts`**. `cash-order` dan `tokenizer` masih memakai harga dari client. Inilah yang membuat Fase 2 punya nilai nyata, bukan sekadar penambahan kode.

---

## 12. Catatan Pelaksanaan

Bagian ini mencatat apa yang **berbeda** dari rencana di atas, supaya dokumen tetap bisa dipakai sebagai rujukan tanpa menyesatkan.

### 12.1 Penyesuaian saat eksekusi

| Hal | Rencana | Kenyataan |
|---|---|---|
| Migrasi | `prisma migrate dev --name add_grab_price` | Gagal di shell non-interaktif. `migration.sql` ditulis manual di `prisma/migrations/20261125000000_add_grab_price/`, lalu `prisma migrate deploy`. |
| Field `price` di baris item | Tidak dibahas | **Wajib dipertahankan.** Riwayat POS Flutter (`order_detail_panel.dart:379,581`), halaman tiket web, dan laporan omzet membaca `items[].price`, bukan `unitPrice`. Server menulis keduanya dengan nilai sama. |
| Nama varian | Tidak dibahas | Resolver server menimpa `name` dengan nama produk dasar. Order GRAB menggabungkan hasil resolver per indeks dengan `name` kiriman client agar "Kopi Susu (ICE)" tidak hilang. |
| Idempotensi | Tidak dibahas | Ditambahkan: pre-check `clientTransactionId` + penanganan `P2002` (balapan dua request bersamaan). |
| Warna tombol GRAB | Pakai `AppColors.grab` | `AppColors.grab` (2,7:1 terhadap putih) gagal WCAG AA. Dipakai `grabDeep` (5,4:1) untuk latar berteks putih, dan `warning` (`#8A5200`) untuk teks peringatan. |
| Test web | `__tests__/integration/grab-pricing.test.ts` | Diletakkan di `__tests__/unit/` dan dijalankan via `npx jest __tests__/unit`. Suite `integration` yang menyentuh `@/lib/session` gagal karena `jose` (ESM) tidak ditransform Jest — kondisi ini sudah ada sebelum pekerjaan ini. Test `cash-order-grab.test.ts` memock `@/lib/session` langsung untuk menghindarinya. |

### 12.2 Hasil verifikasi

| Pemeriksaan | Sebelum | Sesudah |
|---|---|---|
| `flutter analyze` | 11 info (3 lint + 8 `use_build_context`) | 11 info, sama persis |
| `flutter test` | 111 lulus / 15 gagal | 142 lulus / 15 gagal (31 test baru) |
| Web `npx tsc --noEmit` | tanpa error di file terkait | sama (error `.next/types` super-admin sudah ada) |
| Web `npm run lint` | 485 masalah / 238 error | byte-identik |
| Web `npm test` | 9 suite gagal / 87 lulus / 4 test gagal | identik |
| Web `npx jest __tests__/unit` | — | 7 suite, 81 test, semua lulus |

### 12.3 Fase 7 — apa yang sebenarnya dikerjakan

Rencana menyebut "cek label `totalGrab`". Hasil pemeriksaan: label di tutup shift **sudah** "Omzet Grab / Online" dan akurat — tidak diubah. Yang ditambahkan sebagai gantinya:

- Penanda "Harga Grab belum diatur · ditagih harga POS" di `order_detail_panel.dart` untuk baris ber-`priceSource: 'POS_FALLBACK'`. Tanpa ini, omzet Grab yang lebih kecil tidak bisa ditelusuri.
- Reprint struk dari riwayat kini meneruskan `unitPrices` dan `fallbackItemCount`, supaya struk ulang tidak jatuh kembali ke harga dasar produk.

### 12.4 Yang belum dikerjakan

- `tokenizer` (jalur QRIS) masih memakai harga kiriman client. Selaras dengan keputusan 5 di §8.
- Tidak ada harga khusus platform selain Grab (GoFood, ShopeeFood).
- Tidak ada jejak audit perubahan harga Grab (siapa mengubah, kapan).

