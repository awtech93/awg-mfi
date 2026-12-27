(function () {
  if (window.AwgVoiceBridge) return;

  const INPUT_RATE = 16000;
  const OUTPUT_RATE = 24000;

  const CAPTURE_WORKLET_SOURCE = `
class AwgPcm16CaptureProcessor extends AudioWorkletProcessor {
  constructor(options) {
    super();
    this.targetRate = (options && options.processorOptions && options.processorOptions.targetRate) || 16000;
    this.buffer = [];
    this.chunkSamples = 1024;
    this.muted = false;
    this.port.onmessage = (e) => {
      if (e.data && typeof e.data.muted === 'boolean') {
        this.muted = e.data.muted;
      }
    };
  }

  process(inputs) {
    if (this.muted) return true;
    const input = inputs[0];
    if (!input || !input[0] || input[0].length === 0) return true;
    const channel = input[0];
    const inRate = sampleRate || this.targetRate;
    if (inRate === this.targetRate) {
      for (let i = 0; i < channel.length; i++) this.buffer.push(channel[i]);
    } else {
      const ratio = inRate / this.targetRate;
      const outLen = Math.floor(channel.length / ratio);
      for (let i = 0; i < outLen; i++) {
        const pos = i * ratio;
        const idx = Math.floor(pos);
        const frac = pos - idx;
        const s0 = channel[idx] || 0;
        const s1 = channel[Math.min(idx + 1, channel.length - 1)] || s0;
        this.buffer.push(s0 + (s1 - s0) * frac);
      }
    }

    while (this.buffer.length >= this.chunkSamples) {
      const slice = this.buffer.splice(0, this.chunkSamples);
      const pcm = new Int16Array(slice.length);
      for (let i = 0; i < slice.length; i++) {
        const s = Math.max(-1, Math.min(1, slice[i]));
        pcm[i] = s < 0 ? s * 0x8000 : s * 0x7fff;
      }
      this.port.postMessage(pcm.buffer, [pcm.buffer]);
    }
    return true;
  }
}
registerProcessor('awg-flutter-pcm16-capture', AwgPcm16CaptureProcessor);
`;

  let ws = null;
  let micStream = null;
  let captureCtx = null;
  let playCtx = null;
  let sourceNode = null;
  let workletNode = null;
  let workletUrl = null;
  let procNode = null;
  let silentGain = null;
  let activeSources = [];
  let playQueue = [];
  let isPlaying = false;
  let nextPlayTime = 0;
  let muted = false;
  let setupReady = false;
  let historyInjected = false;
  let eventCb = null;
  let userText = '';
  let assistantText = '';

  // Dictation state
  let dictStream = null;
  let dictRecorder = null;
  let dictChunks = [];

  function emit(obj) {
    if (!eventCb) return;
    try {
      eventCb(JSON.stringify(obj));
    } catch (e) {
      console.warn('[AwgVoiceBridge] emit error', e);
    }
  }

  function resampleFloat32(input, fromRate, toRate) {
    if (!fromRate || fromRate === toRate) return input;
    const ratio = fromRate / toRate;
    const newLen = Math.max(1, Math.round(input.length / ratio));
    const out = new Float32Array(newLen);
    for (let i = 0; i < newLen; i++) {
      const pos = i * ratio;
      const idx = Math.floor(pos);
      const frac = pos - idx;
      const s0 = input[idx] || 0;
      const s1 = input[Math.min(idx + 1, input.length - 1)] || s0;
      out[i] = s0 + (s1 - s0) * frac;
    }
    return out;
  }

  function floatTo16BitPCM(float32) {
    const out = new Int16Array(float32.length);
    for (let i = 0; i < float32.length; i++) {
      const s = Math.max(-1, Math.min(1, float32[i]));
      out[i] = s < 0 ? s * 0x8000 : s * 0x7fff;
    }
    return out;
  }

  function int16ToBase64(int16) {
    const bytes = new Uint8Array(int16.buffer, int16.byteOffset, int16.byteLength);
    let binary = '';
    const chunk = 0x8000;
    for (let i = 0; i < bytes.length; i += chunk) {
      binary += String.fromCharCode.apply(null, Array.from(bytes.subarray(i, i + chunk)));
    }
    return btoa(binary);
  }

  function base64ToInt16(b64) {
    const binary = atob(b64);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    return new Int16Array(bytes.buffer);
  }

  function stopAllPlayback() {
    activeSources.forEach((s) => {
      try { s.stop(); } catch (_) {}
    });
    activeSources = [];
    playQueue = [];
    isPlaying = false;
    nextPlayTime = 0;
  }

  function playNextChunk() {
    if (!playCtx || playQueue.length === 0) {
      isPlaying = false;
      return;
    }
    isPlaying = true;
    const int16 = playQueue.shift();
    const float32 = new Float32Array(int16.length);
    for (let i = 0; i < int16.length; i++) float32[i] = int16[i] / 0x8000;

    const buffer = playCtx.createBuffer(1, float32.length, OUTPUT_RATE);
    buffer.copyToChannel(float32, 0);
    const src = playCtx.createBufferSource();
    src.buffer = buffer;
    src.connect(playCtx.destination);

    const now = playCtx.currentTime;
    const startAt = Math.max(now, nextPlayTime);
    src.start(startAt);
    nextPlayTime = startAt + buffer.duration;

    activeSources.push(src);
    src.onended = () => {
      activeSources = activeSources.filter((s) => s !== src);
      playNextChunk();
    };
  }

  function enqueueAudio(int16) {
    playQueue.push(int16);
    if (!isPlaying) playNextChunk();
  }

  function stopLiveSession() {
    try {
      if (ws && ws.readyState === WebSocket.OPEN) {
        ws.send(JSON.stringify({ realtimeInput: { audioStreamEnd: true } }));
      }
    } catch (_) {}
    try { if (ws) ws.close(); } catch (_) {}
    ws = null;
    stopAllPlayback();

    try { if (workletNode) workletNode.disconnect(); } catch (_) {}
    workletNode = null;
    if (workletUrl) {
      try { URL.revokeObjectURL(workletUrl); } catch (_) {}
      workletUrl = null;
    }
    try { if (procNode) procNode.disconnect(); } catch (_) {}
    try { if (sourceNode) sourceNode.disconnect(); } catch (_) {}
    try { if (silentGain) silentGain.disconnect(); } catch (_) {}
    procNode = null;
    sourceNode = null;
    silentGain = null;

    try { if (captureCtx) captureCtx.close(); } catch (_) {}
    captureCtx = null;
    try { if (playCtx) playCtx.close(); } catch (_) {}
    playCtx = null;

    if (micStream) {
      try { micStream.getTracks().forEach((t) => t.stop()); } catch (_) {}
      micStream = null;
    }

    muted = false;
    setupReady = false;
    historyInjected = false;
    userText = '';
    assistantText = '';
    emit({ type: 'state', state: 'idle', status: '' });
  }

  function flushTurn() {
    const u = userText.trim();
    const a = assistantText.trim();
    userText = '';
    assistantText = '';
    if (u || a) {
      emit({ type: 'turn_complete', userText: u, assistantText: a });
    }
  }

  async function startLiveSession(wsUrl, model, toolsJson, historyJson, onEvent) {
    stopLiveSession();
    eventCb = onEvent;
    muted = false;
    setupReady = false;
    historyInjected = false;
    emit({ type: 'state', state: 'connecting', status: 'Connecting…' });

    let parsedTools = [];
    let parsedHistory = [];
    try { parsedTools = JSON.parse(toolsJson || '[]'); } catch (_) {}
    try { parsedHistory = JSON.parse(historyJson || '[]'); } catch (_) {}

    const baseAudio = {
      echoCancellation: true,
      noiseSuppression: true,
      autoGainControl: true,
    };

    try {
      micStream = await navigator.mediaDevices.getUserMedia({
        audio: { ...baseAudio, channelCount: 1, sampleRate: { ideal: INPUT_RATE } },
      });
    } catch (err1) {
      if (err1 && err1.name === 'OverconstrainedError') {
        micStream = await navigator.mediaDevices.getUserMedia({ audio: baseAudio });
      } else {
        stopLiveSession();
        throw err1;
      }
    }

    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    playCtx = new AudioCtx({ sampleRate: OUTPUT_RATE });
    if (playCtx.state === 'suspended') {
      try { await playCtx.resume(); } catch (_) {}
    }

    const socket = new WebSocket(wsUrl);
    ws = socket;

    const setupPromise = new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        if (!setupReady) {
          reject(new Error('Gemini Live connection timed out waiting for setupComplete.'));
        }
      }, 10000);

      socket.__markReady = () => {
        if (setupReady) return;
        setupReady = true;
        clearTimeout(timer);
        resolve();
      };

      socket.addEventListener('error', () => {
        clearTimeout(timer);
        if (!setupReady) reject(new Error('Gemini Live WebSocket error during setup.'));
      }, { once: true });
    });

    socket.onopen = async () => {
      const setupMsg = {
        setup: {
          model: `models/${model}`,
          generationConfig: { responseModalities: ['AUDIO'] },
          inputAudioTranscription: {},
          outputAudioTranscription: {},
          tools: [{ functionDeclarations: parsedTools }],
        },
      };
      try {
        socket.send(JSON.stringify(setupMsg));
      } catch (e) {
        emit({ type: 'error', message: e && e.message ? e.message : 'Failed sending setup' });
      }

      captureCtx = new AudioCtx({ sampleRate: INPUT_RATE });
      if (captureCtx.state === 'suspended') {
        try { await captureCtx.resume(); } catch (_) {}
      }
      sourceNode = captureCtx.createMediaStreamSource(micStream);
      silentGain = captureCtx.createGain();
      silentGain.gain.value = 0;

      const sendPcmFrame = (int16) => {
        if (!setupReady || !ws || ws.readyState !== WebSocket.OPEN || muted) return;
        try {
          ws.send(JSON.stringify({
            realtimeInput: {
              audio: { mimeType: `audio/pcm;rate=${INPUT_RATE}`, data: int16ToBase64(int16) },
            },
          }));
        } catch (_) {}
      };

      let workletStarted = false;
      if (typeof AudioWorkletNode !== 'undefined' && captureCtx.audioWorklet) {
        try {
          const blob = new Blob([CAPTURE_WORKLET_SOURCE], { type: 'application/javascript' });
          workletUrl = URL.createObjectURL(blob);
          await captureCtx.audioWorklet.addModule(workletUrl);
          if (ws === socket && socket.readyState === WebSocket.OPEN && captureCtx) {
            workletNode = new AudioWorkletNode(captureCtx, 'awg-flutter-pcm16-capture', {
              processorOptions: { targetRate: INPUT_RATE },
            });
            workletNode.port.onmessage = (evt) => {
              if (evt.data instanceof ArrayBuffer) {
                sendPcmFrame(new Int16Array(evt.data));
              }
            };
            sourceNode.connect(workletNode);
            workletNode.connect(silentGain);
            silentGain.connect(captureCtx.destination);
            workletStarted = true;
          }
        } catch (_) {}
      }

      if (!workletStarted && captureCtx) {
        procNode = captureCtx.createScriptProcessor(2048, 1, 1);
        procNode.onaudioprocess = (e) => {
          if (!setupReady || !ws || ws.readyState !== WebSocket.OPEN || muted) return;
          const raw = e.inputBuffer.getChannelData(0);
          const f32 = captureCtx.sampleRate !== INPUT_RATE
            ? resampleFloat32(raw, captureCtx.sampleRate, INPUT_RATE)
            : raw;
          sendPcmFrame(floatTo16BitPCM(f32));
        };
        sourceNode.connect(procNode);
        procNode.connect(silentGain);
        silentGain.connect(captureCtx.destination);
      }
    };

    socket.onmessage = async (event) => {
      let raw = '';
      if (typeof event.data === 'string') {
        raw = event.data;
      } else if (event.data instanceof Blob) {
        raw = await event.data.text();
      } else {
        return;
      }
      let msg;
      try { msg = JSON.parse(raw); } catch (_) { return; }

      if (socket.__markReady) socket.__markReady();

      if ((msg.setupComplete || msg.setup_complete) && !historyInjected) {
        historyInjected = true;
        if (Array.isArray(parsedHistory) && parsedHistory.length > 0) {
          const turns = parsedHistory
            .filter((m) => m && typeof m.content === 'string' && m.content.trim().length > 0)
            .slice(-8)
            .map((m) => ({
              role: m.role === 'assistant' ? 'model' : 'user',
              parts: [{ text: m.content.slice(0, 1200) }],
            }));
          if (turns.length > 0 && socket.readyState === WebSocket.OPEN) {
            try {
              socket.send(JSON.stringify({
                clientContent: { turns, turnComplete: false },
              }));
            } catch (_) {}
          }
        }
        emit({ type: 'state', state: muted ? 'idle' : 'listening', status: muted ? 'Mic muted' : 'Listening…' });
      }

      if (msg.interactionStatus === 'IN_PROGRESS') {
        emit({ type: 'state', state: 'thinking', status: 'Thinking…' });
      }

      const sc = msg.serverContent;
      if (sc) {
        if (sc.interrupted) {
          stopAllPlayback();
          emit({ type: 'state', state: muted ? 'idle' : 'listening', status: muted ? 'Mic muted' : 'Listening…' });
        }

        const parts = (sc.modelTurn && sc.modelTurn.parts) || [];
        for (const part of parts) {
          const inline = part.inlineData || part.inline_data;
          if (inline && inline.data) {
            emit({ type: 'state', state: 'speaking', status: 'Speak anytime to interrupt' });
            enqueueAudio(base64ToInt16(inline.data));
          }
          if (part.text) {
            assistantText += part.text;
            emit({ type: 'assistant_transcript', text: assistantText });
          }
        }

        const outT = sc.outputTranscription || sc.output_transcription;
        if (outT && outT.text) {
          assistantText += outT.text;
          emit({ type: 'assistant_transcript', text: assistantText });
        }

        const inT = sc.inputTranscription || sc.input_transcription;
        if (inT && inT.text) {
          userText += inT.text;
          emit({ type: 'user_transcript', text: userText.trim() });
        }

        if (sc.turnComplete) {
          flushTurn();
          emit({ type: 'state', state: muted ? 'idle' : 'listening', status: muted ? 'Mic muted' : 'Listening…' });
        }
      }

      if (msg.interactionStatus === 'IDLE' && (assistantText.trim() || userText.trim())) {
        flushTurn();
        if (!isPlaying) {
          emit({ type: 'state', state: muted ? 'idle' : 'listening', status: muted ? 'Mic muted' : 'Listening…' });
        }
      }

      const toolCall = msg.toolCall || msg.tool_call;
      if (toolCall && Array.isArray(toolCall.functionCalls)) {
        for (const fc of toolCall.functionCalls) {
          emit({
            type: 'tool_call',
            id: fc.id,
            name: fc.name,
            args: fc.args || {},
          });
        }
      }

      if (msg.error) {
        emit({ type: 'error', message: msg.error.message || 'Gemini Live error' });
      }
    };

    socket.onerror = () => {
      emit({ type: 'error', message: 'Gemini Live connection error.' });
    };

    socket.onclose = (ev) => {
      if (ws === socket) {
        ws = null;
        emit({ type: 'closed', code: ev.code, reason: ev.reason || '' });
      }
    };

    await setupPromise;
  }

  const BLOCKING_TOOLS = new Set([
    'get_user_context',
    'get_goal_details',
    'get_recent_activity',
    'get_loans_and_insurance',
    'check_loan_eligibility',
    'get_wealth_opportunities',
    'get_product_catalog',
    'get_estimator_config',
    'search_knowledge_base',
  ]);

  function sendToolResponse(callId, name, responseJson) {
    if (!ws || ws.readyState !== WebSocket.OPEN) return;
    let parsed = {};
    try { parsed = JSON.parse(responseJson || '{}'); } catch (_) { parsed = { text: responseJson }; }
    const fnResp = { id: callId, name: name, response: parsed };
    if (!BLOCKING_TOOLS.has(name)) {
      fnResp.scheduling = 'INTERRUPTED';
    }
    try {
      ws.send(JSON.stringify({
        toolResponse: {
          functionResponses: [fnResp],
        },
      }));
    } catch (e) {
      console.warn('[AwgVoiceBridge] sendToolResponse failed', e);
    }
  }

  function setMuted(isMuted) {
    muted = !!isMuted;
    try { if (workletNode) workletNode.port.postMessage({ muted: muted }); } catch (_) {}
    try {
      if (micStream) {
        micStream.getAudioTracks().forEach((t) => { t.enabled = !muted; });
      }
    } catch (_) {}
    if (muted && ws && ws.readyState === WebSocket.OPEN) {
      try { ws.send(JSON.stringify({ realtimeInput: { audioStreamEnd: true } })); } catch (_) {}
      emit({ type: 'state', state: 'idle', status: 'Mic muted — tap to unmute' });
    } else if (!muted && ws) {
      emit({ type: 'state', state: 'listening', status: 'Listening…' });
    }
  }

  async function startDictation() {
    cancelDictation();
    dictStream = await navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
    });
    dictChunks = [];
    const preferredTypes = ['audio/webm;codecs=opus', 'audio/webm', 'audio/mp4', ''];
    let opts = undefined;
    for (const mime of preferredTypes) {
      if (!mime) break;
      if (typeof MediaRecorder !== 'undefined' && MediaRecorder.isTypeSupported(mime)) {
        opts = { mimeType: mime };
        break;
      }
    }
    dictRecorder = new MediaRecorder(dictStream, opts);
    dictRecorder.ondataavailable = (e) => {
      if (e.data && e.data.size > 0) dictChunks.push(e.data);
    };
    dictRecorder.start(200);
  }

  function stopDictation() {
    return new Promise((resolve, reject) => {
      if (!dictRecorder) {
        reject(new Error('No active recording'));
        return;
      }
      const recorder = dictRecorder;
      const mimeType = recorder.mimeType || 'audio/webm';
      recorder.onstop = async () => {
        try {
          const blob = new Blob(dictChunks, { type: mimeType });
          const buf = await blob.arrayBuffer();
          const bytes = new Uint8Array(buf);
          let binary = '';
          const step = 0x8000;
          for (let i = 0; i < bytes.length; i += step) {
            binary += String.fromCharCode.apply(null, Array.from(bytes.subarray(i, i + step)));
          }
          const base64 = btoa(binary);
          cancelDictation();
          resolve(JSON.stringify({ audio_base64: base64, mime_type: mimeType }));
        } catch (err) {
          cancelDictation();
          reject(err);
        }
      };
      try {
        recorder.stop();
      } catch (err) {
        cancelDictation();
        reject(err);
      }
    });
  }

  function cancelDictation() {
    try {
      if (dictRecorder && dictRecorder.state !== 'inactive') dictRecorder.stop();
    } catch (_) {}
    dictRecorder = null;
    dictChunks = [];
    if (dictStream) {
      try { dictStream.getTracks().forEach((t) => t.stop()); } catch (_) {}
      dictStream = null;
    }
  }

  window.AwgVoiceBridge = {
    startLiveSession,
    sendToolResponse,
    setMuted,
    stopLiveSession,
    startDictation,
    stopDictation,
    cancelDictation,
  };
})();
