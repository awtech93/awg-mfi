import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/providers/portal_data_provider.dart';

class EducationScreen extends ConsumerWidget {
  const EducationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final courses = ref.watch(portalSnapshotProvider).courses;
    final isFr = ref.watch(localeProvider) == 'fr';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Text('Financial Education', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
        const SizedBox(height: 12),
        for (final c in courses)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AwGlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.graduationCap, color: t.primaryFgAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(isFr ? c.titleFr : c.titleEn,
                            style: AwText.s(15, weight: FontWeight.w700, color: t.text)),
                      ),
                      Text('${c.durationMinutes} min', style: AwText.s(11, color: t.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(isFr ? c.descriptionFr : c.descriptionEn,
                      style: AwText.s(12, color: t.textMuted)),
                  const SizedBox(height: 10),
                  AwProgressBar(value: c.progressPct.toDouble()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
