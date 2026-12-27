import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

typedef GeminiLiveEventCallback = void Function(Map<String, dynamic> event);

class GeminiLiveBridge {
  static const MethodChannel _channel =
      MethodChannel('com.alphawolfgoals.awg/voice_audio');
  static const EventChannel _audioStream =
      EventChannel('com.alphawolfgoals.awg/voice_audio_stream');

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  static WebSocket? _ws;
  static StreamSubscription<dynamic>? _micSub;
  static StreamSubscription<dynamic>? _wsSub;
  static GeminiLiveEventCallback? _eventCb;
  static bool _muted = false;
  static bool _setupReady = false;
  static bool _historyInjected = false;
  static String _userText = '';
  static String _assistantText = '';
  static List<Map<String, String>> _pendingHistory = const [];

  static void _emit(Map<String, dynamic> event) {
    final cb = _eventCb;
    if (cb == null) return;
    try {
      cb(event);
    } catch (_) {}
  }

  static void _flushTurn() {
    final u = _userText.trim();
    final a = _assistantText.trim();
    _userText = '';
    _assistantText = '';
    if (u.isNotEmpty || a.isNotEmpty) {
      _emit({
        'type': 'turn_complete',
        'userText': u,
        'assistantText': a,
      });
    }
  }

  static Future<void> startLiveSession({
    required String wsUrl,
    required String model,
    required List<Map<String, dynamic>> tools,
    required List<Map<String, String>> history,
    required GeminiLiveEventCallback onEvent,
  }) async {
    stopLiveSession();
    _eventCb = onEvent;
    _muted = false;
    _setupReady = false;
    _historyInjected = false;
    _userText = '';
    _assistantText = '';
    _pendingHistory = history;

    _emit({'type': 'state', 'state': 'connecting', 'status': 'Checking mic…'});

    final hasPerm =
        await _channel.invokeMethod<bool>('ensurePermission') ?? false;
    if (!hasPerm) {
      throw Exception(
        'Microphone permission denied. Please allow Microphone permission in Settings → Apps → AWG Portal.',
      );
    }

    _emit({
      'type': 'state',
      'state': 'connecting',
      'status': 'Connecting to Gemini 3.8 Live…',
    });

    final socket = await WebSocket.connect(wsUrl);
    _ws = socket;

    final setupCompleter = Completer<void>();
    final timeoutTimer = Timer(const Duration(seconds: 10), () {
      if (!setupCompleter.isCompleted) {
        setupCompleter.completeError(
          Exception('Gemini Live connection timed out waiting for setupComplete.'),
        );
      }
    });

    void markReady() {
      if (!_setupReady) {
        _setupReady = true;
      }
      if (timeoutTimer.isActive) timeoutTimer.cancel();
      if (!setupCompleter.isCompleted) {
        setupCompleter.complete();
      }
    }

    _wsSub = socket.listen(
      (rawData) {
        String? rawText;
        if (rawData is String) {
          rawText = rawData;
        } else if (rawData is List<int>) {
          try {
            rawText = utf8.decode(rawData);
          } catch (_) {
            return;
          }
        }
        if (rawText == null || rawText.isEmpty) return;

        Map<String, dynamic> msg;
        try {
          final decoded = jsonDecode(rawText);
          if (decoded is! Map) return;
          msg = Map<String, dynamic>.from(decoded);
        } catch (_) {
          return;
        }

        markReady();

        if ((msg['setupComplete'] != null || msg['setup_complete'] != null) &&
            !_historyInjected) {
          _historyInjected = true;
          if (_pendingHistory.isNotEmpty) {
            final recent = _pendingHistory
                .where((m) => (m['content'] ?? '').trim().isNotEmpty)
                .toList();
            final sliced = recent.length > 8
                ? recent.sublist(recent.length - 8)
                : recent;
            final turns = sliced.map((m) {
              final text = m['content'] ?? '';
              return {
                'role': m['role'] == 'assistant' ? 'model' : 'user',
                'parts': [
                  {
                    'text': text.length > 1200 ? text.substring(0, 1200) : text,
                  },
                ],
              };
            }).toList();
            if (turns.isNotEmpty) {
              try {
                socket.add(jsonEncode({
                  'clientContent': {
                    'turns': turns,
                    'turnComplete': false,
                  },
                }));
              } catch (_) {}
            }
          }
          _emit({
            'type': 'state',
            'state': _muted ? 'idle' : 'listening',
            'status': _muted ? 'Mic muted' : 'Listening…',
          });
        }

        if (msg['interactionStatus'] == 'IN_PROGRESS') {
          _emit({
            'type': 'state',
            'state': 'thinking',
            'status': 'Thinking…',
          });
        }

        final sc = msg['serverContent'];
        if (sc is Map) {
          if (sc['interrupted'] == true) {
            _channel.invokeMethod('flushPlayback').catchError((_) {});
            _emit({
              'type': 'state',
              'state': _muted ? 'idle' : 'listening',
              'status': _muted ? 'Mic muted' : 'Listening…',
            });
          }

          final modelTurn = sc['modelTurn'];
          if (modelTurn is Map && modelTurn['parts'] is List) {
            for (final rawPart in (modelTurn['parts'] as List)) {
              if (rawPart is! Map) continue;
              final inline = rawPart['inlineData'] ?? rawPart['inline_data'];
              if (inline is Map && inline['data'] != null) {
                final b64 = inline['data'].toString();
                if (b64.isNotEmpty) {
                  _emit({
                    'type': 'state',
                    'state': 'speaking',
                    'status': 'Speak anytime to interrupt',
                  });
                  _channel.invokeMethod('playPcm24k', {'data': b64}).catchError((_) {});
                }
              }
              final partText = rawPart['text']?.toString() ?? '';
              if (partText.isNotEmpty) {
                _assistantText += partText;
                _emit({'type': 'assistant_transcript', 'text': _assistantText});
              }
            }
          }

          final outT = sc['outputTranscription'] ?? sc['output_transcription'];
          if (outT is Map && outT['text'] != null) {
            _assistantText += outT['text'].toString();
            _emit({'type': 'assistant_transcript', 'text': _assistantText});
          }

          final inT = sc['inputTranscription'] ?? sc['input_transcription'];
          if (inT is Map && inT['text'] != null) {
            _userText += inT['text'].toString();
            _emit({'type': 'user_transcript', 'text': _userText.trim()});
          }

          if (sc['turnComplete'] == true) {
            _flushTurn();
            _emit({
              'type': 'state',
              'state': _muted ? 'idle' : 'listening',
              'status': _muted ? 'Mic muted' : 'Listening…',
            });
          }
        }

        if (msg['interactionStatus'] == 'IDLE' &&
            (_assistantText.trim().isNotEmpty || _userText.trim().isNotEmpty)) {
          _flushTurn();
          _emit({
            'type': 'state',
            'state': _muted ? 'idle' : 'listening',
            'status': _muted ? 'Mic muted' : 'Listening…',
          });
        }

        final toolCall = msg['toolCall'] ?? msg['tool_call'];
        if (toolCall is Map && toolCall['functionCalls'] is List) {
          for (final rawFc in (toolCall['functionCalls'] as List)) {
            if (rawFc is! Map) continue;
            _emit({
              'type': 'tool_call',
              'id': rawFc['id'],
              'name': rawFc['name'],
              'args': rawFc['args'] is Map
                  ? Map<String, dynamic>.from(rawFc['args'] as Map)
                  : <String, dynamic>{},
            });
          }
        }

        if (msg['error'] is Map) {
          final errMap = msg['error'] as Map;
          _emit({
            'type': 'error',
            'message': errMap['message']?.toString() ?? 'Gemini Live error',
          });
        }
      },
      onError: (Object err) {
        if (timeoutTimer.isActive) timeoutTimer.cancel();
        if (!setupCompleter.isCompleted) {
          setupCompleter.completeError(err);
        }
        _emit({
          'type': 'error',
          'message': 'Gemini Live connection error.',
        });
      },
      onDone: () {
        if (timeoutTimer.isActive) timeoutTimer.cancel();
        if (!setupCompleter.isCompleted) {
          setupCompleter.completeError(
            Exception('Gemini Live connection closed before setup completed.'),
          );
        }
        if (_ws == socket) {
          _ws = null;
          _emit({
            'type': 'closed',
            'code': socket.closeCode ?? 1000,
            'reason': socket.closeReason ?? '',
          });
        }
      },
    );

    // Send Live setup message immediately upon WebSocket connect
    socket.add(jsonEncode({
      'setup': {
        'model': 'models/$model',
        'generationConfig': {
          'responseModalities': ['AUDIO'],
        },
        'inputAudioTranscription': {},
        'outputAudioTranscription': {},
        'tools': [
          {'functionDeclarations': tools},
        ],
      },
    }));

    // Wait for setupComplete before starting mic stream
    await setupCompleter.future;

    _micSub = _audioStream.receiveBroadcastStream().listen((chunk) {
      if (!_setupReady || _muted || _ws == null) return;
      final b64 = chunk?.toString() ?? '';
      if (b64.isEmpty) return;
      try {
        _ws?.add(jsonEncode({
          'realtimeInput': {
            'audio': {
              'mimeType': 'audio/pcm;rate=16000',
              'data': b64,
            },
          },
        }));
      } catch (_) {}
    });

    await _channel.invokeMethod('startCapture');
    _emit({
      'type': 'state',
      'state': _muted ? 'idle' : 'listening',
      'status': _muted ? 'Mic muted' : 'Listening…',
    });
  }

