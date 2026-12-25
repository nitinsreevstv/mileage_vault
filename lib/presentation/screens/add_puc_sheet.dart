import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../domain/entities/puc_record.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';

class AddPucSheet extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const AddPucSheet({super.key, required this.vehicle});

  @override
  ConsumerState<AddPucSheet> createState() => _AddPucSheetState();
}

class _AddPucSheetState extends ConsumerState<AddPucSheet> {
  final _formKey = GlobalKey<FormState>();
  final _feeCtrl = TextEditingController();
  final _certNoCtrl = TextEditingController();
  final _centerCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  DateTime _expiryDate = DateTime.now().add(const Duration(days: 180));
  String? _pickedAttachmentPath;
  bool _saving = false;

  @override
  void dispose() {
    _feeCtrl.dispose();
    _certNoCtrl.dispose();
    _centerCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final xFile =
        await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (xFile != null && mounted) {
      setState(() => _pickedAttachmentPath = xFile.path);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (result != null && result.files.single.path != null && mounted) {
      setState(() => _pickedAttachmentPath = result.files.single.path);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(vaultRepositoryProvider);
    final storage = ref.read(receiptStorageProvider);
    final tickNotifier = ref.read(dataRefreshTickProvider.notifier);

    setState(() => _saving = true);
    try {
      String? savedPath;
      if (_pickedAttachmentPath != null) {
        savedPath = await storage.saveAttachment(_pickedAttachmentPath!);
      }

      final feeText = _feeCtrl.text.trim();
      final fee = feeText.isEmpty ? 0.0 : double.parse(feeText);

      final record = PucRecord(
        id: const Uuid().v4(),
        vehicleId: widget.vehicle.id,
        testDate: DateTime.now(),
        expiryDate: _expiryDate,
        fee: fee,
        certificateNumber: _certNoCtrl.text.trim().isEmpty
            ? null
            : _certNoCtrl.text.trim().toUpperCase(),
        testingCenter: _centerCtrl.text.trim().isEmpty
            ? null
            : _centerCtrl.text.trim(),
        attachmentPath: savedPath,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );

      await repo.savePucRecord(record);
      tickNotifier.state++;
      if (mounted) {
        await resyncAllExpiryNotifications(ref);
      }
      if (mounted) navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('PUC certificate saved successfully.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to save PUC: $e')),
      );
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
        top: 8,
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
                'Add PUC Certificate',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'For ${widget.vehicle.name} — sets offline expiry alerts automatically.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _expiryDate,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2045),
                  );
                  if (picked != null && mounted) {
                    setState(() => _expiryDate = picked);
                  }
                },
                icon: const Icon(Icons.event_busy_rounded, size: 18),
                label: Text('PUC Expiry Date: ${dateFmt.format(_expiryDate)}'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('+6 Months'),
                    onPressed: () => setState(() {
                      _expiryDate =
                          DateTime.now().add(const Duration(days: 180));
                    }),
                  ),
                  ActionChip(
                    label: const Text('+1 Year'),
                    onPressed: () => setState(() {
                      _expiryDate =
                          DateTime.now().add(const Duration(days: 365));
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _feeCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText:
                            'PUC Fee (${settings.currencySymbol}, Opt.)',
                        hintText: 'e.g., 100',
                      ),
                      validator: (v) {
                        final txt = (v ?? '').trim();
                        if (txt.isEmpty) return null;
                        final parsed = double.tryParse(txt);
                        if (parsed == null || parsed < 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _certNoCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Cert. No. (Opt.)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _centerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Testing Center (Optional)',
                  hintText: 'e.g., HP Petrol Pump Emission Center',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'PUC Photo / PDF (Optional)',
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
                    onPressed: _pickFile,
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
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                decoration: const InputDecoration(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save PUC Certificate'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}