import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/service_record.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';

class AddServiceSheet extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  const AddServiceSheet({super.key, required this.vehicle});

  @override
  ConsumerState<AddServiceSheet> createState() => _AddServiceSheetState();
}

class _DraftPart {
  final String name;
  final PartActionType action;
  final double? cost;
  _DraftPart(this.name, this.action, this.cost);
}

class _AddServiceSheetState extends ConsumerState<AddServiceSheet> {
  final _formKey = GlobalKey<FormState>();
  final _odoCtrl = TextEditingController();
  final _centerCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _customPartCtrl = TextEditingController();

  DateTime _servicedAt = DateTime.now();
  final List<_DraftPart> _parts = [];
  String? _pickedImageTempPath;
  bool _saving = false;

  @override
  void dispose() {
    _odoCtrl.dispose();
    _centerCtrl.dispose();
    _costCtrl.dispose();
    _notesCtrl.dispose();
    _customPartCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt(ImageSource source) async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(source: source, imageQuality: 85);
    if (xFile != null) {
      setState(() => _pickedImageTempPath = xFile.path);
    }
  }

  void _togglePresetPart(String partName) {
    final idx = _parts.indexWhere((p) => p.name == partName);
    setState(() {
      if (idx >= 0) {
        _parts.removeAt(idx);
      } else {
        _parts.add(_DraftPart(partName, PartActionType.replaced, null));
      }
    });
  }

  void _addCustomPart() {
    final text = _customPartCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _parts.add(_DraftPart(text, PartActionType.replaced, null));
      _customPartCtrl.clear();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      String? receiptRelPath;
      if (_pickedImageTempPath != null) {
        receiptRelPath = await ref
            .read(receiptStorageProvider)
            .saveCompressedReceipt(_pickedImageTempPath!);
      }

      final serviceId = const Uuid().v4();
      final record = ServiceRecord(
        id: serviceId,
        vehicleId: widget.vehicle.id,
        servicedAt: _servicedAt,
        odometerKm: double.parse(_odoCtrl.text.trim()),
        serviceCenter: _centerCtrl.text.trim(),
        totalCost: double.parse(_costCtrl.text.trim()),
        receiptPath: receiptRelPath,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        parts: _parts
            .map((p) => ServicePart(
                  id: const Uuid().v4(),
                  serviceId: serviceId,
                  partName: p.name,
                  actionType: p.action,
                  partCost: p.cost,
                ))
            .toList(),
      );

      await ref.read(vaultRepositoryProvider).saveServiceRecord(record);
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
                    'Add Service Record',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _servicedAt,
                        firstDate: DateTime(2015),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) setState(() => _servicedAt = picked);
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(DateFormat('dd MMM yyyy').format(_servicedAt)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _odoCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Odometer (${settings.distanceUnit}) *',
                      ),
                      validator: (v) =>
                          (double.tryParse((v ?? '').trim()) ?? -1) < 0
                              ? 'Required'
                              : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _costCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Total Cost (${settings.currencySymbol}) *',
                      ),
                      validator: (v) =>
                          (double.tryParse((v ?? '').trim()) ?? -1) < 0
                              ? 'Required'
                              : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _centerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Service Center / Mechanic *',
                  hintText: 'e.g., Authorized Workshop, Sharma Auto',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              Text(
                'Parts Changed / Serviced',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: AppConstants.commonServiceParts.map((part) {
                  final selected = _parts.any((p) => p.name == part);
                  return FilterChip(
                    selected: selected,
                    label: Text(part),
                    onSelected: (_) => _togglePresetPart(part),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customPartCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Add custom part or job',
                        hintText: 'e.g., Headlight Bulb',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _addCustomPart,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              if (_parts.isNotEmpty) ...[
                const SizedBox(height: 10),
                ..._parts.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final part = entry.value;
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(part.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButton<PartActionType>(
                          value: part.action,
                          underline: const SizedBox.shrink(),
                          items: PartActionType.values
                              .map((a) => DropdownMenuItem(
                                  value: a, child: Text(a.label)))
                              .toList(),
                          onChanged: (a) {
                            if (a == null) return;
                            setState(() => _parts[idx] =
                                _DraftPart(part.name, a, part.cost));
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() => _parts.removeAt(idx)),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 12),
              Text(
                'Bill / Receipt Photo (Optional)',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickReceipt(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text('Camera'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => _pickReceipt(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
              if (_pickedImageTempPath != null) ...[
                const SizedBox(height: 10),
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(_pickedImageTempPath!),
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: cs.surface.withAlpha(220),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () =>
                              setState(() => _pickedImageTempPath = null),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Service Record'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
