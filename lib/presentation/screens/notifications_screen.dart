import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/notification_service.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<bool> _ensurePermission(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final granted =
        await ref.read(notificationServiceProvider).requestPermission();
    if (!granted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Notification permission denied. Enable it in phone Settings to receive expiry reminders.',
          ),
        ),
      );
    }
    return granted;
  }

  Future<void> _toggleInsurance(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (value && !await _ensurePermission(context, ref)) return;

    await ref.read(settingsProvider.notifier).setInsuranceAlertsEnabled(value);
    if (context.mounted) {
      await resyncAllExpiryNotifications(ref);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          value
              ? 'Insurance expiry alerts enabled.'
              : 'Insurance expiry alerts turned off.',
        ),
      ),
    );
  }

  Future<void> _togglePuc(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (value && !await _ensurePermission(context, ref)) return;

    await ref.read(settingsProvider.notifier).setPucAlertsEnabled(value);
    if (context.mounted) {
      await resyncAllExpiryNotifications(ref);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          value ? 'PUC expiry alerts enabled.' : 'PUC expiry alerts turned off.',
        ),
      ),
    );
  }

  Future<void> _applyScheduleUpdate(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() updateFn,
  ) async {
    await updateFn();
    if (context.mounted) {
      await resyncAllExpiryNotifications(ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;
    final anyEnabled =
        settings.insuranceAlertsEnabled || settings.pucAlertsEnabled;

    final activeOffsets = NotificationService.buildReminderOffsets(
      oneMonthBefore: settings.notifyOneMonthBefore,
      oneWeekBefore: settings.notifyOneWeekBefore,
      oneDayBefore: settings.notifyOneDayBefore,
      repeat: settings.reminderRepeat,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text(
            'Expiry Alert Channels',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          VaultCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.sky500.withAlpha(28),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: AppColors.sky500,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Insurance Expiry Alerts',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Offline reminders for all saved vehicle policies.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: settings.insuranceAlertsEnabled,
                  onChanged: (v) => _toggleInsurance(context, ref, v),
                ),
                Divider(height: 8, color: cs.outline.withAlpha(130)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.amber500.withAlpha(28),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.eco_rounded,
                      color: AppColors.amber500,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'PUC Expiry Alerts',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Offline reminders before your PUC certificate expires.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: settings.pucAlertsEnabled,
                  onChanged: (v) => _togglePuc(context, ref, v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Remind Me Before Expiry',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          VaultCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '1 Month Before (30 days)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  value: settings.notifyOneMonthBefore,
                  onChanged: (v) => _applyScheduleUpdate(
                    context,
                    ref,
                    () => ref
                        .read(settingsProvider.notifier)
                        .setNotifyOneMonthBefore(v ?? false),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '1 Week Before (7 days)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  value: settings.notifyOneWeekBefore,
                  onChanged: (v) => _applyScheduleUpdate(
                    context,
                    ref,
                    () => ref
                        .read(settingsProvider.notifier)
                        .setNotifyOneWeekBefore(v ?? false),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    '1 Day Before',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  value: settings.notifyOneDayBefore,
                  onChanged: (v) => _applyScheduleUpdate(
                    context,
                    ref,
                    () => ref
                        .read(settingsProvider.notifier)
                        .setNotifyOneDayBefore(v ?? false),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Repeat Frequency',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          VaultCard(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: ReminderRepeat.values.map((mode) {
                final selected = settings.reminderRepeat == mode;
                final desc = switch (mode) {
                  ReminderRepeat.exactOnly =>
                    'Notify strictly on the boxes checked above.',
                  ReminderRepeat.weekly =>
                    'Repeat once every week during the final 30 days.',
                  ReminderRepeat.dailyLastWeek =>
                    'Repeat every day during the final 7 days.',
                };
                return Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _applyScheduleUpdate(
                      context,
                      ref,
                      () => ref
                          .read(settingsProvider.notifier)
                          .setReminderRepeat(mode),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? cs.primaryContainer.withAlpha(90)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selected ? cs.primary : cs.onSurfaceVariant,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  mode.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  desc,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),
          VaultCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  anyEnabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  color: anyEnabled ? cs.primary : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        anyEnabled ? 'Active Schedule' : 'Alerts Paused',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        !anyEnabled
                            ? 'Turn on Insurance or PUC alerts above to schedule offline reminders.'
                            : activeOffsets.isEmpty
                                ? 'Select at least one lead time (1 Month, 1 Week, or 1 Day) above.'
                                : 'Reminders fire offline at 9:00 AM on: ${activeOffsets.map((d) => '${d}d').join(', ')} before expiry.',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}