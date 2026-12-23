import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';
import '../widgets/vehicle_selector_bar.dart';

class ServiceHistoryScreen extends ConsumerStatefulWidget {
  const ServiceHistoryScreen({super.key});

  @override
  ConsumerState<ServiceHistoryScreen> createState() =>
      _ServiceHistoryScreenState();
}

class _ServiceHistoryScreenState extends ConsumerState<ServiceHistoryScreen> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final servicesAsync = ref.watch(activeServiceRecordsProvider);
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const VehicleSelectorBar(),
        const SizedBox(height: 12),
        if (activeVehicle == null)
          const VaultCard(child: Text('Add a vehicle first to track service records.'))
        else ...[
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search part or service center (e.g., Engine Oil)',
            ),
            onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          servicesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (records) {
              final filtered = _searchQuery.isEmpty
                  ? records
                  : records.where((r) {
                      final inCenter =
                          r.serviceCenter.toLowerCase().contains(_searchQuery);
                      final inNotes =
                          (r.notes ?? '').toLowerCase().contains(_searchQuery);
                      final inParts = r.parts.any(
                        (p) => p.partName.toLowerCase().contains(_searchQuery),
                      );
                      return inCenter || inNotes || inParts;
                    }).toList();

              if (filtered.isEmpty) {
                return const VaultCard(
                  child: Text('No matching service records found.'),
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
                                  onPressed: () async {
                                    final file = await ref
                                        .read(receiptStorageProvider)
                                        .resolveReceiptFile(srv.receiptPath);
                                    if (file != null && context.mounted) {
                                      await showDialog(
                                        context: context,
                                        builder: (_) =>
                                            _ReceiptViewerDialog(file: file),
                                      );
                                    }
                                  },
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
                                  await ref
                                      .read(receiptStorageProvider)
                                      .deleteReceipt(srv.receiptPath);
                                  await ref
                                      .read(vaultRepositoryProvider)
                                      .deleteServiceRecord(srv.id);
                                  ref.read(dataRefreshTickProvider.notifier).state++;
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
      ],
    );
  }
}

class _ReceiptViewerDialog extends StatelessWidget {
  final File file;
  const _ReceiptViewerDialog({required this.file});

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(title: const Text('Service Bill')),
        body: Center(
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.0,
            child: Image.file(file),
          ),
        ),
      ),
    );
  }
}
