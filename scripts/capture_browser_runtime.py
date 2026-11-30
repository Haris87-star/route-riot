"""
Route Riot - Automated Browser Runtime Verification & Screenshot Capture
Uses Chrome Headless via Chrome DevTools Protocol (CDP) WebSocket to:
- Test commuter & admin web applications
- Capture screenshots of all primary screens
- Detect and record any browser console errors or unhandled exceptions
"""

import asyncio
import base64
import json
import os
import subprocess
import time
import urllib.request
import websockets
from pathlib import Path

CHROME_PATH = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
PROJECT_DIR = Path(r"c:\Users\Harish\OneDrive\Desktop\Mini Project\route-riot")
OUT_DIR = PROJECT_DIR / "screenshots"
ARTIFACT_DIR = Path(r"C:\Users\Harish\.gemini\antigravity\brain\b8d4d232-49a1-481d-a216-519e1ffc7d8f\screenshots")

OUT_DIR.mkdir(parents=True, exist_ok=True)
ARTIFACT_DIR.mkdir(parents=True, exist_ok=True)

TARGET_SCREENS = [
    # Commuter Application
    ("commuter_01_home", "http://localhost:8080/#/"),
    ("commuter_02_routes", "http://localhost:8080/#/routes"),
    ("commuter_03_radar", "http://localhost:8080/#/radar"),
    ("commuter_04_saved", "http://localhost:8080/#/saved"),
    ("commuter_05_settings", "http://localhost:8080/#/settings"),
    # Admin Operator Application
    ("admin_01_fleet", "http://localhost:8081/#/"),
    ("admin_02_camera", "http://localhost:8081/#/camera"),
    ("admin_03_forecast", "http://localhost:8081/#/forecast"),
    ("admin_04_server", "http://localhost:8081/#/server"),
    ("admin_05_sensors", "http://localhost:8081/#/sensors"),
]


async def run_browser_verification():
    print("=" * 80)
    print("ROUTE RIOT - AUTOMATED BROWSER RUNTIME AUDIT & SCREENSHOT CAPTURE")
    print("=" * 80)

    # 1. Spawn Headless Chrome with remote debugging
    chrome_args = [
        CHROME_PATH,
        "--headless=new",
        "--remote-debugging-port=9222",
        "--window-size=1280,850",
        "--disable-gpu",
        "--no-sandbox",
        "--disable-extensions",
        "--disable-background-networking",
        "about:blank",
    ]
    proc = subprocess.Popen(chrome_args)
    print("[*] Launched Chrome Headless (PID: %d) on port 9222..." % proc.pid)

    await asyncio.sleep(2.0)

    try:
        # Get WebSocket debugger URL
        req = urllib.request.Request("http://127.0.0.1:9222/json")
        with urllib.request.urlopen(req, timeout=5) as res:
            targets = json.loads(res.read().decode("utf-8"))
        
        ws_url = targets[0]["webSocketDebuggerUrl"]
        print(f"[*] Connected to CDP WebSocket: {ws_url}")

        console_errors = []

        async with websockets.connect(ws_url, max_size=50 * 1024 * 1024) as ws:
            msg_id = 0

            async def send_cmd(method, params=None):
                nonlocal msg_id
                msg_id += 1
                payload = {"id": msg_id, "method": method, "params": params or {}}
                await ws.send(json.dumps(payload))
                while True:
                    raw = await ws.recv()
                    data = json.loads(raw)
                    # Check for console messages / errors
                    if data.get("method") == "Runtime.consoleAPICalled":
                        c_type = data["params"].get("type")
                        args = [str(a.get("value", a.get("description", ""))) for a in data["params"].get("args", [])]
                        msg_text = " ".join(args)
                        if c_type in ["error", "warning"]:
                            console_errors.append((c_type, msg_text))
                    elif data.get("method") == "Runtime.exceptionThrown":
                        exc = data["params"].get("exceptionDetails", {}).get("text", "")
                        console_errors.append(("EXCEPTION", exc))
                    
                    if data.get("id") == payload["id"]:
                        return data

            # Enable Page, Runtime, DOM
            await send_cmd("Page.enable")
            await send_cmd("Runtime.enable")
            await send_cmd("DOM.enable")

            for name, url in TARGET_SCREENS:
                print(f"\n---> Navigating to [{name}]: {url}")
                await send_cmd("Page.navigate", {"url": url})
                
                # Wait for Flutter rendering and async data loading
                await asyncio.sleep(4.0)

                # Capture screenshot
                shot_resp = await send_cmd("Page.captureScreenshot", {"format": "png"})
                img_b64 = shot_resp.get("result", {}).get("data")
                if img_b64:
                    raw_bytes = base64.b64decode(img_b64)
                    file1 = OUT_DIR / f"{name}.png"
                    file2 = ARTIFACT_DIR / f"{name}.png"
                    file1.write_bytes(raw_bytes)
                    file2.write_bytes(raw_bytes)
                    print(f"     [OK] Saved screenshot: {file1.name} ({len(raw_bytes)//1024} KB)")
                else:
                    print("     [FAIL] Could not capture screenshot!")

            print("\n" + "=" * 80)
            print("BROWSER CONSOLE ERROR LOG SUMMARY")
            print("=" * 80)
            severe_errors = [e for e in console_errors if e[0] in ["error", "EXCEPTION"]]
            if not severe_errors:
                print("[SUCCESS] Zero fatal JavaScript or Flutter runtime errors detected!")
            else:
                print(f"[!] Detected {len(severe_errors)} console errors:")
                for err_type, err_msg in severe_errors:
                    print(f"    [{err_type}] {err_msg[:120]}")

    finally:
        proc.terminate()
        proc.wait()
        print("[*] Chrome process terminated cleanly.")


if __name__ == "__main__":
    asyncio.run(run_browser_verification())
