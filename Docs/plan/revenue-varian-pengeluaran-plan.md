# Rencana: Harga Varian M/L, Revenue Cabang, dan Pengeluaran Harian

**Status**: Final, siap dieksekusi  
**Dibuat**: 2026-12-18  
**Project**: `tiknol-mobile-flutter` (client) + `tiknol-reserve-web` (backend)  
**Tujuan**: menutup tiga kebutuhan operasional tanpa menambah arsitektur baru:

1. Varian ukuran **M/L** punya harga sendiri per cabang dan harga itu benar-benar dipakai di POS, cart, struk, CASH, QRIS, dan Grab.
2. **Revenue cabang** bisa dilihat dari aplikasi.
3. **Pengeluaran kas harian** (galon, es batu, operasional) tercatat, mengurangi kas shift, dan mengurangi laba di laporan revenue.

---

## 1. Ringkasan Temuan Baseline

### 1.1 Varian sudah ada, tetapi belum punya harga

| Lokasi | Kondisi sekarang |
|---|---|
| `lib/models/product.dart` | `CustomizationOptions` hanya menyimpan `temps` dan `sizes`. Tidak ada harga per ukuran. |
| `lib/screens/product_management_screen.dart` | Form sudah punya toggle `M` dan `L`, tetapi hanya menyimpan nama ukuran. Tidak ada input harga. |
| `lib/screens/product_form_screen.dart` | Form lama dengan `REGULAR/MEDIUM/LARGE`. **File ini tidak dipakai router mana pun** (dead code). |
| `lib/screens/pos_screen.dart` | Bottom sheet kustomisasi menampilkan `product.price` untuk semua ukuran. |
| `lib/models/cart_item.dart` | `subtotal => product.price * qty`; ukuran tidak memengaruhi harga. |
| `lib/core/pricing.dart` | `resolveUnitPrice()` hanya menerima produk dan mode, tidak menerima ukuran. |
| `lib/screens/widgets/cart_panel.dart` | `PricedLine` dipetakan dengan `productId` sebagai key. Dua varian produk yang sama akan saling menimpa harga. |
| `lib/services/order_service.dart` | Item order mengirim `price: item.product.price`; ukuran hanya ada di `name`. |
| Backend `app/api/cash-order/route.ts` | Jalur CASH masih memakai harga dan total dari client. Jalur GRAB sudah server-authoritative. |
| Backend `app/api/tokenizer/route.ts` | QRIS menghitung total dari `items[].price` kiriman client. |
| Backend `lib/orderPricing.ts` | Resolver harga sudah ada dan sudah dipakai GRAB, tetapi belum mengenal ukuran dan belum dipakai untuk POS/QRIS. |

**Kesimpulan**: data ukuran sudah sampai ke cart dan struk, tetapi tidak pernah sampai ke perhitungan uang. Ini akar masalahnya.

### 1.2 Revenue sudah tersedia di backend, belum ada di aplikasi

- Endpoint `GET /api/admin/revenue` sudah ada di `tiknol-reserve-web/app/api/admin/revenue/route.ts`.
- Endpoint mengembalikan `summary`, `chartData`, `paymentMethods`, `topProducts`, `recentTransactions`, `branchBreakdown`.
- Endpoint dilindungi `requireMinRole(session, 'MANAGER')`, jadi hanya MANAGER/ADMIN. Rencana ini membukanya untuk semua role dengan scoping cabang dari sesi.
- Aplikasi Flutter belum punya service, model, provider, screen, route, atau nav item untuk revenue.

### 1.3 Pengeluaran kas sudah mengurangi kas, tetapi belum "terhubung"

- `CashLedger` sudah punya tipe `CASH_OUT` dan `CASH_IN_OTHER`.
- `lib/shiftCash.ts` sudah mengurangi `expectedCash` saat ada `CASH_OUT`. Secara kas, pengeluaran sudah benar.
- **Tetapi `ManualCashEntryDialog` tidak dipanggil dari layar mana pun.** Kasir tidak punya jalan untuk mencatat pengeluaran dari aplikasi.
- Belum ada kategori pengeluaran; semua `CASH_OUT` hanya punya catatan bebas.
- `GET /api/admin/revenue` tidak membaca `CashLedger`, jadi laba tidak dikurangi pengeluaran.
- `GET /api/shift/[id]/summary` hanya menghitung omzet, tidak menghitung pengeluaran.
- Status order yang dihitung shift (`PAID`, `COMPLETED`) berbeda dari revenue (`PAID`, `PREPARING`, `READY`, `COMPLETED`). Order yang sudah masuk dapur bisa hilang dari rekap shift.

---

## 2. Keputusan Desain (agar tidak overengineering)

