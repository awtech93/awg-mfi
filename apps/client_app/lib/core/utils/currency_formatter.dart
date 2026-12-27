import 'package:intl/intl.dart';
import '../config/app_branding.dart';

/// Single-currency formatter locked to the active MFI operating currency.
/// Zero Supabase or multi-currency FX rate lookups.
class CurrencyFormatter {
  static const Set<String> _decimalCurrencies = {'USD', 'EUR', 'GBP'};

  static const Map<String, String> _symbols = {
    'XAF': 'FCFA',
    'XOF': 'FCFA',
    'EUR': '€',
    'USD': '\$',
    'GBP': '£',
    'NGN': '₦',
    'KES': 'KSh',
    'GHS': '₵',
    'ZAR': 'R',
  };

  static String get activeCurrency => MfiPartnerBranding.active.currency;

  static Future<void> initialize() async {}

  static String rawSymbolFor([String? currencyCode]) {
    final code = (currencyCode ?? activeCurrency).trim().toUpperCase();
    return _symbols[code] ?? code;
  }

  static String format(num amount, {String? currencyCode}) {
    final code = (currencyCode ?? activeCurrency).trim().toUpperCase();
    final isDecimal = _decimalCurrencies.contains(code);
    final fmt = NumberFormat(isDecimal ? '#,##0.00' : '#,##0', 'en_US');
    final formatted = fmt.format(amount);
    final sym = rawSymbolFor(code);
    return isDecimal ? '$sym$formatted' : '$formatted $sym';
  }

  static String formatCompact(num amount, {String? currencyCode}) {
    final code = (currencyCode ?? activeCurrency).trim().toUpperCase();
    final sym = rawSymbolFor(code);
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 1e9) return '$sign${(abs / 1e9).toStringAsFixed(1)}B $sym';
    if (abs >= 1e6) return '$sign${(abs / 1e6).toStringAsFixed(1)}M $sym';
    if (abs >= 1e3) return '$sign${(abs / 1e3).toStringAsFixed(1)}K $sym';
    return format(amount, currencyCode: code);
  }
}
