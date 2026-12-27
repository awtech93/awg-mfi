import 'dart:convert';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Native (Android & iOS) YouTube streaming bridge powered by `webview_flutter`
/// with:
/// - `setMediaPlaybackRequiresUserGesture(false)` on Android &
///   `allowsInlineMediaPlayback: true` on iOS so Flutter Play/Pause buttons
///   never get silently blocked by WebView autoplay policies.
/// - Clean HTTPS app origin (`https://alphawolfgoals.com`) + `strict-origin-when-cross-origin`
///   referrer policy + non-`wv` mobile User-Agent so YouTube never rejects embeds
///   with Error 152/153.
/// - Subframe navigation allowed (`!request.isMainFrame`) so YouTube's internal
///   iframe/media bootstrap is never blocked.
/// - Automatic fallback to `youtube-nocookie.com` direct embed + one-tap
///   "Open in YouTube" fallback if an uploader disabled embedding (101/150).
class YouTubeEmbedBridge {
  WebViewController? _controller;
  void Function(int currentSeconds, int durationSeconds, bool isPlaying)?
      _onTelemetry;
  VoidCallback? _onEnded;
  VoidCallback? _onReady;
  void Function(int errorCode)? _onError;
  bool _isReady = false;
  int _lastDuration = 0;
  int _lastPosition = 0;
  bool _lastPlaying = false;
  bool _pendingPlay = false;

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
  }

  void _attachErrorHandler(void Function(int errorCode)? onError) {
    _onError = onError;
  }

  void _handleChannelMessage(String text) {
    if (!text.startsWith('{')) return;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) return;
      final event = decoded['event']?.toString();
      if (event == 'onReady') {
        _isReady = true;
        _onReady?.call();
        if (_pendingPlay) {
          _pendingPlay = false;
          play();
        }
        return;
      }
      if (event == 'onError') {
        final code = decoded['code'];
        if (code is num) {
          _onError?.call(code.toInt());
        }
        return;
      }
      if (event == 'infoDelivery') {
        final cur = decoded['currentTime'];
        final dur = decoded['duration'];
        final state = decoded['playerState'];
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
    } catch (_) {}
  }

  void _runJs(String script) {
    final c = _controller;
    if (c == null) return;
    c.runJavaScript(script).catchError((_) {});
  }

  void play() {
    if (!_isReady) {
      _pendingPlay = true;
      // Also attempt direct play in case the player is already interactive
      _runJs('window.awPlay && window.awPlay();');
      return;
    }
    _runJs('window.awPlay && window.awPlay();');
  }

  void pause() {
    _pendingPlay = false;
    if (!_isReady) return;
    _runJs('window.awPause && window.awPause();');
  }

  void seekTo(int seconds) {
    if (!_isReady) return;
    _runJs('window.awSeekTo && window.awSeekTo($seconds);');
  }

  void setPlaybackRate(double rate) {
    if (!_isReady) return;
    _runJs('window.awSetRate && window.awSetRate($rate);');
  }

  void setMuted(bool muted) {
    if (!_isReady) return;
    _runJs(
        'window.awSetMuted && window.awSetMuted(${muted ? 'true' : 'false'});');
  }

  void _bindController(WebViewController controller) {
    _controller = controller;
    _isReady = false;
  }

  void _unbindController(WebViewController controller) {
    if (identical(_controller, controller)) {
      _controller = null;
      _isReady = false;
      _pendingPlay = false;
      _onError = null;
    }
  }

  void dispose() {
    _controller = null;
    _onTelemetry = null;
    _onEnded = null;
    _onReady = null;
    _onError = null;
    _isReady = false;
    _pendingPlay = false;
  }
}

Widget buildYouTubeIframeSurface({
  required String videoId,
  required int startSeconds,
  required bool autoplay,
  required YouTubeEmbedBridge bridge,
}) {
  return _NativeYouTubePlayerWidget(
    key: ValueKey('yt-native-$videoId-$startSeconds'),
    videoId: videoId,
    startSeconds: startSeconds,
    autoplay: autoplay,
    bridge: bridge,
  );
}

class _NativeYouTubePlayerWidget extends StatefulWidget {
  final String videoId;
  final int startSeconds;
  final bool autoplay;
  final YouTubeEmbedBridge bridge;

  const _NativeYouTubePlayerWidget({
    super.key,
    required this.videoId,
    required this.startSeconds,
    required this.autoplay,
    required this.bridge,
  });

  @override
  State<_NativeYouTubePlayerWidget> createState() =>
      _NativeYouTubePlayerWidgetState();
}

