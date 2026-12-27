import 'package:flutter/material.dart';

/// Controller bridge for embedded YouTube playback across Web (IFrame)
/// and Native platforms (Interactive player fallback).
class YouTubeEmbedBridge {
  bool get isWebIframeSupported => false;

  void attach({
    void Function(int currentSeconds, int durationSeconds, bool isPlaying)?
        onTelemetry,
    VoidCallback? onEnded,
    VoidCallback? onReady,
  }) {}

  void play() {}

  void pause() {}

  void seekTo(int seconds) {}

  void setPlaybackRate(double rate) {}

  void setMuted(bool muted) {}

  void dispose() {}
}

Widget buildYouTubeIframeSurface({
  required String videoId,
  required int startSeconds,
  required bool autoplay,
  required YouTubeEmbedBridge bridge,
}) {
  return const SizedBox.shrink();
}
