class PumpVerificationResult {
  final double expectedQuantity;
  final double actualQuantity;
  final double quantityDifference;
  final double monetaryDifference;
  final bool isShortDispensed;
  final bool hasSignificantDiscrepancy;

  const PumpVerificationResult({
    required this.expectedQuantity,
    required this.actualQuantity,
    required this.quantityDifference,
    required this.monetaryDifference,
    required this.isShortDispensed,
    required this.hasSignificantDiscrepancy,
  });
}

/// Calculates expected fuel volume from (Price per Unit, Amount Paid)
/// so users can verify the petrol/diesel/CNG dispenser meter in real time.
class PumpVerificationCalculator {
  static double calculateExpectedQuantity({
    required double pricePerUnit,
    required double amountPaid,
  }) {
    if (pricePerUnit <= 0 || amountPaid <= 0) return 0.0;
    return double.parse((amountPaid / pricePerUnit).toStringAsFixed(3));
  }

  static PumpVerificationResult verify({
    required double pricePerUnit,
    required double amountPaid,
    required double actualMeterQuantity,
  }) {
    final expected = calculateExpectedQuantity(
      pricePerUnit: pricePerUnit,
      amountPaid: amountPaid,
    );
    final diff = double.parse((actualMeterQuantity - expected).toStringAsFixed(3));
    final moneyDiff = double.parse((diff * pricePerUnit).toStringAsFixed(2));
    return PumpVerificationResult(
      expectedQuantity: expected,
      actualQuantity: actualMeterQuantity,
      quantityDifference: diff,
      monetaryDifference: moneyDiff,
      isShortDispensed: diff <= -0.02,
      hasSignificantDiscrepancy: diff.abs() >= 0.02,
    );
  }
}
