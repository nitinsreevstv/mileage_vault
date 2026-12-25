import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';
import 'add_vehicle_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _runBackup() async {
    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).createAndShareBackup();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runRestore() async {
    setState(() => _busy = true);
    try {
      final restored =
          await ref.read(backupServiceProvider).pickAndRestoreBackup();
      if (restored && mounted) {
        await resyncInsuranceNotifications(ref);
        ref.read(dataRefreshTickProvider.notifier).state++;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup restored successfully.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runCsvExport() async {
    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).exportCsvReport();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleInsuranceAlerts(bool value) async {
    if (value) {
      final granted =
          await ref.read(notificationServiceProvider).requestPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Notification permission denied. Enable it in phone Settings to receive weekly expiry alerts.',
              ),
            ),
          );
        }
        return;
      }
    }

    await ref
        .read(settingsProvider.notifier)
        .setInsuranceAlertsEnabled(value);
    await resyncInsuranceNotifications(ref);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? 'Weekly insurance expiry alerts enabled (4, 3, 2, 1 wk & 1 day prior).'
                : 'Insurance expiry alerts turned off.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? [];
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Text(
          '1-Tap Local Backup & Export',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        VaultCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'All MileageVault data stays 100% on your device with zero cloud access. Export a SHA-256 verified .zip backup (including bill photos & PDF policies) anytime.',
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : _runBackup,
                icon: const Icon(Icons.backup_rounded),
                label: const Text('1-Tap Local Backup (.zip)'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _runRestore,
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: const Text('Restore .zip'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _runCsvExport,
                      icon: const Icon(Icons.table_chart_rounded, size: 18),
                      label: const Text('Export CSV'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Insurance Expiry Alerts (Opt-In)',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        VaultCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Weekly Insurance Expiry Alerts',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Offline reminder once a week during the final 30 days before a policy expires.',
              style: TextStyle(fontSize: 12),
            ),
            value: settings.insuranceAlertsEnabled,
            onChanged: _toggleInsuranceAlerts,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Garage (${vehicles.length}/${AppConstants.maxVehicles})',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (vehicles.isEmpty)
          const VaultCard(child: Text('No vehicles added yet.'))
        else
          VaultCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: vehicles.map((v) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    v.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${v.vehicleType.label} • ${v.supportedFuels.map((f) {
                      final cap = v.tankCapacityFor(f);
                      return cap != null
                          ? '${f.label} (${cap.toStringAsFixed(cap == cap.roundToDouble() ? 0 : 1)} ${f.defaultUnit})'
                          : f.label;
                    }).join(' + ')}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit Vehicle & Tank Capacity',
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => AddVehicleSheet(existingVehicle: v),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final repo = ref.read(vaultRepositoryProvider);
                          final tickNotifier =
                              ref.read(dataRefreshTickProvider.notifier);

                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (dialogCtx) => AlertDialog(
                              title: const Text('Delete Vehicle?'),
                              content: Text(
                                'Delete ${v.name} and all its fuel, service, insurance, challan, and FASTag records? This cannot be undone.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogCtx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogCtx, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (confirm != true) return;

                          try {
                            await repo.deleteVehicle(v.id);
                            tickNotifier.state++;
                            if (mounted) {
                              await resyncInsuranceNotifications(ref);
                            }
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Vehicle deleted.'),
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('Failed to delete vehicle: $e'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 18),
        Text(
          'Appearance & Units',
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
              const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (s) =>
                    ref.read(settingsProvider.notifier).setThemeMode(s.first),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: settings.currencySymbol,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: const [
                        DropdownMenuItem(value: '₹', child: Text('INR (₹)')),
                        DropdownMenuItem(value: '\$', child: Text('USD (\$)')),
                        DropdownMenuItem(value: '€', child: Text('EUR (€)')),
                        DropdownMenuItem(value: '£', child: Text('GBP (£)')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          ref.read(settingsProvider.notifier).setCurrency(v);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: settings.distanceUnit,
                      decoration: const InputDecoration(labelText: 'Distance'),
                      items: const [
                        DropdownMenuItem(
                            value: 'km', child: Text('Kilometers (km)')),
                        DropdownMenuItem(value: 'mi', child: Text('Miles (mi)')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          ref
                              .read(settingsProvider.notifier)
                              .setDistanceUnit(v);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        VaultCard(
          child: Row(
            children: [
              Icon(Icons.shield_rounded, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Offline & Privacy Verified',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${AppConstants.appName} v${AppConstants.appVersion} • Zero internet permissions • Zero ads • Zero telemetry.',
                      style:
                          TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}