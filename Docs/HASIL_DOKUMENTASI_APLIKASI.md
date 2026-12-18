# Hasil Pembelajaran Dokumentasi — Tiknol POS Mobile (Flutter)

**Disusun dari:** 22 file `.md` di repo + knowledge graph `graphify-out/`
**Commit saat analisis:** `b34988a`
**Status graph:** fresh (commit graph == HEAD)
**Tanggal analisis:** 23 November 2026

---

## 1. Ringkasan Aplikasi

`tiknol_reserve_mobile` adalah aplikasi **POS (Point of Sale) Android tablet** untuk Titik Nol Coffee Reserve, dengan orientasi landscape yang dipaksa di tiga lapis (manifest, `main.dart`, dan `_ForceLandscape` berbasis `RotatedBox`).

Aplikasi ini bukan POS sederhana: ia mencakup siklus operasional harian coffee shop secara utuh — login staf, buka shift, transaksi (cash/QRIS/WebView), cetak struk thermal Bluetooth, dapur (KDS), riwayat, manajemen produk, inventory, tutup shift dengan blind count, sampai profil kasir.

| Aspek | Nilai |
|---|---|
| Versi publikasi | `1.0.0+2` (`pubspec.yaml`) |
| SDK | Dart `^3.11.0` |
| Backend | Next.js API (`tiknol-reserve-web`), PostgreSQL + Prisma |
| Payment gateway | Duitku (QRIS + hosted payment page) |
| State management | Riverpod v3 (`Notifier` / `AsyncNotifier`) |
| Navigasi | `go_router` + `ShellRoute` |
| Ukuran kode | **54 file Dart** di `lib/`, **29 file** test |
| Corpus graph | **177 file**, ~**233.631 kata**, **2.971 node**, **3.725 edge**, **186 komunitas** |

---

## 2. Metode: graphify + pembacaan dokumen

Graph dibaca lewat tiga cara:

1. `graphify-out/GRAPH_REPORT.md` — ringkasan struktur, god nodes, knowledge gaps.
2. `graphify query "<pertanyaan>"` — subgraph BFS depth 2 yang jauh lebih kecil dari raw grep.
3. `graphify explain "<node>"` — konteks satu node.

Direktori `graphify-out/` berisi `graph.json`, `graph.html`, `manifest.json`, `cache/`. Tidak ada `wiki/index.md`, jadi navigasi dilakukan lewat `GRAPH_REPORT.md` + query.

### God nodes (abstraksi inti aplikasi)

| Node | Edge | Makna arsitektural |
|---|---|---|
| `authProvider` | 23 | Hampir semua layar bergantung pada sesi staf (branch, role, nama) |
| `shiftProvider` | 21 | Shift adalah gerbang transaksi — cart, shell, close-shift, manual cash |
| `apiClientProvider` | 18 | Satu pintu HTTP untuk seluruh service |
| `orderServiceProvider` | 15 | Titik sentral pembayaran (cash, tokenizer, check-status, manual confirm) |

Empat node ini menjelaskan bentuk aplikasi: **auth → shift → cart → payment**, dengan `ApiClient` sebagai jalur tunggal ke backend. Tidak ada import cycle yang terdeteksi.

### Knowledge gap yang dilaporkan graph

- **1.930 node terisolasi** (≤1 koneksi) — sebagian besar adalah field privat widget (`_products`, `_searchQuery`, `_activeCategory`), artinya UI state lokal tidak saling terhubung dalam graph. Ini bukan bug, tapi menandakan graph tidak bisa dipakai untuk menelusuri alur di dalam satu screen.
- **14 komunitas tipis** (<3 node) tidak dimasukkan ke laporan.

---

## 3. Stack & Struktur

Dependency produksi (`pubspec.yaml`): `flutter_riverpod` 3.2.1, `go_router` 17.1.0, `dio` 5.9.1, `flutter_secure_storage` 10.0.0, `google_fonts`, `lucide_flutter`, `cached_network_image`, `intl`, `url_launcher`, `webview_flutter` 4.10.0, `flutter_blue_plus`, `flutter_bluetooth_serial`, `esc_pos_utils_plus`, `permission_handler`, `shared_preferences`, `file_picker`, `image`, `qr_flutter`, `crop_your_image`, `path_provider`.

