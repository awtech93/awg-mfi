import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

@JS('window')
external _JSWindow get _jsWindow;

@JS('document')
external _JSDocument get _jsDocument;

extension type _JSWindow(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
  external void postMessage(JSAny? message, String targetOrigin);
}

extension type _JSDocument(JSObject _) implements JSObject {
  external _JSIFrameElement createElement(String tagName);
}

extension type _JSIFrameElement(JSObject _) implements JSObject {
  external set id(String value);
  external set src(String value);
  external set allow(String value);
  external set allowFullscreen(bool value);
  external _JSCssStyle get style;
  external _JSWindow? get contentWindow;
  external void setAttribute(String name, String value);
  external void addEventListener(String type, JSFunction listener);
}

extension type _JSCssStyle(JSObject _) implements JSObject {
  external set border(String value);
  external set width(String value);
  external set height(String value);
  external set display(String value);
}

extension type _JSMessageEvent(JSObject _) implements JSObject {
  external JSAny? get data;
}

class YouTubeEmbedBridge {
  static int _viewCounter = 0;

  _JSIFrameElement? _iframe;
  JSFunction? _messageHandler;
  void Function(int currentSeconds, int durationSeconds, bool isPlaying)?
      _onTelemetry;
  VoidCallback? _onEnded;
  VoidCallback? _onReady;
  bool _isReady = false;
  int _lastDuration = 0;
  int _lastPosition = 0;
  bool _lastPlaying = false;

  bool get isWebIframeSupported => true;

  void attach({
    void Function(int currentSeconds, int durationSeconds, bool isPlaying)?
        onTelemetry,
    VoidCallback? onEnded,
    VoidCallback? onReady,
  }) {
    _onTelemetry = onTelemetry;
    _onEnded = onEnded;
    _onReady = onReady;
    _ensureMessageListener();
  }

  void _ensureMessageListener() {
    if (_messageHandler != null) return;
    _messageHandler = ((JSObject rawEvent) {
      final data = _JSMessageEvent(rawEvent).data;
      if (data == null || !data.isA<JSString>()) return;
      final text = (data as JSString).toDart;
      if (!text.startsWith('{')) return;
      try {
        final decoded = jsonDecode(text);
        if (decoded is! Map<String, dynamic>) return;
        final event = decoded['event']?.toString();
        if (event == 'onReady') {
          _isReady = true;
          _onReady?.call();
          return;
        }
        if (event == 'infoDelivery') {
          final info = decoded['info'];
          if (info is Map<String, dynamic>) {
            final cur = info['currentTime'];
            final dur = info['duration'];
            final state = info['playerState'];
            if (cur is num) _lastPosition = cur.round();
            if (dur is num && dur > 0) _lastDuration = dur.round();
            if (state is num) {
              final st = state.toInt();
              _lastPlaying = st == 1;
              if (st == 0) {
                _onEnded?.call();
              }
            }
            _onTelemetry?.call(_lastPosition, _lastDuration, _lastPlaying);
          }
        }
      } catch (_) {}
    }).toJS;
    _jsWindow.addEventListener('message', _messageHandler!);
  }

  void _sendHandshake() {
    final cw = _iframe?.contentWindow;
    if (cw == null) return;
    cw.postMessage(
      jsonEncode({'event': 'listening', 'id': 'aw-yt-player'}).toJS,
      '*',
    );
  }

  void _sendCommand(String func, [List<dynamic> args = const []]) {
    final cw = _iframe?.contentWindow;
    if (cw == null) return;
    cw.postMessage(
      jsonEncode({
        'event': 'command',
        'func': func,
        'args': args,
      }).toJS,
      '*',
    );
  }

  void play() => _sendCommand('playVideo');

  void pause() => _sendCommand('pauseVideo');

  void seekTo(int seconds) {
    if (_isReady) {
      _sendCommand('seekTo', [seconds, true]);
    }
  }

  void setPlaybackRate(double rate) {
    _sendCommand('setPlaybackRate', [rate]);
  }

  void setMuted(bool muted) {
    _sendCommand(muted ? 'mute' : 'unMute');
  }

  String registerFrame({
    required String videoId,
    required int startSeconds,
    required bool autoplay,
  }) {
    _viewCounter++;
    final viewType = 'aw-yt-iframe-$videoId-$_viewCounter';
    final embedUrl = Uri.https('www.youtube.com', '/embed/$videoId', {
      'start': startSeconds.toString(),
      'autoplay': autoplay ? '1' : '0',
      'enablejsapi': '1',
      'playsinline': '1',
      'rel': '0',
      'modestbranding': '1',
      'fs': '1',
      'controls': '1',
    }).toString();

    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final iframe = _jsDocument.createElement('iframe');
      iframe.id = 'aw-yt-iframe-$viewId';
      iframe.src = embedUrl;
      iframe.allow =
          'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; fullscreen';
      iframe.allowFullscreen = true;
      iframe.setAttribute('allowfullscreen', 'true');
      iframe.style.border = '0';
      iframe.style.width = '100%';
      iframe.style.height = '100%';
      iframe.style.display = 'block';
      _iframe = iframe;
      iframe.addEventListener(
        'load',
        ((JSObject _) {
          _sendHandshake();
        }).toJS,
      );
      return iframe;
    });

    return viewType;
  }

  void dispose() {
    if (_messageHandler != null) {
      _jsWindow.removeEventListener('message', _messageHandler!);
      _messageHandler = null;
    }
    _iframe = null;
    _onTelemetry = null;
    _onEnded = null;
    _onReady = null;
  }
}

Widget buildYouTubeIframeSurface({
  required String videoId,
  required int startSeconds,
  required bool autoplay,
  required YouTubeEmbedBridge bridge,
}) {
  return _YouTubeIframeWidget(
    key: ValueKey('yt-$videoId-$startSeconds'),
    videoId: videoId,
    startSeconds: startSeconds,
    autoplay: autoplay,
    bridge: bridge,
  );
}

class _YouTubeIframeWidget extends StatefulWidget {
  final String videoId;
  final int startSeconds;
  final bool autoplay;
  final YouTubeEmbedBridge bridge;

  const _YouTubeIframeWidget({
    super.key,
    required this.videoId,
    required this.startSeconds,
    required this.autoplay,
    required this.bridge,
  });

  @override
  State<_YouTubeIframeWidget> createState() => _YouTubeIframeWidgetState();
}

class _YouTubeIframeWidgetState extends State<_YouTubeIframeWidget> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = widget.bridge.registerFrame(
      videoId: widget.videoId,
      startSeconds: widget.startSeconds,
      autoplay: widget.autoplay,
    );
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
