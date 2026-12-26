import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/notification_service.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';

class _UpcomingExpiryItem {
  final String vehicleName;
  final String docLabel;
  final DateTime expiryDate;
  final int daysRemaining;
  final bool isInsurance;

  const _UpcomingExpiryItem({
    required this.vehicleName,
    required this.docLabel,
    required this.expiryDate,
    required this.daysRemaining,
    required this.isInsurance,
  });
}

final _upcomingExpiriesProvider =
    FutureProvider<List<_UpcomingExpiryItem>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final repo = ref.watch(vaultRepositoryProvider);
  final latestInsurance = await repo.getLatestInsurancePerVehicle();
  final latestPuc = await repo.getLatestPucPerVehicle();

  final items = <_UpcomingExpiryItem>[];
  for (final entry in latestInsurance.entries) {
    items.add(
      _UpcomingExpiryItem(
        vehicleName: entry.key.name,
        docLabel: 'Insurance',
        expiryDate: entry.value.expiryDate,
        daysRemaining: entry.value.daysRemaining(),
        isInsurance: true,
      ),
    );
  }
  for (final entry in latestPuc.entries) {
    items.add(
      _UpcomingExpiryItem(
        vehicleName: entry.key.name,
        docLabel: 'PUC',
        expiryDate: entry.value.expiryDate,
        daysRemaining: entry.value.daysRemaining(),
        isInsurance: false,
      ),
    );
  }
  items.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
  return items;
});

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

  Future<void> _sendTestAlert(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await _ensurePermission(context, ref)) return;
    await ref.read(notificationServiceProvider).showTestNotification();
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Test reminder sent. Check your notification bar.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final upcomingAsync = ref.watch(_upcomingExpiriesProvider);
    final cs = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM yyyy');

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
        actions: [
          if (anyEnabled)
            TextButton.icon(
              onPressed: () => _sendTestAlert(context, ref),
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('Test'),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // 1. Simple On/Off switches
          Text(
            'Alert Channels',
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
                    'Insurance Reminders',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Alerts before your policy expires',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: settings.insuranceAlertsEnabled,
                  onChanged: (v) => _toggleInsurance(context, ref, v),
                ),
                Divider(height: 8, color: cs.outline.withAlpha(120)),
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
                    'PUC Reminders',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Alerts before your PUC certificate expires',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: settings.pucAlertsEnabled,
                  onChanged: (v) => _togglePuc(context, ref, v),
                ),
              ],
            ),
          ),

          // 2. Compact Reminder Timing (only visible when at least one alert is ON)
          if (anyEnabled) ...[
            const SizedBox(height: 18),
            Text(
              'Reminder Timing',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            VaultCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notify me before expiry',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('1 Month'),
                        selected: settings.notifyOneMonthBefore,
                        onSelected: (v) => _applyScheduleUpdate(
                          context,
                          ref,
                          () => ref
                              .read(settingsProvider.notifier)
                              .setNotifyOneMonthBefore(v),
                        ),
                      ),
                      FilterChip(
                        label: const Text('1 Week'),
                        selected: settings.notifyOneWeekBefore,
                        onSelected: (v) => _applyScheduleUpdate(
                          context,
                          ref,
                          () => ref
                              .read(settingsProvider.notifier)
                              .setNotifyOneWeekBefore(v),
                        ),
                      ),
                      FilterChip(
                        label: const Text('1 Day'),
                        selected: settings.notifyOneDayBefore,
                        onSelected: (v) => _applyScheduleUpdate(
                          context,
                          ref,
                          () => ref
                              .read(settingsProvider.notifier)
                              .setNotifyOneDayBefore(v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Extra repeat reminders',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ReminderRepeat>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ReminderRepeat.exactOnly,
                          label: Text('Off'),
                        ),
                        ButtonSegment(
                          value: ReminderRepeat.weekly,
                          label: Text('Weekly'),
                        ),
                        ButtonSegment(
                          value: ReminderRepeat.dailyLastWeek,
                          label: Text('Daily (7d)'),
                        ),
                      ],
                      selected: {settings.reminderRepeat},
                      onSelectionChanged: (selection) => _applyScheduleUpdate(
                        context,
                        ref,
                        () => ref
                            .read(settingsProvider.notifier)
                            .setReminderRepeat(selection.first),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: activeOffsets.isEmpty
                          ? AppColors.amber500.withAlpha(24)
                          : cs.primaryContainer.withAlpha(75),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          activeOffsets.isEmpty
                              ? Icons.warning_amber_rounded
                              : Icons.schedule_rounded,
                          size: 18,
                          color: activeOffsets.isEmpty
                              ? AppColors.amber500
                              : cs.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            activeOffsets.isEmpty
                                ? 'Pick at least one chip above to schedule reminders.'
                                : 'Offline at 9:00 AM • ${activeOffsets.map((d) => '${d}d').join(', ')} before expiry',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 3. Live Upcoming Expiries Tracker
          const SizedBox(height: 18),
          Text(
            'Upcoming Expiries',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          upcomingAsync.when(
            loading: () => const VaultCard(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => VaultCard(child: Text('Error: $e')),
            data: (items) {
              if (items.isEmpty) {
                return VaultCard(
                  child: Row(
                    children: [
                      Icon(Icons.folder_copy_outlined,
                          color: cs.onSurfaceVariant),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'No Insurance or PUC expiry dates saved yet. Add them in Glovebox or Records to track reminders here.',
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return VaultCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Column(
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      _UpcomingExpiryRow(
                        item: items[i],
                        dateLabel: dateFmt.format(items[i].expiryDate),
                        alertActive: items[i].isInsurance
                            ? settings.insuranceAlertsEnabled
                            : settings.pucAlertsEnabled,
                      ),
                      if (i < items.length - 1)
                        Divider(height: 12, color: cs.outline.withAlpha(110)),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _UpcomingExpiryRow extends StatelessWidget {
  final _UpcomingExpiryItem item;
  final String dateLabel;
  final bool alertActive;

  const _UpcomingExpiryRow({
    required this.item,
    required this.dateLabel,
    required this.alertActive,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final days = item.daysRemaining;

    final Color statusColor;
    final String statusText;
    if (days < 0) {
      statusColor = AppColors.rose500;
      statusText = 'Expired ${days.abs()}d ago';
    } else if (days == 0) {
      statusColor = AppColors.rose500;
      statusText = 'Today';
    } else if (days <= 30) {
      statusColor = AppColors.amber500;
      statusText = '${days}d left';
    } else {
      statusColor = AppColors.emerald600;
      statusText = '${days}d left';
    }

    final accent = item.isInsurance ? AppColors.sky500 : AppColors.amber500;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withAlpha(26),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              item.isInsurance
                  ? Icons.verified_user_rounded
                  : Icons.eco_rounded,
              color: accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.vehicleName} • ${item.docLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'Expires $dateLabel',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withAlpha(26),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: statusColor,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            alertActive
                ? Icons.notifications_active_rounded
                : Icons.notifications_off_outlined,
            size: 16,
            color: alertActive ? cs.primary : cs.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}