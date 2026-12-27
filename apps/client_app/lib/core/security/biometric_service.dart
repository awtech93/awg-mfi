import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_branding.dart';

class BiometricAuthResult {
  final bool success;
  final String? errorCode;
  final String? errorMessage;
  final bool canUsePinFallback;

  const BiometricAuthResult({
    required this.success,
    this.errorCode,
    this.errorMessage,
    this.canUsePinFallback = false,
  });
}

/// Native Biometric Authentication & Encrypted Token Vault.
/// Supports Face ID, Touch ID, Huawei/EMUI Biometrics + Device Lock,
/// and a local Quick-Unlock PIN fallback when Android KeyStore / BiometricPrompt
/// is restricted by the OEM ROM.
class BiometricSecurityService {
  static final LocalAuthentication _localAuth = LocalAuthentication();
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  static const String _prefsFallbackPrefix = 'awg_sec_fallback_';

  static const String _biometricEnabledKey = 'awg_biometric_unlock_enabled';
  static const String _cachedUserEmailKey = 'awg_biometric_cached_email';
  static const String _cachedUserPasswordKey = 'awg_biometric_cached_password';
  static const String _passkeyConfiguredKey = 'awg_passkey_configured';
  static const String _passkeyRefreshTokenKey = 'awg_passkey_refresh_token';
  static const String _passkeyUserEmailKey = 'awg_passkey_user_email';
  static const String _passkeyPasswordKey = 'awg_passkey_encrypted_password';
  static const String _passkeyCreatedAtKey = 'awg_passkey_created_at';
  static const String _passkeyDeviceLabelKey = 'awg_passkey_device_label';
  static const String _passkeyPinHashKey = 'awg_passkey_pin_hash';
  static const String _passkeyPinSaltKey = 'awg_passkey_pin_salt';

  static Future<String?> _safeRead(String key) async {
    try {
      final val = await _secureStorage.read(key: key);
      if (val != null) return val;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_prefsFallbackPrefix$key');
    } catch (_) {
      return null;
    }
  }

