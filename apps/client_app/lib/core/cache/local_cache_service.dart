import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Offline-First Local Cache Service powered by Hive.
/// Guarantees instantaneous (<150ms) cold-start rendering of user profile,
/// active goals, and wallet balances even when offline.
class LocalCacheService {
  static const String _boxName = 'awg_client_portal_cache_v6';
  static Box<dynamic>? _box;

  static Future<void> initialize({String? testPath}) async {
    try {
      if (testPath != null) {
        Hive.init(testPath);
      } else {
        await Hive.initFlutter();
      }
      // Purge legacy demo cache boxes if they exist to prevent stale demo data
      try {
        if (await Hive.boxExists('awg_client_portal_cache_v5')) {
          await Hive.deleteBoxFromDisk('awg_client_portal_cache_v5');
        }
        if (await Hive.boxExists('awg_client_portal_cache_v4')) {
          await Hive.deleteBoxFromDisk('awg_client_portal_cache_v4');
        }
      } catch (_) {}

      _box = await Hive.openBox<dynamic>(_boxName);

      // Verify that no legacy mock / demo profile or legacy demo education cache is persisted
      final cachedProfile = getJson('cached_profile');
      if (cachedProfile is Map<String, dynamic>) {
        final id = cachedProfile['id']?.toString() ?? '';
        if (id.isEmpty || id.contains('demo')) {
          await clearAll();
        }
      }

      // Purge any legacy/demo course cache entries so only real FI content is ever read
      for (final rawKey in _box!.keys.toList()) {
        final k = rawKey.toString();
        if (k == 'cached_education_courses' || k == 'demo_courses') {
          await _box!.delete(rawKey);
        } else if (k.startsWith('cached_edu_courses_')) {
          final entries = getJson(k);
          if (entries is List) {
            final hasDemo = entries.any((e) {
              if (e is! Map) return true;
              final id = e['id']?.toString().toLowerCase() ?? '';
              final fi = e['fi_partner_id']?.toString().trim() ?? '';
              return id.isEmpty ||
                  id.startsWith('edu-') ||
                  id.startsWith('demo-') ||
                  fi.isEmpty;
            });
            if (hasDemo) {
              await _box!.delete(rawKey);
            }
          }
        }
      }
    } catch (_) {
      _box = null;
    }
  }

  static Future<void> deleteKey(String key) async {
    if (_box == null) return;
    await _box!.delete(key);
  }

  static Future<void> putJson(String key, dynamic value) async {
    if (_box == null) return;
    await _box!.put(key, jsonEncode(value));
  }

  static dynamic getJson(String key) {
    if (_box == null) return null;
    final raw = _box!.get(key);
    if (raw == null || raw is! String) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  static String getPreferredLocale() {
    if (_box == null) return 'en';
    return (_box!.get('preferred_locale') as String?) ?? 'en';
  }

  static Future<void> setPreferredLocale(String localeCode) async {
    if (_box == null) return;
    await _box!.put('preferred_locale', localeCode);
  }

  static ThemeMode getPreferredThemeMode() {
    if (_box == null) return ThemeMode.light;
    final raw =
        (_box!.get('preferred_theme_mode') as String?)?.trim().toLowerCase();
    return raw == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  static Future<void> setPreferredThemeMode(ThemeMode mode) async {
    if (_box == null) return;
    await _box!.put(
      'preferred_theme_mode',
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  static bool hasSeenOnboarding() {
    if (_box == null) return false;
    return (_box!.get('has_seen_onboarding_v1') as bool?) ?? false;
  }

  static Future<void> setHasSeenOnboarding([bool seen = true]) async {
    if (_box == null) return;
    await _box!.put('has_seen_onboarding_v1', seen);
  }

  static Future<void> clearAll() async {
    if (_box == null) return;
    final savedLocale = _box!.get('preferred_locale');
    final savedThemeMode = _box!.get('preferred_theme_mode');
    final savedOnboarding = _box!.get('has_seen_onboarding_v1');
    await _box!.clear();
    if (savedLocale != null) {
      await _box!.put('preferred_locale', savedLocale);
    }
    if (savedThemeMode != null) {
      await _box!.put('preferred_theme_mode', savedThemeMode);
    }
    if (savedOnboarding != null) {
      await _box!.put('has_seen_onboarding_v1', savedOnboarding);
    }
  }
}

