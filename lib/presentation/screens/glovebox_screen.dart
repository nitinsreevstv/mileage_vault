import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/receipt_storage_service.dart';
import '../../domain/entities/glovebox_document.dart';
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/puc_record.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';
import '../widgets/attachment_viewer.dart';
import '../widgets/vault_card.dart';
import '../widgets/vehicle_selector_bar.dart';
import 'add_glovebox_doc_sheet.dart';
import 'add_insurance_sheet.dart';
import 'add_puc_sheet.dart';

class GloveboxScreen extends ConsumerWidget {
  const GloveboxScreen({super.key});

  Future<void> _deleteGloveboxDoc(
    BuildContext context,
    WidgetRef ref,
    GloveboxDocument doc,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final storage = ref.read(receiptStorageProvider);
    final repo = ref.read(vaultRepositoryProvider);
    final tickNotifier = ref.read(dataRefreshTickProvider.notifier);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Delete ${doc.docType.label}?'),
        content: const Text(
          'This removes the saved document and its attachment from your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await repo.deleteGloveboxDocument(doc.id);
      try {
        await storage.deleteReceipt(doc.attachmentPath);
      } catch (_) {
        // Ignore missing attachment cleanup failure.
      }
      tickNotifier.state++;
      messenger.showSnackBar(
        SnackBar(content: Text('${doc.docType.label} removed from Glovebox.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to delete document: $e')),
      );
    }
  }