| Keputusan | Pilihan | Alasan |
|---|---|---|
| Sumber harga varian | `ProductBranch.sizePrices` dan `ProductBranch.grabSizePrices` berupa JSON | Harga harus berbeda per cabang; `customizationOptions` tetap hanya mendefinisikan ukuran yang tersedia. |
| Bentuk harga varian | **Harga absolut per ukuran per cabang**, bukan tambahan | Sesuai kebutuhan "harganya dimasukkan"; tidak ada perhitungan delta yang membingungkan. |
| Harga varian per cabang | **Wajib per cabang** | Contoh: Ternate punya harga POS/Grab sendiri, cabang lain tidak terpengaruh. |
| Harga Grab varian | **Wajib diisi untuk setiap ukuran** saat varian aktif | Harga Grab platform memang berbeda per ukuran dan per cabang; untuk data baru tidak boleh fallback diam-diam ke harga POS. |
| Sumber pengeluaran | **Pakai `CashLedger` yang sudah ada**, tambah kategori | Tidak membuat buku kas kedua. Kas shift dan laporan otomatis konsisten. |
| Kategori pengeluaran | 3 kategori tetap: `BAHAN_BAKU`, `OPERASIONAL`, `LAINNYA` | Cukup untuk galon/es batu/gas; tidak perlu master data kategori. |
| Pengeluaran non-tunai | Di luar scope | Flow saat ini berbasis kas shift. |
| Laba | `omzet neto - pengeluaran` | Bukan "uang di laci". Uang di laci tetap `expectedCash`. |
| Pengeluaran melebihi kas | **Diizinkan dengan peringatan** di client dan server | Kas bisa saja diisi di luar sistem; kasir tetap diberi peringatan jelas sebelum menyimpan. |
| Akses Revenue | **Semua role**, tetap terikat cabang masing-masing | Tidak ada lagi guard MANAGER; backend wajib memaksa `session.branchId` agar STAFF tidak bisa melihat cabang lain. |
| Branch switcher | **Ada, hanya untuk `isGlobalAccess`** | User global bisa memilih cabang laporan tanpa logout. Bersifat read-only; transaksi tetap memakai cabang sesi. |
| Chart | Satu grafik batang harian sederhana, tanpa library baru | Data `chartData` sudah tersedia. |
| Offline | Tetap tidak ada | Konsisten dengan arsitektur sekarang. |

### 2.1 Definisi angka yang dipakai

```
Omzet bruto        = total order berstatus PAID/PREPARING/READY/COMPLETED
Fee QRIS           = 0,7% dari order QRIS (lib/fees.ts)
Omzet neto         = omzet bruto - fee QRIS
Pengeluaran        = total CASH_OUT pada rentang tanggal
Laba operasional   = omzet neto - pengeluaran
Kas sistem         = modal awal + penjualan cash + kas masuk lain
                     - kembalian - kas keluar
```

Grab tidak dikenakan fee di aplikasi ini. Komisi platform Grab tidak dihitung dan harus disebut sebagai keterbatasan, bukan diam-diam dianggap nol.

---

## 3. Workstream A — Harga Varian M/L

### 3.1 Kontrak data

`Product.customizationOptions` tetap mendefinisikan ukuran yang tersedia. **Harga tidak lagi disimpan di Product**, karena harus berbeda per cabang.

`Product.customizationOptions`:

```json
{
  "temps": ["ICE", "HOT"],
  "sizes": ["M", "L"]
}
```

`ProductBranch` menyimpan harga per cabang:

```json
{
  "branchId": "branch_ternate",
  "isAvailable": true,
  "branchPrice": 22000,
  "grabPrice": 27000,
  "sizePrices": {
    "M": 22000,
    "L": 27000
  },
  "grabSizePrices": {
    "M": 28000,
    "L": 33000
  }
}
```

Aturan validasi:

- `sizePrices` dan `grabSizePrices` hanya boleh berisi key yang ada di `Product.customizationOptions.sizes`.
- Jika `hasCustomization = true` dan `sizes` tidak kosong, **setiap** ukuran wajib punya harga di `sizePrices` dan `grabSizePrices`.
- Harga wajib bilangan bulat minimal 1.
- `branchPrice`/`grabPrice` tetap dipakai untuk produk tanpa varian dan sebagai harga dasar.
- `price` global tetap wajib; fungsinya fallback produk lama dan prefill harga M di cabang baru.
- Produk lama yang belum punya `sizePrices` tetap jalan dengan `branchPrice ?? price`, tetapi diberi badge "Harga varian belum diatur" di manajemen produk.

### 3.2 Urutan harga efektif

Semua harga di-resolve dari `ProductBranch` cabang aktif, bukan dari `Product` global.

```
Mode POS:
  sizePrices[ukuran]  ->  branchPrice  ->  price

Mode GRAB:
  grabSizePrices[ukuran]  ->  grabPrice
    ->  sizePrices[ukuran]  ->  branchPrice  ->  price
```

Catatan:

- Jika ukuran dipilih, harga POS memakai `sizePrices[ukuran]` milik cabang itu.
- Harga Grab varian memakai `grabSizePrices[ukuran]` milik cabang itu. Hanya produk lama yang belum disimpan ulang boleh kosong; untuk data seperti itu fallback ke rantai di atas dan baris ditandai `POS_FALLBACK` seperti mekanisme Grab sekarang.
- `branchPrice` tidak lagi menjadi override tunggal untuk baris bervarian; nilai per ukuran yang menang.
- `Product.price` tidak boleh dipakai untuk checkout cabang jika `ProductBranch` ada. Ini sudah menjadi pola `branchPrice` sekarang, diperluas ke ukuran.
- Produk dengan dua cabang bisa punya `sizePrices` yang sama atau berbeda; tidak ada saling memengaruhi.

### 3.3 Perubahan Flutter

