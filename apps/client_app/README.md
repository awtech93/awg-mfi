# Native Flutter Mobile Client Portal (`/app`)

This is the native iOS & Android Flutter application for the **Alpha Wolf & FI Partner Client Portal**.

## Key Architectural Principles

1. **100% Hard-Coded Build-Time Branding (Zero DB Lookups)**:
   - There are **zero database queries or RPC calls** to fetch partner logos, colors, or names.
   - All branding, colors, typography, default currencies, feature toggles, and `fiPartnerId` UUIDs are compiled directly into the native binary inside [`lib/core/config/app_branding.dart`](./lib/core/config/app_branding.dart).
   - Cold launches paint the branded interface in **under 150ms** with zero network latency.

2. **How to Rebrand for a New FI Partner in 2 Minutes**:
   - **Step 1**: Open [`lib/core/config/app_branding.dart`](./lib/core/config/app_branding.dart).
   - **Step 2**: Add or edit a `FiPartnerBranding` preset with the partner's `fiPartnerId` (matching `public.fi_partners.id` in Supabase), `slug`, `appName`, color hex codes, and currency settings.
   - **Step 3**: Set `static const FiPartnerBranding active = yourPartnerPreset;` (or pass `--dart-define=FI_PARTNER=ecobank` at build time).
   - **Step 4**: Place the partner's logo files into `assets/branding/<slug>/`.
   - **Step 5**: Build the native APK / AppBundle / iOS IPA:
     ```bash
     flutter pub get
     flutter build apk --release --dart-define=FI_PARTNER=ecobank
     flutter build ipa --release --dart-define=FI_PARTNER=ecobank
     ```

3. **Native Mobile Superpowers**:
   - **Face ID / Touch ID / Fingerprint Biometrics**: Instant hardware-backed unlock via `local_auth` and `flutter_secure_storage`.
   - **Financial Advisor V4.0 (Voice & Text)**:
     - GPU-accelerated custom shader Orb (`GlowingOrbWidget`).
     - Simplified, jargon-free welcome screen with personalized first-name salutation (`"Hello, {FirstName} 👋"`).
     - Stage-gated non-assumptive discovery & 1-click Fiduciary Action execution cards.
     - Account-wide personal AI memory purge & per-screen chat history management.
   - **5-Asset Deterministic Wealth Engine**: Native Dart port of the 4-Pillar / 5-Asset portfolio allocator and compounding calculator (with 3.5% traditional bank comparison).
   - **Offline-First Local Cache**: Instant cold-start rendering via `hive_flutter`.

