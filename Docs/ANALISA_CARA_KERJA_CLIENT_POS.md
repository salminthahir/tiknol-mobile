# Analisa Cara Kerja Client POS — Tiknol Reserve Mobile

**Tanggal & waktu penyusunan:** Senin, 23 November 2026, 13:01 WIT
**Commit saat analisis:** `b34988a`
**Cakupan:** 22 file `.md` di repo + pembacaan langsung kode `lib/`
**Metode:** `graphify` (query / explain / GRAPH_REPORT) + verifikasi silang terhadap source code

> Dokumen ini adalah hasil analisa **cara kerja client POS**, disusun dari pembacaan kode langsung, bukan dari ringkasan dokumentasi. Dokumen pendamping: `Docs/HASIL_DOKUMENTASI_APLIKASI.md` (hasil pembelajaran dokumentasi).

---

## 1. Tujuan & Metode Kerja

Pekerjaan ini dijalankan dalam dua tahap:

1. **Pembelajaran dokumentasi** — seluruh 22 file `.md` dibaca dan distrukturkan, diringkas ke `Docs/HASIL_DOKUMENTASI_APLIKASI.md`.
2. **Verifikasi terhadap kode** — karena ditemukan dokumentasi yang tidak akurat, setiap klaim arsitektural dan alur transaksi diverifikasi ulang dengan membaca source code.

Pembacaan kode difokuskan pada rantai operasional harian:

| Layer | File utama | Baris |
|---|---|---|
| Navigasi | `lib/core/router.dart` | 120 |
| Bootstrap & shell | `lib/main.dart`, `lib/screens/shell_screen.dart` | — |
| Gerbang transaksi | `lib/screens/pos_screen.dart` | 1.276 |
| Orkestrasi pembayaran | `lib/screens/widgets/cart_panel.dart` | 2.043 |
| State | `cart_provider`, `auth_provider`, `shift_provider`, `stock_provider`, `kitchen_provider`, `active_qris_provider` | — |
| Service | `order_service`, `auth_service`, `shift_service`, `stock_service`, `pending_payment_service` | — |
| Infrastruktur | `lib/core/api_client.dart`, `lib/core/constants.dart` | — |

---

## 2. Kesimpulan Utama

Client POS ini adalah **lapisan UI kasir yang tebal pada validasi UX, tetapi tipis pada logika bisnis**. Semua keputusan yang menyangkut uang — pembuatan order, status pembayaran, kas shift, pembukaan/penutupan shift — **diverifikasi ke server**. Client tidak menyimpan otoritas apa pun atas kebenaran transaksi.

Satu-satunya "kecerdasan lokal" pada client adalah:

1. **Manajemen stok** (dikurangi lokal saat order sukses, lalu dipersistensi ke disk).
2. **Pending payment QRIS** (disimpan ke `SharedPreferences` agar transaksi tidak hilang saat app ditutup).

Konsekuensi desain yang paling penting: **aplikasi tidak memiliki mode offline**. Server tidak tersedia berarti tidak ada transaksi sama sekali.

---

## 3. Pola Arsitektur

```
UI (screens/, widgets/)
  → State (providers/, Riverpod v3: Notifier / AsyncNotifier)
    → Service (services/)
      → ApiClient (Dio + cookie interceptor)
        → Backend (Next.js API + PostgreSQL/Prisma + Duitku)
      ↘ shared_preferences / flutter_secure_storage / Bluetooth ESC-POS
```

Poin-poin konkret:

- **State management:** Riverpod v3. Semua state global lewat `Notifier` / `AsyncNotifier`; derivasi lewat `Provider` (contoh: `cartTotalProvider`, `stockAvailableByIdProvider`, `cartHasStockIssueProvider`).
- **Navigasi:** `go_router` dengan `ShellRoute`. Redirect terpusat di `router.dart`: `!loggedIn → /login`, `loggedIn && onLogin → /pos`. Refresh router dipicu perubahan `isLoggedIn`.
- **HTTP:** satu `ApiClient` (Dio) untuk semua service. Cookie `staff_session` disisipkan otomatis oleh interceptor. Respons **401** memicu `clearSession()` + `authProvider.sessionExpired()` → redirect ke login.
- **Backend sebagai sumber kebenaran:** tidak ada cache order, tidak ada optimistic write untuk transaksi.
- **God nodes (graphify):** `authProvider` (23 edge), `shiftProvider` (21), `apiClientProvider` (18), `orderServiceProvider` (15). Empat node ini merangkum bentuk aplikasi: **auth → shift → cart → payment**.

