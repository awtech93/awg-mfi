import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/cache/local_cache_service.dart';
import 'core/utils/currency_formatter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Local Offline Hive Cache (<50ms)
  await LocalCacheService.initialize().timeout(
    const Duration(seconds: 4),
    onTimeout: () {},
  );

  // 2. Initialize single-currency formatter (zero Supabase / zero FX)
  await CurrencyFormatter.initialize();

  runApp(
    const ProviderScope(
      child: AwgMfiClientApp(),
    ),
  );
}