  static const Set<String> _blockingTools = {
    'get_user_context',
    'get_goal_details',
    'get_recent_activity',
    'get_loans_and_insurance',
    'check_loan_eligibility',
    'get_wealth_opportunities',
    'get_product_catalog',
    'get_estimator_config',
    'search_knowledge_base',
  };

  static void sendToolResponse(
    String callId,
    String name,
    Map<String, dynamic> response,
  ) {
    final socket = _ws;
    if (socket == null) return;
    final fnResp = <String, dynamic>{
      'id': callId,
      'name': name,
      'response': response,
    };
    if (!_blockingTools.contains(name)) {
      fnResp['scheduling'] = 'INTERRUPTED';
    }
    try {
      socket.add(jsonEncode({
        'toolResponse': {
          'functionResponses': [fnResp],
        },
      }));
    } catch (_) {}
  }

  static void setMuted(bool muted) {
    _muted = muted;
    _channel.invokeMethod('setMuted', {'muted': muted}).catchError((_) {});
    if (muted && _ws != null) {
      try {
        _ws?.add(jsonEncode({
          'realtimeInput': {'audioStreamEnd': true},
        }));
      } catch (_) {}
      _emit({
        'type': 'state',
        'state': 'idle',
        'status': 'Mic muted — tap to unmute',
      });
    } else if (!muted && _ws != null) {
      _emit({
        'type': 'state',
        'state': 'listening',
        'status': 'Listening…',
      });
    }
  }

