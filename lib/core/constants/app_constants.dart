class AppConstants {
  static const String appName = 'MileageVault';
  static const String appVersion = '1.3.0';
  static const int dbVersion = 4;
  static const int backupSchemaVersion = 4;
  static const int maxVehicles = 3;

  static const List<String> commonServiceParts = [
    'Engine Oil',
    'Oil Filter',
    'Air Filter',
    'Brake Pads',
    'Spark Plug',
    'Coolant',
    'Battery',
    'Tyre Replacement',
    'Wheel Alignment',
    'Chain / Sprocket',
    'Clutch Plate',
    'AC Filter',
    'Wiper Blades',
  ];

  static const List<String> commonChallanReasons = [
    'Overspeeding',
    'Signal Jump',
    'No Helmet / Seatbelt',
    'Wrong Parking',
    'Wrong Side Driving',
    'PUC / Pollution Expired',
    'Using Phone While Driving',
    'No Entry Violation',
    'Tinted Glass',
    'Documents Missing',
  ];

  static const List<String> commonFastagProviders = [
    'NHAI / IHMCL',
    'ICICI Bank',
    'HDFC Bank',
    'SBI FASTag',
    'IDFC First',
    'Airtel Payments',
    'Axis Bank',
    'Kotak Bank',
  ];
}
