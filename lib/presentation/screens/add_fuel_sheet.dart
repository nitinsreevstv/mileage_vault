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
import '../widgets/vault_motion.dart';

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
  static const List<double> _tankPresets = [25, 50, 75, 90];

  final _formKey = GlobalKey<FormState>();
  final _odoCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _actualQtyCtrl = TextEditingController();
  final _stationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late FuelType _selectedFuel;
  DateTime _filledAt = DateTime.now();
  bool _userEditedAmount = false;
  bool _userEditedActualQty = false;
  bool _isFullTank = false;
  double? _tankLevelPct;
  bool _saving = false;
  String? _odometerError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final lastFuel = widget.lastLog?.fuelType;
    if (lastFuel != null && widget.vehicle.supportedFuels.contains(lastFuel)) {
      _selectedFuel = lastFuel;
    } else {
      _selectedFuel = widget.vehicle.primaryFuel;
    }
  }

  @override
  void dispose() {
    _odoCtrl.dispose();
    _priceCtrl.dispose();
    _amountCtrl.dispose();
    _actualQtyCtrl.dispose();
    _stationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

 void _onPriceChanged() {
    final price = double.tryParse(_priceCtrl.text.trim());
    if (price != null && price > 0) {
      if (_userEditedAmount && !_userEditedActualQty) {
        final amount = double.tryParse(_amountCtrl.text.trim());
        if (amount != null && amount > 0) {
          _actualQtyCtrl.text = (amount / price).toStringAsFixed(2);
        }
      } else if (_userEditedActualQty && !_userEditedAmount) {
        final qty = double.tryParse(_actualQtyCtrl.text.trim());
        if (qty != null && qty > 0) {
          _amountCtrl.text = (price * qty).toStringAsFixed(2);
        }
      }
    }
    setState(() {});
  }

  void _onAmountChanged(String value) {
    final hasText = value.trim().isNotEmpty;
    _userEditedAmount = hasText;

    if (!_userEditedActualQty) {
      final price = double.tryParse(_priceCtrl.text.trim());
      final amount = double.tryParse(value.trim());
      if (price != null && price > 0 && amount != null && amount > 0) {
        _actualQtyCtrl.text = (amount / price).toStringAsFixed(2);
      } else if (!hasText) {
        _actualQtyCtrl.clear();
      }
    }
    setState(() {});
  }

  void _onActualQtyChanged(String value) {
    final hasText = value.trim().isNotEmpty;
    _userEditedActualQty = hasText;

    if (!_userEditedAmount) {
      final price = double.tryParse(_priceCtrl.text.trim());
      final qty = double.tryParse(value.trim());
      if (price != null && price > 0 && qty != null && qty > 0) {
        _amountCtrl.text = (price * qty).toStringAsFixed(2);
      } else if (!hasText) {
        _amountCtrl.clear();
      }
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

    final overlay = Overlay.of(context, rootOverlay: true);
    final navigator = Navigator.of(context);
    final repo = ref.read(vaultRepositoryProvider);
    final settings = ref.read(settingsProvider);
    final previousAvg = ref.read(activeAnalyticsProvider).overallAverageMileage;
    final tickNotifier = ref.read(dataRefreshTickProvider.notifier);

    setState(() {
      _saving = true;
      _odometerError = null;
      _saveError = null;
    });

    try {
      final odo = double.parse(_odoCtrl.text.trim());
      final price = double.parse(_priceCtrl.text.trim());
      final amount = double.parse(_amountCtrl.text.trim());
      final actualQty = double.parse(_actualQtyCtrl.text.trim());
      final expectedQty = double.parse((amount / price).toStringAsFixed(2));

      final log = FuelLog(
        id: const Uuid().v4(),
        vehicleId: widget.vehicle.id,
        filledAt: _filledAt,
        odometerKm: odo,
        fuelType: _selectedFuel,
        fuelUnit: _selectedFuel.defaultUnit,
        pricePerUnit: price,
        amountPaid: amount,
        expectedQuantity: expectedQty,
        actualQuantity: actualQty,
        isFullTank: _isFullTank,
        tankLevelAfterPct: _isFullTank ? 100.0 : _tankLevelPct,
        stationName: _stationCtrl.text.trim().isEmpty
            ? null
            : _stationCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );

      await repo.saveFuelLog(log);
      final updatedLogs = await repo.getFuelLogs(widget.vehicle.id);
      FuelLog? savedLog;
      for (final item in updatedLogs) {
        if (item.id == log.id) {
          savedLog = item;
          break;
        }
      }

      tickNotifier.state++;
      if (mounted) navigator.pop();

      final String headline;
      final String subtitle;
      if (savedLog?.computedMileage != null) {
        final m = savedLog!.computedMileage!;
        final dist = (savedLog.computedDistance ?? 0).toStringAsFixed(0);
        headline = '$m ${settings.distanceUnit}/${savedLog.fuelUnit}';
        if (previousAvg != null) {
          final diff = m - previousAvg;
          subtitle =
              '${diff >= 0 ? '▲ +' : '▼ '}${diff.toStringAsFixed(1)} vs avg • +$dist ${settings.distanceUnit}';
        } else {
          subtitle = 'Fuel logged • +$dist ${settings.distanceUnit}';
        }
      } else {
        headline = 'Fuel Logged!';
        subtitle =
            '${NumberFormat('#,##0').format(odo.round())} ${settings.distanceUnit} • ${settings.currencySymbol}${amount.toStringAsFixed(0)}';
      }

      FuelCelebrationOverlay.show(
        overlay: overlay,
        headline: headline,
        subtitle: subtitle,
      );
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
    final unit = _selectedFuel.defaultUnit;

    final price = double.tryParse(_priceCtrl.text.trim());
    final amount = double.tryParse(_amountCtrl.text.trim());
    final expectedAmount = (price != null &&
            price > 0 &&
            actualQty != null &&
            actualQty > 0)
        ? double.parse((price * actualQty).toStringAsFixed(2))
        : null;
    final actualQty = double.tryParse(_actualQtyCtrl.text.trim());

    final pumpCheck = (price != null &&
            price > 0 &&
            amount != null &&
            amount > 0 &&
            actualQty != null &&
            actualQty > 0)
        ? PumpVerificationCalculator.verify(
            pricePerUnit: price,
            amountPaid: amount,
            actualMeterQuantity: actualQty,
          )
        : null;

    final tankCap = widget.vehicle.tankCapacityFor(_selectedFuel);
    final bool isOverCapacity = tankCap != null &&
        actualQty != null &&
        actualQty > (tankCap * 1.05);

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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Log Fuel Fill',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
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
                const SizedBox(height: 8),
                SegmentedButton<FuelType>(
                  segments: widget.vehicle.supportedFuels
                      .map((f) => ButtonSegment(
                            value: f,
                            label: Text('${f.label} (${f.defaultUnit})'),
                          ))
                      .toList(),
                  selected: {_selectedFuel},
                  onSelectionChanged: (s) {
                    setState(() {
                      _selectedFuel = s.first;
                    });
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _odoCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _priceCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => _onPriceChanged(),
                          decoration: InputDecoration(
                            labelText: 'Rate (${settings.currencySymbol}/$unit) *',
                            hintText: widget.lastLog != null &&
                                    widget.lastLog!.fuelType == _selectedFuel
                                ? widget.lastLog!.pricePerUnit.toStringAsFixed(2)
                                : null,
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
                          onChanged: _onAmountChanged,
                          decoration: InputDecoration(
                            labelText: 'Amount Paid (${settings.currencySymbol}) *',
                            helperText: expectedAmount != null
                                ? 'Expected: ${settings.currencySymbol}${expectedAmount.toStringAsFixed(2)}'
                                : 'Auto-calc from Qty × Rate',
                            helperMaxLines: 2,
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
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _actualQtyCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: _onActualQtyChanged,
                    decoration: InputDecoration(
                      labelText: 'Actual Pump Meter Quantity ($unit) *',
                      helperText: pumpCheck != null
                          ? 'Expected: ${pumpCheck.expectedQuantity.toStringAsFixed(2)} $unit'
                          : 'Enter qty to auto-calc Amount, or Amount to auto-calc qty',
                    ),
                    validator: (v) {
                      final val = double.tryParse((v ?? '').trim());
                      if (val == null || val <= 0) return 'Enter valid quantity';
                      return null;
                    },
                  ),
                        
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _actualQtyCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) {
                  _userEditedActualQty = v.trim().isNotEmpty;
                  setState(() {});
                },
                decoration: InputDecoration(
                  labelText: 'Actual Pump Meter Quantity ($unit) *',
                  helperText: pumpCheck != null
                      ? 'Expected: ${pumpCheck.expectedQuantity.toStringAsFixed(2)} $unit'
                      : 'Auto-calculated from Amount ÷ Rate; edit if pump meter differs',
                ),
                validator: (v) {
                  final val = double.tryParse((v ?? '').trim());
                  if (val == null || val <= 0) return 'Enter valid quantity';
                  return null;
                },
              ),
              if (pumpCheck != null &&
                  pumpCheck.quantityDifference.abs() >= 0.02) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (pumpCheck.isShortDispensed
                            ? AppColors.rose500
                            : AppColors.emerald500)
                        .withAlpha(24),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: pumpCheck.isShortDispensed
                          ? AppColors.rose500
                          : AppColors.emerald500,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        pumpCheck.isShortDispensed
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 18,
                        color: pumpCheck.isShortDispensed
                            ? AppColors.rose500
                            : AppColors.emerald600,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          pumpCheck.isShortDispensed
                              ? 'Short dispense: ${pumpCheck.quantityDifference.toStringAsFixed(2)} $unit (${settings.currencySymbol}${pumpCheck.monetaryDifference.abs().toStringAsFixed(1)} less)'
                              : 'Pump bonus: +${pumpCheck.quantityDifference.toStringAsFixed(2)} $unit (+${settings.currencySymbol}${pumpCheck.monetaryDifference.abs().toStringAsFixed(1)})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: pumpCheck.isShortDispensed
                                ? AppColors.rose500
                                : AppColors.emerald600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isOverCapacity) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.amber500.withAlpha(28),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.amber500),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.amber500,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Quantity (${actualQty.toStringAsFixed(1)} $unit) exceeds your saved tank capacity (${tankCap.toStringAsFixed(1)} $unit). Double-check for a typo before saving.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // 3-Tier Accuracy Controls (Optional Full Tank + Optional Gauge % Presets)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withAlpha(140),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outline.withAlpha(150)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _isFullTank,
                      onChanged: (val) {
                        setState(() {
                          _isFullTank = val ?? false;
                          if (_isFullTank) {
                            _tankLevelPct = 100.0;
                          } else if (_tankLevelPct == 100.0) {
                            _tankLevelPct = null;
                          }
                        });
                      },
                      title: const Text(
                        'Full Tank Fill (Optional)',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        _selectedFuel == FuelType.cng
                            ? 'Filled to full pressure — averages accurately over consecutive fills'
                            : 'Check when filled to auto-cut for Exact mileage',
                        style:
                            TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                      ),
                    ),
                    if (!_isFullTank) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Tank Level After Fill (Optional)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _tankPresets.map((pct) {
                          final selected = _tankLevelPct == pct;
                          return ChoiceChip(
                            selected: selected,
                            label: Text('${pct.toInt()}%'),
                            onSelected: (isSelected) {
                              setState(() {
                                _tankLevelPct = isSelected ? pct : null;
                              });
                            },
                          );
                        }).toList(),
                      ),
                      if (tankCap == null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Tip: Add tank capacity under Backup → Garage to activate gauge % estimates.',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _stationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Fuel Station (Optional)',
                  hintText: 'e.g., IndianOil, HP, Shell',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  hintText: 'e.g., Highway trip, AC on',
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