  static void stopLiveSession() {
    _micSub?.cancel();
    _micSub = null;
    _wsSub?.cancel();
    _wsSub = null;

    final socket = _ws;
    _ws = null;
    if (socket != null) {
      try {
        socket.add(jsonEncode({
          'realtimeInput': {'audioStreamEnd': true},
        }));
      } catch (_) {}
      try {
        socket.close();
      } catch (_) {}
    }

    _channel.invokeMethod('stopCapture').catchError((_) {});
    _muted = false;
    _setupReady = false;
    _historyInjected = false;
    _userText = '';
    _assistantText = '';
    _emit({'type': 'state', 'state': 'idle', 'status': ''});
  }

  static Future<void> startDictation() async {
    final hasPerm =
        await _channel.invokeMethod<bool>('ensurePermission') ?? false;
    if (!hasPerm) {
      throw Exception(
        'Microphone permission denied. Please allow Microphone permission in phone Settings.',
      );
    }
    await _channel.invokeMethod('startDictation');
  }

  static Future<Map<String, String>> stopDictation() async {
    final res =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('stopDictation');
    if (res == null) {
      return const {'audio_base64': '', 'mime_type': 'audio/wav'};
    }
    return {
      'audio_base64': res['audio_base64']?.toString() ?? '',
      'mime_type': res['mime_type']?.toString() ?? 'audio/wav',
    };
  }

  static void cancelDictation() {
    _channel.invokeMethod('cancelDictation').catchError((_) {});
  }
}