| File | Perubahan |
|---|---|
| `lib/models/product.dart` | Tambah `Map<String,int> sizePrices` dan `Map<String,int> grabSizePrices` di level produk (hasil flatten `ProductBranch` dari API, seperti `branchPrice`/`grabPrice` sekarang); `CustomizationOptions` tetap hanya `temps`/`sizes`. Helper `int? posPriceForSize(String? size)`, `int? grabPriceForSize(String? size)`, `int get displayPrice`, `bool get hasSizePricing`. |
| `lib/models/cart_item.dart` | `subtotal` memakai `unitPrice`; tambah getter `unitPrice => product.posPriceForSize(selectedSize)`. |
| `lib/core/pricing.dart` | `resolveUnitPrice(product, mode, {String? size})`; `resolveSubtotal()` meneruskan `item.selectedSize`; `PricedLine` tetap membawa `unitPrice`. |
| `lib/providers/cart_provider.dart` | Tidak berubah untuk key (sudah memakai size). `cartTotalProvider` otomatis benar setelah `subtotal` diperbaiki. |
| `lib/screens/product_management_screen.dart` | Tampilkan input harga untuk **setiap ukuran yang aktif**, masing-masing POS dan Grab (M aktif: POS M + Grab M; M/L aktif: empat input). Semua wajib. Prefill dari `branchPrice`/`grabPrice` untuk produk lama. Data disimpan ke `productBranches` cabang aktif. Badge "harga varian belum diatur" di list. |
| `lib/screens/pos_screen.dart` | Kartu produk menampilkan harga POS terendah varian + penanda `M/L`. Bottom sheet menampilkan harga di tiap chip ukuran, header mengikuti ukuran terpilih, tombol menjadi `TAMBAH • Rp X`. |
| `lib/screens/widgets/cart_panel.dart` | Hapus asumsi `product.price`; tampilkan `item.subtotal`. Ganti map `unitPrices[productId]` menjadi lookup **per index baris** agar dua varian tidak bertabrakan. Total CASH/QRIS memakai `cartTotalProvider` yang sudah varian-aware. |
| `lib/services/product_service.dart` | Create: sertakan `sizePrices`/`grabSizePrices` di dalam `productBranches[]` (pola create yang sudah ada). Update: kirim sebagai field top-level sejajar `branchPrice`/`grabPrice` (pola update yang sudah ada). Backend menerima keduanya. |
| `lib/services/order_service.dart` | Kirim `size` dan `temp` per item; kirim `price: item.unitPrice` untuk kompatibilitas. Total tetap dikirim, tetapi server yang menghitung ulang. |
| `lib/services/receipt_service.dart` | Harga baris memakai `item.unitPrice`/`PricedLine` per index, bukan `product.price`. Nama sudah memuat ukuran lewat `displayName`. |
| `lib/screens/widgets/order_detail_panel.dart` | Tidak perlu perubahan format; data `items[].price` dari server sudah berisi harga varian. |

File `lib/screens/product_form_screen.dart` **tidak perlu diubah**. Sebaiknya dihapus pada cleanup terpisah agar tidak ada dua form produk.

### 3.4 Perubahan backend

#### `prisma/schema.prisma`

`ProductBranch` tambah dua kolom JSON:

```prisma
model ProductBranch {
  // field lama tetap
  sizePrices     Json? // { "M": 22000, "L": 27000 } harga POS per cabang
  grabSizePrices Json? // { "M": 28000, "L": 33000 } harga Grab per cabang
}
```

Tidak ada perubahan pada `Product.customizationOptions`. Ukuran tetap global; harga per cabang.

#### `app/api/admin/products/route.ts`

- GET dengan `branchId`: angkat `sizePrices` dan `grabSizePrices` ke top-level produk, seperti `branchPrice`/`grabPrice` sekarang.
- POST/PUT `productBranches[]`: terima dan validasi `sizePrices`/`grabSizePrices`.
- Validasi dilakukan terhadap `customizationOptions.sizes` produk:
  - key harga harus subset dari `sizes`;
  - jika `sizes` tidak kosong, semua ukuran wajib ada di kedua map;
  - nilai harus integer minimal 1.
- `parsePriceField` yang sudah ada bisa dipakai per nilai.
- Saat update, semantik `undefined = pertahankan`, `null = hapus` tetap berlaku untuk kedua map.

#### `lib/orderPricing.ts`

- `ClientOrderItem` tambah `size?: string`, `temp?: string`.
- `priceItemsFromDb()` membaca `branchRecord.sizePrices` dan `branchRecord.grabSizePrices`, bukan `Product.customizationOptions`.
- Validasi ukuran terhadap `product.customizationOptions.sizes`.
- Mode POS: `sizePrices[size]` -> `branchPrice` -> `price`.
- Mode GRAB: `grabSizePrices[size]` -> `grabPrice` -> `sizePrices[size]` -> `branchPrice` -> `price`.
- Jika `size` tidak dikirim untuk produk bervarian, pakai rantai non-varian dan biarkan perilaku lama; client baru selalu mengirim `size`.
- `PricedItem` tetap menyimpan `price` dan `unitPrice` dengan nilai sama agar pembaca lama tidak rusak.

#### `app/api/cash-order/route.ts`

- Jalur POS ikut memakai `calculateOrderPricing()`, bukan hanya GRAB.
- Gabungkan hasil server dengan `name`, `size`, `temp` dari client, seperti pola GRAB sekarang.
- `totalAmount`, `subtotal`, `discountAmount` yang dipakai adalah hasil server.
- Validasi `uangDiterima >= finalTotal` tetap.
- Efek: harga varian per cabang tidak bisa dimanipulasi dari client, dan celah lama "POS percaya harga client" ikut tertutup.

