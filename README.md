<p align="center">
  <img src="kasir_pintar/assets/images/nexapos_logo.png" alt="NexaPos Logo" width="140" />
</p>

<h1 align="center">NexaPos — Sistem Kasir Pintar &amp; Layanan SOA Terpadu</h1>

<p align="center">
  Proyek Ujian Akhir Semester (UAS) — Mata Kuliah <strong>SOA &amp; Web Services</strong><br/>
  Program Studi Teknologi Rekayasa Perangkat Lunak (TRPL) • Universitas Pendidikan Ganesha (2026)
</p>

---

## Anggota Kelompok (TRPL-24)

| No | Nama Lengkap | NIM | Peran |
| :-: | :--- | :---: | :--- |
| 1 | **I Putu Arya Dipta Yudistira** | `2455011002` | Ketua Kelompok — Aplikasi Flutter NexaPos, Arsitektur SOA, &amp; Endpoint REST |
| 2 | **Putu Rangga Raditya Putra** | `2455011007` | Anggota — JWT Auth Middleware, Integrasi Supabase, &amp; Event-Driven Pub/Sub |
| 3 | **Didat Akmal Fatron** | `2455011012` | Anggota — Pengujian HTTP/1.0 vs HTTP/2.0, Locust Load Testing, &amp; Analisis |

---

## Tentang Aplikasi

**NexaPos** adalah aplikasi kasir digital (*Point of Sale*) dan manajemen toko terpadu berbasis **Flutter** (Android) dan **Supabase**, yang dikembangkan lebih lanjut dengan lapisan **SOA API Gateway** (`kasir_pintar/soa-backend/`) berbasis **FastAPI**, **Uvicorn**, dan **Hypercorn**.

### Fitur Utama Aplikasi Mobile (`kasir_pintar/`)
- **Multi-Role RBAC (6 Peran):** `Owner`, `Admin`, `Kasir`, `Driver`, `PJ Operasional`, dan `Customer`.
- **Point of Sale (POS) Lengkap:** mendukung penjualan barang fisik, jasa, makanan, barang per gram, barang sewa/rental, diskon, struk transaksi, serta retur/pembatalan.
- **Mode Offline & Sinkronisasi Otomatis:** transaksi tetap berjalan saat internet mati menggunakan cache **SQLite** lokal dan otomatis tersinkronkan ke **Supabase** saat koneksi kembali.
- **GPS COD & Buka Maps:** pelanggan COD dapat mengambil lokasi GPS otomatis menjadi nama alamat yang mudah dibaca (*reverse geocoding*), dilengkapi tombol **Buka Maps** pada dashboard Driver.
- **Realtime Chat & Notifikasi Lokal:** komunikasi langsung pelanggan–toko via Supabase Realtime dengan notifikasi lokal (`flutter_local_notifications`).

### Komponen SOA & Web Services (`kasir_pintar/soa-backend/`)
- **REST Method Lengkap:** `GET`, `POST`, `PUT`, `PATCH`, dan `DELETE` pada endpoint `/api/products`, `/api/transactions`, `/api/events`, `/api/auth/login`, dan `/api/health`.
- **JWT Authentication Middleware:** menolak permintaan tanpa/invalid token dengan `401 Unauthorized` dan membatasi penghapusan produk khusus `owner`/`admin` (`403 Forbidden` bagi `kasir`).
- **Event-Driven (Pub/Sub):** mem-publish event (`product.created`, `product.updated`, `stock.updated`, `product.deleted`, `transaction.created`) ke topik `nexapos.events` dan memprosesnya secara asinkron lewat *background consumer*.
- **Skenario HTTP/1.0 vs HTTP/2.0:** perbandingan koneksi *non-persistent* (`82,1 RPS`, `486,98 ms`) vs *multiplexing* HTTP/2.0 (`518,3 RPS`, `77,18 ms` — ~6,3x lebih cepat).
- **Load Testing (Locust):** pengujian 30 *concurrent users* menghasilkan `0%` failures (`290` requests, `37,5 RPS`, rata-rata `18,29 ms`).

---

## Struktur Proyek

```text
├── kasir_pintar/
│   ├── lib/                    # Kode sumber aplikasi Flutter (13 screen + 10 tab)
│   ├── soa-backend/            # Layanan SOA Gateway (FastAPI, Hypercorn, Locust)
│   │   ├── app/
│   │   │   ├── main.py         # Entrypoint FastAPI + lifespan event consumer
│   │   │   ├── middleware.py   # JWTAuthMiddleware (401 & 403)
│   │   │   ├── broker.py       # AsyncPubSubBroker (Publish & Async Consume)
│   │   │   ├── routes.py       # Endpoint GET, POST, PUT, PATCH, DELETE
│   │   │   └── supabase_client.py
│   │   ├── run_http1.py        # Server HTTP/1.0 & HTTP/1.1 (port 8000)
│   │   ├── run_http2.py        # Server HTTP/2.0 Hypercorn TLS (port 8443)
│   │   ├── test_http_comparison.py
│   │   └── locustfile.py       # Skrip load testing Locust
│   └── docs/
│       └── Laporan_UAS_SOA_NexaPos.pdf
└── supabase/                   # Skema database, RLS policies, & Edge Functions
```

---

## Cara Menjalankan Layanan SOA

```powershell
cd kasir_pintar/soa-backend
pip install -r requirements.txt

# Terminal 1: Server HTTP/1.0 & HTTP/1.1 (port 8000)
python run_http1.py

# Terminal 2: Server HTTP/2.0 Hypercorn (port 8443)
python run_http2.py

# Terminal 3: Uji perbandingan HTTP/1.0 vs HTTP/2.0 & Locust
python test_http_comparison.py
python -m locust -f locustfile.py --host http://127.0.0.1:8000
```

Buka **Swagger UI** di `http://127.0.0.1:8000/docs` dan **Locust Web UI** di `http://127.0.0.1:8089`.

---

## Tautan Video, Rilis APK & Laporan

- **Rilis APK (GitHub Releases):** [https://github.com/arryakk/nexapos/releases/tag/v2.0.0](https://github.com/arryakk/nexapos/releases/tag/v2.0.0)
- **Video Demo & Presentasi (YouTube):** [https://youtu.be/VS5tXa9Bb5w?is=mF6BncBoOfMqqaL_](https://youtu.be/VS5tXa9Bb5w?is=mF6BncBoOfMqqaL_)
- **Laporan Resmi UAS (PDF):** [kasir_pintar/docs/Laporan_UAS_SOA_NexaPos.pdf](kasir_pintar/docs/Laporan_UAS_SOA_NexaPos.pdf)