---

## 4. Alur Runtime End-to-End

### 4.1 Boot → siap transaksi

1. `main.dart` bootstrap: locale `id`, kunci landscape, warm-up konfigurasi server.
2. `AuthNotifier.build()` menjalankan `_restoreSession()` — jika ada sesi tersimpan (`flutter_secure_storage`), kasir langsung masuk tanpa login ulang.
3. Router redirect ke `/pos` karena `isLoggedIn == true`.
4. `PosScreen.initState()` → `checkActiveShift()`. Jika `hasActiveShift == false`, sheet **"Buka Shift"** dipaksa tampil. **Kasir tidak dapat bertransaksi sebelum shift dibuka.**
5. Produk diambil via `productsProvider` (FutureProvider), lalu difilter kategori / pencarian / sortir **secara client-side**.
6. Stok yang tampil di badge POS = `stok persisten − qty di cart` (`stockAvailableByIdProvider`), sehingga badge berkurang real-time saat item ditambahkan.

### 4.2 Gerbang transaksi

Tiga tombol bayar — **CASH**, **QRIS**, **GRAB** — memanggil `_showConfirmDialog(tipe)`. Ketiganya **disabled** jika:

- `_isProcessing == true`, atau
- `cartHasStockIssueProvider == true` (ada item di cart dengan qty > stok persisten).

### 4.3 Pola umum ketiga jalur pembayaran

Setiap method `_process*` di `cart_panel.dart` mengikuti pola yang sama:

1. **Guard anti double-tap:** `if (_submitting) return;`
2. **Guard cart kosong:** `if (cart.isEmpty) return;`
3. **Gerbang shift:** ditolak dengan snackbar `"Tidak ada shift aktif. Buka shift terlebih dahulu."` jika `!hasActiveShift` atau `currentShift == null`.
4. Eksekusi + `_submitting = true` / `_isProcessing = true` (spinner pada tombol).
5. `finally { _submitting = false; }`

### 4.4 Jalur CASH

1. Dialog konfirmasi menampilkan item, subtotal, diskon, total.
2. Input uang diterima dengan chip cepat: **Uang Pas**, pembulatan ke atas, **+10.000**, **+50.000**. Tombol konfirmasi disabled sampai nominal valid.
3. `OrderService.createCashOrder(...)` → `POST /api/cash-order`.
4. Payload: `customerName`, `whatsapp: 'N/A'`, `orderType`, `items[{id,name,price,qty}]`, `totalAmount`, `subtotal`, `discountAmount`, `voucherId`, `shiftId`, `uangDiterima`, `clientTransactionId`, `createdAt` (UTC ISO-8601), `paymentType: 'CASH'`.
5. Jika sukses HTTP 200:
   - `refreshExpectedCash()` — kas harapan di server ikut ter-update.
   - `stockProvider.deductForCart(...)` — stok dikurangi **permanen** (clamp 0…9999) dan dipersistensi.
   - `cartProvider.clear()`, controller nama & voucher dibersihkan.
   - Dialog sukses → **auto-print struk** ESC/POS via Bluetooth jika printer terhubung. Flag class-level `_hasAutoPrinted` mencegah loop cetak.
6. Jika error: snackbar pesan ter-parse (`_parseError`: 503/timeout, 401, 400, 429) dan cart **tetap utuh**.

### 4.5 Jalur GRAB

Order GRAB **tidak** memakai harga POS. Setiap produk punya harga Grab sendiri di `ProductBranch.grabPrice`, karena harga yang dibayar pelanggan di aplikasi platform berbeda dari harga POS.

**Urutan:**

