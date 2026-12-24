import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/receipt_storage_service.dart';
import '../../domain/entities/insurance_record.dart';
import '../providers/vault_providers.dart';
import '../widgets/attachment_viewer.dart';
import '../widgets/vault_card.dart';
import '../widgets/vehicle_selector_bar.dart';

class RecordsHubScreen extends ConsumerStatefulWidget {
  const RecordsHubScreen({super.key});

  @override
  ConsumerState<RecordsHubScreen> createState() => _RecordsHubScreenState();
}

class _RecordsHubScreenState extends ConsumerState<RecordsHubScreen> {
  String _serviceSearch = '';

  @override
  Widget build(BuildContext context) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final subTab = ref.watch(recordsSubTabProvider);
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const VehicleSelectorBar(),
        const SizedBox(height: 12),
        if (activeVehicle == null)
          const VaultCard(
            child: Text(
              'Add a vehicle first to track Service, Insurance, Challans & FASTag.',
            ),
          )
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.build_rounded, size: 16),
                  label: Text('Service'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.verified_user_rounded, size: 16),
                  label: Text('Insurance'),
                ),
                ButtonSegment(
                  value: 2,
                  icon: Icon(Icons.gavel_rounded, size: 16),
                  label: Text('Challans'),
                ),
                ButtonSegment(
                  value: 3,
                  icon: Icon(Icons.toll_rounded, size: 16),
                  label: Text('FASTag'),
                ),
              ],
              selected: {subTab},
              onSelectionChanged: (set) =>
                  ref.read(recordsSubTabProvider.notifier).state = set.first,
            ),
          ),
          const SizedBox(height: 14),
          if (subTab == 0) _buildServiceSection(context, cs),
          if (subTab == 1) _buildInsuranceSection(context, cs),
          if (subTab == 2) _buildChallanSection(context, cs),
          if (subTab == 3) _buildFastagSection(context, cs),
        ],
      ],
    );
  }

  Widget _buildServiceSection(BuildContext context, ColorScheme cs) {
    final servicesAsync = ref.watch(activeServiceRecordsProvider);
    final settings = ref.watch(settingsProvider);

    return Column(
      children: [
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Search part or service center (e.g., Engine Oil)',
          ),
          onChanged: (v) =>
              setState(() => _serviceSearch = v.trim().toLowerCase()),
        ),
        const SizedBox(height: 12),
        servicesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Error: $e'),
          data: (records) {
            final filtered = _serviceSearch.isEmpty
                ? records
                : records.where((r) {
                    final inCenter =
                        r.serviceCenter.toLowerCase().contains(_serviceSearch);
                    final inNotes =
                        (r.notes ?? '').toLowerCase().contains(_serviceSearch);
                    final inParts = r.parts.any(
                      (p) => p.partName.toLowerCase().contains(_serviceSearch),
                    );
                    return inCenter || inNotes || inParts;
                  }).toList();

            if (filtered.isEmpty) {
              return const VaultCard(
                child: Text('No service records yet. Tap + Add Record below.'),
              );
            }

            return Column(
              children: filtered.map((srv) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: VaultCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                srv.serviceCenter,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              '${settings.currencySymbol}${srv.totalCost.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: cs.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${DateFormat('dd MMM yyyy').format(srv.servicedAt)}  •  ${srv.odometerKm.toStringAsFixed(0)} ${settings.distanceUnit}',
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                        if (srv.parts.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: srv.parts
                                .map((p) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        '${p.partName} (${p.actionType.label})',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                        if (srv.notes != null && srv.notes!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            srv.notes!,
                            style: TextStyle(
                                fontSize: 13, color: cs.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (srv.receiptPath != null)
                              TextButton.icon(
                                onPressed: () => openSavedAttachment(
                                  context: context,
                                  storage: ref.read(receiptStorageProvider),
                                  relativePath: srv.receiptPath!,
                                  title: 'Service Bill - ${srv.serviceCenter}',
                                ),
                                icon: const Icon(Icons.receipt_long_rounded,
                                    size: 18),
                                label: const Text('View Bill'),
                              )
                            else
                              const SizedBox.shrink(),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 19),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final storage = ref.read(receiptStorageProvider);
                                final repo = ref.read(vaultRepositoryProvider);
                                final tickNotifier =
                                    ref.read(dataRefreshTickProvider.notifier);

                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogCtx) => AlertDialog(
                                    title: const Text('Delete Service Record?'),
                                    content: Text(
                                      'Delete service record for ${srv.serviceCenter}? This cannot be undone.',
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
                                  await repo.deleteServiceRecord(srv.id);
                                  try {
                                    await storage.deleteReceipt(srv.receiptPath);
                                  } catch (_) {
                                    // Ignore missing receipt cleanup failure.
                                  }
                                  tickNotifier.state++;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Service record deleted.'),
                                    ),
                                  );
                                } catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Failed to delete service: $e'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildInsuranceSection(BuildContext context, ColorScheme cs) {
    final insAsync = ref.watch(activeInsuranceRecordsProvider);
    final settings = ref.watch(settingsProvider);
    final dateFmt = DateFormat('dd MMM yyyy');

    return insAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Error: $e'),
      data: (records) {
        if (records.isEmpty) {
          return const VaultCard(
            child: Text(
              'No insurance policies recorded yet. Tap + Add Record to track your current & past policies.',
            ),
          );
        }

        return Column(
          children: records.asMap().entries.map((entry) {
            final isLatest = entry.key == 0;
            final ins = entry.value;
            final status = ins.status();
            final days = ins.daysRemaining();

            final Color badgeColor = switch (status) {
              InsuranceStatus.active => AppColors.emerald500,
              InsuranceStatus.expiringSoon => AppColors.amber500,
              InsuranceStatus.expired => AppColors.rose500,
            };

            final String statusLabel = !isLatest
                ? 'Previous Policy'
                : switch (status) {
                    InsuranceStatus.active => 'Active ($days days left)',
                    InsuranceStatus.expiringSoon =>
                      days == 0 ? 'Expires Today!' : 'Expires in $days days',
                    InsuranceStatus.expired =>
                      'Expired ${days.abs()} days ago',
                  };

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VaultCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (isLatest ? badgeColor : cs.secondary)
                                .withAlpha(32),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isLatest ? badgeColor : cs.secondary,
                            ),
                          ),
                        ),
                        Text(
                          '${settings.currencySymbol}${ins.amount.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ins.companyName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ins.insuranceType.label}${ins.policyNumber != null ? '  •  #${ins.policyNumber}' : ''}',
                      style:
                          TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Expiry Date: ${dateFmt.format(ins.expiryDate)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (ins.notes != null && ins.notes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        ins.notes!,
                        style:
                            TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (ins.attachmentPath != null)
                          TextButton.icon(
                            onPressed: () => openSavedAttachment(
                              context: context,
                              storage: ref.read(receiptStorageProvider),
                              relativePath: ins.attachmentPath!,
                              title: 'Insurance Policy - ${ins.companyName}',
                            ),
                            icon: Icon(
                              ReceiptStorageService.isPdf(ins.attachmentPath)
                                  ? Icons.picture_as_pdf_rounded
                                  : Icons.image_rounded,
                              size: 18,
                            ),
                            label: Text(
                              ReceiptStorageService.isPdf(ins.attachmentPath)
                                  ? 'Open PDF Policy'
                                  : 'View Policy Photo',
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 19),
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final storage = ref.read(receiptStorageProvider);
                            final repo = ref.read(vaultRepositoryProvider);
                            final tickNotifier =
                                ref.read(dataRefreshTickProvider.notifier);

                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (dialogCtx) => AlertDialog(
                                title: const Text('Delete Insurance?'),
                                content: Text(
                                  'Delete ${ins.companyName} policy? This cannot be undone.',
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
                              await repo.deleteInsuranceRecord(ins.id);
                              try {
                                await storage.deleteReceipt(ins.attachmentPath);
                              } catch (_) {
                                // Ignore missing attachment cleanup failure.
                              }
                              tickNotifier.state++;
                              if (mounted) {
                                await resyncInsuranceNotifications(ref);
                              }
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Insurance policy deleted.'),
                                ),
                              );
                            } catch (e) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Failed to delete policy: $e'),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildChallanSection(BuildContext context, ColorScheme cs) {
    final challanAsync = ref.watch(activeChallanRecordsProvider);
    final settings = ref.watch(settingsProvider);
    final dateFmt = DateFormat('dd MMM yyyy');

    return challanAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Error: $e'),
      data: (records) {
        if (records.isEmpty) {
          return const VaultCard(
            child: Text('No paid challans recorded. Drive safe!'),
          );
        }

        final totalPaid = records.fold(0.0, (sum, c) => sum + c.amount);

        return Column(
          children: [
            VaultCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Paid Challans (${records.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${settings.currencySymbol}${totalPaid.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.rose500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ...records.map((ch) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VaultCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              ch.reason,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${settings.currencySymbol}${ch.amount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.rose500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${dateFmt.format(ch.paidAt)}  •  ${ch.place}',
                        style:
                            TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                      ),
                      if (ch.challanNumber != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Challan #${ch.challanNumber}',
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                      if (ch.notes != null && ch.notes!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          ch.notes!,
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (ch.receiptPath != null)
                            TextButton.icon(
                              onPressed: () => openSavedAttachment(
                                context: context,
                                storage: ref.read(receiptStorageProvider),
                                relativePath: ch.receiptPath!,
                                title: 'Challan Receipt - ${ch.reason}',
                              ),
                              icon: const Icon(Icons.receipt_long_rounded,
                                  size: 18),
                              label: const Text('View Receipt'),
                            )
                          else
                            const SizedBox.shrink(),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 19),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final storage = ref.read(receiptStorageProvider);
                              final repo = ref.read(vaultRepositoryProvider);
                              final tickNotifier =
                                  ref.read(dataRefreshTickProvider.notifier);

                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (dialogCtx) => AlertDialog(
                                  title: const Text('Delete Challan?'),
                                  content: Text(
                                    'Delete ${ch.reason} challan (${settings.currencySymbol}${ch.amount.toStringAsFixed(0)})? This cannot be undone.',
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
                                await repo.deleteChallanRecord(ch.id);
                                try {
                                  await storage.deleteReceipt(ch.receiptPath);
                                } catch (_) {
                                  // Ignore missing receipt cleanup failure.
                                }
                                tickNotifier.state++;
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('Challan deleted.'),
                                  ),
                                );
                              } catch (e) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content:
                                        Text('Failed to delete challan: $e'),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _buildFastagSection(BuildContext context, ColorScheme cs) {
    final fastagAsync = ref.watch(activeFastagRechargesProvider);
    final settings = ref.watch(settingsProvider);
    final dateFmt = DateFormat('dd MMM yyyy');

    return fastagAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Error: $e'),
      data: (records) {
        if (records.isEmpty) {
          return const VaultCard(
            child: Text(
              'No FASTag recharges logged yet. Tap + Add Record whenever you top up your FASTag account.',
            ),
          );
        }

        final totalAdded = records.fold(0.0, (sum, f) => sum + f.amount);

        return Column(
          children: [
            VaultCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Added to FASTag (${records.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${settings.currencySymbol}${totalAdded.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.sky500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ...records.map((tag) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VaultCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.sky500.withAlpha(30),
                        child: const Icon(Icons.toll_rounded,
                            color: AppColors.sky500, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tag.provider ?? 'FASTag Account Recharge',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${dateFmt.format(tag.rechargedAt)}${tag.notes != null ? '  •  ${tag.notes}' : ''}',
                              style: TextStyle(
                                  fontSize: 12, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '+${settings.currencySymbol}${tag.amount.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                      IconButton(
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 19),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final repo = ref.read(vaultRepositoryProvider);
                          final tickNotifier =
                              ref.read(dataRefreshTickProvider.notifier);

                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (dialogCtx) => AlertDialog(
                              title: const Text('Delete FASTag Recharge?'),
                              content: Text(
                                'Delete ${settings.currencySymbol}${tag.amount.toStringAsFixed(0)} recharge (${tag.provider ?? 'FASTag'})? This cannot be undone.',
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
                            await repo.deleteFastagRecharge(tag.id);
                            tickNotifier.state++;
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('FASTag recharge deleted.'),
                              ),
                            );
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text('Failed to delete recharge: $e'),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
