import '../../../core/l10n/app_strings.dart';
import 'package:flutter/material.dart' hide Text, RichText, InputDecoration, Tooltip;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/aw/aw_primitives.dart';
import '../../../core/aw/aw_tokens.dart';
import '../../../core/providers/portal_data_provider.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.aw;
    final items = ref.watch(portalSnapshotProvider).notifications;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Notifications', style: AwText.s(20, weight: FontWeight.w800, color: t.text)),
            TextButton(
              onPressed: () => ref.read(portalSnapshotProvider.notifier).markAllNotificationsRead(),
              child: const Text('Mark all read'),
            ),
          ],
        ),
        for (final n in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AwGlassCard(
              padding: const EdgeInsets.all(14),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(LucideIcons.bell, color: n.isRead ? t.textMuted : t.primaryFgAccent),
                title: Text(n.title, style: AwText.s(14, weight: FontWeight.w700, color: t.text)),
                subtitle: Text(n.body, style: AwText.s(12, color: t.textMuted)),
              ),
            ),
          ),
      ],
    );
  }
}
