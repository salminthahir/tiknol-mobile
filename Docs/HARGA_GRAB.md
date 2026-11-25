# Harga Grab / Online per Produk

**Dibuat:** Rabu, 25 November 2026
**Status:** Sudah diimplementasikan
**Repo terlibat:** `tiknol-mobile-flutter` (client) + `tiknol-reserve-web` (API/DB)

---

## 1. Kenapa Ini Ada

Sebelum perubahan ini, tombol **GRAB** hanya mencatat order memakai **harga POS**. Harga yang benar-benar dibayar pelanggan di aplikasi Grab berbeda — platform menaikkan harga untuk menutup komisi. Dua akibatnya:

1. **Omzet Grab tercatat lebih kecil** dari uang yang benar-benar masuk.
2. Tidak ada tempat menyimpan harga Grab per menu.

Sekarang setiap produk punya **harga Grab** sendiri, dan checkout GRAB memakai harga itu.

---

## 2. Mengisi Harga Grab

Buka **Produk** → pilih produk → bagian **Informasi Produk** → field **Harga Grab / Online (opsional)**.

| Isi field | Artinya |
|---|---|
| Angka, mis. `30000` | Harga Grab produk ini. Checkout GRAB menagih angka ini. |
| Dikosongkan | Belum diatur. Checkout GRAB memakai **harga POS** dan meminta konfirmasi kasir. |
| `0` atau bukan angka | Ditolak. "Belum diatur" diwakili kosong, bukan nol — supaya `0` tidak ambigu dengan "gratis". |

Harga Grab boleh **lebih murah** dari harga POS (misal sedang promo platform), tapi akan muncul peringatan karena omzet Grab jadi lebih kecil dari harga POS.

Di daftar produk, setiap item menampilkan statusnya:

- **`Grab Rp 30.000`** (hijau gelap) — sudah diatur.
- **`Grab belum diatur`** (oranye) — masih memakai fallback, perlu diisi.

---

## 3. Apa yang Terjadi Saat Checkout GRAB

1. **Harga dari server, bukan dari perangkat.** Client hanya mengirim id produk, nama varian, dan qty. Server membaca harga dari database dan mengembalikan harga final. Angka di dialog, struk, dan database pasti sama.
2. **Voucher dinilai terhadap harga Grab**, bukan harga POS. Diskon persen dan minimum purchase jadi benar.
3. **Tipe order dipaksa TAKE AWAY.** Chip DINE IN / TAKE AWAY dikunci selama dialog terbuka; pilihan sebelumnya dipulihkan bila kasir membatalkan.
4. **Order tidak bisa tercatat dua kali.** Setiap checkout punya `clientTransactionId`; retry setelah timeout mengembalikan order yang sudah ada.
5. **Kas fisik tidak terpengaruh.** Order Grab tidak masuk `cash_ledger` dan tidak mengubah kas harapan.
6. **Struk menampilkan harga Grab per baris**, bukan harga POS.

---

## 4. Kalau Harga Grab Belum Diatur

Checkout **tetap bisa jalan**. Yang tidak boleh terjadi adalah fallback yang senyap, jadi kondisi itu ditandai di lima tempat:

| Tempat | Tanda |
|---|---|
| Panel cart | Banner oranye di atas tombol GRAB: "N item belum punya harga Grab dan akan ditagih memakai harga POS." |
| Dialog konfirmasi | Keterangan di bawah baris item + kotak peringatan + **checkbox wajib** "Saya mengerti dan ingin tetap mencatat order ini". Tombol **Catat Order** terkunci sebelum dicentang. |
| Data order | Setiap baris diberi `priceSource: 'POS_FALLBACK'` (baris normal `'GRAB'`). |
| Struk | Baris "N item tanpa harga Grab". |
| Riwayat order | Label "Harga Grab belum diatur · ditagih harga POS" di bawah nama item. |
| Dialog sukses | "N item memakai harga POS karena harga Grab belum diatur". |

Jadi bila omzet Grab terlihat lebih kecil, penyebabnya bisa ditelusuri dari order-nya.

---

## 5. Dari Sisi API

### `GET /api/admin/products?branchId=...`

