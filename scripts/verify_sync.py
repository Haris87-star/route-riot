import urllib.request
import json
import base64
import cv2
import numpy as np

# Health check
req = urllib.request.Request('http://127.0.0.1:8000/health')
with urllib.request.urlopen(req) as resp:
    print('Backend Health:', resp.status, json.loads(resp.read().decode('utf-8')))

# Test frame ingestion with valid image
img = np.zeros((160, 160, 3), dtype=np.uint8)
ok, buf = cv2.imencode('.jpg', img)
b64 = base64.b64encode(buf.tobytes()).decode('ascii')
payload = json.dumps({
    'image_base64': b64,
    'bus_id': 'RR_BUS_01',
    'route_id': '356C',
    'camera_source': 'Phone Hardware Camera (Rear)',
    'stop_id': 'BS001',
    'stop_name': 'Kempegowda Bus Station',
    'capacity': 50,
    'include_annotated_image': False
}).encode('utf-8')

req2 = urllib.request.Request('http://127.0.0.1:8000/detect/frame', data=payload, headers={'Content-Type': 'application/json'})
with urllib.request.urlopen(req2) as resp:
    data = json.loads(resp.read().decode('utf-8'))
    print('Detect Frame Status:', resp.status)
    print('Camera Source:', data.get('camera_source'))
    print('Is Synced:', data.get('is_synced'))
    print('Pax:', data.get('passenger_count'))

# Test stop telemetry returns is_synced and camera_source
req3 = urllib.request.Request('http://127.0.0.1:8000/detect/stop/BS001')
with urllib.request.urlopen(req3) as resp:
    stop_data = json.loads(resp.read().decode('utf-8'))
    buses = stop_data.get('buses', [])
    top = buses[0] if buses else {}
    print('Stop Top Bus ID:', top.get('bus_id'))
    print('Top Bus Is Synced:', top.get('is_synced'))
    print('Top Bus Live Cam Source:', top.get('live_detection', {}).get('camera_source'))
