typedef GeminiLiveEventCallback = void Function(Map<String, dynamic> event);

class GeminiLiveBridge {
  static bool get isSupported => false;

  static Future<void> startLiveSession({
    required String wsUrl,
    required String model,
    required List<Map<String, dynamic>> tools,
    required List<Map<String, String>> history,
    required GeminiLiveEventCallback onEvent,
  }) async {
    throw UnsupportedError('Gemini Live audio bridge is supported on Flutter Web.');
  }

  static void sendToolResponse(
    String callId,
    String name,
    Map<String, dynamic> response,
  ) {}

  static void setMuted(bool muted) {}

  static void stopLiveSession() {}

  static Future<void> startDictation() async {
    throw UnsupportedError('Voice dictation is supported on Flutter Web.');
  }

  static Future<Map<String, String>> stopDictation() async {
    throw UnsupportedError('Voice dictation is supported on Flutter Web.');
  }

  static void cancelDictation() {}
}