  Future<void> _deletePuc(
    BuildContext context,
    WidgetRef ref,
    PucRecord puc,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final storage = ref.read(receiptStorageProvider);
    final repo = ref.read(vaultRepositoryProvider);
    final tickNotifier = ref.read(dataRefreshTickProvider.notifier);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete PUC Certificate?'),
        content: const Text(
          'Delete this PUC certificate? Expiry reminders will update automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await repo.deletePucRecord(puc.id);
      try {
        await storage.deleteReceipt(puc.attachmentPath);
      } catch (_) {
        // Ignore missing attachment cleanup failure.
      }
      tickNotifier.state++;
      if (context.mounted) {
        await resyncAllExpiryNotifications(ref);
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('PUC certificate deleted.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to delete PUC: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final dlAsync = ref.watch(drivingLicenseProvider);
    final rcAsync = ref.watch(activeVehicleRcProvider);
    final insuranceAsync = ref.watch(activeInsuranceRecordsProvider);
    final pucAsync = ref.watch(activePucRecordsProvider);
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Glovebox',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text(
            'Driver Document',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          dlAsync.when(
            loading: () => const VaultCard(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => VaultCard(child: Text('Error: $e')),
            data: (dl) => _DocumentSlotCard(
              icon: Icons.badge_rounded,
              accent: AppColors.violet500,
              title: 'Driving License (DL)',
              badgeText: dl != null ? 'Saved • Shared' : 'Not Uploaded',
              badgeColor: dl != null ? AppColors.emerald600 : cs.outline,
              subtitle: dl != null
                  ? [
                      if (dl.documentNumber != null) '#${dl.documentNumber}',
                      if (dl.expiryDate != null)
                        'Valid till ${dateFmt.format(dl.expiryDate!)}',
                      if (dl.documentNumber == null && dl.expiryDate == null)
                        'Document attached offline',
                    ].join('  •  ')
                  : 'Upload once — accessible offline for all vehicles.',
              notes: dl?.notes,
              attachmentPath: dl?.attachmentPath,
              attachmentTitle: 'Driving License',
              onAddOrEdit: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => AddGloveboxDocSheet(
                  docType: GloveboxDocType.drivingLicense,
                  existing: dl,
                ),
              ),
              onDelete: dl != null
                  ? () => _deleteGloveboxDoc(context, ref, dl)
                  : null,
              actionLabel: dl == null ? 'Upload DL' : 'Update',
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Vehicle Documents',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const VehicleSelectorBar(),
          const SizedBox(height: 12),
          if (activeVehicle == null)
            const VaultCard(
              child: Text(
                'Add a vehicle first to store RC, Insurance, and PUC documents.',
              ),
            )
          else ...[
            // 1. Registration Certificate (RC)
            rcAsync.when(
              loading: () => const VaultCard(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => VaultCard(child: Text('Error: $e')),
              data: (rc) => _DocumentSlotCard(
                icon: Icons.article_rounded,
                accent: AppColors.emerald600,
                title: 'Registration Certificate (RC)',
                badgeText: rc != null ? 'Saved' : 'Not Uploaded',
                badgeColor: rc != null ? AppColors.emerald600 : cs.outline,
                subtitle: rc != null
                    ? [
                        if (rc.documentNumber != null) '#${rc.documentNumber}',
                        if (rc.expiryDate != null)
                          'Valid till ${dateFmt.format(rc.expiryDate!)}',
                        if (rc.documentNumber == null && rc.expiryDate == null)
                          'RC attached offline',
                      ].join('  •  ')
                    : 'Upload RC PDF or photo for ${activeVehicle.name}.',
                notes: rc?.notes,
                attachmentPath: rc?.attachmentPath,
                attachmentTitle: 'RC - ${activeVehicle.name}',
                onAddOrEdit: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => AddGloveboxDocSheet(
                    docType: GloveboxDocType.rc,
                    vehicle: activeVehicle,
                    existing: rc,
                  ),
                ),
                onDelete: rc != null
                    ? () => _deleteGloveboxDoc(context, ref, rc)
                    : null,
                actionLabel: rc == null ? 'Upload RC' : 'Update',
              ),
            ),
            const SizedBox(height: 12),

            // 2. Insurance (Auto-synced with Records -> Insurance)
            insuranceAsync.when(
              loading: () => const VaultCard(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => VaultCard(child: Text('Error: $e')),
              data: (policies) => _buildSyncedInsuranceCard(
                context: context,
                vehicle: activeVehicle,
                latest: policies.isNotEmpty ? policies.first : null,
                currency: settings.currencySymbol,
                dateFmt: dateFmt,
              ),
            ),
            const SizedBox(height: 12),

            // 3. PUC Certificate (Latest + history)
            pucAsync.when(
              loading: () => const VaultCard(
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => VaultCard(child: Text('Error: $e')),
              data: (pucs) => _buildPucSection(
                context: context,
                ref: ref,
                vehicle: activeVehicle,
                pucs: pucs,
                currency: settings.currencySymbol,
                dateFmt: dateFmt,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSyncedInsuranceCard({
    required BuildContext context,
    required Vehicle vehicle,
    required InsuranceRecord? latest,
    required String currency,
    required DateFormat dateFmt,
  }) {
    final cs = Theme.of(context).colorScheme;

    if (latest == null) {
      return _DocumentSlotCard(
        icon: Icons.verified_user_rounded,
        accent: AppColors.sky500,
        title: 'Insurance Policy',
        badgeText: 'Synced with Records',
        badgeColor: AppColors.sky500,
        subtitle: 'No policy saved yet. Add it once to sync with Records.',
        onAddOrEdit: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => AddInsuranceSheet(vehicle: vehicle),
        ),
        actionLabel: 'Add Policy',
      );
    }

    final status = latest.status();
    final days = latest.daysRemaining();
    final Color statusColor = switch (status) {
      InsuranceStatus.active => AppColors.emerald600,
      InsuranceStatus.expiringSoon => AppColors.amber500,
      InsuranceStatus.expired => AppColors.rose500,
    };
    final String statusLabel = switch (status) {
      InsuranceStatus.active => 'Active • ${days}d left',
      InsuranceStatus.expiringSoon =>
        days == 0 ? 'Expires Today!' : 'Expires in ${days}d',
      InsuranceStatus.expired => 'Expired ${days.abs()}d ago',
    };

    return _DocumentSlotCard(
      icon: Icons.verified_user_rounded,
      accent: AppColors.sky500,
      title: 'Insurance Policy (Synced)',
      badgeText: statusLabel,
      badgeColor: statusColor,
      subtitle:
          '${latest.companyName} (${latest.insuranceType.label})  •  Exp: ${dateFmt.format(latest.expiryDate)}',
      notes: [
        if (latest.policyNumber != null) '#${latest.policyNumber}',
        '$currency${latest.amount.toStringAsFixed(0)}',
        if (latest.attachmentPath == null) 'No PDF/photo attached',
      ].join('  •  '),
      attachmentPath: latest.attachmentPath,
      attachmentTitle: 'Insurance - ${latest.companyName}',
      onAddOrEdit: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => AddInsuranceSheet(vehicle: vehicle),
      ),
      actionLabel: 'Renew / Add',
      secondaryHintColor: cs.onSurfaceVariant,
    );
  }

  Widget _buildPucSection({
    required BuildContext context,
    required WidgetRef ref,
    required Vehicle vehicle,
    required List<PucRecord> pucs,
    required String currency,
    required DateFormat dateFmt,
  }) {
    final cs = Theme.of(context).colorScheme;

    if (pucs.isEmpty) {
      return _DocumentSlotCard(
        icon: Icons.eco_rounded,
        accent: AppColors.amber500,
        title: 'PUC Certificate',
        badgeText: 'Not Set',
        badgeColor: cs.outline,
        subtitle:
            'Add your PUC expiry date & photo to enable offline expiry alerts.',
        onAddOrEdit: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => AddPucSheet(vehicle: vehicle),
        ),
        actionLabel: 'Add PUC',
      );
    }

    final latest = pucs.first;
    final status = latest.status();
    final days = latest.daysRemaining();
    final Color statusColor = switch (status) {
      PucStatus.active => AppColors.emerald600,
      PucStatus.expiringSoon => AppColors.amber500,
      PucStatus.expired => AppColors.rose500,
    };
    final String statusLabel = switch (status) {
      PucStatus.active => 'Valid • ${days}d left',
      PucStatus.expiringSoon =>
        days == 0 ? 'Expires Today!' : 'Expires in ${days}d',
      PucStatus.expired => 'Expired ${days.abs()}d ago',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DocumentSlotCard(
          icon: Icons.eco_rounded,
          accent: AppColors.amber500,
          title: 'PUC Certificate',
          badgeText: statusLabel,
          badgeColor: statusColor,
          subtitle:
              'Expiry Date: ${dateFmt.format(latest.expiryDate)}${latest.fee > 0 ? '  •  Fee: $currency${latest.fee.toStringAsFixed(0)}' : ''}',
          notes: [
            if (latest.certificateNumber != null) '#${latest.certificateNumber}',
            if (latest.testingCenter != null) latest.testingCenter!,
            if (latest.notes != null) latest.notes!,
          ].join('  •  '),
          attachmentPath: latest.attachmentPath,
          attachmentTitle: 'PUC - ${vehicle.name}',
          onAddOrEdit: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => AddPucSheet(vehicle: vehicle),
          ),
          onDelete: () => _deletePuc(context, ref, latest),
          actionLabel: 'Renew / Add',
        ),
        if (pucs.length > 1) ...[
          const SizedBox(height: 10),
          VaultCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Previous PUC History (${pucs.length - 1})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                ...pucs.skip(1).map((oldPuc) {
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Exp: ${dateFmt.format(oldPuc.expiryDate)}${oldPuc.fee > 0 ? ' • $currency${oldPuc.fee.toStringAsFixed(0)}' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (oldPuc.attachmentPath != null)
                        IconButton(
                          tooltip: 'View Attachment',
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            ReceiptStorageService.isPdf(oldPuc.attachmentPath)
                                ? Icons.picture_as_pdf_rounded
                                : Icons.image_rounded,
                            size: 18,
                          ),
                          onPressed: () => openSavedAttachment(
                            context: context,
                            storage: ref.read(receiptStorageProvider),
                            relativePath: oldPuc.attachmentPath!,
                            title: 'PUC - ${dateFmt.format(oldPuc.expiryDate)}',
                          ),
                        ),
                      IconButton(
                        tooltip: 'Delete',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        onPressed: () => _deletePuc(context, ref, oldPuc),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DocumentSlotCard extends ConsumerWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String badgeText;
  final Color badgeColor;
  final String subtitle;
  final String? notes;
  final String? attachmentPath;
  final String? attachmentTitle;
  final VoidCallback onAddOrEdit;
  final VoidCallback? onDelete;
  final String actionLabel;
  final Color? secondaryHintColor;

  const _DocumentSlotCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    required this.subtitle,
    this.notes,
    this.attachmentPath,
    this.attachmentTitle,
    required this.onAddOrEdit,
    this.onDelete,
    required this.actionLabel,
    this.secondaryHintColor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;

    return VaultCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withAlpha(28),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withAlpha(28),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: badgeColor == cs.outline
                        ? cs.onSurfaceVariant
                        : badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          if (notes != null && notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              notes!,
              style: TextStyle(
                fontSize: 12,
                color: secondaryHintColor ?? cs.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (attachmentPath != null)
                FilledButton.tonalIcon(
                  onPressed: () => openSavedAttachment(
                    context: context,
                    storage: ref.read(receiptStorageProvider),
                    relativePath: attachmentPath!,
                    title: attachmentTitle ?? title,
                  ),
                  icon: Icon(
                    ReceiptStorageService.isPdf(attachmentPath)
                        ? Icons.picture_as_pdf_rounded
                        : Icons.image_rounded,
                    size: 17,
                  ),
                  label: Text(
                    ReceiptStorageService.isPdf(attachmentPath)
                        ? 'Open PDF'
                        : 'View Photo',
                  ),
                ),
              const Spacer(),
              OutlinedButton(
                onPressed: onAddOrEdit,
                child: Text(actionLabel),
              ),
              if (onDelete != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  onPressed: onDelete,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}