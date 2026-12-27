import 'dart:convert';
import 'dart:js_interop';

typedef GeminiLiveEventCallback = void Function(Map<String, dynamic> event);

@JS('AwgVoiceBridge.startLiveSession')
external JSPromise<JSAny?> _jsStartLiveSession(
  JSString wsUrl,
  JSString model,
  JSString toolsJson,
  JSString historyJson,
  JSFunction onEvent,
);

@JS('AwgVoiceBridge.sendToolResponse')
external void _jsSendToolResponse(
  JSString callId,
  JSString name,
  JSString responseJson,
);

@JS('AwgVoiceBridge.setMuted')
external void _jsSetMuted(JSBoolean muted);

@JS('AwgVoiceBridge.stopLiveSession')
external void _jsStopLiveSession();

@JS('AwgVoiceBridge.startDictation')
external JSPromise<JSAny?> _jsStartDictation();

@JS('AwgVoiceBridge.stopDictation')
external JSPromise<JSString> _jsStopDictation();

@JS('AwgVoiceBridge.cancelDictation')
external void _jsCancelDictation();

class GeminiLiveBridge {
  static bool get isSupported => true;

  static Future<void> startLiveSession({
    required String wsUrl,
    required String model,
    required List<Map<String, dynamic>> tools,
    required List<Map<String, String>> history,
    required GeminiLiveEventCallback onEvent,
  }) async {
    final callback = ((JSString rawEvent) {
      try {
        final decoded = jsonDecode(rawEvent.toDart);
        if (decoded is Map) {
          onEvent(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }).toJS;

    await _jsStartLiveSession(
      wsUrl.toJS,
      model.toJS,
      jsonEncode(tools).toJS,
      jsonEncode(history).toJS,
      callback,
    ).toDart;
  }

  static void sendToolResponse(
    String callId,
    String name,
    Map<String, dynamic> response,
  ) {
    _jsSendToolResponse(callId.toJS, name.toJS, jsonEncode(response).toJS);
  }

  static void setMuted(bool muted) {
    _jsSetMuted(muted.toJS);
  }

  static void stopLiveSession() {
    _jsStopLiveSession();
  }

  static Future<void> startDictation() async {
    await _jsStartDictation().toDart;
  }

  static Future<Map<String, String>> stopDictation() async {
    final raw = (await _jsStopDictation().toDart).toDart;
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return {
        'audio_base64': decoded['audio_base64']?.toString() ?? '',
        'mime_type': decoded['mime_type']?.toString() ?? 'audio/webm',
      };
    }
    return const {'audio_base64': '', 'mime_type': 'audio/webm'};
  }

  static void cancelDictation() {
    _jsCancelDictation();
  }
}
