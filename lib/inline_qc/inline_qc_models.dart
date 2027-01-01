/// Data model and quality rules for Garment Inline QC Inspection.
///
/// Standard: inspect 7 pieces per operator.
/// 0 defects = GOOD (green); 1 = WARNING (yellow);
/// 2 = CRITICAL (red); 3 or more = STOP (black).
library;

enum InlineQcStatus { good, warning, critical, stop }

extension InlineQcStatusInfo on InlineQcStatus {
  String get label {
    switch (this) {
      case InlineQcStatus.good: return 'GOOD';
      case InlineQcStatus.warning: return 'WARNING';
      case InlineQcStatus.critical: return 'CRITICAL';
      case InlineQcStatus.stop: return 'STOP';
    }
  }

  String get colorHex {
    switch (this) {
      case InlineQcStatus.good: return '#15966A';
      case InlineQcStatus.warning: return '#F2C230';
      case InlineQcStatus.critical: return '#D64545';
      case InlineQcStatus.stop: return '#202124';
    }
  }

  bool get processMustStop => this == InlineQcStatus.stop;
}

class InlineQcRules {
  static const int sampleSize = 7;

  static InlineQcStatus statusFor(int defectCount) {
    if (defectCount < 0) {
      throw ArgumentError.value(defectCount, 'defectCount', 'Cannot be negative');
    }
    if (defectCount == 0) return InlineQcStatus.good;
    if (defectCount == 1) return InlineQcStatus.warning;
    if (defectCount == 2) return InlineQcStatus.critical;
    return InlineQcStatus.stop;
  }

  static double defectRate(int defectCount) {
    if (defectCount < 0) {
      throw ArgumentError.value(defectCount, 'defectCount', 'Cannot be negative');
    }
    return defectCount / sampleSize * 100;
  }
}

class InlineQcInspection {
  final String id;
  final DateTime inspectedAt;
  final String line;
  final String operatorId;
  final String operatorName;
  final String style;
  final String process;
  final String qcCheckerId;
  final String qcCheckerName;
  final int inspectedQty;
  final int defectQty;
  final Map<String, int> defects;
  final String remarks;
  final String status;
  final String correctiveAction;
  final String reinspectionResult;
  final String actionOwner;
  final bool processStopped;

  const InlineQcInspection({
    required this.id,
    required this.inspectedAt,
    required this.line,
    required this.operatorId,
    required this.operatorName,
    required this.style,
    required this.process,
    required this.qcCheckerId,
    required this.qcCheckerName,
    this.inspectedQty = InlineQcRules.sampleSize,
    required this.defectQty,
    this.defects = const {},
    this.remarks = '',
    this.status = 'OPEN',
    this.correctiveAction = '',
    this.reinspectionResult = '',
    this.actionOwner = '',
    this.processStopped = false,
  }) : assert(inspectedQty == InlineQcRules.sampleSize),
       assert(defectQty >= 0);

  InlineQcStatus get qualityStatus => InlineQcRules.statusFor(defectQty);
  double get defectRate => InlineQcRules.defectRate(defectQty);

  Map<String, dynamic> toMap() => {
    'inspectedAt': inspectedAt.toIso8601String(),
    'line': line,
    'operatorId': operatorId,
    'operatorName': operatorName,
    'style': style,
    'process': process,
    'qcCheckerId': qcCheckerId,
    'qcCheckerName': qcCheckerName,
    'inspectedQty': inspectedQty,
    'defectQty': defectQty,
    'defects': defects,
    'defectRate': defectRate,
    'qualityStatus': qualityStatus.name,
    'status': status,
    'remarks': remarks,
    'correctiveAction': correctiveAction,
    'reinspectionResult': reinspectionResult,
    'actionOwner': actionOwner,
    'processStopped': processStopped || qualityStatus.processMustStop,
  };

  factory InlineQcInspection.fromMap(String id, Map<String, dynamic> map) {
    final rawDefects = Map<String, dynamic>.from(map['defects'] ?? {});
    return InlineQcInspection(
      id: id,
      inspectedAt: DateTime.tryParse(map['inspectedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      line: (map['line'] ?? '').toString(),
      operatorId: (map['operatorId'] ?? '').toString(),
      operatorName: (map['operatorName'] ?? '').toString(),
      style: (map['style'] ?? '').toString(),
      process: (map['process'] ?? '').toString(),
      qcCheckerId: (map['qcCheckerId'] ?? '').toString(),
      qcCheckerName: (map['qcCheckerName'] ?? '').toString(),
      inspectedQty: (map['inspectedQty'] as num? ?? InlineQcRules.sampleSize).toInt(),
      defectQty: (map['defectQty'] as num? ?? 0).toInt(),
      defects: rawDefects.map((key, value) =>
          MapEntry(key, (value as num? ?? 0).toInt())),
      remarks: (map['remarks'] ?? '').toString(),
      status: (map['status'] ?? 'OPEN').toString(),
      correctiveAction: (map['correctiveAction'] ?? '').toString(),
      reinspectionResult: (map['reinspectionResult'] ?? '').toString(),
      actionOwner: (map['actionOwner'] ?? '').toString(),
      processStopped: map['processStopped'] == true,
    );
  }
}
