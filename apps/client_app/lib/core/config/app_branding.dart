import 'package:flutter/material.dart';

/// 100% HARD-CODED COMPILE-TIME MFI PARTNER BRANDING SPECIFICATION.
///
/// Design Philosophy:
/// - ZERO database queries or RPC calls for branding.
/// - Single operating currency per MFI build (no multi-currency FX wallets).
/// - To generate a native app for a new MFI partner:
///   pass `--dart-define=MFI_PARTNER=<slug> --dart-define=API_BASE_URL=https://api.mfi.local/api/v1`.
class MfiPartnerBranding {
  final String mfiPartnerId;
  final String slug;
  final String appName;
  String get partnerName => appName;
  final String shortBrandMonogram;
  final String companyName;
  final String advisorTitle;
  final String advisorVersionBadge;

  /// Material 3 Color Palette
  final Color primaryColor;
  final Color primaryDarkColor;
  final Color secondaryColor;
  final Color accentColor;
  final Color backgroundColor;
  final Color surfaceColor;
  final Color cardColor;

  /// Bundled Local Asset Paths
  final String logoLightAsset;
  final String logoDarkAsset;
  final String appIconAsset;

  /// Single Locked Operating Currency (Zero multi-currency FX)
  final String currency;
  final String jurisdictionLabel;

  /// Feature Toggles
  final bool enableLoans;
  final bool enableInsurance;
  final bool enableSavingsProducts;
  final bool enableEducation;
  final bool enableAdvisorVoiceMode;

  /// Support Coordinates
  final String supportEmail;
  final String supportPhone;
  final String termsUrl;
  final String privacyUrl;

  const MfiPartnerBranding({
    required this.mfiPartnerId,
    required this.slug,
    required this.appName,
    required this.shortBrandMonogram,
    required this.companyName,
    this.advisorTitle = 'Financial Advisor',
    this.advisorVersionBadge = 'V4.0',
    required this.primaryColor,
    required this.primaryDarkColor,
    required this.secondaryColor,
    required this.accentColor,
    this.backgroundColor = const Color(0xFFF6F9FB),
    this.surfaceColor = const Color(0xFFFFFFFF),
    this.cardColor = const Color(0xFFFFFFFF),
    required this.logoLightAsset,
    required this.logoDarkAsset,
    required this.appIconAsset,
    required this.currency,
    required this.jurisdictionLabel,
    this.enableLoans = true,
    this.enableInsurance = true,
    this.enableSavingsProducts = true,
    this.enableEducation = true,
    this.enableAdvisorVoiceMode = true,
    required this.supportEmail,
    required this.supportPhone,
    required this.termsUrl,
    required this.privacyUrl,
  });

  static const MfiPartnerBranding alphaWolfMfi = MfiPartnerBranding(
    mfiPartnerId: 'awg-mfi-hq',
    slug: 'awg-mfi',
    appName: 'Alpha Wolf MFI',
    shortBrandMonogram: 'MFI',
    companyName: 'Alpha Wolf Microfinance Institution',
    advisorTitle: 'Financial Advisor',
    advisorVersionBadge: 'V4.0',
    primaryColor: Color(0xFF0A4D64),
    primaryDarkColor: Color(0xFF063242),
    secondaryColor: Color(0xFF10B981),
    accentColor: Color(0xFF0284C7),
    logoLightAsset: 'assets/branding/awg/logo_light.png',
    logoDarkAsset: 'assets/branding/awg/logo_dark.png',
    appIconAsset: 'assets/branding/awg/icon.png',
    currency: 'XAF',
    jurisdictionLabel: 'COBAC / EMF Regulated',
    supportEmail: 'support@alphawolfmfi.local',
    supportPhone: '+237 233 40 00 00',
    termsUrl: 'https://alphawolfmfi.local/terms',
    privacyUrl: 'https://alphawolfmfi.local/privacy',
  );

  static const MfiPartnerBranding defaultActivePreset = alphaWolfMfi;

  static const String _compileTimePartnerSlug = String.fromEnvironment(
    'MFI_PARTNER',
    defaultValue: '',
  );

  static MfiPartnerBranding get active {
    switch (_compileTimePartnerSlug.toLowerCase()) {
      case 'awg-mfi':
      case 'awg':
      default:
        return defaultActivePreset;
    }
  }
}

/// Backward-compatible type alias for existing theme tokens & shared widgets.
typedef FiPartnerBranding = MfiPartnerBranding;
