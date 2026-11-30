/**
 * ROUTE RIOT - LIVE YOLO26n DETECTION & BMTC XGBOOST PREDICTION WORKSTATION
 * 100% Original Live Detection:
 * - Zero Demo/Simulation streams
 * - Zero fabricated bounding boxes or random numbers
 * - Streams real WebRTC webcam frames or IP camera snapshots to FastAPI /detect/frame
 * - Renders real YOLO26n bounding boxes, track IDs, confidences, and BMTC XGBoost predictions
 */

(function () {
  'use strict';

  const API_BASE = window.location.port === '8000'
    ? window.location.origin
    : 'http://localhost:8000';

  const state = {
    cameraActive: false,
    snapshotImage: null,
    inferenceInFlight: false,
    inferenceTimerId: null,
    inferenceIntervalMs: 600,

    // Target Bus, Stop & Corridor
    busId: 'BMTC_356C_HUB_SILK_BOARD',
    routeId: '356-C',
    stopId: 'HUB_SILK_BOARD',
    stopName: 'Central Silk Board Interchange',
    busCapacity: 55,

    // Live YOLO Parameters
    confidenceThreshold: 0.45,
    nmsThreshold: 0.45,

    // Layer Overlays
    layers: {
      reticle: true,
      yolo: true,
      tracks: true,
      thermal: false,
      hud: true
    },

    // Real Measured Telemetry
    fps: 0.0,
    inferenceMs: null,
    passengerCount: 0,
    occupancyPct: 0.0,
    occupancyStatus: 'LOW',
    modelName: 'yolo26n.pt',
    sourceName: 'AWAITING LIVE CAMERA',
    audioDb: null,

    // Real YOLO Detections & Track Trails
    detections: [],
    trackTrails: new Map(),

    // Recording
    recording: false,
    recordStartTime: 0,
    recordTimerId: null,
    recordedFrames: [],

    // Hardware Streams
    videoStream: null,
    audioContext: null,
    audioAnalyser: null,
    audioDataArray: null,

    // Rolling Real History
    history: {
      headcount: new Array(60).fill(0),
      latency: new Array(60).fill(0),
      audioFreq: new Array(32).fill(0)
    },

    // Log
    logFilter: 'ALL',
    autoScroll: true,
    logs: []
  };

  const el = {};
  const captureCanvas = document.createElement('canvas');
  const captureCtx = captureCanvas.getContext('2d');

  function cacheDom() {
    el.canvas = document.getElementById('hudCanvas');
    el.ctx = el.canvas.getContext('2d');
    el.video = document.getElementById('webcamVideo');
    el.standbyCard = document.getElementById('cameraStandbyCard');

    el.statusIndicator = document.getElementById('statusIndicator');
    el.statusLabel = document.getElementById('statusLabel');
    el.hwIndicator = document.getElementById('hwIndicator');
    el.hwDot = document.getElementById('hwDot');
    el.hwLabel = document.getElementById('hwLabel');
    el.fpsReadout = document.getElementById('fpsReadout');
    el.latencyReadout = document.getElementById('latencyReadout');
    el.paxReadout = document.getElementById('paxReadout');
    el.modelReadout = document.getElementById('modelReadout');

    el.busSelect = document.getElementById('busSelect');
    el.videoSource = document.getElementById('videoSource');
    el.audioSource = document.getElementById('audioSource');
    el.cameraToggleBtn = document.getElementById('cameraToggleBtn');
    el.standbyStartCamBtn = document.getElementById('standbyStartCamBtn');
    el.btnInbuiltSnapshot = document.getElementById('btnInbuiltSnapshot');
    el.ipCamUrlInput = document.getElementById('ipCamUrlInput');
    el.btnCaptureIpSnapshot = document.getElementById('btnCaptureIpSnapshot');

    el.recBtn = document.getElementById('recBtn');
    el.recTimer = document.getElementById('recTimer');
    el.exportJsonBtn = document.getElementById('exportJsonBtn');
    el.exportCsvBtn = document.getElementById('exportCsvBtn');
    el.dockToggleBtn = document.getElementById('dockToggleBtn');
    el.cockpitGrid = document.querySelector('.cockpit-grid');
    el.syncBadge = document.getElementById('syncBadge');

    el.layerPills = {
      reticle: document.getElementById('pillReticle'),
      yolo: document.getElementById('pillYolo'),
      tracks: document.getElementById('pillTracks'),
      thermal: document.getElementById('pillThermal'),
      hud: document.getElementById('pillHud')
    };

    el.reticleCorners = document.querySelectorAll('.reticle-corner');
    el.hudOverlay = document.getElementById('hudOverlay');
    el.hudBusId = document.getElementById('hudBusId');
    el.hudSource = document.getElementById('hudSource');
    el.hudDetected = document.getElementById('hudDetected');
    el.hudOcc = document.getElementById('hudOcc');
    el.hudUtc = document.getElementById('hudUtc');

    // ML Prediction Card
    el.btnRunPredict = document.getElementById('btnRunPredict');
    el.mlOccVal = document.getElementById('mlOccVal');
    el.mlStatusBadge = document.getElementById('mlStatusBadge');
    el.mlPaxVal = document.getElementById('mlPaxVal');
    el.mlConfVal = document.getElementById('mlConfVal');
    el.mlModelName = document.getElementById('mlModelName');
    el.mlRecommendation = document.getElementById('mlRecommendation');
    el.mlHourlyGrid = document.getElementById('mlHourlyGrid');

    // Charts
    el.chartHeadcount = document.getElementById('chartHeadcount');
    el.chartAudio = document.getElementById('chartAudio');
    el.chartLatency = document.getElementById('chartLatency');
    el.valHeadcount = document.getElementById('valHeadcount');
    el.valAudio = document.getElementById('valAudio');
    el.valLatency = document.getElementById('valLatency');

    // Sliders
    el.sliderConf = document.getElementById('sliderConf');
    el.sliderNms = document.getElementById('sliderNms');
    el.sliderInterval = document.getElementById('sliderInterval');
    el.valConf = document.getElementById('valConf');
    el.valNms = document.getElementById('valNms');
    el.valInterval = document.getElementById('valInterval');

    // Event Log
    el.eventLogEntries = document.getElementById('eventLogEntries');
    el.btnLogPause = document.getElementById('btnLogPause');
    el.btnLogClear = document.getElementById('btnLogClear');
    el.filterChips = document.querySelectorAll('.log-filter-chip');
  }

  function resizeCanvas() {
    const rect = el.canvas.parentElement.getBoundingClientRect();
    if (rect.width > 0 && rect.height > 0) {
      el.canvas.width = rect.width;
      el.canvas.height = rect.height;
    }
  }

  function escapeHtml(str) {
    return String(str).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  }

  function logEvent(type, message) {
    const now = new Date();
    const timeStr = now.toTimeString().split(' ')[0];
    state.logs.push({ time: timeStr, type, message });
    if (state.logs.length > 200) state.logs.shift();

    if (state.logFilter !== 'ALL') {
      const match = (state.logFilter === 'DETECT' && type === 'detect') ||
        (state.logFilter === 'ALERTS' && (type === 'warning' || type === 'critical'));
      if (!match) return;
    }

    const row = document.createElement('div');
    row.className = 'log-row';
    row.innerHTML = `<span class="log-time">[${timeStr}]</span> <span class="log-type ${type}">${type.toUpperCase()}</span> <span>${escapeHtml(message)}</span>`;
    el.eventLogEntries.appendChild(row);
    if (state.autoScroll) {
      el.eventLogEntries.scrollTop = el.eventLogEntries.scrollHeight;
    }
  }

  // --- Enumerate Real Hardware Devices Only ---
  async function enumerateDevices() {
    if (!navigator.mediaDevices || !navigator.mediaDevices.enumerateDevices) {
      logEvent('warning', 'WebRTC mediaDevices API unavailable in this browser context.');
      return;
    }
    try {
      const devices = await navigator.mediaDevices.enumerateDevices();
      el.videoSource.innerHTML = '<option value="inbuilt">Inbuilt Integrated Camera (Default 0)</option>';
      el.audioSource.innerHTML = '<option value="">No Microphone</option>';

      let vCount = 0;
      let aCount = 0;
      devices.forEach(d => {
        const opt = document.createElement('option');
        opt.value = d.deviceId;
        if (d.kind === 'videoinput') {
          vCount++;
          opt.textContent = `CAM: ${d.label || 'Camera ' + vCount}`;
          el.videoSource.appendChild(opt);
        } else if (d.kind === 'audioinput') {
          aCount++;
          opt.textContent = `MIC: ${d.label || 'Microphone ' + aCount}`;
          el.audioSource.appendChild(opt);
        }
      });
      logEvent('nominal', `Hardware scan complete: Inbuilt integrated camera ready, ${vCount} camera(s), ${aCount} mic(s) detected.`);
    } catch (err) {
      logEvent('warning', `Hardware enumeration error: ${err.message}`);
    }
  }

  // --- Start / Stop Real WebRTC Live Camera ---
  async function startLiveCamera() {
    stopLiveCamera();
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      logEvent('critical', 'Browser does not support WebRTC getUserMedia camera access.');
      return;
    }

    const vidId = el.videoSource.value;
    const audId = el.audioSource.value;

    const constraints = {
      video: (vidId && vidId !== 'inbuilt')
        ? { deviceId: { exact: vidId }, width: { ideal: 1280 }, height: { ideal: 720 } }
        : { facingMode: 'user', width: { ideal: 1280 }, height: { ideal: 720 } },
      audio: audId ? { deviceId: { exact: audId } } : false
    };

    try {
      logEvent('action', 'Requesting live camera stream for real YOLO26n inference...');
      const stream = await navigator.mediaDevices.getUserMedia(constraints);
      state.videoStream = stream;
      state.snapshotImage = null;
      state.cameraActive = true;
      el.video.srcObject = stream;
      await el.video.play();

      el.standbyCard.classList.add('hidden');
      el.cameraToggleBtn.textContent = 'STOP CAMERA';
      el.cameraToggleBtn.classList.remove('primary-btn');
      el.cameraToggleBtn.classList.add('stop-btn');

      state.sourceName = `LIVE WEBCAM (${el.video.videoWidth}x${el.video.videoHeight})`;
      el.hudSource.textContent = state.sourceName;

      if (constraints.audio) {
        setupAudioContext(stream);
      }

      // Re-enumerate to unlock camera labels after permission grant
      enumerateDevices();
      startInferenceLoop();
      logEvent('nominal', `Live camera active: ${state.sourceName}`);
    } catch (err) {
      logEvent('critical', `Camera access failed: ${err.message}`);
      state.cameraActive = false;
    }
  }

  function stopLiveCamera() {
    if (state.inferenceTimerId) {
      clearInterval(state.inferenceTimerId);
      state.inferenceTimerId = null;
    }
    if (state.videoStream) {
      state.videoStream.getTracks().forEach(t => t.stop());
      state.videoStream = null;
    }
    if (state.audioContext && state.audioContext.state !== 'closed') {
      state.audioContext.close().catch(() => { });
      state.audioContext = null;
      state.audioAnalyser = null;
      state.audioDataArray = null;
      state.audioDb = null;
      state.history.audioFreq.fill(0);
    }
    state.cameraActive = false;
    el.cameraToggleBtn.textContent = 'START LIVE CAMERA';
    el.cameraToggleBtn.classList.remove('stop-btn');
    el.cameraToggleBtn.classList.add('primary-btn');
    if (!state.snapshotImage) {
      el.standbyCard.classList.remove('hidden');
      state.sourceName = 'AWAITING LIVE CAMERA';
      el.hudSource.textContent = state.sourceName;
    }
  }

  function setupAudioContext(stream) {
    try {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      state.audioContext = new AudioCtx();
      const src = state.audioContext.createMediaStreamSource(stream);
      state.audioAnalyser = state.audioContext.createAnalyser();
      state.audioAnalyser.fftSize = 64;
      src.connect(state.audioAnalyser);
      state.audioDataArray = new Uint8Array(state.audioAnalyser.frequencyBinCount);
      logEvent('nominal', 'Live microphone 32-band FFT connected.');
    } catch (err) {
      logEvent('warning', `Microphone audio setup failed: ${err.message}`);
    }
  }

  // --- Live YOLO26n Frame Dispatch Loop ---
  function startInferenceLoop() {
    if (state.inferenceTimerId) clearInterval(state.inferenceTimerId);
    runSingleFrameDetection();
    state.inferenceTimerId = setInterval(runSingleFrameDetection, state.inferenceIntervalMs);
  }

  async function runSingleFrameDetection() {
    if (!state.cameraActive || state.inferenceInFlight || el.video.readyState < 2) return;
    state.inferenceInFlight = true;

    try {
      const targetW = 640;
      const aspect = (el.video.videoHeight || 480) / (el.video.videoWidth || 640);
      const targetH = Math.round(targetW * aspect);
      captureCanvas.width = targetW;
      captureCanvas.height = targetH;
      captureCtx.drawImage(el.video, 0, 0, targetW, targetH);
      const jpegDataUri = captureCanvas.toDataURL('image/jpeg', 0.78);

      const resp = await fetch(`${API_BASE}/detect/frame`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          image_base64: jpegDataUri,
          bus_id: state.busId,
          route_id: state.routeId,
          stop_id: state.stopId,
          stop_name: state.stopName,
          capacity: state.busCapacity,
          conf_threshold: state.confidenceThreshold,
          iou_threshold: state.nmsThreshold,
          persist: true
        })
      });

      if (!resp.ok) {
        const errText = await resp.text();
        logEvent('critical', `YOLO /detect/frame HTTP ${resp.status}: ${errText}`);
        el.syncBadge.textContent = `ERR ${resp.status}`;
        return;
      }

      const data = await resp.json();
      applyLiveDetectionResponse(data);
    } catch (err) {
      logEvent('critical', `Backend connection failed: ${err.message}`);
      el.syncBadge.textContent = 'OFFLINE';
    } finally {
      state.inferenceInFlight = false;
    }
  }

  // --- Capture Real Frame from Backend OpenCV / IP Camera ---
  async function captureBackendCameraSnapshot() {
    const camSrc = (el.ipCamUrlInput.value || '0').trim();
    logEvent('action', `Requesting live OpenCV snapshot detection from source '${camSrc}'...`);
    el.btnCaptureIpSnapshot.disabled = true;
    el.btnCaptureIpSnapshot.textContent = 'DETECTING...';

    try {
      const resp = await fetch(`${API_BASE}/detect/camera-snapshot`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          camera_source: camSrc,
          bus_id: state.busId,
          route_id: state.routeId,
          stop_id: state.stopId,
          stop_name: state.stopName,
          capacity: state.busCapacity,
          conf_threshold: state.confidenceThreshold,
          iou_threshold: state.nmsThreshold,
          include_annotated_image: true
        })
      });

      const data = await resp.json();
      if (!resp.ok) {
        logEvent('critical', data.detail || `Camera capture failed (HTTP ${resp.status})`);
        return;
      }

      if (data.annotated_image_base64) {
        const img = new Image();
        img.onload = () => {
          state.snapshotImage = img;
          el.standbyCard.classList.add('hidden');
        };
        img.src = data.annotated_image_base64;
      }
      state.sourceName = `LIVE OPENCV CAM (${camSrc})`;
      el.hudSource.textContent = state.sourceName;
      applyLiveDetectionResponse(data);
    } catch (err) {
      logEvent('critical', `Camera snapshot request failed: ${err.message}`);
    } finally {
      el.btnCaptureIpSnapshot.disabled = false;
      el.btnCaptureIpSnapshot.textContent = 'CAPTURE SNAPSHOT';
    }
  }

  // --- Apply Real YOLO + XGBoost Result to HUD State ---
  function applyLiveDetectionResponse(data) {
    state.detections = Array.isArray(data.detections) ? data.detections : [];
    state.passengerCount = data.passenger_count ?? 0;
    state.occupancyPct = data.occupancy_percentage ?? 0.0;
    state.occupancyStatus = data.occupancy_status || 'LOW';
    state.inferenceMs = data.inference_ms ?? null;
    state.modelName = data.model_name || 'yolo26n.pt';

    // Update Track Trails from real centroids
    const activeIds = new Set();
    state.detections.forEach(d => {
      const key = d.track_id != null ? String(d.track_id) : `${d.norm_bbox[0]}_${d.norm_bbox[1]}`;
      activeIds.add(key);
      const cx = d.norm_bbox[0] + d.norm_bbox[2] / 2;
      const cy = d.norm_bbox[1] + d.norm_bbox[3] / 2;
      if (!state.trackTrails.has(key)) state.trackTrails.set(key, []);
      const trail = state.trackTrails.get(key);
      trail.push({ x: cx, y: cy });
      if (trail.length > 20) trail.shift();
    });
    for (const key of state.trackTrails.keys()) {
      if (!activeIds.has(key)) state.trackTrails.delete(key);
    }

    // Push Real Measured History
    state.history.headcount.shift();
    state.history.headcount.push(state.passengerCount);
    state.history.latency.shift();
    state.history.latency.push(state.inferenceMs || 0);

    // Update ML Prediction Panel
    if (data.prediction) {
      renderMlPrediction(data.prediction);
    }

    el.syncBadge.textContent = `SYNCED ${state.inferenceMs ? state.inferenceMs.toFixed(0) + 'ms' : 'OK'}`;
    el.modelReadout.textContent = state.modelName;
    el.paxReadout.textContent = `${state.passengerCount} / ${state.busCapacity}`;
    el.hudDetected.textContent = `${state.passengerCount} PERSON${state.passengerCount === 1 ? '' : 'S'}`;
    el.hudOcc.textContent = `${state.occupancyPct.toFixed(1)}% (${state.occupancyStatus})`;

    if (state.recording) {
      state.recordedFrames.push({
        t: data.timestamp || new Date().toISOString(),
        bus_id: state.busId,
        model: state.modelName,
        inference_ms: state.inferenceMs,
        count: state.passengerCount,
        occ: state.occupancyPct,
        status: state.occupancyStatus
      });
    }

    logEvent('detect', `${state.modelName} detected ${state.passengerCount} person(s) (${state.occupancyPct.toFixed(1)}%) in ${state.inferenceMs}ms -> DB synced`);
  }

  // --- Fetch Real BMTC XGBoost ML Prediction On Demand ---
  async function fetchRealMlPrediction() {
    el.btnRunPredict.textContent = 'RUNNING...';
    try {
      const resp = await fetch(`${API_BASE}/predict`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          bus_id: state.busId,
          route_id: state.routeId,
          current_occupancy: state.occupancyPct > 0 ? state.occupancyPct : null,
          horizon_hours: 4
        })
      });
      if (!resp.ok) {
        logEvent('critical', `ML /predict failed with HTTP ${resp.status}`);
        return;
      }
      const pred = await resp.json();
      renderMlPrediction(pred);
      logEvent('nominal', `ML Forecast (${pred.model_version}): ${pred.predicted_occupancy_percentage}% (${pred.predicted_status})`);
    } catch (err) {
      logEvent('critical', `ML /predict unreachable: ${err.message}`);
    } finally {
      el.btnRunPredict.textContent = 'REFRESH ML';
    }
  }

  function renderMlPrediction(pred) {
    const avail = pred.availability || pred.prediction_availability;
    if (avail && avail !== 'AVAILABLE') {
      el.mlOccVal.textContent = 'N/A';
      el.mlStatusBadge.textContent = avail;
      el.mlPaxVal.textContent = '--';
      el.mlConfVal.textContent = '--';
      el.mlRecommendation.textContent = pred.message || 'Model unavailable.';
      el.mlHourlyGrid.innerHTML = '';
      return;
    }

    const occ = pred.predicted_occupancy_percentage;
    el.mlOccVal.textContent = occ != null ? `${Number(occ).toFixed(1)}%` : '--%';
    el.mlStatusBadge.textContent = pred.predicted_status || 'UNKNOWN';
    el.mlPaxVal.textContent = pred.predicted_target_value != null ? `${Number(pred.predicted_target_value).toFixed(1)} pax` : '--';
    el.mlConfVal.textContent = pred.confidence != null ? `${(Number(pred.confidence) * 100).toFixed(0)}%` : '--';
    el.mlModelName.textContent = `Model: ${pred.model_version || 'RouteRiot-BMTC-XGBOOST'}`;
    el.mlRecommendation.textContent = pred.recommendation || pred.message || '';

    el.mlHourlyGrid.innerHTML = '';
    const hourly = Array.isArray(pred.hourly_forecast) ? pred.hourly_forecast : [];
    hourly.slice(0, 4).forEach(pt => {
      const cell = document.createElement('div');
      cell.className = 'ml-hour-cell';
      const hr = String(pt.target_hour).padStart(2, '0') + ':00';
      cell.innerHTML = `<div class="h-time">${hr}</div><div class="h-val">${Number(pt.predicted_occupancy_percentage).toFixed(0)}%</div>`;
      el.mlHourlyGrid.appendChild(cell);
    });
  }

  // --- Canvas Rendering (Live Video + Real YOLO Boxes in Electric Blue) ---
  function renderCanvas() {
    const ctx = el.ctx;
    const w = el.canvas.width;
    const h = el.canvas.height;

    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, 0, w, h);

    let drawX = 0, drawY = 0, drawW = w, drawH = h;
    let hasFrame = false;

    if (state.cameraActive && el.video.readyState >= 2) {
      const fit = fitContain(el.video.videoWidth, el.video.videoHeight, w, h);
      drawX = fit.x; drawY = fit.y; drawW = fit.w; drawH = fit.h;
      ctx.drawImage(el.video, drawX, drawY, drawW, drawH);
      hasFrame = true;
    } else if (state.snapshotImage) {
      const fit = fitContain(state.snapshotImage.width, state.snapshotImage.height, w, h);
      drawX = fit.x; drawY = fit.y; drawW = fit.w; drawH = fit.h;
      ctx.drawImage(state.snapshotImage, drawX, drawY, drawW, drawH);
      hasFrame = true;
    } else {
      // Clean subtle light engineering grid on white canvas when standby
      ctx.strokeStyle = '#F1F5F9';
      ctx.lineWidth = 1;
      for (let gx = 0; gx < w; gx += 48) {
        ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, h); ctx.stroke();
      }
      for (let gy = 0; gy < h; gy += 48) {
        ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
      }
    }

    if (hasFrame && state.layers.thermal) {
      renderDensityOverlay(ctx, drawX, drawY, drawW, drawH);
    }
    if (hasFrame && state.layers.tracks) {
      renderTrails(ctx, drawX, drawY, drawW, drawH);
    }
    if (hasFrame && state.layers.yolo) {
      renderRealBoundingBoxes(ctx, drawX, drawY, drawW, drawH);
    }
    if (state.layers.reticle) {
      renderReticle(ctx, w, h);
    }
  }

  function fitContain(srcW, srcH, dstW, dstH) {
    if (!srcW || !srcH) return { x: 0, y: 0, w: dstW, h: dstH };
    const ratio = Math.min(dstW / srcW, dstH / srcH);
    const rw = srcW * ratio;
    const rh = srcH * ratio;
    return { x: (dstW - rw) / 2, y: (dstH - rh) / 2, w: rw, h: rh };
  }

  function renderDensityOverlay(ctx, ox, oy, fw, fh) {
    ctx.save();
    state.detections.forEach(det => {
      const [nx, ny, nw, nh] = det.norm_bbox;
      const cx = ox + (nx + nw / 2) * fw;
      const cy = oy + (ny + nh / 2) * fh;
      const rad = Math.max(24, nh * fh * 0.6);
      const grad = ctx.createRadialGradient(cx, cy, 4, cx, cy, rad);
      grad.addColorStop(0, 'rgba(0, 102, 255, 0.35)');
      grad.addColorStop(1, 'rgba(0, 102, 255, 0.0)');
      ctx.fillStyle = grad;
      ctx.beginPath();
      ctx.arc(cx, cy, rad, 0, Math.PI * 2);
      ctx.fill();
    });
    ctx.restore();
  }

  function renderTrails(ctx, ox, oy, fw, fh) {
    ctx.save();
    ctx.strokeStyle = '#0066FF';
    ctx.lineWidth = 2;
    ctx.setLineDash([4, 3]);
    state.trackTrails.forEach(trail => {
      if (trail.length < 2) return;
      ctx.beginPath();
      trail.forEach((pt, idx) => {
        const px = ox + pt.x * fw;
        const py = oy + pt.y * fh;
        if (idx === 0) ctx.moveTo(px, py);
        else ctx.lineTo(px, py);
      });
      ctx.stroke();
    });
    ctx.restore();
  }

  function renderRealBoundingBoxes(ctx, ox, oy, fw, fh) {
    ctx.save();
    state.detections.forEach(det => {
      const [nx, ny, nw, nh] = det.norm_bbox;
      const bx = ox + nx * fw;
      const by = oy + ny * fh;
      const bw = nw * fw;
      const bh = nh * fh;

      ctx.strokeStyle = '#0066FF';
      ctx.lineWidth = 2;
      ctx.strokeRect(bx, by, bw, bh);

      const tag = `PERSON ${det.track_id != null ? '#' + det.track_id + ' ' : ''}${(det.confidence * 100).toFixed(0)}%`;
      ctx.font = '700 11px "JetBrains Mono"';
      const tw = ctx.measureText(tag).width;

      ctx.fillStyle = '#0066FF';
      ctx.fillRect(bx, Math.max(0, by - 20), tw + 10, 19);
      ctx.fillStyle = '#FFFFFF';
      ctx.fillText(tag, bx + 5, Math.max(13, by - 6));
    });
    ctx.restore();
  }

  function renderReticle(ctx, w, h) {
    const cx = w / 2;
    const cy = h / 2;
    ctx.save();
    ctx.strokeStyle = 'rgba(0, 102, 255, 0.35)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(cx - 12, cy); ctx.lineTo(cx - 4, cy);
    ctx.moveTo(cx + 4, cy); ctx.lineTo(cx + 12, cy);
    ctx.moveTo(cx, cy - 12); ctx.lineTo(cx, cy - 4);
    ctx.moveTo(cx, cy + 4); ctx.lineTo(cx, cy + 12);
    ctx.stroke();
    ctx.restore();
  }

  // --- Real Charts (White / Light Slate Background, Electric Blue Lines) ---
  function renderCharts() {
    renderLineChart(
      el.chartHeadcount,
      state.history.headcount,
      0,
      Math.max(10, state.busCapacity),
      '#0066FF',
      el.valHeadcount,
      `${state.passengerCount} / ${state.busCapacity}`
    );

    // Real WebAudio FFT if mic connected, else flat 0
    if (state.audioAnalyser && state.audioDataArray) {
      state.audioAnalyser.getByteFrequencyData(state.audioDataArray);
      let sum = 0;
      for (let i = 0; i < 32; i++) {
        const v = state.audioDataArray[i] || 0;
        state.history.audioFreq[i] = v;
        sum += v;
      }
      const avg = sum / 32;
      state.audioDb = (avg / 255) * 60 - 60;
      renderBarChart(el.chartAudio, state.history.audioFreq, el.valAudio, `${state.audioDb.toFixed(1)} dB`);
    } else {
      renderBarChart(el.chartAudio, state.history.audioFreq, el.valAudio, 'NO MIC');
    }

    renderLineChart(
      el.chartLatency,
      state.history.latency,
      0,
      300,
      '#0066FF',
      el.valLatency,
      state.inferenceMs != null ? `${state.inferenceMs.toFixed(1)} ms` : '-- ms'
    );
  }

  function renderLineChart(canvas, data, minVal, maxVal, color, labelEl, text) {
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    const w = canvas.width;
    const h = canvas.height;
    ctx.fillStyle = '#F8FAFC';
    ctx.fillRect(0, 0, w, h);

    ctx.strokeStyle = '#E2E8F0';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(0, h * 0.5); ctx.lineTo(w, h * 0.5);
    ctx.stroke();

    ctx.strokeStyle = color;
    ctx.lineWidth = 2;
    ctx.beginPath();
    const step = w / (data.length - 1);
    data.forEach((v, i) => {
      const norm = Math.max(0, Math.min(1, (v - minVal) / (maxVal - minVal)));
      const x = i * step;
      const y = h - (norm * (h - 10) + 4);
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    });
    ctx.stroke();

    ctx.lineTo(w, h);
    ctx.lineTo(0, h);
    ctx.fillStyle = 'rgba(0, 102, 255, 0.12)';
    ctx.fill();

    if (labelEl) labelEl.textContent = text;
  }

  function renderBarChart(canvas, bands, labelEl, text) {
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    const w = canvas.width;
    const h = canvas.height;
    ctx.fillStyle = '#F8FAFC';
    ctx.fillRect(0, 0, w, h);

    const barW = (w / bands.length) - 1;
    bands.forEach((val, i) => {
      const bh = (val / 255) * (h - 8);
      ctx.fillStyle = '#0066FF';
      ctx.fillRect(i * (barW + 1), h - bh, barW, bh);
    });
    if (labelEl) labelEl.textContent = text;
  }

  function updateReadouts() {
    el.fpsReadout.textContent = state.fps.toFixed(1);
    el.latencyReadout.textContent = state.inferenceMs != null ? `${state.inferenceMs.toFixed(0)}ms` : '-- ms';
    el.hudUtc.textContent = new Date().toISOString().split('T')[1].slice(0, 8) + ' UTC';

    if (state.cameraActive || state.snapshotImage) {
      if (state.occupancyPct >= 80) {
        el.statusIndicator.className = 'status-indicator critical';
        el.statusLabel.textContent = 'CROWD ALERT';
      } else {
        el.statusIndicator.className = 'status-indicator live';
        el.statusLabel.textContent = 'LIVE DETECT';
      }
    } else {
      el.statusIndicator.className = 'status-indicator standby';
      el.statusLabel.textContent = 'STANDBY';
    }
  }

  // --- Controls & Event Bindings ---
  function bindControls() {
    el.cameraToggleBtn.addEventListener('click', () => {
      if (state.cameraActive) stopLiveCamera();
      else startLiveCamera();
    });
    el.standbyStartCamBtn.addEventListener('click', startLiveCamera);
    if (el.btnInbuiltSnapshot) {
      el.btnInbuiltSnapshot.addEventListener('click', () => {
        el.ipCamUrlInput.value = 'inbuilt';
        captureBackendCameraSnapshot();
      });
    }
    el.btnCaptureIpSnapshot.addEventListener('click', captureBackendCameraSnapshot);
    el.btnRunPredict.addEventListener('click', fetchRealMlPrediction);

    el.busSelect.addEventListener('change', (e) => {
      const [busId, routeId, cap, stopId, stopName] = e.target.value.split('|');
      state.busId = busId;
      state.routeId = routeId;
      state.busCapacity = parseInt(cap, 10) || 55;
      state.stopId = stopId || 'HUB_SILK_BOARD';
      state.stopName = stopName || 'Bengaluru';
      el.hudBusId.textContent = `${routeId} · ${state.stopName}`;
      el.paxReadout.textContent = `${state.passengerCount} / ${state.busCapacity}`;
      logEvent('action', `Target stop switched: ${state.stopName} (Route ${routeId}, Bus ${busId})`);
      fetchRealMlPrediction();
    });

    el.videoSource.addEventListener('change', () => {
      if (state.cameraActive) startLiveCamera();
    });
    el.audioSource.addEventListener('change', () => {
      if (state.cameraActive) startLiveCamera();
    });

    el.sliderConf.addEventListener('input', (e) => {
      state.confidenceThreshold = parseFloat(e.target.value);
      el.valConf.textContent = state.confidenceThreshold.toFixed(2);
    });
    el.sliderNms.addEventListener('input', (e) => {
      state.nmsThreshold = parseFloat(e.target.value);
      el.valNms.textContent = state.nmsThreshold.toFixed(2);
    });
    el.sliderInterval.addEventListener('input', (e) => {
      state.inferenceIntervalMs = parseInt(e.target.value, 10);
      el.valInterval.textContent = `${state.inferenceIntervalMs} ms`;
      if (state.cameraActive) startInferenceLoop();
    });

    Object.keys(el.layerPills).forEach(key => {
      el.layerPills[key].addEventListener('click', () => {
        state.layers[key] = !state.layers[key];
        el.layerPills[key].classList.toggle('active', state.layers[key]);
        if (key === 'reticle') {
          el.reticleCorners.forEach(c => c.style.opacity = state.layers.reticle ? '1' : '0');
        }
        if (key === 'hud') {
          el.hudOverlay.style.display = state.layers.hud ? 'flex' : 'none';
        }
      });
    });

    el.dockToggleBtn.addEventListener('click', () => {
      el.cockpitGrid.classList.toggle('dock-collapsed');
      el.dockToggleBtn.textContent = el.cockpitGrid.classList.contains('dock-collapsed') ? '◀' : '▶';
      setTimeout(resizeCanvas, 220);
    });

    el.recBtn.addEventListener('click', toggleRecording);
    el.exportJsonBtn.addEventListener('click', () => {
      downloadFile(JSON.stringify({
        bus_id: state.busId,
        route_id: state.routeId,
        model: state.modelName,
        recorded_frames: state.recordedFrames.length ? state.recordedFrames : state.logs
      }, null, 2), 'route_riot_live_detection.json', 'application/json');
    });
    el.exportCsvBtn.addEventListener('click', () => {
      let csv = 'Timestamp,BusId,Model,InferenceMs,PassengerCount,OccupancyPct,Status\n';
      state.recordedFrames.forEach(f => {
        csv += `${f.t},${f.bus_id},${f.model},${f.inference_ms},${f.count},${f.occ},${f.status}\n`;
      });
      downloadFile(csv, 'route_riot_live_detection.csv', 'text/csv');
    });

    el.btnLogPause.addEventListener('click', () => {
      state.autoScroll = !state.autoScroll;
      el.btnLogPause.classList.toggle('active', !state.autoScroll);
      el.btnLogPause.textContent = state.autoScroll ? 'PAUSE' : 'RESUME';
    });
    el.btnLogClear.addEventListener('click', () => {
      state.logs = [];
      el.eventLogEntries.innerHTML = '';
    });
    el.filterChips.forEach(chip => {
      chip.addEventListener('click', () => {
        el.filterChips.forEach(c => c.classList.remove('active'));
        chip.classList.add('active');
        state.logFilter = chip.getAttribute('data-filter');
      });
    });
  }

  function toggleRecording() {
    state.recording = !state.recording;
    if (state.recording) {
      state.recordStartTime = performance.now();
      state.recordedFrames = [];
      el.recBtn.classList.add('recording');
      state.recordTimerId = setInterval(() => {
        const s = Math.floor((performance.now() - state.recordStartTime) / 1000);
        el.recTimer.textContent = `REC ${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
      }, 500);
      logEvent('action', 'Recording live YOLO telemetry frames...');
    } else {
      clearInterval(state.recordTimerId);
      el.recBtn.classList.remove('recording');
      el.recTimer.textContent = 'REC 00:00';
      logEvent('nominal', `Recording stopped (${state.recordedFrames.length} real frames saved).`);
    }
  }

  function downloadFile(content, fileName, mimeType) {
    const blob = new Blob([content], { type: mimeType });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = fileName;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }

  // --- Background Resilient Telemetry Polling (Non-blocking) ---
  let bgPollTimer = null;
  async function pollBackgroundTelemetry() {
    if (state.cameraActive) return;

    try {
      const [healthResp, hwResp, latestResp] = await Promise.allSettled([
        fetch(`${API_BASE}/health`, { signal: AbortSignal.timeout(2000) }),
        fetch(`${API_BASE}/sensors/status`, { signal: AbortSignal.timeout(2000) }),
        fetch(`${API_BASE}/detect/latest?bus_id=${state.busId}`, { signal: AbortSignal.timeout(2000) })
      ]);

      if (healthResp.status === 'fulfilled' && healthResp.value.ok) {
        if (el.statusIndicator) {
          el.statusIndicator.className = 'status-indicator nominal';
          el.statusLabel.textContent = 'Backend Online';
        }
      } else {
        if (el.statusIndicator) {
          el.statusIndicator.className = 'status-indicator critical';
          el.statusLabel.textContent = 'Backend Offline';
        }
      }

      if (hwResp.status === 'fulfilled' && hwResp.value.ok) {
        const hwData = await hwResp.value.json();
        if (el.hwIndicator) {
          if (hwData.online_count > 0) {
            el.hwIndicator.className = 'status-indicator nominal';
            el.hwLabel.textContent = `ESP32 ToF: ${hwData.online_count} Online`;
          } else {
            el.hwIndicator.className = 'status-indicator standby';
            el.hwLabel.textContent = 'ESP32: Standby';
          }
        }
      }

      if (latestResp.status === 'fulfilled' && latestResp.value.ok) {
        const latestData = await latestResp.value.json();
        if (latestData && latestData.has_live_detection) {
          applyLiveDetectionResponse(latestData);
          try {
            localStorage.setItem('route_riot_hud_last_known', JSON.stringify(latestData));
          } catch (_) {}
        }
      } else {
        const cached = localStorage.getItem('route_riot_hud_last_known');
        if (cached && !state.cameraActive) {
          try {
            const parsed = JSON.parse(cached);
            parsed.source = `${parsed.source || 'CACHE'} (Last Known)`;
            applyLiveDetectionResponse(parsed);
          } catch (_) {}
        }
      }
    } catch (_) {
      if (el.statusIndicator) {
        el.statusIndicator.className = 'status-indicator critical';
        el.statusLabel.textContent = 'Backend Offline';
      }
    }
  }

  function startBackgroundStatePolling() {
    if (bgPollTimer) clearInterval(bgPollTimer);
    pollBackgroundTelemetry();
    bgPollTimer = setInterval(pollBackgroundTelemetry, 2000);
  }

  // --- Render Loop ---
  let frameCount = 0;
  let fpsTimer = performance.now();

  function animate(now) {
    requestAnimationFrame(animate);
    frameCount++;
    if (now - fpsTimer >= 500) {
      state.fps = (frameCount * 1000) / (now - fpsTimer);
      frameCount = 0;
      fpsTimer = now;
      updateReadouts();
    }
    renderCanvas();
    renderCharts();
  }

  async function init() {
    cacheDom();
    resizeCanvas();
    window.addEventListener('resize', resizeCanvas);
    bindControls();
    enumerateDevices();
    logEvent('nominal', 'Route Riot Live YOLO26n & XGBoost Workstation initialized (Zero Demo Mode).');

    // Immediately pull real BMTC XGBoost ML prediction from backend
    fetchRealMlPrediction();
    startBackgroundStatePolling();
    requestAnimationFrame(animate);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