Dev: `mocktail`, `integration_test`, `flutter_launcher_icons`.

### Lapisan arsitektur (konsisten di seluruh modul)

```
UI (screens/)  →  State (providers/, Riverpod)  →  Service (services/)  →  ApiClient (Dio)  →  Backend
                                                    ↘ shared_preferences / secure_storage / Bluetooth
```

```
lib/
├── main.dart              # bootstrap, locale id, landscape lock, warm-up server config
├── core/                  # constants (env + base URL), api_client (cookie interceptor), router, theme
├── models/                # product, cart_item, shift, cash_ledger_entry, payment_status, receipt_template
├── providers/             # auth, cart, product, shift, kitchen, history, stock, active_qris, printer_settings
├── screens/               # login, pos, kitchen, history, close_shift, inventory, product_*, printer_settings,
│                          # profile, qris_payment, payment_webview, shell  (+ widgets/)
├── services/              # auth, order, shift, product, stock, voucher, receipt, receipt_template,
│                          # printer, bluetooth_classic, server_config, pending_payment
└── widgets/               # image_crop_dialog
```

Pola yang berulang dan konsisten: provider mengekspos `State`/`AsyncValue` + `Notifier` dengan flag `_busy` untuk anti double-submit; service tipis dan hanya memanggil endpoint; error permukaan diteruskan ke `state.error`.

### Tema

`AppColors` memisahkan dua dunia visual dalam satu app:

- **POS/dark**: `posBg #1E1E24`, `posCartBg #25252D`, `posCardBg #2C2C35`
- **Brand**: `primary #552CB7` (ungu), `accent`/`reserve` `#FBC02D` (kuning nol.coffee)
- Tipografi: **Inter** untuk UI, **SpaceMono** untuk label teknis ("NOL POS", kode cabang, "OUT OF\nSTOCK")

---

## 4. Peta Navigasi

`initialLocation: '/login'`, redirect berbasis `authProvider` (`isLoading` → tahan, belum login → `/login`, sudah login di `/login` → `/pos`). Refresh router memakai `_GoRouterRefreshNotifier` yang hanya fire saat `isLoggedIn` berubah.

| Route | Screen | Di shell? |
|---|---|---|
| `/login` | `LoginScreen` (split layout tablet) | tidak |
| `/pos` | `PosScreen` (grid + `CartPanel`) | ya |
| `/kitchen` | `KitchenScreen` (kanban) | ya |
| `/history` | `HistoryScreen` | ya |
| `/printer` | `PrinterSettingsScreen` | ya |
| `/products` | `ProductManagementScreen` | ya |
| `/inventory` | `InventoryScreen` | ya |
| `/profile` | `ProfileScreen` | ya |
| `/close-shift` | `CloseShiftScreen` | ya |

Nav rail kiri (`shell_screen.dart`): POS, Kitchen, History, Printer, Produk, Inventory, Tutup Shift, lalu blok avatar user (→ `/profile`) + Logout. Ada guard: logout saat shift masih aktif diarahkan ke dialog "tutup shift dulu", dan order yang masih pending disimpan lewat `PendingPaymentService`.

---

## 5. Modul & Alur Fitur

### 5.1 Autentikasi & sesi

- Login staf: `employeeId` + `pin` → `POST /api/auth/staff/login`.
- Sesi berbentuk **cookie JWT** `staff_session`, bukan token di body. `ApiClient` membaca cookie dari `flutter_secure_storage` pada `onRequest`, menangkap `Set-Cookie` pada `onResponse`, dan pada `401` memanggil `clearSession()` + `sessionExpired()` sehingga router melempar ke `/login`.
- State menyimpan `userName`, `role`, `branchId`, `branchName`, `branchCode` — dipakai POS, kitchen (filter branch), shell, dan profile.
- Login screen menyediakan pengaturan URL server (`ServerConfigService`) sehingga tablet bisa diarahkan ke backend LAN tanpa rebuild.

### 5.2 POS & keranjang