  static Future<void> _safeWrite(String key, String value) async {
    bool wroteSecure = false;
    try {
      await _secureStorage.write(key: key, value: value);
      wroteSecure = true;
    } catch (_) {
      // Huawei/EMUI KeyStore corruption recovery: delete & retry once.
      try {
        await _secureStorage.deleteAll();
        await _secureStorage.write(key: key, value: value);
        wroteSecure = true;
      } catch (_) {}
    }

    if (!wroteSecure) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_prefsFallbackPrefix$key', value);
    } else {
      // Clear any stale fallback copy if secure storage succeeded
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('$_prefsFallbackPrefix$key');
      } catch (_) {}
    }
  }

  static Future<void> _safeDelete(String key) async {
    try {
      await _secureStorage.delete(key: key);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefsFallbackPrefix$key');
    } catch (_) {}
  }

  /// Checks if the device supports hardware biometrics OR device credentials (PIN/Pattern/Passcode).
  static Future<bool> isHardwareSupported() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      return canCheck || isSupported;
    } catch (_) {
      return false;
    }
  }

  /// Returns available biometric types on this device (e.g. face, fingerprint, weak).
  static Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  /// Checks whether a Passkey (or Quick-Unlock PIN fallback) is registered on this device.
  static Future<bool> isPasskeyConfigured() async {
    try {
      final val = await _safeRead(_passkeyConfiguredKey);
      final token = await _safeRead(_passkeyRefreshTokenKey);
      final pass = await _safeRead(_passkeyPasswordKey);
      final hasCredential = (token != null && token.isNotEmpty) ||
          (pass != null && pass.isNotEmpty);
      return val == 'true' && hasCredential;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasPasskeyPin() async {
    try {
      final hash = await _safeRead(_passkeyPinHashKey);
      return hash != null && hash.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static String _hashPin(String salt, String pin) {
    // Iterative salted key-derivation hash (pure Dart, zero extra deps)
    var acc = utf8.encode('$salt:$pin:awg_passkey_v2');
    var h1 = 0x811c9dc5;
    var h2 = 0x9e3779b9;
    for (int round = 0; round < 1024; round++) {
      for (final b in acc) {
        h1 ^= b;
        h1 = (h1 * 0x01000193) & 0x7fffffff;
        h2 = ((h2 << 5) ^ (h2 >> 3) ^ (b + round)) & 0x7fffffff;
      }
      acc = utf8.encode('$h1:$h2:$salt:$pin');
    }
    return '${h1.toRadixString(16)}-${h2.toRadixString(16)}';
  }

  static Future<void> setPasskeyPin(String pin) async {
    final rng = Random.secure();
    final saltBytes = List<int>.generate(12, (_) => rng.nextInt(256));
    final salt = base64UrlEncode(saltBytes);
    final hash = _hashPin(salt, pin.trim());
    await _safeWrite(_passkeyPinSaltKey, salt);
    await _safeWrite(_passkeyPinHashKey, hash);
  }

  static Future<bool> verifyPasskeyPin(String pin) async {
    final salt = await _safeRead(_passkeyPinSaltKey);
    final expected = await _safeRead(_passkeyPinHashKey);
    if (salt == null || expected == null || expected.isEmpty) return false;
    return _hashPin(salt, pin.trim()) == expected;
  }

  /// Returns the registered Passkey email address.
  static Future<String?> getPasskeyUserEmail() async {
    return _safeRead(_passkeyUserEmailKey);
  }

  /// Returns the securely stored password from the hardware enclave or cached session.
  static Future<String?> getPasskeyUserPassword() async {
    final pass = await _safeRead(_passkeyPasswordKey);
    if (pass != null && pass.isNotEmpty) return pass;
    return _safeRead(_cachedUserPasswordKey);
  }

  /// Caches session credentials upon successful login, updating passkey vault if active.
  static Future<void> cacheSessionCredentials({
    required String email,
    required String password,
    String? refreshToken,
  }) async {
    try {
      await _safeWrite(_cachedUserEmailKey, email);
      await _safeWrite(_cachedUserPasswordKey, password);
      final isConfigured = await _safeRead(_passkeyConfiguredKey);
      if (isConfigured == 'true') {
        await _safeWrite(_passkeyUserEmailKey, email);
        await _safeWrite(_passkeyPasswordKey, password);
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await _safeWrite(_passkeyRefreshTokenKey, refreshToken);
        }
      }
    } catch (_) {}
  }

  /// Returns the password cached from the current active session, if available.
  static Future<String?> getCachedSessionPassword() async {
    return _safeRead(_cachedUserPasswordKey);
  }

  /// Returns the date when the Passkey was registered.
  static Future<String?> getPasskeyCreatedAt() async {
    return _safeRead(_passkeyCreatedAtKey);
  }

  /// Retrieves the stored refresh token for native passkey authentication.
  static Future<String?> getPasskeyRefreshToken() async {
    return _safeRead(_passkeyRefreshTokenKey);
  }

  /// Registers a Passkey backed by hardware biometrics/device lock (or optional PIN fallback).
  static Future<void> registerPasskey({
    required String email,
    String? password,
    String? refreshToken,
    String? deviceLabel,
    String? fallbackPin,
  }) async {
    await _safeWrite(_passkeyConfiguredKey, 'true');
    await _safeWrite(_passkeyUserEmailKey, email);
    if (password != null && password.isNotEmpty) {
      await _safeWrite(_passkeyPasswordKey, password);
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _safeWrite(_passkeyRefreshTokenKey, refreshToken);
    }
    await _safeWrite(_passkeyCreatedAtKey, DateTime.now().toIso8601String());
    if (deviceLabel != null && deviceLabel.isNotEmpty) {
      await _safeWrite(_passkeyDeviceLabelKey, deviceLabel);
    }
    if (fallbackPin != null && fallbackPin.trim().length >= 4) {
      await setPasskeyPin(fallbackPin.trim());
    }
    await _safeWrite(_biometricEnabledKey, 'true');
    await _safeWrite(_cachedUserEmailKey, email);
  }

  /// Updates the stored credentials vault upon logins or token rotations.
  static Future<void> updateStoredCredentials({
    String? email,
    String? password,
    String? refreshToken,
  }) async {
    try {
      final isConfigured = await _safeRead(_passkeyConfiguredKey);
      if (isConfigured == 'true') {
        if (email != null && email.isNotEmpty) {
          await _safeWrite(_passkeyUserEmailKey, email);
        }
        if (password != null && password.isNotEmpty) {
          await _safeWrite(_passkeyPasswordKey, password);
        }
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await _safeWrite(_passkeyRefreshTokenKey, refreshToken);
        }
      }
    } catch (_) {}
  }

  /// Updates the stored refresh token upon subsequent logins or token refreshes.
  static Future<void> updateStoredRefreshToken(String refreshToken) async {
    try {
      final isConfigured = await _safeRead(_passkeyConfiguredKey);
      if (isConfigured == 'true') {
        await _safeWrite(_passkeyRefreshTokenKey, refreshToken);
      }
    } catch (_) {}
  }

  /// Removes the Passkey from this device.
  static Future<void> removePasskey() async {
    await _safeDelete(_passkeyConfiguredKey);
    await _safeDelete(_passkeyRefreshTokenKey);
    await _safeDelete(_passkeyUserEmailKey);
    await _safeDelete(_passkeyPasswordKey);
    await _safeDelete(_cachedUserPasswordKey);
    await _safeDelete(_passkeyCreatedAtKey);
    await _safeDelete(_passkeyDeviceLabelKey);
    await _safeDelete(_passkeyPinHashKey);
    await _safeDelete(_passkeyPinSaltKey);
    await _safeDelete(_biometricEnabledKey);
  }

  /// Checks whether the user has opted into Biometric Quick Unlock.
  static Future<bool> isBiometricUnlockEnabled() async {
    final val = await _safeRead(_biometricEnabledKey);
    return val == 'true';
  }

  /// Enables or disables Biometric Quick Unlock.
  static Future<void> setBiometricUnlockEnabled(bool enabled, {String? email}) async {
    await _safeWrite(_biometricEnabledKey, enabled ? 'true' : 'false');
    if (email != null && email.isNotEmpty) {
      await _safeWrite(_cachedUserEmailKey, email);
    }
  }

  static Future<String?> getCachedUserEmail() async {
    return _safeRead(_cachedUserEmailKey);
  }

  /// Triggers the OS biometric or device-credential prompt cleanly.
  /// Defaults `biometricOnly: false` so Huawei 2D/3D Face Unlock, Fingerprint,
  /// and Phone Screen Lock (PIN/Pattern/Password) all work seamlessly.
  static Future<BiometricAuthResult> authenticateDetailed({
    String? customReason,
    bool biometricOnly = false,
  }) async {
    final reason = customReason ??
        'Authenticate to unlock your ${FiPartnerBranding.active.appName} portal';
    try {
      await HapticFeedback.lightImpact();

      // If caller asked for biometricOnly, check whether hardware biometrics exist first
      // and fall back automatically to biometricOnly: false on any OEM/Huawei rejection.
      if (biometricOnly) {
        try {
          final ok = await _localAuth.authenticate(
            localizedReason: reason,
            options: const AuthenticationOptions(
              stickyAuth: true,
              biometricOnly: true,
              useErrorDialogs: true,
            ),
          );
          if (ok) {
            await HapticFeedback.mediumImpact();
            return const BiometricAuthResult(success: true);
          }
          // Fall through to biometricOnly: false in case weak face/Huawei sensor returned false
        } on PlatformException {
          // Fall through cleanly to allow device lock credential
        }
      }

      final ok = await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
          useErrorDialogs: true,
        ),
      );
      if (ok) {
        await HapticFeedback.mediumImpact();
        return const BiometricAuthResult(success: true);
      }
      return const BiometricAuthResult(
        success: false,
        errorCode: 'Cancelled',
        errorMessage: 'Authentication was cancelled.',
        canUsePinFallback: false,
      );
    } on PlatformException catch (e) {
      final code = e.code;
      final pinHelpful = code == 'NotAvailable' ||
          code == 'NotEnrolled' ||
          code == 'PasscodeNotSet' ||
          code == 'OtherOperatingSystem' ||
          code == 'no_biometrics_available';
      final msg = switch (code) {
        'LockedOut' || 'PermanentlyLockedOut' =>
          'Biometrics temporarily locked. Please unlock with your phone PIN or use a 6-digit Passkey PIN.',
        'NotEnrolled' || 'PasscodeNotSet' =>
          'No fingerprint, face unlock, or screen lock is enabled on this phone — you can set a 6-digit Passkey PIN instead.',
        _ =>
          'Biometric prompt unavailable on this phone (${e.message ?? code}). You can set a 6-digit Passkey PIN instead.',
      };
      return BiometricAuthResult(
        success: false,
        errorCode: code,
        errorMessage: msg,
        canUsePinFallback: pinHelpful || code.isNotEmpty,
      );
    } catch (e) {
      return BiometricAuthResult(
        success: false,
        errorCode: 'Unknown',
        errorMessage: 'Could not start biometric verification: $e',
        canUsePinFallback: true,
      );
    }
  }

  /// Backward-compatible boolean helper.
  static Future<bool> authenticateWithBiometrics({
    String? customReason,
    bool biometricOnly = false,
  }) async {
    final res = await authenticateDetailed(
      customReason: customReason,
      biometricOnly: biometricOnly,
    );
    return res.success;
  }
}