#### `app/api/tokenizer/route.ts`

- Sebelum memanggil Duitku, panggil `calculateOrderPricing()` dengan `pricingMode: 'POS'`.
- Simpan `items`, `subtotal`, `discountAmount`, `totalAmount` hasil server.
- Kirim `amount` hasil server ke Duitku.
- Tanpa ini, QRIS akan menagih harga dasar atau harga cabang lain walau kasir memilih L.

### 3.5 Alur setelah perubahan

```
Pilih produk
  -> pilih ICE/HOT dan M/L (harga terlihat)
  -> cart menyimpan product + size
  -> cart total memakai harga ukuran
  -> checkout CASH/QRIS/Grab mengirim size
  -> server menghitung ulang dari DB
  -> dialog sukses & struk memakai angka server
```

### 3.6 Kompatibilitas data lama

- Produk dengan `sizes` tetapi tanpa `sizePrices`/`grabSizePrices` di cabang tersebut: tetap bisa dijual dengan harga dasar cabang, diberi tanda di manajemen produk.
- Produk lama yang sudah punya `branchPrice`/`grabPrice` tetapi belum punya harga varian: prefill form memakai nilai tersebut untuk setiap ukuran, lalu admin menyesuaikan.
- Produk dengan label lama `REGULAR/MEDIUM/LARGE`: tetap tampil di POS karena POS merender isi `sizes` apa adanya. Form manajemen hanya mengelola `M/L`; sediakan peringatan "produk memakai label ukuran lama" dan minta admin migrasi manual. Jangan auto-rename data.
- Setelah admin menyimpan ulang produk untuk cabang tersebut, validasi baru berlaku di cabang itu saja.

---

## 4. Workstream B — Pengeluaran Harian yang Terhubung ke Laba

### 4.1 Model data

Tetap memakai `CashLedger`. Tambah satu kolom opsional:

```prisma
enum ExpenseCategory {
  BAHAN_BAKU
  OPERASIONAL
  LAINNYA
}

model CashLedger {
  // field lama tetap
  expenseCategory ExpenseCategory?
  @@index([type, createdAt])
}
```

Aturan:

- `CASH_OUT` wajib punya `expenseCategory`.
- `CASH_IN_OTHER` tidak boleh punya `expenseCategory`.
- `MODAL_AWAL`, `SALE_CASH_IN`, `CHANGE_OUT` tidak berubah.
- Data `CASH_OUT` lama yang `null` ditampilkan sebagai `LAINNYA`. Tidak perlu backfill.

### 4.2 Backend

#### `app/api/cash-ledger/route.ts`

- Terima `category` untuk `CASH_OUT`.
- Validasi kategori termasuk tiga nilai di atas.
- Hitung `expectedCash` shift aktif; jika `CASH_OUT` melebihi kas, **tetap simpan** tetapi kembalikan `warning` di response: "Pengeluaran melebihi kas sistem. Periksa kembali catatan kas."
- Client menghitung `expectedCash` lokal dan menampilkan konfirmasi peringatan **sebelum mengirim**; server tetap menyimpan dan mengembalikan `warning` sebagai backstop jika angkanya meleset.
- Tetap idempoten lewat `clientTxnId`.
- `CASH_IN_OTHER` tetap seperti sekarang.

#### `app/api/shift/[id]/summary/route.ts`

- Samakan status order dengan revenue: `PAID`, `PREPARING`, `READY`, `COMPLETED`.
- Tambah agregasi `CASH_OUT` untuk shift tersebut.
- Tambah `totalFee` memakai `calculateFee()` per payment type.
- Response baru:

```json
{
  "totalTransactions": 12,
  "totalOmzet": 450000,
  "totalCash": 300000,
  "totalQris": 100000,
  "totalGrab": 50000,
  "totalFee": 700,
  "totalExpense": 35000,
  "netProfit": 414300
}
```

`netProfit = totalOmzet - totalFee - totalExpense`.

#### `app/api/admin/revenue/route.ts`

- **Hapus guard `requireMinRole('MANAGER')`**; cukup `getVerifiedSession()`, semua role boleh melihat.
- **Paksa cabang dari sesi**:
  - Jika `session.isGlobalAccess = true` dan query `branchId` diisi, pakai cabang itu (validasi cabang ada dan aktif).
  - Selain itu, `branchId = session.branchId`; query `branchId` lain diabaikan.
  - Ini mencegah STAFF mengganti query dan melihat cabang lain.
- Switcher hanya memengaruhi pembacaan; endpoint ini tidak menulis apa pun.
- Ambil `CashLedger` tipe `CASH_OUT` pada rentang tanggal, difilter lewat relasi `shift.branchId`.
- Tambah ke response:

```json
{
  "summary": {
    "grossRevenue": 0,
    "totalFee": 0,
    "netRevenue": 0,
    "totalExpense": 0,
    "netProfit": 0
  },
  "expenses": {
    "total": 0,
    "byCategory": [
      { "category": "BAHAN_BAKU", "total": 0 }
    ],
    "entries": [
      {
        "id": "...",
        "amount": 15000,
        "category": "BAHAN_BAKU",
        "note": "Galon + es batu",
        "createdAt": "2026-12-18T...",
        "cashierName": "..."
      }
    ]
  }
}
```