- Grid produk responsif (phone/tablet), kategori, search, sort harga, animasi stagger + bounce, skeleton loading.
- `CartPanel` selalu terlihat di tablet: item, qty, nama pelanggan, tipe order (DINE IN / TAKE AWAY), voucher, total.
- Customization produk: suhu (ICE/HOT) dan ukuran (M/L); item dikunci dengan `key` unik agar varian berbeda tidak tergabung.
- Produk `isAvailable: false` **tetap tampil** di grid, dengan overlay `OUT OF STOCK` dan tap yang di-disable (lihat §5.8).

### 5.3 Voucher

`POST /api/vouchers/validate` dengan `voucherCode` + total keranjang. Server yang menentukan diskon (persen/fixed); client hanya menampilkan hasil. Ini konsisten dengan perbaikan PV-3.

### 5.4 Pembayaran — inti sistem

Tiga jalur, satu aturan: **sukses hanya ditentukan server**.

```
CartPanel
 ├─ CASH        → POST /api/cash-order → kembalian → struk
 ├─ QRIS        → POST /api/tokenizer → QrisPaymentScreen (poll 5s, max 120 attempt = 10 menit)
 │                                     ├─ tombol "Periksa Sekarang" (cek manual)
 │                                     └─ tombol "Pelanggan sudah membayar?" muncul setelah 10 detik
 │                                        → POST /api/payment/manual-confirm → pop 'paid'
 └─ WebView     → PaymentWebView (viewer saja) → tutup → verifikasi server
```

**QRIS manual confirmation (fallback):** setelah 10 detik polling tanpa `PAID`, kasir boleh menandai lunas. Status DB tetap `PAID`, ditambah tiga field audit (`manualConfirmedAt`, `manualConfirmedBy`, `manualConfirmNote`). Webhook Duitku yang datang terlambat dijaga agar tidak menimpa order yang sudah dikonfirmasi manual. Idempotency dijaga lewat `clientTransactionId` unik saat membuat order QRIS.

**Verifikasi sepihak client dihapus.** `PaymentWebView` dulu menilai sukses dari substring URL (`status=success`, `result=00`) — sekarang ia hanya viewer dengan allow-list host Duitku dan deteksi path return `/ticket/{id}`; URL apa pun hanya bisa **menutup** WebView, tidak pernah menyatakan lunas. `_verifyPaymentWithServer` (retry 3×, jeda 2 detik, gagal = tetap pending) adalah satu-satunya gerbang sukses, berlaku untuk QRIS maupun WebView.

**Fail-closed:** `checkPaymentStatus` mengembalikan `PaymentStatus` enum; error jaringan/timeout/respons aneh melempar `PaymentCheckException`, bukan diam-diam menjadi `PENDING`. Status tak dikenal = `unknown` = bukan sukses.

**Pending payment:** order yang belum tuntas disimpan (`PendingPaymentService`) sehingga kasir bisa melanjutkan pembayaran dari detail order tanpa kehilangan keranjang.

### 5.5 Shift & rekonsiliasi kas

- Endpoint: `GET /api/shift/current`, `POST /api/shift/open`, `POST /api/shift/close`, `GET /api/shift/:id/ledger`, `GET /api/shift/:id/summary`, `POST /api/cash-ledger`.
- Buka shift: input modal awal manual **atau** breakdown denominasi (100rb … 100).
- Selama shift: setiap transaksi sukses memicu `refreshExpectedCash()`.
- Catat kas manual (CASH_IN / CASH_OUT) dengan catatan wajib.
- Tutup shift **2 langkah blind count**: step 1 hitung fisik tanpa melihat expected → step 2 review selisih + catatan. Jika `isFlagged`, muncul dialog peringatan untuk manager.
- Guard: transaksi ditolak jika tidak ada shift aktif; logout dipaksa menutup shift dulu.

Audit shift (docs/plan) menemukan 9 masalah; 8 sudah dieksekusi, termasuk dua yang kritikal: step 2 sekarang mengirim `_physicalCountStep1` **asli** (bukan rekonstruksi `expectedCash + difference`), dan step 1 tidak lagi lanjut ke step 2 saat request gagal. Offline queue **belum** diimplementasikan (menunggu keputusan bisnis).

### 5.6 Kitchen Display System (KDS)

