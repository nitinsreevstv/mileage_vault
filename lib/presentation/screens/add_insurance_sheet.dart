import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';

class AddInsuranceSheet extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const AddInsuranceSheet({super.key, required this.vehicle});

  @override
  ConsumerState<AddInsuranceSheet> createState() => _AddInsuranceSheetState();
}

class _AddInsuranceSheetState extends ConsumerState<AddInsuranceSheet> {
  final _formKey = GlobalKey<FormState>();
  final _companyCtrl = TextEditingController();
  final _policyNoCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  InsuranceType _type = InsuranceType.comprehensive;
  DateTime _startDate = DateTime.now();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 365));
  String? _pickedAttachmentPath;
  bool _saving = false;

  @override
  void dispose() {
    _companyCtrl.dispose();
    _policyNoCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final xFile =
        await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (xFile != null) {
      setState(() => _pickedAttachmentPath = xFile.path);
    }
  }

  Future<void> _pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (result != null && result.files.single.path != null) {
      setState(() => _pickedAttachmentPath = result.files.single.path);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_expiryDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expiry date must be after the policy start date.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      String? savedPath;
      if (_pickedAttachmentPath != null) {
        savedPath = await ref
            .read(receiptStorageProvider)
            .saveAttachment(_pickedAttachmentPath!);
      }

      final record = InsuranceRecord(
        id: const Uuid().v4(),
        vehicleId: widget.vehicle.id,
        companyName: _companyCtrl.text.trim(),
        insuranceType: _type,
        policyNumber: _policyNoCtrl.text.trim().isEmpty
            ? null
            : _policyNoCtrl.text.trim().toUpperCase(),
        amount: double.parse(_amountCtrl.text.trim()),
        startDate: _startDate,
        expiryDate: _expiryDate,
        attachmentPath: savedPath,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );

      await ref.read(vaultRepositoryProvider).saveInsuranceRecord(record);
      await resyncInsuranceNotifications(ref);
      ref.read(recordsSubTabProvider.notifier).state = 1;
      ref.read(dataRefreshTickProvider.notifier).state++;
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM yyyy');

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Add Insurance Policy',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _companyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Insurance Company *',
                  hintText: 'e.g., HDFC ERGO, ICICI Lombard, Acko',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<InsuranceType>(
                      value: _type,
                      decoration: const InputDecoration(labelText: 'Type *'),
                      items: InsuranceType.values
                          .map((t) =>
                              DropdownMenuItem(value: t, child: Text(t.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _type = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Amount (${settings.currencySymbol}) *',
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) return 'Required';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _startDate,
                          firstDate: DateTime(2015),
                          lastDate: DateTime(2040),
                        );
                        if (picked != null) {
                          setState(() {
                            _startDate = picked;
                            if (!_expiryDate.isAfter(_startDate)) {
                              _expiryDate =
                                  _startDate.add(const Duration(days: 365));
                            }
                          });
                        }
                      },
                      icon: const Icon(Icons.event_available_rounded, size: 16),
                      label: Text('Start: ${dateFmt.format(_startDate)}',
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _expiryDate,
                          firstDate: DateTime(2015),
                          lastDate: DateTime(2045),
                        );
                        if (picked != null) {
                          setState(() => _expiryDate = picked);
                        }
                      },
                      icon: const Icon(Icons.event_busy_rounded, size: 16),
                      label: Text('Expiry: ${dateFmt.format(_expiryDate)}',
                          overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _policyNoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Policy Number (Optional)',
                  hintText: 'e.g., POL-2026-998811',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Policy Document (PDF / Photo — Optional)',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickPdf,
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: const Text('PDF / File'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text('Camera'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
              if (_pickedAttachmentPath != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withAlpha(90),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _pickedAttachmentPath!.toLowerCase().endsWith('.pdf')
                            ? Icons.picture_as_pdf_rounded
                            : Icons.image_rounded,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p.basename(_pickedAttachmentPath!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () =>
                            setState(() => _pickedAttachmentPath = null),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  hintText: 'e.g., IDV value, add-ons, agent contact',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Insurance Policy'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