1. Tombol GRAB (`AppColors.grabDeep`) menghitung pratinjau lokal lewat `resolveUnitPrice(product, PriceMode.grab)` dengan rantai `grabPrice -> branchPrice -> price`. Bila ada item tanpa `grabPrice`, muncul banner kuning di atas tombol: "N item belum punya harga Grab dan akan ditagih memakai harga POS."
2. Dialog konfirmasi menampilkan harga per baris hasil resolusi tersebut, bukan `product.price`. Baris fallback diberi keterangan "Harga Grab belum diatur, dipakai harga POS Rp N".
3. `orderType` dipaksa `TAKE_AWAY` (order platform selalu dibawa pulang). Chip DINE IN / TAKE AWAY dikunci selama dialog GRAB terbuka (`_isGrabCheckout`); nilai `_orderType` sebelumnya disimpan dan dipulihkan bila kasir membatalkan dialog.
4. Bila ada item fallback, tombol **Catat Order** terkunci sampai kasir mencentang "Saya mengerti dan ingin tetap mencatat order ini". Tanpa centang, tombol disabled.
5. `OrderService.createGrabOrder(...)` → `POST /api/cash-order` dengan `pricingMode: 'GRAB'`. **Hanya `id`, `name`, dan `qty` yang dikirim** — tidak ada harga, subtotal, atau total.
6. Server me-resolve harga dari database (`lib/orderPricing.ts`, `priceItemsFromDb`) dan mengembalikan `items[].unitPrice`, `items[].priceSource`, `subtotal`, `discountAmount`, `totalAmount`, serta `fallbackItemCount`. Nilai itulah yang disimpan dan dipakai untuk dialog sukses + struk, sehingga angka di layar tidak bisa berbeda dari database.
7. `orderType` juga dipaksa `TAKE_AWAY` di server — kiriman client tidak dipercaya.
8. `clientTransactionId` (`grab_<epoch ms>`) membuat request idempoten: retry setelah timeout mengembalikan order yang sudah ada, bukan membuat order kedua.
9. **`refreshExpectedCash()` dilewati** dan **tidak ada `cashLedger`** — order Grab tidak memengaruhi kas fisik.

`totalAmount` yang dikirim client untuk GRAB diabaikan sepenuhnya. Client lama yang tidak mengirim `pricingMode` tetap dilayani dengan harga POS, supaya server bisa dideploy lebih dulu.

Bila `grabPrice` suatu produk belum diisi, checkout tetap berjalan memakai `branchPrice ?? price` — tetapi kondisi itu **selalu terlihat**: banner di panel cart, peringatan per baris di dialog, checkbox wajib, penanda `POS_FALLBACK` di item order, catatan di struk, dan label di riwayat order. Tidak ada fallback senyap.

> Catatan cakupan: jalur CASH dan QRIS masih memakai `totalAmount`/`items[].price` kiriman client (celah PV-3 yang belum ditutup). Fase ini hanya menutup jalur GRAB.


### 4.6 Jalur QRIS (paling kompleks)

1. `clientTransactionId = 'qris_<epoch ms>'`.
2. `OrderService.createOnlinePayment(...)` → `POST /api/tokenizer`. Backend memilih QRIS otomatis.
3. Respons di-parse: `orderId`, `qrString`, `amount`, `expiryPeriod`.
4. **Preemptive save:** QR disimpan ke `SharedPreferences` (`PendingPaymentService`) **sebelum** layar dibuka — mengantisipasi app tertutup paksa atau navigasi lewat NavRail yang menghancurkan route tanpa `Navigator.pop`.
5. `activeQrisProvider.setActive(orderId)` — flag global agar NavRail & Logout dapat mengintervensi navigasi selama QRIS aktif.
6. Layar dibuka (`fullscreenDialog`):
   - Jika `qrString` tidak kosong → `QrisPaymentScreen`.
   - Jika kosong → fallback `PaymentWebView` (viewer-only, host Duitku di-allow-list).
   - `finally`: `activeQrisProvider.clear()` saat layar di-pop dalam kondisi apa pun.
7. `QrisPaymentScreen` bekerja dengan tiga timer:
   - **Countdown expiry** — per detik.
   - **Polling status** — tiap **5 detik**, maksimum **120 percobaan** (≈10 menit).
   - **Tombol manual** — "Pelanggan sudah membayar?" muncul setelah **10 detik**.
