import 'package:intl/intl.dart';

class EscPosReceipt {
  final String receiptNumber;
  final String branchName;
  final String branchCode;
  final String collectorCode;
  final String collectorName;
  final String clientCode;
  final String clientName;
  final String targetLabel;
  final double amount;
  final DateTime capturedAt;
  final double? gpsLat;
  final double? gpsLng;

  const EscPosReceipt({
    required this.receiptNumber,
    required this.branchName,
    required this.branchCode,
    required this.collectorCode,
    required this.collectorName,
    required this.clientCode,
    required this.clientName,
    required this.targetLabel,
    required this.amount,
    required this.capturedAt,
    this.gpsLat,
    this.gpsLng,
  });

  /// Formats a 58mm/80mm thermal printer receipt string ready for Bluetooth ESC/POS output.
  String toThermalText() {
    final fmtAmt = NumberFormat('#,##0', 'en_US').format(amount);
    final fmtDate = DateFormat('yyyy-MM-dd HH:mm').format(capturedAt);
    final gpsLine = (gpsLat != null && gpsLng != null)
        ? 'GPS: ${gpsLat!.toStringAsFixed(4)}, ${gpsLng!.toStringAsFixed(4)}\n'
        : '';
    return '''
================================
       ALPHA WOLF MFI
   $branchName ($branchCode)
================================
Receipt No : $receiptNumber
Date/Time  : $fmtDate
Collector  : $collectorName
Col. Code  : $collectorCode
--------------------------------
Client     : $clientName
Client ID  : $clientCode
Account    : $targetLabel
AMOUNT     : $fmtAmt FCFA
$gpsLine--------------------------------
SMS confirmation sent to client.
Thank you for saving with us!
================================
''';
  }
}