Field `grabPrice` ikut dikembalikan per cabang (juga `branchPrice` di top-level).

### `PUT /api/admin/products`

Semantik tiga keadaan, karena `undefined` dan `null` berbeda arti:

| Isi body | Efek |
|---|---|
| Field tidak dikirim | Nilai lama dipertahankan |
| `"grabPrice": null` atau `""` | Nilai dihapus (kembali ke fallback) |
| `"grabPrice": 30000` | Nilai disimpan |

Nilai `< 1` mengembalikan **400**. Ini juga memperbaiki bug lama: mengosongkan harga di form tidak pernah sampai ke server karena client hanya menyertakan field bila tidak null.

### `POST /api/cash-order` dengan `pricingMode: 'GRAB'`

- `totalAmount`, `subtotal`, `discountAmount`, dan `items[].price` dari client **diabaikan**.
- Harga dihitung di `lib/orderPricing.ts` dengan rantai `grabPrice -> branchPrice -> Product.price`.
- Respons berisi `items[]` (dengan `unitPrice`, `price`, `lineTotal`, `priceSource`), `subtotal`, `discountAmount`, `totalAmount`, dan `fallbackItemCount`.
- `orderType` dipaksa `TAKE_AWAY`; `totalAmount <= 0` ditolak.
- Baris `items[]` menyimpan **`price` dan `unitPrice` dengan nilai sama** karena pembaca lama (riwayat POS Flutter, halaman tiket, laporan omzet) membaca `items[].price`.
- Nama varian kiriman client (`displayName`, mis. "Kopi Susu (ICE)") dipertahankan.

### `POST /api/vouchers/validate`

Menerima `pricingMode`; bila `'GRAB'`, subtotal untuk minimum purchase dan diskon dihitung dari harga Grab.

---

## 6. Urutan Deploy

Perubahan bergantung satu sama lain, jadi urutannya penting:

1. **Database** — migration `20261125000000_add_grab_price` menambah kolom `ProductBranch.grabPrice` (`INTEGER`, nullable).
2. **Web API** — endpoint produk + `cash-order` + `vouchers/validate`.
3. **Client Flutter** — field di tab Produk + alur checkout GRAB.

Client lama yang belum mengirim `pricingMode` tetap dilayani dengan harga POS, sehingga web bisa dinaikkan lebih dulu tanpa memutus kasir. Urutan sebaliknya (client dulu) akan membuat checkout GRAB gagal.

---

## 7. Cakupan & Batasan

| Sudah | Belum |
|---|---|
| Harga Grab per produk per cabang | Harga khusus platform lain (GoFood, ShopeeFood) |
| Checkout GRAB memakai harga server | CASH/QRIS masih memakai total kiriman client (celah PV-3) |
| Voucher GRAB dinilai dari harga Grab | Riwayat harga Grab (audit perubahan siapa/kapan) |
| Fallback selalu terlihat | Peringatan otomatis bila banyak produk belum diisi harga Grab |

---

## 8. Test

Klien:

- `test/unit/product/grab_pricing_test.dart` — rantai harga, penandaan fallback, parsing respons server.
- `test/unit/product/product_grab_price_parsing_test.dart` — parsing field `grabPrice` dan input form.
- `test/widget/cart/cart_panel_grab_test.dart` — dialog GRAB: harga per baris, peringatan fallback, checkbox wajib, tipe order.

Web:

- `__tests__/unit/grab-pricing.test.ts` — resolver harga server.
- `__tests__/unit/admin-products-grab-price.test.ts` — semantik absent/null/angka pada PUT/POST.
- `__tests__/unit/cash-order-grab.test.ts` — harga otoritatif, anti-tamper, idempotensi, jalur CASH tidak berubah.

Jalankan: `flutter test` (klien), `npx jest __tests__/unit` (web).

---

## Lihat Juga

- `Docs/plan/grab-pricing-checkout-plan.md` — rencana lengkap 11 bagian.
- `Docs/ANALISA_CARA_KERJA_CLIENT_POS.md` §4.5 — jalur GRAB dari sisi alur runtime.
- `Docs/PAYMENT_SECURITY_IMPLEMENTATION.md` — konteks PV-3 (harga otoritatif server).