8. **Layar QRIS dan WebView tidak dipercaya menentukan sukses.** Nilai baliknya hanya "isyarat bahwa user selesai". Otoritas ada di `_verifyPaymentWithServer()`:
   - Maksimum **3 percobaan**, jeda **2 detik** antar percobaan.
   - Gagal verifikasi → `PaymentStatus.pending` (**fail-closed**, tidak pernah diasumsikan paid).
9. Hasil verifikasi:
   - `paid` → deduct stok → `cartProvider.clear()` → dialog sukses + struk (`paymentType: 'QRIS'`).
   - bukan `paid` → order dibatalkan best-effort (`POST /api/payment/reset`) kecuali status `pending`/`unknown`; pending record lokal dihapus; snackbar sesuai kondisi (kedaluwarsa / dibatalkan / belum terkonfirmasi).
10. Jika user memilih **tunda** (`paymentResult == 'pending'`): order tetap hidup, QR disimpan lokal, **cart tidak di-clear**, verifikasi server dilewati. Transaksi dapat dilanjutkan dari `order_detail_panel`.

### 4.7 Setelah pembayaran sukses

- Dialog sukses menampilkan status printer (stream `connectionState`), daftar item, total, dan tombol **Cetak Struk** / **Atur Printer**.
- Struk dihasilkan oleh `ReceiptTemplateService.load()` + `ReceiptGenerator.generateEscPosBytes(...)` → `PrinterService.sendBytes(...)`.
- Pada layar non-tablet, route cart di-pop lebih dulu.

### 4.8 Shift & rekonsiliasi kas

`ShiftNotifier` (guard `_busy` untuk mencegah permintaan ganda):

| Method | Perilaku |
|---|---|
| `checkActiveShift()` | Ambil shift aktif dari server; dipanggil saat POS dibuka |
| `openShift(startCash)` | Buka shift; error **409** ditangani dengan reload state (shift ternyata sudah aktif) |
| `closeShift(physicalCount, step)` | Dua langkah: input hitung fisik → review selisih → finalisasi (step 2 → reset state) |
| `refreshExpectedCash()` | Sinkron ulang kas harapan; jika gagal, **error tidak ditelan** — disimpan ke state agar UI menampilkan indikator |
| `recordManualCash(type, amount, note)` | Uang masuk/keluar manual, selalu diikuti `refreshExpectedCash()` |

### 4.9 Kitchen Display (KDS)

- `KitchenNotifier.fetchAll()` dengan **debounce 5 detik** (`_lastFetch`) — bukan realtime.
- Filter order `status != 'CANCELLED'`, dikelompokkan per status: `PAID → PREPARING → READY → COMPLETED`.

---

## 5. Matriks Kunci API

| Aksi | Endpoint | Dipakai oleh |
|---|---|---|
| Login | `POST` (via `auth_service`) | Login screen |
| Order tunai | `POST /api/cash-order` (`paymentType: 'CASH'`) | `_processCashPayment` |
| Order Grab (harga otoritatif server) | `POST /api/cash-order` (`paymentType: 'GRAB'`, `pricingMode: 'GRAB'`) | `_processGrabOrder` |
| Buat pembayaran online | `POST /api/tokenizer` | `_processOnlinePayment` |
| Cek status pembayaran | `POST /api/payment/check-status` | `_verifyPaymentWithServer`, polling QRIS |
| Konfirmasi manual | `POST /api/payment/manual-confirm` | Tombol manual di QRIS screen |
| Batalkan order | `POST /api/payment/reset` | Jalur gagal verifikasi |
| Shift aktif | `GET` (via `shift_service`) | `checkActiveShift`, `refreshExpectedCash` |
| Produk | via `productsProvider` | Grid POS |
| Harga produk & harga Grab | `GET/POST/PUT /api/admin/products?branchId=...` | Tab Produk (field "Harga Grab / Online") |
| Daftar order dapur | `GET /api/admin/orders?branchId=...` | KDS |

Catatan keamanan (`order_service.dart`): `checkPaymentStatus` **fail-closed** — error transport, respons tidak valid, atau status tak dikenal melempar `PaymentCheckException`, bukan diam-diam mengembalikan pending/paid.

---

## 6. Persistensi & Batasan

### Yang dipersistensi