- `branchBreakdown` boleh ditambah `totalExpense` dan `netProfit`; tidak wajib untuk aplikasi v1.
- Tidak perlu endpoint revenue baru.

#### `app/api/admin/branches/route.ts`

- **GET saat ini tidak punya guard sesi.** Tambahkan `getVerifiedSession()`.
- `isGlobalAccess = true`: kembalikan cabang aktif (minimal `id`, `code`, `name`, `isActive`) untuk mengisi dropdown.
- `isGlobalAccess = false`: kembalikan hanya cabang sesi, agar daftar cabang tidak bocor.
- POST tidak berubah (`SUPER_ADMIN` only).

### 4.3 Flutter

| File | Perubahan |
|---|---|
| `lib/models/cash_ledger_entry.dart` | Tambah `ExpenseCategory? category`; parsing `expenseCategory`; label kategori. |
| `lib/models/shift.dart` | `ShiftSummary` tambah `totalFee`, `totalExpense`, `netProfit`; parsing dengan default 0. |
| `lib/services/shift_service.dart` | Kirim `category` pada `recordManualCash`. |
| `lib/providers/shift_provider.dart` | `recordManualCash` menerima kategori. `refreshExpectedCash` tetap dipanggil setelah sukses. |
| `lib/screens/widgets/manual_cash_entry_dialog.dart` | **Dipakai kembali**. Tambah pilihan kategori (chip), info "Kas sistem saat ini" dan "Sisa setelah pengeluaran", serta peringatan konfirmasi jika nominal melebihi kas sistem. Ganti judul menjadi "Catat Kas / Pengeluaran". |
| `lib/screens/pos_screen.dart` | Tambah tombol ikon dompet "Kas" di header tablet dan phone. Jika tidak ada shift aktif, arahkan ke buka shift. |
| `lib/screens/close_shift_screen.dart` | Tampilkan kartu `Pengeluaran` dan `Laba Shift`; tampilkan kategori di riwayat kas; tambah tombol "Catat Pengeluaran" di tab Rekap. Perbaiki label "Omzet Kas Bersih" menjadi "Kas Bersih" agar tidak tertukar dengan laba. |

### 4.4 Alur pengeluaran

```
Kasir buka shift (modal Rp 200.000)
  -> beli galon/es batu Rp 35.000
  -> tap "Kas" di header POS
  -> pilih kategori BAHAN_BAKU, isi nominal + catatan
  -> simpan
  -> CashLedger CASH_OUT dibuat
  -> expectedCash turun menjadi Rp 165.000
  -> tampil di Rekap Shift
  -> saat tutup shift, selisih dihitung dari kas yang sudah dikurangi pengeluaran
  -> Revenue hari itu: pengeluaran Rp 35.000, laba turun Rp 35.000
```

Yang **tidak** dilakukan:

- Tidak membuat tabel `Expense` terpisah.
- Tidak membuat double-entry accounting.
- Tidak mengurangi stok inventory otomatis dari pengeluaran (itu modul lain).

---

## 5. Workstream C — Revenue Cabang di Aplikasi

### 5.1 Service dan model

**Baru**: `lib/models/revenue.dart`

Field minimum yang dipakai layar:

```dart
class RevenueSummary {
  final int grossRevenue;
  final int totalFee;
  final int netRevenue;
  final int totalExpense;
  final int netProfit;
  final int totalOrders;
  final double avgOrderValue;
}

class RevenueData {
  final RevenueSummary summary;
  final List<RevenueChartPoint> chartData;
  final List<PaymentMethodStat> paymentMethods;
  final List<TopProductStat> topProducts; // opsional ditampilkan
  final List<RevenueExpense> expenses;
}
```

**Baru**: `lib/services/revenue_service.dart`

```dart
GET /api/admin/revenue
  ?branchId=<selectedBranchId ?? auth.branchId>
  &startDate=<yyyy-MM-dd>
  &endDate=<yyyy-MM-dd>
```

`selectedBranchId` hanya diisi jika `auth.isGlobalAccess`; role lain selalu memakai `auth.branchId`.

**Baru**: `lib/providers/revenue_provider.dart`

- `RevenueNotifier` menyimpan `from`, `to`, `selectedBranchId`, `branches`, `data`, `isLoading`, `error`.
- `fetch()`, `setRange()`, `setBranch(String branchId)`, `refresh()`.
- `setBranch` mengosongkan `data`, lalu fetch ulang. Tidak mengubah sesi login.
- Jika `!auth.isGlobalAccess`, `branches` kosong dan `selectedBranchId` selalu `auth.branchId`.
- Tidak memakai family provider per tanggal; cukup satu state seperti `historyProvider`.

**Baru**: `lib/models/branch.dart`

```dart
class BranchOption {
  final String id;
  final String code;
  final String name;
  final bool isActive;
}
```

**Baru**: `lib/services/branch_service.dart` memanggil `GET /api/admin/branches`; hanya dipakai saat `isGlobalAccess`.

**Modifikasi**: `lib/providers/auth_provider.dart`, `lib/services/auth_service.dart`, `lib/core/constants.dart`

- Simpan `isGlobalAccess` dari respons login (`employee.isGlobalAccess`) dan `GET /api/auth/me`.
- Tambah `bool get isGlobalAccess` di `AuthState` dan key storage baru.
- Tanpa ini, layar tidak tahu kapan harus menampilkan switcher.

### 5.2 Layar

