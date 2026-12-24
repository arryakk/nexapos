import asyncio
import json
import socket
import time

import httpx

HTTP1_HOST = "127.0.0.1"
HTTP1_PORT = 8000
HTTP2_URL = "https://127.0.0.1:8443"
TOTAL_REQUESTS = 40


def get_jwt_token() -> str:
    resp = httpx.post(
        f"http://{HTTP1_HOST}:{HTTP1_PORT}/api/auth/login",
        json={"username": "owner", "password": "owner123"},
        timeout=5.0,
    )
    resp.raise_for_status()
    return resp.json()["access_token"]


def single_http10_request(token: str) -> tuple[int, float]:
    """Simulasi HTTP/1.0 non-persistent: 1 koneksi TCP baru per request."""
    t0 = time.perf_counter()
    raw_req = (
        f"GET /api/products HTTP/1.0\r\n"
        f"Host: {HTTP1_HOST}:{HTTP1_PORT}\r\n"
        f"Authorization: Bearer {token}\r\n"
        f"Connection: close\r\n\r\n"
    ).encode("ascii")

    with socket.create_connection((HTTP1_HOST, HTTP1_PORT), timeout=5.0) as sock:
        sock.sendall(raw_req)
        chunks = []
        while True:
            data = sock.recv(4096)
            if not data:
                break
            chunks.append(data)

    elapsed_ms = (time.perf_counter() - t0) * 1000
    raw_resp = b"".join(chunks).decode("utf-8", errors="replace")
    status_line = raw_resp.splitlines()[0] if raw_resp else ""
    status_code = int(status_line.split()[1]) if len(status_line.split()) >= 2 else 0
    return status_code, elapsed_ms


def run_http10_benchmark(token: str) -> dict:
    t0 = time.perf_counter()
    latencies = []
    ok_count = 0
    for _ in range(TOTAL_REQUESTS):
        code, ms = single_http10_request(token)
        latencies.append(ms)
        if code == 200:
            ok_count += 1
    total_s = time.perf_counter() - t0
    return {
        "protocol": "HTTP/1.0 (Non-Persistent)",
        "requests": TOTAL_REQUESTS,
        "success": ok_count,
        "connections": TOTAL_REQUESTS,
        "total_time_ms": total_s * 1000,
        "avg_latency_ms": sum(latencies) / len(latencies),
        "rps": TOTAL_REQUESTS / total_s,
    }


async def run_http20_benchmark(token: str) -> dict:
    """Simulasi HTTP/2.0 multiplexing: 1 koneksi untuk banyak request paralel."""
    headers = {"Authorization": f"Bearer {token}"}
    async with httpx.AsyncClient(http2=True, verify=False, timeout=10.0) as client:
        # Warm-up 1 request agar TLS + H2 connection sudah terbentuk untuk multiplexing
        warm = await client.get(f"{HTTP2_URL}/api/health")
        http_ver = warm.http_version

        t0 = time.perf_counter()

        async def _one():
            r0 = time.perf_counter()
            r = await client.get(f"{HTTP2_URL}/api/products", headers=headers)
            return r.status_code, (time.perf_counter() - r0) * 1000, r.http_version

        results = await asyncio.gather(*[_one() for _ in range(TOTAL_REQUESTS)])
        total_s = time.perf_counter() - t0

    ok_count = sum(1 for code, _, _ in results if code == 200)
    latencies = [ms for _, ms, _ in results]
    proto_seen = results[0][2] if results else http_ver
    return {
        "protocol": f"{proto_seen} (Multiplexing)",
        "requests": TOTAL_REQUESTS,
        "success": ok_count,
        "connections": 1,
        "total_time_ms": total_s * 1000,
        "avg_latency_ms": sum(latencies) / len(latencies),
        "rps": TOTAL_REQUESTS / total_s,
    }


if __name__ == "__main__":
    token = get_jwt_token()
    res_10 = run_http10_benchmark(token)
    res_20 = asyncio.run(run_http20_benchmark(token))

    print("\n=== PERBANDINGAN HTTP/1.0 vs HTTP/2.0 (NexaPos SOA) ===")
    for r in (res_10, res_20):
        print(
            f"{r['protocol']:<28} | OK: {r['success']}/{r['requests']} | "
            f"TCP Conn: {r['connections']:<2} | Total: {r['total_time_ms']:.2f} ms | "
            f"Avg: {r['avg_latency_ms']:.2f} ms | RPS: {r['rps']:.1f}"
        )
    print("\nJSON_SUMMARY:" + json.dumps([res_10, res_20]))
