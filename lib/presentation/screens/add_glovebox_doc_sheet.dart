import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/glovebox_document.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';

class AddGloveboxDocSheet extends ConsumerStatefulWidget {
  final GloveboxDocType docType;
  final Vehicle? vehicle;
  final GloveboxDocument? existing;

  const AddGloveboxDocSheet({
    super.key,
    required this.docType,
    this.vehicle,
    this.existing,
  });

  @override
  ConsumerState<AddGloveboxDocSheet> createState() =>
      _AddGloveboxDocSheetState();
}

class _AddGloveboxDocSheetState extends ConsumerState<AddGloveboxDocSheet> {
  final _docNoCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  DateTime? _expiryDate;
  String? _existingAttachmentPath;
  String? _pickedNewAttachmentPath;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _docNoCtrl.text = ex.documentNumber ?? '';
      _notesCtrl.text = ex.notes ?? '';
      _expiryDate = ex.expiryDate;
      _existingAttachmentPath = ex.attachmentPath;
    } else if (widget.docType == GloveboxDocType.rc &&
        widget.vehicle?.registrationNo != null) {
      _docNoCtrl.text = widget.vehicle!.registrationNo!;
    }
  }

  @override
  void dispose() {
    _docNoCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final xFile =
        await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (xFile != null && mounted) {
      setState(() {
        _pickedNewAttachmentPath = xFile.path;
        _errorMessage = null;
      });
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (result != null && result.files.single.path != null && mounted) {
      setState(() {
        _pickedNewAttachmentPath = result.files.single.path;
        _errorMessage = null;
      });
    }
  }

  Future<void> _submit() async {
    final docNo = _docNoCtrl.text.trim().toUpperCase();
    final hasFile =
        _pickedNewAttachmentPath != null || _existingAttachmentPath != null;

    if (docNo.isEmpty && !hasFile) {
      setState(() {
        _errorMessage =
            'Please upload a document photo/PDF or enter a document number.';
      });
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(vaultRepositoryProvider);
    final storage = ref.read(receiptStorageProvider);
    final tickNotifier = ref.read(dataRefreshTickProvider.notifier);

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      String? finalAttachmentPath = _existingAttachmentPath;
      final oldPath = widget.existing?.attachmentPath;

      if (_pickedNewAttachmentPath != null) {
        finalAttachmentPath =
            await storage.saveAttachment(_pickedNewAttachmentPath!);
        if (oldPath != null && oldPath != finalAttachmentPath) {
          try {
            await storage.deleteReceipt(oldPath);
          } catch (_) {
            // Ignore old attachment cleanup errors.
          }
        }
      } else if (_existingAttachmentPath == null && oldPath != null) {
        try {
          await storage.deleteReceipt(oldPath);
        } catch (_) {
          // Ignore old attachment cleanup errors.
        }
      }

      final doc = GloveboxDocument(
        id: widget.existing?.id ?? const Uuid().v4(),
        docType: widget.docType,
        vehicleId: widget.docType == GloveboxDocType.drivingLicense
            ? null
            : widget.vehicle?.id,
        documentNumber: docNo.isEmpty ? null : docNo,
        expiryDate: _expiryDate,
        attachmentPath: finalAttachmentPath,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        updatedAt: DateTime.now(),
      );

      await repo.saveGloveboxDocument(doc);
      tickNotifier.state++;
      if (mounted) navigator.pop();
      messenger.showSnackBar(
        SnackBar(content: Text('${widget.docType.label} saved to Glovebox.')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Failed to save document: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM yyyy');
    final isDl = widget.docType == GloveboxDocType.drivingLicense;
    final displayPath = _pickedNewAttachmentPath ?? _existingAttachmentPath;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.existing == null
                  ? 'Add ${widget.docType.label}'
                  : 'Update ${widget.docType.label}',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              isDl
                  ? 'Stored once offline and shared across all vehicles.'
                  : 'Stored offline for ${widget.vehicle?.name ?? 'this vehicle'}.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _docNoCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: isDl
                    ? 'DL Number (Optional)'
                    : 'RC / Registration Number (Optional)',
                hintText: isDl ? 'e.g., UP32 20190012345' : 'e.g., UP32AB1234',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _expiryDate ??
                            DateTime.now().add(const Duration(days: 3650)),
                        firstDate: DateTime(2015),
                        lastDate: DateTime(2065),
                      );
                      if (picked != null && mounted) {
                        setState(() => _expiryDate = picked);
                      }
                    },
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text(
                      _expiryDate != null
                          ? 'Valid Till: ${dateFmt.format(_expiryDate!)}'
                          : 'Valid Till / Expiry (Optional)',
                    ),
                  ),
                ),
                if (_expiryDate != null)
                  IconButton(
                    tooltip: 'Clear date',
                    icon: const Icon(Icons.close_rounded, size: 19),
                    onPressed: () => setState(() => _expiryDate = null),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Document File (PDF / Photo)',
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
            if (displayPath != null) ...[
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
                      displayPath.toLowerCase().endsWith('.pdf')
                          ? Icons.picture_as_pdf_rounded
                          : Icons.image_rounded,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        p.basename(displayPath),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() {
                        _pickedNewAttachmentPath = null;
                        _existingAttachmentPath = null;
                      }),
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
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.rose500.withAlpha(24),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.rose500),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.rose500,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(
                _saving ? 'Saving...' : 'Save to Glovebox',
              ),
            ),
          ],
        ),
      ),
    );
  }
}