**Baru**: `lib/screens/revenue_screen.dart`

Isi layar, dari atas ke bawah:

1. Header: "Revenue Cabang" + pemilih cabang + tombol refresh.
   - Role biasa: hanya nama cabang sesi, tanpa dropdown.
   - `isGlobalAccess`: dropdown berisi cabang aktif dari `GET /api/admin/branches`, default cabang sesi.
2. Filter tanggal: Hari Ini, 7 Hari, Bulan Ini, Custom.
3. Kartu utama: **Omzet Neto**, **Pengeluaran**, **Laba Operasional**.
4. Baris sekunder: Omzet Bruto, Fee QRIS, Jumlah Order, Rata-rata Order.
5. Grafik batang harian sederhana dari `chartData` (tanpa package chart).
6. Breakdown pembayaran: CASH, QRIS, Grab (bruto dan jumlah order).
7. Daftar pengeluaran pada rentang tanggal, dengan kategori dan catatan.
8. Top produk (opsional, maksimal 5 baris).

Aturan tampilan:

- Semua role bisa membuka Revenue; data selalu milik cabang user yang login.
- Tidak ada pesan "khusus manager".
- Jika endpoint mengembalikan 401, arahkan ke login. 403 hanya muncul jika sesi tidak punya cabang.
- Jika `totalExpense = 0`, tetap tampilkan kolom pengeluaran dengan nilai Rp 0 agar laba tidak terlihat "ajaib".
- Jangan menampilkan `branchBreakdown` di v1; switcher sudah cukup untuk memilih satu cabang.
- **Branch switcher** hanya mengubah cabang yang dibaca layar Revenue. Ia tidak mengubah POS, cart, harga, shift, atau kas: semua transaksi tetap memakai `session.branchId` dan server menolak penulisan ke cabang lain. Jadi switcher bersifat read-only untuk laporan.
- Saat cabang diganti: tampilkan loading, kosongkan angka lama, fetch ulang. Jangan menampilkan data cabang sebelumnya sambil menunggu.
- Pilihan cabang tidak mengubah sesi dan tidak perlu login ulang. Default kembali ke cabang sesi saat aplikasi dibuka.
- Jika daftar cabang gagal dimuat, tetap tampilkan cabang sesi dan sembunyikan dropdown; jangan blokir layar.

### 5.3 Navigasi

| File | Perubahan |
|---|---|
| `lib/core/router.dart` | Tambah route `/revenue` di dalam `ShellRoute`; tanpa guard role. |
| `lib/screens/shell_screen.dart` | Tambah nav item "Revenue" dengan ikon grafik untuk semua role. |

Urutan nav yang disarankan:

```
POS
Kitchen (opsional)
History
Revenue        <-- baru, semua role, data per cabang
Printer
Produk
Inventory
Tutup Shift
Profil
Logout
```

Satu tab baru saja. Pengeluaran **tidak** dijadikan tab nav terpisah; input pengeluaran ada di POS/Shift, dan daftarnya ada di dalam Revenue. Ini menghindari nav yang penuh dan dua tempat pencatatan.

---

## 6. Perubahan Kontrak API (Ringkas)

| Endpoint | Perubahan |
|---|---|
| `GET /api/admin/products` | `ProductBranch.sizePrices`/`grabSizePrices` diangkat ke top-level per cabang. |
| `POST/PUT /api/admin/products` | Validasi `sizePrices`/`grabSizePrices` per cabang. |
| `POST /api/cash-order` | `items[].size`/`temp` dibaca; POS & GRAB sama-sama server-authoritative. |
| `POST /api/tokenizer` | Harga per cabang/ukuran dihitung server sebelum Duitku. |
| `POST /api/cash-ledger` | `category` wajib untuk `CASH_OUT`; kelebihan kas hanya menghasilkan `warning`. |
| `GET /api/shift/[id]/summary` | Tambah `totalFee`, `totalExpense`, `netProfit`; status order disamakan. |
| `GET /api/admin/revenue` | Semua role; branch dipaksa dari sesi, kecuali `isGlobalAccess` memilih via query; tambah `summary.totalExpense`, `summary.netProfit`, `expenses`. |
| `GET /api/admin/branches` | Tambah guard sesi; global access mendapat daftar cabang, role lain hanya cabangnya. |
| `GET /api/admin/pos-history` | Tidak berubah. `items[].price` sudah berisi harga varian dari server. |

---

## 7. File Impact Matrix

### Flutter

| File | Aksi |
|---|---|
| `lib/models/product.dart` | Modifikasi |
| `lib/models/cart_item.dart` | Modifikasi |
| `lib/models/cash_ledger_entry.dart` | Modifikasi |
| `lib/models/shift.dart` | Modifikasi |
| `lib/models/revenue.dart` | **Baru** |
| `lib/models/branch.dart` | **Baru** |
| `lib/core/pricing.dart` | Modifikasi |
| `lib/core/constants.dart` | Modifikasi kecil (`isGlobalAccess` key) |
| `lib/providers/auth_provider.dart` | Modifikasi kecil |
| `lib/providers/shift_provider.dart` | Modifikasi |
| `lib/providers/revenue_provider.dart` | **Baru** |
| `lib/services/product_service.dart` | Modifikasi |
| `lib/services/order_service.dart` | Modifikasi |
| `lib/services/shift_service.dart` | Modifikasi |
| `lib/services/receipt_service.dart` | Modifikasi |
| `lib/services/revenue_service.dart` | **Baru** |
| `lib/services/branch_service.dart` | **Baru** |
| `lib/screens/product_management_screen.dart` | Modifikasi |
| `lib/screens/pos_screen.dart` | Modifikasi |
| `lib/screens/close_shift_screen.dart` | Modifikasi |
| `lib/screens/revenue_screen.dart` | **Baru** |
| `lib/screens/widgets/cart_panel.dart` | Modifikasi |
| `lib/screens/widgets/manual_cash_entry_dialog.dart` | Modifikasi |
| `lib/screens/shell_screen.dart` | Modifikasi |
| `lib/core/router.dart` | Modifikasi |
| `lib/screens/product_form_screen.dart` | Tidak dipakai; kandidat hapus |

