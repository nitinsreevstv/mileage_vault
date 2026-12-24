import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/fuel_log.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/mileage_engine.dart';
import '../../domain/services/pump_verification_calculator.dart';
import '../providers/vault_providers.dart';

class AddFuelSheet extends ConsumerStatefulWidget {
  final Vehicle vehicle;
  final FuelLog? lastLog;

  const AddFuelSheet({
    super.key,
    required this.vehicle,
    this.lastLog,
  });

  @override
  ConsumerState<AddFuelSheet> createState() => _AddFuelSheetState();
}

class _AddFuelSheetState extends ConsumerState<AddFuelSheet> {
  final _formKey = GlobalKey<FormState>();
  final _odoCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _actualQtyCtrl = TextEditingController();
  final _stationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late FuelType _selectedFuel;
  DateTime _filledAt = DateTime.now();
  bool _userEditedActualQty = false;
  bool _saving = false;
  String? _odometerError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _selectedFuel = widget.vehicle.primaryFuel;
    if (widget.lastLog != null && widget.lastLog!.fuelType == _selectedFuel) {
      _rateCtrl.text = widget.lastLog!.pricePerUnit.toStringAsFixed(2);
    }
    _rateCtrl.addListener(_recalculateExpected);
    _amountCtrl.addListener(_recalculateExpected);
  }

  @override
  void dispose() {
    _odoCtrl.dispose();
    _rateCtrl.dispose();
    _amountCtrl.dispose();
    _actualQtyCtrl.dispose();
    _stationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _recalculateExpected() {
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final expected = PumpVerificationCalculator.calculateExpectedQuantity(
      pricePerUnit: rate,
      amountPaid: amount,
    );
    if (!_userEditedActualQty) {
      _actualQtyCtrl.text = expected > 0 ? expected.toStringAsFixed(2) : '';
    }
    setState(() {});
  }

  void _checkOdometerLive() {
    final odo = double.tryParse(_odoCtrl.text.trim());
    if (odo == null || odo <= 0) {
      if (_odometerError != null) {
        setState(() => _odometerError = null);
      }
      return;
    }
    final existingLogs =
        ref.read(activeFuelLogsProvider).valueOrNull ?? const [];
    try {
      MileageEngine.validateOdometerOrder(
        existingLogs: existingLogs,
        filledAt: _filledAt,
        odometerKm: odo,
      );
      if (_odometerError != null) {
        setState(() => _odometerError = null);
      }
    } on OdometerValidationException catch (e) {
      if (_odometerError != e.message) {
        setState(() => _odometerError = e.message);
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _odometerError = null;
      _saveError = null;
    });
    try {
      final rate = double.parse(_rateCtrl.text.trim());
      final amount = double.parse(_amountCtrl.text.trim());
      final expected = PumpVerificationCalculator.calculateExpectedQuantity(
        pricePerUnit: rate,
        amountPaid: amount,
      );
      final actual = double.parse(_actualQtyCtrl.text.trim());

      final log = FuelLog(
        id: const Uuid().v4(),
        vehicleId: widget.vehicle.id,
        filledAt: _filledAt,
        odometerKm: double.parse(_odoCtrl.text.trim()),
        fuelType: _selectedFuel,
        fuelUnit: _selectedFuel.defaultUnit,
        pricePerUnit: rate,
        amountPaid: amount,
        expectedQuantity: expected,
        actualQuantity: actual,
        stationName: _stationCtrl.text.trim().isEmpty
            ? null
            : _stationCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );

      await ref.read(vaultRepositoryProvider).saveFuelLog(log);
      ref.read(dataRefreshTickProvider.notifier).state++;
      if (mounted) Navigator.pop(context);
    } on OdometerValidationException catch (e) {
      if (mounted) {
        setState(() => _odometerError = e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saveError = 'Failed to save fuel entry: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final actual = double.tryParse(_actualQtyCtrl.text.trim()) ?? 0;

    final verification = (rate > 0 && amount > 0)
        ? PumpVerificationCalculator.verify(
            pricePerUnit: rate,
            amountPaid: amount,
            actualMeterQuantity: actual > 0 ? actual : 0,
          )
        : null;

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
                    'Log Fuel Fill',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _filledAt,
                        firstDate: DateTime(2015),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null && mounted) {
                        setState(() => _filledAt = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              _filledAt.hour,
                              _filledAt.minute,
                            ));
                        _checkOdometerLive();
                      }
                    },
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(DateFormat('dd MMM yyyy').format(_filledAt)),
                  ),
                ],
              ),
              if (widget.vehicle.isDualFuel) ...[
                const SizedBox(height: 10),
                SegmentedButton<FuelType>(
                  segments: widget.vehicle.supportedFuels
                      .map((f) => ButtonSegment(
                            value: f,
                            label: Text('${f.label} (${f.defaultUnit})'),
                          ))
                      .toList(),
                  selected: {_selectedFuel},
                  onSelectionChanged: (set) {
                    setState(() {
                      _selectedFuel = set.first;
                      _userEditedActualQty = false;
                    });
                  },
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _odoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _checkOdometerLive(),
                decoration: InputDecoration(
                  labelText: 'Current Odometer (${settings.distanceUnit}) *',
                  helperText: widget.lastLog != null
                      ? 'Last recorded: ${widget.lastLog!.odometerKm.toStringAsFixed(1)} ${settings.distanceUnit}'
                      : 'First entry establishes baseline odometer',
                  errorText: _odometerError,
                  errorMaxLines: 3,
                ),
                validator: (v) {
                  final val = double.tryParse((v ?? '').trim());
                  if (val == null || val <= 0) return 'Enter valid odometer';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _rateCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText:
                            'Fuel Rate (${settings.currencySymbol}/${_selectedFuel.defaultUnit}) *',
                      ),
                      validator: (v) {
                        final val = double.tryParse((v ?? '').trim());
                        if (val == null || val <= 0) return 'Required';
                        return null;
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
                        labelText: 'Amount Paid (${settings.currencySymbol}) *',
                      ),
                      validator: (v) {
                        final val = double.tryParse((v ?? '').trim());
                        if (val == null || val <= 0) return 'Required';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              if (verification != null && verification.expectedQuantity > 0) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: verification.isShortDispensed
                        ? AppColors.rose500.withAlpha(24)
                        : cs.primaryContainer.withAlpha(110),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: verification.isShortDispensed
                          ? AppColors.rose500
                          : cs.primary,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            verification.isShortDispensed
                                ? Icons.warning_amber_rounded
                                : Icons.verified_rounded,
                            size: 18,
                            color: verification.isShortDispensed
                                ? AppColors.rose500
                                : cs.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Pump Meter Verification',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: verification.isShortDispensed
                                  ? AppColors.rose500
                                  : cs.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Station meter should show: ${verification.expectedQuantity.toStringAsFixed(2)} ${_selectedFuel.defaultUnit}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (verification.hasSignificantDiscrepancy && actual > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Discrepancy: ${verification.quantityDifference >= 0 ? '+' : ''}${verification.quantityDifference.toStringAsFixed(2)} ${_selectedFuel.defaultUnit} '
                          '(${verification.monetaryDifference >= 0 ? '+' : ''}${settings.currencySymbol}${verification.monetaryDifference.toStringAsFixed(2)})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: verification.isShortDispensed
                                ? AppColors.rose500
                                : cs.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _actualQtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) {
                  _userEditedActualQty = true;
                  setState(() {});
                },
                decoration: InputDecoration(
                  labelText:
                      'Actual Pump Meter Quantity (${_selectedFuel.defaultUnit}) *',
                  helperText: 'Auto-filled from rate & amount; edit if pump meter differs',
                ),
                validator: (v) {
                  final val = double.tryParse((v ?? '').trim());
                  if (val == null || val <= 0) return 'Enter dispensed quantity';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _stationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Petrol Station (Optional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                ),
              ),
              if (_odometerError != null || _saveError != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.rose500.withAlpha(24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.rose500),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: AppColors.rose500,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _saveError ?? _odometerError!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.rose500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Saving...' : 'Save Fuel Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
