import '../../../core/l10n/app_strings.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/config/app_branding.dart';
import '../../../core/providers/portal_data_provider.dart';

class BrandedAuthScreen extends ConsumerStatefulWidget {
  final bool initialSignUp;
  const BrandedAuthScreen({super.key, this.initialSignUp = false});

  @override
  ConsumerState<BrandedAuthScreen> createState() => _BrandedAuthScreenState();
}

class _BrandedAuthScreenState extends ConsumerState<BrandedAuthScreen> {
  late bool _isSignUp = widget.initialSignUp;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController(text: 'client@alphawolfmfi.local');
  final _passCtrl = TextEditingController(text: 'Password123!');
  MfiBranchItem _selectedBranch = kDefaultBranches.first;
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      if (_isSignUp) {
        await ref.read(portalSnapshotProvider.notifier).signUp(
              fullName: _nameCtrl.text.trim().isEmpty ? 'New Member' : _nameCtrl.text.trim(),
              email: _emailCtrl.text.trim(),
              phone: _phoneCtrl.text.trim(),
              password: _passCtrl.text,
              homeBranch: _selectedBranch,
            );
      } else {
        await ref.read(portalSnapshotProvider.notifier).signIn(
              email: _emailCtrl.text.trim(),
              password: _passCtrl.text,
            );
      }
      if (mounted) context.go('/app');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.aw;
    final brand = MfiPartnerBranding.active;
    final branches = ref.watch(portalSnapshotProvider).branches;

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AwGlassCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        brand.logoLightAsset,
                        height: 44,
                        errorBuilder: (_, __, ___) => Text(brand.appName,
                            style: AwText.s(22, weight: FontWeight.w900, color: t.primary)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _isSignUp ? 'Open Your MFI Account' : 'Welcome to ${brand.appName}',
                      textAlign: TextAlign.center,
                      style: AwText.s(20, weight: FontWeight.w800, color: t.text),
                    ),
                    Text(
                      'On-Premise Self-Hosted · Single Currency (${brand.currency})',
                      textAlign: TextAlign.center,
                      style: AwText.s(11, color: t.textMuted),
                    ),
                    const SizedBox(height: 18),
                    if (_isSignUp) ...[
                      TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                      const SizedBox(height: 10),
                      TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone Number')),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<MfiBranchItem>(
                        initialValue: _selectedBranch,
                        decoration: const InputDecoration(labelText: 'Select Home Branch'),
                        items: [
                          for (final b in branches)
                            DropdownMenuItem(value: b, child: Text('${b.name} (${b.code})')),
                        ],
                        onChanged: (v) => setState(() => _selectedBranch = v ?? _selectedBranch),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                    const SizedBox(height: 10),
                    TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: _busy
                          ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignUp ? 'Create Account' : 'Sign In'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => setState(() => _isSignUp = !_isSignUp),
                      child: Text(_isSignUp ? 'Already have an account? Sign In' : 'New member? Open an Account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