### Backend

| File | Aksi |
|---|---|
| `prisma/schema.prisma` | `ProductBranch.sizePrices`/`grabSizePrices`, `ExpenseCategory`, `CashLedger.expenseCategory` |
| `prisma/migrations/...` | Migration baru |
| `app/api/admin/products/route.ts` | Validasi harga varian POS/Grab per cabang |
| `lib/orderPricing.ts` | Dukungan `size`, `sizePrices`, `grabSizePrices` |
| `app/api/cash-order/route.ts` | POS server-authoritative + merge `size` |
| `app/api/tokenizer/route.ts` | Harga server sebelum Duitku |
| `app/api/cash-ledger/route.ts` | Kategori + warning kas |
| `app/api/shift/[id]/summary/route.ts` | Fee, pengeluaran, laba, status order |
| `app/api/admin/revenue/route.ts` | Semua role, branch scoping + query global, pengeluaran, laba |
| `app/api/admin/branches/route.ts` | Guard sesi pada GET; daftar cabang untuk `isGlobalAccess` |
| `lib/shiftCash.ts` | Tidak berubah |
| `lib/fees.ts` | Tidak berubah; dipakai ulang |

---

## 8. Rencana Uji

### 8.1 Unit test Flutter

| Test | Yang dipastikan |
|---|---|
| `test/unit/product/variant_pricing_test.dart` (baru) | Parsing `sizePrices`/`grabSizePrices` per cabang; harga M/L benar; fallback produk lama. |
| `test/unit/product/grab_pricing_test.dart` | `resolveUnitPrice` Grab dengan `grabSizePrices`, `grabPrice`, dan fallback POS. |
| `test/unit/cart/cart_provider_test.dart` | Dua varian produk sama tidak menimpa harga; total = M + L. |
| `test/unit/shift/shift_notifier_test.dart` | `recordManualCash` mengirim kategori; gagal jika tanpa shift. |
| `test/unit/revenue/revenue_model_test.dart` (baru) | Parsing summary, expenses, dan nilai default. |

### 8.2 Widget test

| Test | Yang dipastikan |
|---|---|
| `test/widget/pos/pos_screen_test.dart` | Bottom sheet menampilkan harga per ukuran dan total berubah saat ukuran diganti. |
| `test/widget/cart/cart_panel_test.dart` | Baris M dan L punya harga masing-masing; struk memakai harga baris. |
| `test/widget/shift/close_shift_screen_test.dart` | Kartu pengeluaran/laba tampil; kategori tampil di riwayat. |
| `test/widget/revenue/revenue_screen_test.dart` (baru) | Semua role melihat nav Revenue; role non-global tanpa dropdown dan hanya data cabang sesi; `isGlobalAccess` melihat dropdown, ganti cabang memicu fetch baru; 401 ditangani. |

### 8.3 Backend test

| Test | Yang dipastikan |
|---|---|
| `orderPricing` test | `size` memilih harga POS/Grab per cabang; ukuran tidak dikenal ditolak; cabang lain tidak terpengaruh. |
| `cash-order` test | Total CASH/QRIS tidak bisa dimanipulasi; `items[].size` tersimpan. |
| `tokenizer` test | Duitku menerima nominal hasil server. |
| `cash-ledger` test | `CASH_OUT` tanpa kategori ditolak; nominal melebihi kas tetap tersimpan dengan warning. |
| `revenue` test | Pengeluaran mengurangi laba; filter tanggal dan cabang benar; STAFF tidak bisa membaca cabang lain; `isGlobalAccess` bisa membaca cabang pilihan; `branchId` tak dikenal ditolak. |
| `branches` test | GET tanpa sesi 401; role non-global hanya menerima cabangnya; global access menerima daftar cabang aktif. |
| `shift summary` test | Order PREPARING/READY tetap dihitung; fee dan pengeluaran masuk. |

### 8.4 Uji manual end-to-end