| Data | Media | Catatan |
|---|---|---|
| Sesi login | `flutter_secure_storage` | Direstore otomatis saat boot |
| Pending payment QRIS | `SharedPreferences` | `savePendingPayment` / `removePendingPayment` / `getPendingPayments` |
| Konfigurasi printer | lokal | `PrinterService.reconnectToSaved()` |
| Stok produk | lokal (disk) | Key-per-produk, default **99** jika belum ada |

### Yang **tidak** dipersistensi

- **Cart** — `CartNotifier.build()` selalu `[]`. Cart hilang jika app dimatikan.
- **State shift** — hanya di memori; kebenaran ada di server.

### Konsekuensi

1. **Tidak ada mode offline / offline queue.** Server down = tidak bisa transaksi.
2. Semua state in-memory hilang saat app di-kill; hanya pending payment QRIS yang pulih.

---

## 7. Temuan: Dokumentasi vs Kode

Berikut klaim dokumentasi yang **tidak sesuai** dengan kode saat analisis:

| Isu | Klaim dokumen | Kondisi kode |
|---|---|---|
| Anti-spam QRIS | `ANTI_SPAM_IMPLEMENTATION.md` menyebut `_canCheckPayment`, `_cooldownEndTime`, `_recentChecks`, `_CHECK_WINDOW_MS` | **Tidak ada.** Kode hanya punya `_showManualButton` + `Timer(Duration(seconds: 10))` |
| Auto-deduct stok | `plan/inventory-stock-plan.md` menyebut auto-deduct di luar cakupan | **Sudah diimplementasikan** di ketiga jalur pembayaran via `deductForCart` |
| Realtime KDS | Dokumen KDS menyebut realtime, suara, getar, wakelock, BUMP bar | **Tidak ada.** Tidak ada `supabase_flutter`/`audioplayers`/`vibration`/`wakelock_plus` di `pubspec.yaml`; KDS hanya polling dengan debounce 5 detik |
| Idle timeout sesi | Disebut ada | Tidak ditemukan implementasinya |
| Certificate pinning | Disebut ada | `badCertificateCallback` tidak ada |
| `FLAG_SECURE` | Disebut ada | Tidak ditemukan |
| CHANGELOG QRIS | `CHANGELOG_QRIS_ENHANCEMENT.md` | Menjelaskan kode yang tidak pernah ada |
| Jumlah test | `SPRINT_TEST_REPORT.md`: 134/134 lulus | `plan/shift-system-audit-and-improvement-plan.md` §6: 113 lulus / **14 gagal** (`order_service_test.dart`, `auth_provider_test.dart`, `pos_screen_test.dart`, `cart_panel_test.dart`). **Konflik belum terselesaikan.** |

**Dokumen yang paling dapat dipercaya:** `Docs/PAYMENT_SECURITY_IMPLEMENTATION.md` (register PV-1…PV-7). Implementasi fail-closed pada `_verifyPaymentWithServer` dan `checkPaymentStatus` **konsisten** dengan klaim dokumen tersebut.

---

## 8. Penilaian Risiko

| # | Risiko | Dampak | Mitigasi saat ini | Saran |
|---|---|---|---|---|
| R1 | Tidak ada mode offline | Transaksi berhenti total saat jaringan/server bermasalah | Tidak ada | Rancang antrean order lokal atau nyatakan sebagai batasan operasional resmi |
| R2 | Cart hilang saat app di-kill | Kasir harus input ulang pesanan | Tidak ada | Persistensi draft cart (mis. `SharedPreferences`) |
| R3 | Stok dikelola lokal, bukan server | Potensi **stok drift** antar perangkat/kasir | `deductForCart` lokal + clamp | Pindahkan otoritas stok ke server agar konsisten lintas device |
| R4 | Konflik laporan test (134 vs 113/14 gagal) | Tidak ada baseline kualitas yang jelas | Tidak ada | Jalankan `flutter test` dan kunci angka resmi |
| R5 | Dokumentasi menyimpang dari kode | Onboarding salah, ekspektasi fitur keliru | Tidak ada | Jadikan dokumen ini + `HASIL_DOKUMENTASI_APLIKASI.md` sebagai rujukan; jadwalkan audit dokumen |
| R6 | Polling QRIS 5 detik selama 10 menit | Beban server & konsumsi baterai | Batas 120 percobaan | Pertimbangkan long-polling / webhook |
| R7 | Cookbook keamanan belum lengkap | Sesi & perangkat kurang terlindungi persis seperti klaim dokumen | 401 interceptor, fail-closed payment | Implementasikan idle timeout, pinning, `FLAG_SECURE` bila memang disyaratkan |
| R8 | Harga & total CASH/QRIS masih dari client | Total order bisa dimanipulasi pada dua jalur itu (GRAB sudah ditutup) | GRAB memakai harga otoritatif server | Terapkan `calculateOrderPricing` yang sama ke CASH dan QRIS |
| R9 | Harga Grab belum diisi di sebagian produk | Omzet Grab tercatat memakai harga POS sehingga lebih kecil | Banner, peringatan per baris, checkbox wajib, penanda `POS_FALLBACK`, label di riwayat | Isi harga Grab semua produk; pantau label "Grab belum diatur" di tab Produk |