- Kanban **4 kolom**: `PAID → PREPARING → READY → COMPLETED`, layout tablet & phone (tab).
- Data via polling `GET /api/admin/orders?branchId=`, dengan debounce 5 detik (`_lastFetch`) untuk mencegah spam refresh.
- Update status optimistik + rollback saat gagal, `POST /api/admin/update-status`.
- Skeleton screen saat load pertama.

Rencana `kds-supabase-plan.md` (Supabase Realtime + sound + vibration + BUMP bar + wakelock + settings screen) **belum diimplementasikan**: tidak ada dependency `supabase_flutter`, `audioplayers`, `vibration`, atau `wakelock_plus` di `pubspec.yaml`, dan tidak ada `Dismissible` di kitchen screen. `kds-vps-migration-plan.md` adalah rencana lanjutan untuk kondisi setelah Supabase ditinggalkan — statusnya juga belum dieksekusi.

### 5.7 Riwayat transaksi

`GET /api/admin/pos-history` dengan filter tanggal, status, dan pencarian Order ID / nama pelanggan, plus pagination (`_fetchPage`, `hasMore`). Detail order membuka `OrderDetailPanel` yang bisa memuat pending payment dan mencetak ulang struk.

### 5.8 Inventory & stok

- `StockService` menyimpan stok di `SharedPreferences` dengan key `stock_{productId}`, default **99** untuk produk yang belum pernah di-set — karena backend belum punya kolom `stock` numerik.
- `stockProvider` (AsyncNotifier map) + `stockByIdProvider` / `stockAvailableByIdProvider` (family) + `cartHasStockIssueProvider`.
- Out of stock = `stock == 0` **atau** `isAvailable == false`; dua sinyal independen (fisik habis vs admin mematikan).
- `InventoryScreen`: filter kategori, edit stok via dialog, toggle `isAvailable` optimistik dengan rollback, row merah/grey sesuai kondisi.
- **Melampaui rencana:** `deductForCart()` sudah dipanggil di `cart_panel` saat transaksi sukses, padahal `inventory-stock-plan.md` menyatakan pengurangan otomatis out of scope.

### 5.9 Produk & upload gambar

CRUD produk (`GET/POST/PUT/DELETE /api/admin/products`), form dengan kategori, harga, harga per cabang, opsi kustomisasi, foto. Upload lewat `POST /api/admin/upload` ke Cloudflare R2, dengan kompresi gambar **60%** dan resize maksimum **1080px**, batas file **2 MB**, `sendTimeout` 60 detik, serta `ImageCropDialog` (rasio 1:1, grid, ruler) untuk memotong gambar produk.

### 5.10 Printer & struk

- `PrinterService` mendukung **BLE** (`flutter_blue_plus`) dan **Classic** (`flutter_bluetooth_serial`), scan, bonded devices, connect, dan auto-reconnect ke perangkat terakhir.
- `ReceiptGenerator` menghasilkan byte ESC/POS via `esc_pos_utils_plus`; ada preview ASCII untuk debug.
- `ReceiptTemplateService` menyimpan template custom di lokal; `PrinterSettingsScreen` menyediakan editor + live preview + test print.
- `printerDirtyProvider` menandai template berubah agar preview/print ikut segar.

### 5.11 Profil

`ProfileScreen` menampilkan data nyata dari `AuthState` (nama, role terformat, outlet, kode outlet) plus URL API server aktif, dengan avatar inisial berwarna `primary`. Tidak ada edit profil / ganti PIN karena backend belum menyediakan endpoint.

---

## 6. Kontrak API (hasil verifikasi di kode)

