import urllib.request
import time
import json

endpoints = [
    ('/health', 'GET'),
    ('/bus-status', 'GET'),
    ('/routes', 'GET'),
    ('/analytics/summary', 'GET'),
    ('/sensors/status', 'GET'),
    ('/stops/stats', 'GET'),
    ('/stops/search?q=majestic&limit=10', 'GET'),
    ('/stops/live-vehicles', 'GET'),
    ('/stops/corridors/heatmap', 'GET'),
    ('/stops/plan?origin_id=5zunAhWl&destination_id=F8Ad3SAa', 'GET'),
    ('/api/v1/routes', 'GET'),
    ('/api/v1/bus-status', 'GET'),
]

print("=" * 105)
print("ROUTE RIOT - COMPREHENSIVE BACKEND API LATENCY BENCHMARK (10 iterations each)")
print("=" * 105)
print(f"{'Endpoint':<55} | {'Status':<7} | {'Mean Latency':<16} | {'Min':<10} | {'Max':<10}")
print("-" * 105)

for ep, method in endpoints:
    url = f"http://127.0.0.1:8000{ep}"
    latencies = []
    status = "ERR"
    for _ in range(10):
        t0 = time.perf_counter()
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'Benchmark/1.0'})
            with urllib.request.urlopen(req, timeout=5) as res:
                status = str(res.status)
                _ = res.read()
            latencies.append((time.perf_counter() - t0) * 1000.0)
        except Exception as e:
            status = f"ERR({e})"
            break
    if latencies:
        mean_l = sum(latencies) / len(latencies)
        min_l = min(latencies)
        max_l = max(latencies)
        print(f"{ep:<55} | {status:<7} | {mean_l:<12.2f} ms | {min_l:<6.2f} ms | {max_l:<6.2f} ms")
    else:
        print(f"{ep:<55} | {status:<7} | {'FAIL':<16} | {'FAIL':<10} | {'FAIL':<10}")

print("=" * 105)