---

## 9. Rekomendasi Prioritas

1. **Tetapkan sumber kebenaran stok.** Selama stok dikurangi lokal, multi-device satu cabang berpotensi tidak sinkron. Ini risiko bisnis, bukan hanya teknis.
2. **Selesaikan konflik jumlah test** dan jadikan `flutter test` hijau sebagai gate rilis.
3. **Satukan dokumentasi.** Arsipkan atau tandai dokumen yang terbukti tidak akurat (`ANTI_SPAM_IMPLEMENTATION.md`, `CHANGELOG_QRIS_ENHANCEMENT.md`).
4. **Putuskan status mode offline secara eksplisit** — apakah akan diimplementasikan atau didokumentasikan sebagai batasan.
5. **Pertimbangkan persistensi draft cart** sebagai mitigasi risiko R2 yang murah.

---

## 10. Metode Reproduksi Analisa

```bash
# 1. Konteks arsitektur dari knowledge graph
graphify query "cara kerja pembayaran client POS"
graphify explain "authProvider"

# 2. Verifikasi klaim dokumen terhadap kode
grep -rn "deductForCart\|refreshExpectedCash\|_submitting" lib/screens/widgets/cart_panel.dart
grep -rn "_maxPollAttempts\|Duration(seconds" lib/screens/qris_payment_screen.dart

# 3. Perbarui graph setelah perubahan
graphify update .
```

**Status graph saat analisis:** 3.001 node, 3.756 edge, 187 komunitas.

---

## 11. Lampiran: Peta Titik Kode Kunci

| Lokasi | Peran |
|---|---|
| `cart_panel.dart:472` `_processCashPayment` | Order tunai + refresh kas + deduct stok + cetak |
| `cart_panel.dart:565` `_processGrabOrder` | Order Grab; harga dari respons server, tanpa refresh kas fisik |
| `cart_panel.dart:662` `_processOnlinePayment` | Orkestrasi QRIS/WebView + verifikasi server |
| `cart_panel.dart:879` `_verifyPaymentWithServer` | Verifikasi fail-closed, 3 percobaan × 2 detik |
| `cart_panel.dart:915` `_showConfirmDialog` | Pintu masuk ketiga jalur pembayaran; kunci order type + checkbox fallback GRAB |
| `cart_panel.dart:1067` `_showSuccessDialog` | Struk (harga per baris), status printer, auto-print |
| `core/pricing.dart` `resolveUnitPrice` | Rantai harga Grab: `grabPrice -> branchPrice -> price` |
| `product_management_screen.dart` `_buildInfoSection` | Field "Harga Grab / Online" di tab Produk |
| `qris_payment_screen.dart:146` | Polling status tiap 5 detik, maks 120 percobaan |
| `order_service.dart:153` `checkPaymentStatus` | Fail-closed ke `PaymentCheckException` |
| `router.dart:31` `redirect` | Gerbang auth global |
| `pos_screen.dart:50` `_checkShift` | Gerbang shift sebelum transaksi |
| `shell_screen.dart:172` `_handleNavigation` | Intervensi navigasi saat QRIS aktif |

---

**Disusun:** Senin, 23 November 2026, 13:01 WIT
**Commit:** `b34988a`
**Catatan:** tidak ada file kode di `lib/` yang diubah selama analisis ini. Satu-satunya perubahan adalah penambahan dokumen ini.
