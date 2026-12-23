import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/vehicle_guard.dart';
import '../providers/vault_providers.dart';

class AddVehicleSheet extends ConsumerStatefulWidget {
  const AddVehicleSheet({super.key});

  @override
  ConsumerState<AddVehicleSheet> createState() => _AddVehicleSheetState();
}

class _AddVehicleSheetState extends ConsumerState<AddVehicleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _regCtrl = TextEditingController();
  final _odoCtrl = TextEditingController(text: '0');

  VehicleType _type = VehicleType.car;
  FuelType _primaryFuel = FuelType.petrol;
  bool _isDualFuel = false;
  FuelType _secondaryFuel = FuelType.cng;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _regCtrl.dispose();
    _odoCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final vehicle = Vehicle(
        id: const Uuid().v4(),
        name: _nameCtrl.text.trim(),
        vehicleType: _type,
        registrationNo:
            _regCtrl.text.trim().isEmpty ? null : _regCtrl.text.trim().toUpperCase(),
        primaryFuel: _primaryFuel,
        secondaryFuel: _isDualFuel ? _secondaryFuel : null,
        initialOdometer: double.tryParse(_odoCtrl.text.trim()) ?? 0,
        createdAt: DateTime.now(),
      );

      await ref.read(vaultRepositoryProvider).addVehicle(vehicle);
      ref.read(selectedVehicleIdProvider.notifier).state = vehicle.id;
      ref.read(dataRefreshTickProvider.notifier).state++;
      if (mounted) Navigator.pop(context);
    } on VehicleValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secondaryOptions =
        FuelType.values.where((f) => f != _primaryFuel).toList();
    if (!secondaryOptions.contains(_secondaryFuel)) {
      _secondaryFuel = secondaryOptions.first;
    }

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
                'Add Vehicle',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Name *',
                  hintText: 'e.g., Swift VXi, Activa 6G',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a vehicle name' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<VehicleType>(
                      value: _type,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: VehicleType.values
                          .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                          .toList(),
                      onChanged: (v) => setState(() => _type = v ?? VehicleType.car),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _regCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Plate No. (Optional)',
                        hintText: 'UP 32 AB 1234',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _odoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Current Odometer (km)',
                ),
                validator: (v) {
                  final parsed = double.tryParse((v ?? '').trim());
                  if (parsed == null || parsed < 0) return 'Enter a valid reading';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<FuelType>(
                value: _primaryFuel,
                decoration: const InputDecoration(labelText: 'Primary Fuel'),
                items: FuelType.values
                    .map((f) => DropdownMenuItem(
                        value: f, child: Text('${f.label} (${f.defaultUnit})')))
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _primaryFuel = v);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dual-Fuel Vehicle'),
                subtitle: const Text('e.g., Petrol + CNG bi-fuel setup'),
                value: _isDualFuel,
                onChanged: (v) => setState(() => _isDualFuel = v),
              ),
              if (_isDualFuel) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<FuelType>(
                  value: _secondaryFuel,
                  decoration: const InputDecoration(labelText: 'Secondary Fuel'),
                  items: secondaryOptions
                      .map((f) => DropdownMenuItem(
                          value: f, child: Text('${f.label} (${f.defaultUnit})')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _secondaryFuel = v);
                  },
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Vehicle'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