| Endpoint | Method | Pemakai |
|---|---|---|
| `/api/auth/staff/login` | POST | `auth_service` |
| `/api/auth/staff/logout` | POST | `auth_service` |
| `/api/admin/products` | GET/POST/PUT/DELETE | `product_service`, `inventory` |
| `/api/admin/upload` | POST | upload gambar (R2) |
| `/api/admin/orders` | GET | `kitchen_provider` |
| `/api/admin/update-status` | POST | `kitchen_provider` |
| `/api/admin/pos-history` | GET | `history_provider` |
| `/api/cash-order` | POST | `order_service` |
| `/api/tokenizer` | POST | `order_service` (QRIS/WebView) |
| `/api/payment/check-status` | POST | `order_service` (fail-closed) |
| `/api/payment/reset` | POST | `order_service.cancelOrder` |
| `/api/payment/manual-confirm` | POST | `order_service.manuallyConfirmPayment` |
| `/api/vouchers/validate` | POST | `voucher_service` |
| `/api/shift/current` | GET | `shift_service` |
| `/api/shift/open` | POST | `shift_service` |
| `/api/shift/close` | POST | `shift_service` (step 1 & 2) |
| `/api/shift/:id/ledger` | GET | `shift_service` |
| `/api/shift/:id/summary` | GET | `shift_service` |
| `/api/cash-ledger` | POST | `shift_service` |

---

## 7. Keamanan

### 7.1 Register celah pembayaran (PV) dan status nyata

| ID | Severity | Celah | Status |
|---|---|---|---|
| PV-1 | CRITICAL | Sukses dibaca dari substring URL WebView | **Fixed** — viewer only + allow-list host |
| PV-2 | CRITICAL | WebView path tidak verifikasi server | **Fixed** — `_verifyPaymentWithServer` di semua jalur |
| PV-3 | HIGH | Harga/diskon dari client | **Fixed** — `orderPricing.ts` (server) + harga DB, `branchPrice` diprioritaskan |
| PV-4 | HIGH | HTTP cleartext default | **Fixed** — default HTTPS per env, guard `kReleaseMode`, `network_security_config.xml` + `usesCleartextTraffic="false"`, ATS iOS |
| PV-5 | MEDIUM | Error status check jadi `PENDING` diam-diam | **Fixed** — enum + `PaymentCheckException` |
| PV-6 | MEDIUM | Tidak ada certificate pinning | **Belum** — belum ada `badCertificateCallback` |
| PV-7 | LOW | Screenshot di layar bayar | **Belum** — belum ada `FLAG_SECURE` |

Hasil test keamanan saat remediasi: **71/71 PASS** (37 Flutter security + 14 backend unit + 20 backend integration).

### 7.2 Status item audit umum (`SECURITY_AUDIT.md`, 2026-06-23)

| Item audit | Status sekarang |
|---|---|
| Base URL hardcoded | **Fixed** — `String.fromEnvironment` + default per env |
| Debug mode di production | **Fixed** — build release + obfuscation di panduan deploy |
| Session timeout idle 30 menit | **Belum** — tidak ada timer idle di `auth_provider` |
| Certificate pinning | **Belum** |
| Biometric auth | **Belum** (ditunda, alasan: tidak relevan tanpa idle lock) |
| Deep link validation | **Belum** (WebView allow-list menutup sebagian besar risiko) |
| Error message membocorkan stack trace | **Sebagian** — masih ada `e.toString()` ke SnackBar |
| APK obfuscation / integrity check | **Prosedural** — ada di checklist build, bukan di kode |
| JWT di secure storage | **Baik** — `flutter_secure_storage` |
| Rate limiting client | **Baik** — flag `_isChecking`/`_manualRefreshInProgress` + `_busy` per notifier |

### 7.3 Yang secara eksplisit masih jadi follow-up

1. MD5 → HMAC-SHA256 di `duitku.ts` (backend, perlu koordinasi karena mengubah format signature).
2. Certificate pinning setelah domain `api.nol.coffee` final.
3. Routing `_prodDefaultBaseUrl` ke `api.nol.coffee` (saat ini `https://api.nol.coffee` sudah dipakai).
4. `FLAG_SECURE` di `QrisPaymentScreen` dan `PaymentWebView`.
5. Rewrite integration test tokenizer/cash-order lama (era Midtrans).

---

## 8. Testing

Piramida yang direncanakan (unit → widget → integration, target 70/25/5) sudah dijalankan sampai level widget + security; integration test baru ada 4 flow.

| Level | Jumlah | Isi |
|---|---|---|
| Unit | 78 | cart (14), payment (16), payment_status (15), auth (13), kitchen (12), printer (8) |
| Security | 37 | PV-1 (12), PV-2 (7), PV-3/PV-5 (9), PV-4 (9) |
| Widget | 18 | login (3), POS (5), cart panel (6), QRIS (4) |
| Smoke | 1 | app render login |
| **Total** | **134** | semua hijau per 2026-07-01 |
| Shift (tambahan) | 12 | `shift_notifier_test`, `close_shift_screen_test` |
| Integration | 4 flow | auth, cash order, kitchen, qris |