1. Di cabang Ternate, buat produk "Americano" dengan ICE/HOT, POS M Rp 22.000, POS L Rp 27.000, Grab M Rp 28.000, Grab L Rp 33.000.
2. Tambah M dan L ke cart. Pastikan dua baris, total POS Rp 49.000.
3. Checkout CASH. Pastikan struk, riwayat, dan database sama.
4. Checkout QRIS. Pastikan nominal Duitku = total varian Ternate.
5. Checkout Grab M dan L. Pastikan nominal memakai `grabSizePrices` Ternate, bukan harga POS atau harga cabang lain.
6. Buka cabang lain, atur harga varian berbeda. Pastikan perubahan Ternate tidak mengubah cabang tersebut.
7. Buka shift Rp 200.000, catat pengeluaran BAHAN_BAKU Rp 35.000.
8. Pastikan `expectedCash` menjadi Rp 165.000 dan tampil di Rekap Shift.
9. Catat pengeluaran Rp 250.000 saat kas sistem Rp 165.000. Pastikan muncul peringatan, tetapi data tetap tersimpan.
10. Tutup shift, cocokkan selisih.
11. Buka Revenue hari ini sebagai STAFF: omzet, pengeluaran, laba cabang tersebut tampil.
12. Ganti query `branchId` ke cabang lain dari akun STAFF. Pastikan ditolak/diabaikan.
13. Login sebagai user `isGlobalAccess` di cabang Ternate. Pastikan dropdown cabang muncul. Pilih cabang lain, pastikan angka berubah dan tidak perlu login ulang. Kembali ke POS: transaksi tetap tercatat di cabang sesi (Ternate), bukan cabang yang sedang dilihat di Revenue.
14. Login sebagai user non-global: pastikan dropdown tidak muncul dan `GET /api/admin/branches` hanya mengembalikan cabangnya.

---

## 9. Urutan Implementasi

| Fase | Pekerjaan | Output |
|---|---|---|
| 0 | Backend: migration `ProductBranch.sizePrices`/`grabSizePrices`, `expenseCategory`, validasi produk, `orderPricing` ukuran | Kontrak API siap |
| 1 | Backend: `cash-order` + `tokenizer` server-authoritative, `cash-ledger` kategori + warning | Uang tidak bisa dimanipulasi |
| 2 | Flutter: model, pricing, cart, POS sheet, form produk POS/Grab per ukuran, order payload, struk | Varian M/L berfungsi penuh |
| 3 | Backend + Flutter: shift summary, revenue semua role + branch scoping + switcher global, layar Revenue, nav, guard branches | Revenue cabang tampil |
| 4 | Flutter: tombol kas/pengeluaran, dialog kategori + warning, rekap shift | Pengeluaran tercatat |
| 5 | Test, regression, dokumentasi, `graphify update .` | Siap rilis |

Estimasi kasar: **5–7 hari kerja** untuk satu developer yang menguasai kedua repo. Backend harus dideploy lebih dulu atau bersamaan; jangan merilis client yang mengirim `size` ke backend lama karena backend lama akan mengabaikannya dan menagih harga dasar.

---

## 10. Risiko dan Mitigasi

| Risiko | Mitigasi |
|---|---|
| Produk lama punya `sizes` tanpa `sizePrices`/`grabSizePrices` | Fallback ke harga dasar cabang + badge "harga varian belum diatur"; admin melengkapi per cabang. |
| Harga POS berubah karena server kini otoritatif | Dialog sukses dan struk memakai respons server; produk di-refresh saat app dibuka. |
| Harga varian satu cabang bocor ke cabang lain | Harga hanya dibaca dari `ProductBranch` cabang aktif; test dua cabang wajib ada. |
| Dua varian bertabrakan di struk | Lookup harga per index baris, bukan per `productId`. |
| Order PREPARING/READY hilang dari rekap shift | Samakan daftar status dengan revenue. |
| Pengeluaran melebihi kas | Client menampilkan konfirmasi peringatan; server menyimpan dan mengembalikan `warning`. |
| Kategori pengeluaran lama null | Tampilkan `LAINNYA`; tidak perlu backfill. |
| STAFF membuka Revenue cabang lain | Backend memaksa `session.branchId`; query cabang lain ditolak kecuali `isGlobalAccess`. |
| User global salah membaca cabang | Nama cabang aktif selalu terlihat di header; data lama dikosongkan saat ganti cabang. Switcher tidak mengubah sesi transaksi. |
| Laba dianggap sama dengan uang laci | Pisahkan label "Kas Bersih" vs "Laba Operasional" di UI. |
| Harga Grab varian tidak diisi | Validasi form mewajibkan `grabSizePrices` untuk setiap ukuran saat varian aktif. |

---

## 11. Yang Sengaja Tidak Dikerjakan

- Tabel `Expense` atau ledger kedua.
- COGS per resep, pemakaian bahan per cup, dan pengurangan stok otomatis.
- Pengeluaran non-tunai, utang, dan akuntansi double-entry.
- Branch switcher untuk role non-global.
- Grafik revenue interaktif atau library chart baru.
- Mode offline.

Semua item di atas bisa ditambahkan tanpa membongkar desain ini karena sumber datanya sudah jelas: `ProductBranch` untuk harga POS/Grab per cabang dan ukuran, `CashLedger` untuk kas, dan `Order` untuk revenue.

---

## 12. Catatan Eksekusi

Kebutuhan yang sudah dikunci:

1. Revenue bisa dibuka semua role, tetapi data selalu milik cabang user yang login.
2. Harga varian M/L **berbeda per cabang**, termasuk harga Grab per ukuran.
3. Pengeluaran yang melebihi kas sistem **tetap disimpan** dengan peringatan.
4. Kategori pengeluaran: tiga kategori tetap (`BAHAN_BAKU`, `OPERASIONAL`, `LAINNYA`). Tidak ada kategori custom di v1.
5. Branch switcher **masuk v1**, hanya untuk `isGlobalAccess`, dan hanya memengaruhi data Revenue.

Tidak ada keputusan terbuka yang tersisa. Rencana siap dieksekusi.
