import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/vehicle_guard.dart';
import '../providers/vault_providers.dart';

class AddVehicleSheet extends ConsumerStatefulWidget {
  final Vehicle? existingVehicle;
  const AddVehicleSheet({super.key, this.existingVehicle});

  @override
  ConsumerState<AddVehicleSheet> createState() => _AddVehicleSheetState();
}

class _AddVehicleSheetState extends ConsumerState<AddVehicleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _regCtrl = TextEditingController();
  final _odoCtrl = TextEditingController();
  final _primaryCapCtrl = TextEditingController();
  final _secondaryCapCtrl = TextEditingController();

  VehicleType _vehicleType = VehicleType.car;
  FuelType _primaryFuel = FuelType.petrol;
  bool _isDualFuel = false;
  FuelType _secondaryFuel = FuelType.cng;
  bool _saving = false;
  String? _errorMessage;

  bool get _isEditing => widget.existingVehicle != null;

  @override
  void initState() {
    super.initState();
    final v = widget.existingVehicle;
    if (v != null) {
      _nameCtrl.text = v.name;
      _regCtrl.text = v.registrationNo ?? '';
      _odoCtrl.text = _formatNum(v.initialOdometer);
      _vehicleType = v.vehicleType;
      _primaryFuel = v.primaryFuel;
      _isDualFuel = v.isDualFuel;
      if (v.secondaryFuel != null) {
        _secondaryFuel = v.secondaryFuel!;
      } else {
        _secondaryFuel = FuelType.values.firstWhere((f) => f != _primaryFuel);
      }
      if (v.primaryTankCapacity != null) {
        _primaryCapCtrl.text = _formatNum(v.primaryTankCapacity!);
      }
      if (v.secondaryTankCapacity != null) {
        _secondaryCapCtrl.text = _formatNum(v.secondaryTankCapacity!);
      }
    }
  }

  static final TextInputFormatter _decimalFormatter =
      TextInputFormatter.withFunction((oldValue, newValue) {
    final normalized = newValue.text.replaceAll(',', '.');
    if (normalized.isEmpty || RegExp(r'^\d*\.?\d*$').hasMatch(normalized)) {
      if (normalized == newValue.text) return newValue;
      return newValue.copyWith(
        text: normalized,
        composing: TextRange.empty,
      );
    }
    return oldValue;
  });

  double? _parseDecimal(String? raw) {
    return double.tryParse((raw ?? '').trim().replaceAll(',', '.'));
  }

  String _formatNum(double val) {
    return val == val.roundToDouble()
        ? val.toStringAsFixed(0)
        : val.toString();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _regCtrl.dispose();
    _odoCtrl.dispose();
    _primaryCapCtrl.dispose();
    _secondaryCapCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(vaultRepositoryProvider);
    final selectedIdNotifier = ref.read(selectedVehicleIdProvider.notifier);
    final tickNotifier = ref.read(dataRefreshTickProvider.notifier);

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      final primaryCapText = _primaryCapCtrl.text.trim();
      final secondaryCapText = _secondaryCapCtrl.text.trim();
      final primaryCap =
          primaryCapText.isEmpty ? null : double.parse(primaryCapText);
      final secondaryCap = (!_isDualFuel || secondaryCapText.isEmpty)
          ? null
          : double.parse(secondaryCapText);

      final existing = widget.existingVehicle;
      final vehicle = Vehicle(
        id: existing?.id ?? const Uuid().v4(),
        name: _nameCtrl.text.trim(),
        vehicleType: _vehicleType,
        registrationNo: _regCtrl.text.trim().isEmpty
            ? null
            : _regCtrl.text.trim().toUpperCase(),
        primaryFuel: _primaryFuel,
        secondaryFuel: _isDualFuel ? _secondaryFuel : null,
        primaryTankCapacity: primaryCap,
        secondaryTankCapacity: secondaryCap,
        initialOdometer: _parseDecimal(_odoCtrl.text)!,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      if (_isEditing) {
        await repo.updateVehicle(vehicle);
      } else {
        await repo.addVehicle(vehicle);
        selectedIdNotifier.state = vehicle.id;
      }

      tickNotifier.state++;
      if (mounted) navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? '${vehicle.name} updated.'
                : '${vehicle.name} added to your garage.',
          ),
        ),
      );
    } on VehicleValidationException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Failed to save vehicle: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;
    final secondaryOptions =
        FuelType.values.where((f) => f != _primaryFuel).toList();
    if (!secondaryOptions.contains(_secondaryFuel)) {
      _secondaryFuel = secondaryOptions.first;
    }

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
                _isEditing ? 'Edit Vehicle' : 'Add Vehicle',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              SegmentedButton<VehicleType>(
                segments: VehicleType.values
                    .map(
                      (t) => ButtonSegment(
                        value: t,
                        icon: Icon(
                          t.code == 'CAR'
                              ? Icons.directions_car_rounded
                              : Icons.two_wheeler_rounded,
                          size: 18,
                        ),
                        label: Text(t.label),
                      ),
                    )
                    .toList(),
                selected: {_vehicleType},
                onSelectionChanged: (s) =>
                    setState(() => _vehicleType = s.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Name *',
                  hintText: 'e.g., Swift VXi, Activa 6G',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _regCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Reg. No. (Optional)',
                        hintText: 'UP32AB1234',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _odoCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      inputFormatters: [_decimalFormatter],
                      decoration: InputDecoration(
                        labelText: 'Start Odo (${settings.distanceUnit}) *',
                        hintText: 'e.g., 12500.5',
                      ),
                      validator: (v) {
                        final parsed = _parseDecimal(v);
                        if (parsed == null || parsed < 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<FuelType>(
                      value: _primaryFuel,
                      decoration:
                          const InputDecoration(labelText: 'Primary Fuel *'),
                      items: FuelType.values
                          .map((f) =>
                              DropdownMenuItem(value: f, child: Text(f.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _primaryFuel = v;
                          if (_secondaryFuel == _primaryFuel) {
                            _secondaryFuel = FuelType.values
                                .firstWhere((f) => f != _primaryFuel);
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _primaryCapCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText:
                            'Tank Cap. (${_primaryFuel.defaultUnit})',
                        hintText: _primaryFuel == FuelType.cng
                            ? 'Opt. ~8-10'
                            : 'Optional',
                      ),
                      validator: (v) {
                        final txt = (v ?? '').trim();
                        if (txt.isEmpty) return null;
                        final parsed = double.tryParse(txt);
                        if (parsed == null || parsed <= 0) return 'Invalid';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Dual-Fuel Vehicle',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  'Enable for Petrol + CNG or bi-fuel setups',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                value: _isDualFuel,
                onChanged: (val) => setState(() => _isDualFuel = val),
              ),
              if (_isDualFuel) ...[
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<FuelType>(
                        value: _secondaryFuel,
                        decoration: const InputDecoration(
                          labelText: 'Secondary Fuel *',
                        ),
                        items: secondaryOptions
                            .map((f) => DropdownMenuItem(
                                value: f, child: Text(f.label)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _secondaryFuel = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _secondaryCapCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              '2nd Cap. (${_secondaryFuel.defaultUnit})',
                          hintText: _secondaryFuel == FuelType.cng
                              ? 'Opt. ~8-10'
                              : 'Optional',
                        ),
                        validator: (v) {
                          final txt = (v ?? '').trim();
                          if (txt.isEmpty) return null;
                          final parsed = double.tryParse(txt);
                          if (parsed == null || parsed <= 0) return 'Invalid';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Tank capacity is optional — Full Tank mileage works without it. Adding it unlocks Gauge % estimation and typo protection.',
                style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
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
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : (_isEditing ? 'Save Changes' : 'Add Vehicle'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}