**Catatan penting:** `SPRINT_TEST_REPORT` mencatat 134/134 lulus, tetapi `shift-system-audit` mencatat full suite **113 lulus / 14 gagal** (kegagalan pre-existing di `order_service_test`, `auth_provider_test`, `pos_screen_test`, `cart_panel_test`) setelah penambahan test shift. Angka ini **belum direkonsiliasi** — suite perlu dijalankan ulang untuk baseline yang benar.

Bug produksi yang ditemukan lewat test dan sudah diperbaiki: `KitchenState.copyWith` tidak bisa menghapus `error` (null ditelan `?? this.error`).

Helper test yang tersedia: `mock_services.dart` (MockApiClient/MockDio/MockOrderService), `tablet_viewport.dart` (1920×1200 @2.0), `pump_app.dart`, `test_provider.dart`, plus page objects untuk integration test.

---

## 9. Inventaris Dokumen `.md` (22 file)

| Dokumen | Isi | Status terhadap kode |
|---|---|---|
| `README.md` | boilerplate Flutter ("A new Flutter project") | **Usang** — tidak menggambarkan aplikasi sama sekali |
| `AGENTS.md` | routing skill, aturan WCAG, graphify workflow | **Aktif** (konvensi kerja) |
| `RELEASE_NOTES.md` | fitur rilis v1.0.0+2 | **Akurat** — cocok dengan kode |
| `APK_DEPLOYMENT.md` | build APK, GitHub Actions, signing, versioning | **Akurat**, versi masih +1 (basi satu langkah) |
| `Docs/SESSION_RECAP.md` | snapshot kerja 2026-06-24, peta file, bug fix | **Sebagian usang** — belum mencakup shift, inventory, profile, printer, KDS, 12 file baru |
| `Docs/SECURITY_AUDIT.md` | audit 12 temuan + mitigasi | **Sebagian usang** — temuan #1, #5 sudah fixed |
| `SECURITY_AUDIT.md` (root) | audit 22 temuan (C/H/M/L) dengan contoh kode | **Usang sebagai status** — banyak rekomendasi sudah diimplementasi; berguna sebagai katalog pola |
| `PAYMENT_SECURITY_TEST_PLAN.md` | register PV-1…PV-7 + metodologi | **Akurat sebagai temuan awal**, status "vulnerable" sudah tidak berlaku |
| `PAYMENT_SECURITY_REMEDIATION_PLAN.md` | rencana perbaikan per PV | **Selesai dieksekusi** (PV-1…PV-5) |
| `Docs/PAYMENT_SECURITY_IMPLEMENTATION.md` | hasil implementasi + 71 test | **Akurat & terkini** — dokumen keamanan paling dapat dipercaya |
| `Docs/PLAN_QRIS_MANUAL_CONFIRMATION.md` | desain fallback konfirmasi manual | **Terimplementasi** — cocok dengan `qris_payment_screen.dart` |
| `Docs/DEPLOYMENT_NOTES_QRIS_MANUAL.md` | perubahan Prisma/webhook/tokenizer | **Aktif** — instruksi deploy backend |
| `QRIS_ENHANCEMENT_README.md` | manual check + rate limit 30/menit + cache 30s | **Sebagian akurat** — tombol & timestamp benar; rate limit/cache ada di sisi backend, bukan repo ini |
| `ANTI_SPAM_IMPLEMENTATION.md` | 3 lapis anti-spam (`_canCheckPayment`, cooldown 1s, 10 tap/3s) | **Tidak cocok dengan kode** — simbol `_canCheckPayment`, `_cooldownEndTime`, `_recentChecks`, `_CHECK_WINDOW_MS` tidak ada di source. Yang nyata: `_showManualButton` + timer 10 detik + `_manualRefreshInProgress` |
| `CHANGELOG_QRIS_ENHANCEMENT.md` | changelog v1.1.0 | **Tanggal fiktif** (Jan 2024, sebelum project ada); isi fitur sebagian tidak cocok (lihat tabel §10) |
| `DEPLOYMENT_CHECKLIST.md` | checklist deploy QRIS | **Usang** — menyebut repo `tiknol-web-system`, menyatakan frontend "no code changes needed" |
| `TESTING_PLAN.md` | rencana 5 fase (unit → produksi) | **Rencana**, baru fase 1–2 tercapai |
| `Docs/FUNCTIONAL_TESTING_PLAN.md` | full pyramid + struktur folder + CI | **Akurat & relevan** — struktur `test/` sesuai |
| `Docs/SPRINT_TEST_REPORT.md` | 134 test, 8 issue infrastruktur test, BUG-001 | **Akurat untuk cakupannya** (belum termasuk shift) |
| `Docs/kds-supabase-plan.md` | rencana KDS Supabase realtime | **Belum dieksekusi** |
| `Docs/kds-vps-migration-plan.md` | rencana migrasi realtime ke VPS (polling/SSE/WS) | **Belum dieksekusi** |
| `Docs/plan/shift-system-audit-and-improvement-plan.md` | audit 9 bug shift + log eksekusi | **Akurat** — 8/9 selesai, offline queue pending |
| `Docs/plan/flutter-shift-cash-algorithms.md` | spesifikasi model & algoritma shift/kas | **Sebagian** — model cocok; §7–8 offline queue tidak ada |
| `Docs/plan/inventory-stock-plan.md` | rencana inventory lokal | **Sudah dieksekusi** meski status tertulis "Draft"; auto-deduct malah sudah ditambahkan |
| `Docs/plan/profile-page-plan.md` | rencana halaman profil | **Sudah dieksekusi**, status tertulis "Draft" |
| `CHANGELOG`/`ARCHITECTURE_DIAGRAM.txt` | diagram arsitektur QRIS enhancement (Redis, rate limit) | **Aspirational** — menggambarkan arsitektur backend yang belum tentu aktif |

