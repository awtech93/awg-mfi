import '../../../core/l10n/app_strings.dart';
import 'dart:async';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:go_router/go_router.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/config/app_branding.dart';

class _Slide {
  final String image;
  final String badge;
  final String title;
  final String desc;
  const _Slide(this.image, this.badge, this.title, this.desc);
}

const _slides = [
  _Slide('assets/images/onboarding/goals.jpg', 'GOALS', 'Smart Savings Goals',
      'Create personal or group goals, track every milestone, and link the right MFI savings product.'),
  _Slide('assets/images/onboarding/mutual_funds.jpg', 'SAVINGS PRODUCTS', 'MFI Savings Products',
      'Compare Flexible Savings, Term Deposits (DAT), Goal Savings, and Daily Micro-Savings rates.'),
  _Slide('assets/images/onboarding/insurance.jpg', 'INSURANCE', 'Health & Life Policies',
      'Protect your family and your savings with affordable MFI partner insurance coverage.'),
  _Slide('assets/images/onboarding/loans.jpg', 'LOANS', 'Savings-Backed Loans',
      'Unlock transparent micro-credit backed by your goals without breaking your interest.'),
  _Slide('assets/images/onboarding/tim_ai.jpg', 'TIM AI', 'Your MFI Financial Advisor',
      'Get 24/7 guidance on choosing savings products, compounding growth, and borrowing smart.'),
];

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final PageController _ctrl = PageController();
  int _page = 0;
  bool _showOnboarding = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _showOnboarding = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final brand = MfiPartnerBranding.active;

    if (!_showOnboarding) {
      return Scaffold(
        backgroundColor: t.bg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(brand.logoLightAsset, height: 64, errorBuilder: (_, __, ___) => Icon(Icons.account_balance, size: 56, color: t.primary)),
              const SizedBox(height: 16),
              Text(brand.appName, style: AwText.s(26, weight: FontWeight.w900, color: t.primary)),
              const SizedBox(height: 6),
              Text('Save smart. Grow together.', style: AwText.s(14, color: t.textMuted)),
              const SizedBox(height: 12),
              Chip(label: Text(brand.jurisdictionLabel)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => context.go('/auth'), child: const Text('Skip')),
            ),
            Expanded(
              child: PageView.builder(
                controller: _ctrl,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) {
                  final s = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.asset(s.image, height: 260, width: double.infinity, fit: BoxFit.cover),
                        ),
                        const SizedBox(height: 24),
                        Chip(label: Text(s.badge)),
                        const SizedBox(height: 8),
                        Text(s.title, textAlign: TextAlign.center, style: AwText.s(24, weight: FontWeight.w800, color: t.text)),
                        const SizedBox(height: 8),
                        Text(s.desc, textAlign: TextAlign.center, style: AwText.s(14, color: t.textMuted, height: 1.4)),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: ElevatedButton(
                onPressed: () {
                  if (_page < _slides.length - 1) {
                    _ctrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                  } else {
                    context.go('/auth');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: Text(_page < _slides.length - 1 ? 'Next' : 'Get Started'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
