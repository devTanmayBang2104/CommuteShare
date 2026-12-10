/// Represents an individual test case in the QA Test Suite
class QATestCaseModel {
  final String testId;
  final String name;
  final String category;
  final String status; // 'idle', 'running', 'passed', 'failed'
  final int executionTimeMs;
  final int assertionsPassed;
  final int totalAssertions;
  final String message;
  final List<String> logs;

  const QATestCaseModel({
    required this.testId,
    required this.name,
    required this.category,
    this.status = 'idle',
    this.executionTimeMs = 0,
    this.assertionsPassed = 0,
    this.totalAssertions = 0,
    this.message = '',
    this.logs = const [],
  });

  QATestCaseModel copyWith({
    String? testId,
    String? name,
    String? category,
    String? status,
    int? executionTimeMs,
    int? assertionsPassed,
    int? totalAssertions,
    String? message,
    List<String>? logs,
  }) {
    return QATestCaseModel(
      testId: testId ?? this.testId,
      name: name ?? this.name,
      category: category ?? this.category,
      status: status ?? this.status,
      executionTimeMs: executionTimeMs ?? this.executionTimeMs,
      assertionsPassed: assertionsPassed ?? this.assertionsPassed,
      totalAssertions: totalAssertions ?? this.totalAssertions,
      message: message ?? this.message,
      logs: logs ?? this.logs,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'testId': testId,
      'name': name,
      'category': category,
      'status': status,
      'executionTimeMs': executionTimeMs,
      'assertionsPassed': assertionsPassed,
      'totalAssertions': totalAssertions,
      'message': message,
      'logs': logs,
    };
  }

  factory QATestCaseModel.fromMap(Map<String, dynamic> map) {
    return QATestCaseModel(
      testId: map['testId'] ?? '',
      name: map['name'] ?? '',
      category: map['category'] ?? 'General',
      status: map['status'] ?? 'idle',
      executionTimeMs: (map['executionTimeMs'] as num?)?.toInt() ?? 0,
      assertionsPassed: (map['assertionsPassed'] as num?)?.toInt() ?? 0,
      totalAssertions: (map['totalAssertions'] as num?)?.toInt() ?? 0,
      message: map['message'] ?? '',
      logs: List<String>.from(map['logs'] ?? []),
    );
  }
}

/// Represents a compiled QA Test Suite run report
class QATestSuiteReportModel {
  final String suiteRunId;
  final DateTime runTimestamp;
  final int totalCount;
  final int passedCount;
  final int failedCount;
  final int totalDurationMs;
  final double passRatePercent;
  final List<QATestCaseModel> testCases;
  final String environment;

  const QATestSuiteReportModel({
    required this.suiteRunId,
    required this.runTimestamp,
    required this.totalCount,
    required this.passedCount,
    required this.failedCount,
    required this.totalDurationMs,
    required this.passRatePercent,
    required this.testCases,
    this.environment = 'Selenium W3C WebDriver / Flutter Web',
  });

  Map<String, dynamic> toMap() {
    return {
      'suiteRunId': suiteRunId,
      'runTimestamp': runTimestamp.toIso8601String(),
      'totalCount': totalCount,
      'passedCount': passedCount,
      'failedCount': failedCount,
      'totalDurationMs': totalDurationMs,
      'passRatePercent': passRatePercent,
      'testCases': testCases.map((t) => t.toMap()).toList(),
      'environment': environment,
    };
  }

  factory QATestSuiteReportModel.fromMap(Map<String, dynamic> map) {
    return QATestSuiteReportModel(
      suiteRunId: map['suiteRunId'] ?? '',
      runTimestamp: map['runTimestamp'] != null
          ? DateTime.parse(map['runTimestamp'])
          : DateTime.now(),
      totalCount: (map['totalCount'] as num?)?.toInt() ?? 0,
      passedCount: (map['passedCount'] as num?)?.toInt() ?? 0,
      failedCount: (map['failedCount'] as num?)?.toInt() ?? 0,
      totalDurationMs: (map['totalDurationMs'] as num?)?.toInt() ?? 0,
      passRatePercent: (map['passRatePercent'] as num?)?.toDouble() ?? 100.0,
      testCases: (map['testCases'] as List<dynamic>?)
              ?.map((t) => QATestCaseModel.fromMap(t as Map<String, dynamic>))
              .toList() ??
          [],
      environment: map['environment'] ?? 'Selenium W3C WebDriver / Flutter Web',
    );
  }
}