---

## 10. Temuan Inkonsistensi Dokumen vs Kode

Ini bagian yang paling berguna dari analisis: dokumen mana yang bisa dipercaya.

| # | Inkonsistensi | Bukti |
|---|---|---|
| 1 | Nama backend tidak konsisten: `tiknol-reserve-web`, `tiknol-web-system`, `tiknol-reserve-web` | `QRIS_ENHANCEMENT_README`, `DEPLOYMENT_CHECKLIST` vs `SESSION_RECAP`, `PAYMENT_SECURITY_IMPLEMENTATION` |
| 2 | Anti-spam QRIS didokumentasikan detail tapi tidak ada di kode | grep `_canCheckPayment`, `_cooldownEndTime`, `_recentChecks` → 0 hasil |
| 3 | Versi rilis bertentangan: `1.0.0+1` (APK), `1.0.0+2` (pubspec & release notes), `1.1.0` (changelog QRIS) | tiga sumber berbeda |
| 4 | Nama package ikon: docs `lucide_icons`, kode `lucide_flutter` | `pubspec.yaml` |
| 5 | Inventory & Profile berstatus "Draft, belum dieksekusi" padahal screen sudah ada dan ter-route | `Docs/plan/*` vs `router.dart` |
| 6 | Auto-deduct stok dinyatakan out of scope tapi sudah dipakai | `deductForCart` di `cart_panel.dart` |
| 7 | KDS dinyatakan "Planning" tanpa penanda apa pun di release notes; fitur realtime/alert/BUMP belum ada | `kitchen_provider` hanya polling |
| 8 | Jumlah test bertentangan: 134 lulus vs 113 lulus/14 gagal | `SPRINT_TEST_REPORT` vs `shift-system-audit` §6 |
| 9 | `session timeout 30 menit` masih tercantum sebagai "mitigasi" padahal belum diimplementasi maupun dicabut | tidak ada timer idle di `auth_provider` |
| 10 | Diagram arsitektur QRIS menggambarkan Upstash Redis rate limit + cache sebagai bagian sistem, sementara repo Flutter tidak punya jejaknya dan status backend tidak terverifikasi dari repo ini | `ARCHITECTURE_DIAGRAM.txt` |
| 11 | `README.md` masih template Flutter | tidak menyebut POS sama sekali |

