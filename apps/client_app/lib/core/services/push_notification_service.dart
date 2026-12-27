import 'package:flutter/material.dart';

/// Local branch-aware notification token manager for on-premise MFI deployments.
/// Firebase Cloud Messaging is optional per MFI network policy.
class PushNotificationService {
  void Function(String location)? _navigate;

  void bindRouterNavigator(void Function(String location) navigate) {
    _navigate = navigate;
  }

  void openRoute(String route) {
    _navigate?.call(route);
  }

  Future<void> initialize({
    required String locale,
    bool requestPermissionNow = false,
  }) async {}

  Future<void> updateLocale(String locale) async {}

  Future<void> requestOsPermissionAndSyncToken({required String locale}) async {}

  Future<void> onSignedOut() async {}
}

final pushNotificationServiceProviderInstance = PushNotificationService();

/// Riverpod-compatible placeholder key accessed in app.dart & settings.
class PushNotificationBindings {
  static Widget buildDebugBadge() => const SizedBox.shrink();
}
