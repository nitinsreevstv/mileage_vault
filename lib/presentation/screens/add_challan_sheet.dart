import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/challan_record.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';

class AddChallanSheet extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const AddChallanSheet({super.key, required this.vehicle});

  @override
  ConsumerState<AddChallanSheet> createState() => _AddChallanSheetState();
}

class _AddChallanSheetState extends ConsumerState<AddChallanSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _placeCtrl = TextEditingController();
  final _challanNoCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  DateTime _paidAt = DateTime.now();
  String? _pickedReceiptPath;
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    _placeCtrl.dispose();
    _challanNoCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final xFile =
        await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (xFile != null) {
      setState(() => _pickedReceiptPath = xFile.path);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (result != null && result.files.single.path != null) {
      setState(() => _pickedReceiptPath = result.files.single.path);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      String? savedPath;
      if (_pickedReceiptPath != null) {
        savedPath = await ref
            .read(receiptStorageProvider)
            .saveAttachment(_pickedReceiptPath!);
      }

      final record = ChallanRecord(
        id: const Uuid().v4(),
        vehicleId: widget.vehicle.id,
        paidAt: _paidAt,
        amount: double.parse(_amountCtrl.text.trim()),
        reason: _reasonCtrl.text.trim(),
        place: _placeCtrl.text.trim(),
        challanNumber: _challanNoCtrl.text.trim().isEmpty
            ? null
            : _challanNoCtrl.text.trim().toUpperCase(),
        receiptPath: savedPath,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );

      await ref.read(vaultRepositoryProvider).saveChallanRecord(record);
      ref.read(recordsSubTabProvider.notifier).state = 2;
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Add Paid Challan',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _paidAt,
                        firstDate: DateTime(2015),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) setState(() => _paidAt = picked);
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(DateFormat('dd MMM yyyy').format(_paidAt)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText:
                            'Challan Amount (${settings.currencySymbol}) *',
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) return 'Required';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _placeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Place / Location *',
                        hintText: 'e.g., NH-27, Hazratganj',
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Common Challan Reasons',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: AppConstants.commonChallanReasons.map((reason) {
                  final selected = _reasonCtrl.text.trim() == reason;
                  return ChoiceChip(
                    selected: selected,
                    label: Text(reason),
                    onSelected: (_) {
                      setState(() => _reasonCtrl.text = reason);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Challan Reason *',
                  hintText: 'Pick a chip above or enter custom reason',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _challanNoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Challan Number (Optional)',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                    label: const Text('Receipt PDF/File'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text('Camera'),
                  ),
                ],
              ),
              if (_pickedReceiptPath != null) ...[
                const SizedBox(height: 8),
                Chip(
                  backgroundColor: cs.primaryContainer.withAlpha(110),
                  label: Text(p.basename(_pickedReceiptPath!)),
                  onDeleted: () => setState(() => _pickedReceiptPath = null),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Paid Challan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