---

## 11. Risiko & Rekomendasi Prioritas

**P0 — risiko uang & kepercayaan data**
1. Rekonsiliasi baseline test (jalankan `flutter test` penuh, catat hasil nyata). Tanpa ini, klaim "semua hijau" tidak bisa dipegang.
2. Pastikan `prisma db push` / `migrate deploy` untuk 4 kolom baru (`clientTransactionId` unique + 3 kolom audit) benar-benar dijalankan di production sebelum app versi baru dirilis — tanpa itu endpoint manual-confirm error 500.
3. Verifikasi `checkPaymentStatus` backend benar-benar memanggil Duitku `transactionStatus` dengan HMAC-SHA256 (kontrak, bukan asumsi).

**P1 — keamanan & operasional**
4. Hapus atau perbaiki `ANTI_SPAM_IMPLEMENTATION.md` dan `CHANGELOG_QRIS_ENHANCEMENT.md` — dokumen yang salah lebih berbahaya daripada tidak ada dokumen.
5. Implementasi session timeout idle (dokumen sudah menjanjikan) atau hapus dari daftar mitigasi.
6. Sinkronkan `SESSION_RECAP.md` atau arsipkan; saat ini ia menyesatkan karena tidak menyebut shift/inventory/profile/printer.

**P2 — kebersihan dokumen**
7. Ubah `README.md` menjadi deskripsi aplikasi sungguhan (tujuan, cara run, env var, link ke `Docs/`).
8. Tambahkan penanda status eksplisit (`AKTIF` / `SELESAI` / `RENCANA` / `USANG`) di kepala setiap dokumen perencanaan.
9. Konsolidasikan dokumen keamanan: satu register PV sebagai sumber tunggal, sisanya menjadi lampiran historis.
10. Putuskan status KDS: kalau polling sudah cukup, tandai rencana Supabase/VPS sebagai "tidak dilanjutkan" agar tidak dibaca sebagai backlog aktif.

**P3 — fitur yang masih menggantung**
11. Offline queue shift (butuh keputusan bisnis, effort besar).
12. Certificate pinning + `FLAG_SECURE` (PV-6/PV-7).
13. Migrasi stok ke backend (`stock Int?` di Prisma) sesuai §7 `inventory-stock-plan.md` — desainnya sudah disiapkan agar migrasi hanya mengubah `stockProvider`.

---

## 12. Cara Menggunakan graphify di Repo Ini

```bash
# pertanyaan terarah (BFS depth 2, jauh lebih kecil dari grep)
graphify query "bagaimana alur pembayaran QRIS dan konfirmasi manual"
graphify query "shift provider dan cash ledger"

# konteks satu node
graphify explain "authProvider"

# hubungan antar konsep
graphify path "CartPanel" "OrderService"

# setelah mengubah kode (AST-only, tanpa biaya API)
graphify update .
```

Yang perlu diketahui: `graphify explain "authProvider"` bisa menunjuk node duplikat berdegree 1 (`ID: authprovider`) alih-alih node utama berdegree 23 — gunakan `query` untuk mendapat konteks yang lebih lengkap. `GRAPH_REPORT.md` paling berguna untuk gambaran arsitektur; untuk detail alur di dalam satu screen, baca source langsung karena ~1.930 node privat widget tidak terhubung di graph.

---

## 13. Kesimpulan

Aplikasi ini sudah melewati satu siklus pengerasan yang serius: lima celah pembayaran kritikal/tinggi ditutup dengan pendekatan **server-as-source-of-truth**, dilengkapi 71 test keamanan, dan pola yang konsisten (fail-closed, anti double-submit, optimistic update dengan rollback).

Yang belum matang bukan fiturnya, melainkan **pemeliharaan dokumen**: dari 22 file `.md`, hanya sekitar sepertiga yang masih mencerminkan kode. Dua dokumen (anti-spam & changelog QRIS) bahkan mendeskripsikan implementasi yang tidak ada, dan `README.md` masih template. Prioritas perbaikan tertinggi bukan menambah fitur, melainkan menyelaraskan dokumen dengan kenyataan dan merekonsiliasi baseline test.
