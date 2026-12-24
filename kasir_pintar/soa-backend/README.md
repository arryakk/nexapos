# NexaPos SOA & Web Services Backend

Lapisan layanan berbasis **Service-Oriented Architecture (SOA)** untuk proyek **NexaPos (`kasir_pintar`)**, dilengkapi:
- **HTTP/1.0 vs HTTP/2.0** (*non-persistent* vs *multiplexing*)
- **REST Method Lengkap** (`GET`, `POST`, `PUT`, `PATCH`, `DELETE`)
- **JWT Authentication Middleware** (401 Unauthorized & 403 Forbidden berbasis role)
- **Event-Driven Pub/Sub** (`AsyncPubSubBroker` publish & async consume)
- **Load Testing** dengan **Locust** (`locustfile.py`)

## Cara Menjalankan

1. **Jalankan Server HTTP/1.0 & HTTP/1.1** (Terminal 1):
   ```powershell
   python run_http1.py
   ```
2. **Jalankan Server HTTP/2.0 (Hypercorn TLS + h2)** (Terminal 2):
   ```powershell
   python run_http2.py
   ```
3. **Uji Perbandingan HTTP/1.0 vs HTTP/2.0** (Terminal 3):
   ```powershell
   python test_http_comparison.py
   ```
4. **Jalankan Load Testing Locust**:
   - Mode Web UI (buka `http://127.0.0.1:8089`):
     ```powershell
     python -m locust -f locustfile.py --host http://127.0.0.1:8000
     ```
   - Mode Headless:
     ```powershell
     python -m locust -f locustfile.py --headless -u 50 -r 10 -t 15s --host http://127.0.0.1:8000
     ```