class _NativeYouTubePlayerWidgetState
    extends State<_NativeYouTubePlayerWidget> {
  static const String _kEmbedOrigin = 'https://alphawolfgoals.com';
  static const String _kAndroidChromeUa =
      'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  late final WebViewController _controller;
  bool _triedDirectFallback = false;
  int? _fatalErrorCode;

  String get _safeId =>
      widget.videoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');

  String _buildPlayerHtml({
    required String videoId,
    required int startSeconds,
    required bool autoplay,
  }) {
    final safeId = videoId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final autoInt = autoplay ? 1 : 0;
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <meta name="referrer" content="strict-origin-when-cross-origin">
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body, #player { width: 100%; height: 100%; background: #000; overflow: hidden; }
    iframe { width: 100% !important; height: 100% !important; border: 0; }
  </style>
</head>
<body>
  <div id="player"></div>
  <script src="https://www.youtube.com/iframe_api"></script>
  <script>
    var player;
    var timer;
    function postMsg(obj) {
      try {
        if (window.AwYtChannel && window.AwYtChannel.postMessage) {
          window.AwYtChannel.postMessage(JSON.stringify(obj));
        }
      } catch (e) {}
    }
    function emitTelemetry() {
      if (!player || typeof player.getCurrentTime !== 'function') return;
      postMsg({
        event: 'infoDelivery',
        currentTime: player.getCurrentTime() || 0,
        duration: player.getDuration() || 0,
        playerState: player.getPlayerState ? player.getPlayerState() : -1
      });
    }
    function onYouTubeIframeAPIReady() {
      player = new YT.Player('player', {
        width: '100%',
        height: '100%',
        host: 'https://www.youtube.com',
        videoId: '$safeId',
        playerVars: {
          playsinline: 1,
          rel: 0,
          modestbranding: 1,
          controls: 1,
          fs: 1,
          autoplay: $autoInt,
          start: $startSeconds,
          enablejsapi: 1,
          origin: '$_kEmbedOrigin',
          widget_referrer: '$_kEmbedOrigin'
        },
        events: {
          onReady: function() {
            postMsg({ event: 'onReady' });
            emitTelemetry();
            if (timer) clearInterval(timer);
            timer = setInterval(emitTelemetry, 1000);
          },
          onStateChange: function() {
            emitTelemetry();
          },
          onError: function(e) {
            postMsg({ event: 'onError', code: e && e.data ? e.data : -1 });
          }
        }
      });
    }
    window.awPlay = function() { if (player && player.playVideo) player.playVideo(); };
    window.awPause = function() { if (player && player.pauseVideo) player.pauseVideo(); };
    window.awSeekTo = function(s) { if (player && player.seekTo) player.seekTo(s, true); };
    window.awSetRate = function(r) { if (player && player.setPlaybackRate) player.setPlaybackRate(r); };
    window.awSetMuted = function(m) {
      if (!player) return;
      if (m && player.mute) player.mute();
      if (!m && player.unMute) player.unMute();
    };
  </script>
</body>
</html>
''';
  }

  void _handlePlayerError(int code) {
    if (!mounted) return;
    // Retry once via direct youtube-nocookie.com embed with explicit Referer header
    if (!_triedDirectFallback && code != 100 && code != 101 && code != 150) {
      _triedDirectFallback = true;
      final fallbackUri = Uri.parse(
        'https://www.youtube-nocookie.com/embed/$_safeId'
        '?playsinline=1&rel=0&controls=1&fs=1&autoplay=1&start=${widget.startSeconds}',
      );
      _controller.loadRequest(
        fallbackUri,
        headers: const {'Referer': '$_kEmbedOrigin/'},
      );
      return;
    }
    setState(() => _fatalErrorCode = code);
  }

  Future<void> _openInYouTubeApp() async {
    final uri = Uri.parse(
      'https://www.youtube.com/watch?v=$_safeId&t=${widget.startSeconds}s',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();

    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params);

    if (controller.platform is AndroidWebViewController) {
      final androidController = controller.platform as AndroidWebViewController;
      androidController.setMediaPlaybackRequiresUserGesture(false);
    }

    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel(
        'AwYtChannel',
        onMessageReceived: (JavaScriptMessage message) {
          widget.bridge._handleChannelMessage(message.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) {
            // Never block subframe navigations (YouTube's internal embed/media frames)
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }
            final url = request.url;
            if (url.startsWith(_kEmbedOrigin) ||
                url.startsWith('https://www.youtube.com') ||
                url.startsWith('https://www.youtube-nocookie.com') ||
                url.startsWith('https://m.youtube.com') ||
                url.startsWith('about:')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );

    if (defaultTargetPlatform == TargetPlatform.android) {
      controller.setUserAgent(_kAndroidChromeUa);
    }

    controller.loadHtmlString(
      _buildPlayerHtml(
        videoId: widget.videoId,
        startSeconds: widget.startSeconds,
        autoplay: widget.autoplay,
      ),
      baseUrl: _kEmbedOrigin,
    );

    _controller = controller;
    widget.bridge._bindController(_controller);
    widget.bridge._attachErrorHandler(_handlePlayerError);
  }

  @override
  void dispose() {
    widget.bridge._unbindController(_controller);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controller),
        if (_fatalErrorCode != null)
          Container(
            color: Colors.black.withValues(alpha: 0.85),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.play_circle_outline_rounded,
                  color: Colors.white70,
                  size: 40,
                ),
                const SizedBox(height: 8),
                const Text(
                  'This video cannot play embedded (restricted by YouTube).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _openInYouTubeApp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A4D64),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Watch in YouTube'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
