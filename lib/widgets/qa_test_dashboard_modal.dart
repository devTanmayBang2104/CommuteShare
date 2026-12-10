import 'package:flutter/material.dart';
import '../models/qa_test_models.dart';
import '../services/qa_test_harness_service.dart';
import '../theme/app_theme.dart';

class QATestDashboardModal extends StatefulWidget {
  const QATestDashboardModal({super.key});

  @override
  State<QATestDashboardModal> createState() => _QATestDashboardModalState();
}

class _QATestDashboardModalState extends State<QATestDashboardModal> {
  final QATestHarnessService _harness = QATestHarnessService();
  late List<QATestCaseModel> _testCases;
  QATestSuiteReportModel? _report;
  bool _isRunning = false;
  String? _expandedTestId;

  @override
  void initState() {
    super.initState();
    _harness.initializeSuites();
    _testCases = _harness.currentTestCases;
    _report = _harness.latestReport;
    _isRunning = _harness.isRunning;
  }

  Future<void> _runTests() async {
    setState(() => _isRunning = true);
    final report = await _harness.runAllTests();
    setState(() {
      _isRunning = false;
      _report = report;
      _testCases = _harness.currentTestCases;
    });
  }

  @override
  Widget build(BuildContext context) {
    final passedCount = _testCases.where((t) => t.status == 'passed').length;
    final failedCount = _testCases.where((t) => t.status == 'failed').length;
    final totalCount = _testCases.length;
    final double passRate = totalCount > 0 ? (passedCount / totalCount) * 100 : 0.0;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 780),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E88E5).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.bug_report_rounded, color: Color(0xFF1E88E5), size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Selenium & QA Health Automation Center', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('W3C WebDriver Semantic Checks & E2E System Diagnostics', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    key: const ValueKey('close_qa_dashboard_modal_btn'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(height: 24),

              // KPI Row
              Row(
                children: [
                  _statBadge('Total Tests', '$totalCount', Icons.checklist_rounded, Colors.blueGrey),
                  const SizedBox(width: 10),
                  _statBadge('Passed', '$passedCount', Icons.check_circle_rounded, const Color(0xFF2E7D32)),
                  const SizedBox(width: 10),
                  _statBadge('Failed', '$failedCount', Icons.cancel_rounded, failedCount > 0 ? Colors.red : Colors.grey),
                  const SizedBox(width: 10),
                  _statBadge('Pass Rate', '${passRate.toStringAsFixed(0)}%', Icons.analytics_rounded, const Color(0xFF1565C0)),
                  const SizedBox(width: 10),
                  _statBadge('Duration', '${_report?.totalDurationMs ?? 0} ms', Icons.timer_outlined, Colors.purple),
                ],
              ),
              const SizedBox(height: 16),

              // Action Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Automated Diagnostic Matrix', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ElevatedButton.icon(
                    key: const ValueKey('run_qa_suite_btn'),
                    onPressed: _isRunning ? null : _runTests,
                    icon: _isRunning
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(_isRunning ? 'Executing Test Probes...' : 'Run Full QA & Selenium Test Check'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E88E5),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Test Cases List
              Expanded(
                child: ListView.builder(
                  itemCount: _testCases.length,
                  itemBuilder: (context, index) {
                    final tc = _testCases[index];
                    final isExpanded = _expandedTestId == tc.testId;

                    Color statusColor;
                    IconData statusIcon;
                    switch (tc.status) {
                      case 'passed':
                        statusColor = const Color(0xFF2E7D32);
                        statusIcon = Icons.check_circle_rounded;
                        break;
                      case 'failed':
                        statusColor = Colors.red.shade700;
                        statusIcon = Icons.error_rounded;
                        break;
                      case 'running':
                        statusColor = Colors.blue.shade700;
                        statusIcon = Icons.hourglass_top_rounded;
                        break;
                      default:
                        statusColor = Colors.grey.shade600;
                        statusIcon = Icons.circle_outlined;
                    }

                    return Container(
                      key: ValueKey('test_case_card_${tc.testId}'),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: tc.status == 'passed'
                              ? const Color(0xFFC8E6C9)
                              : tc.status == 'failed'
                                  ? const Color(0xFFFFCDD2)
                                  : AppTheme.border,
                        ),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(statusIcon, color: statusColor, size: 22),
                            title: Text(
                              '${tc.testId}: ${tc.name}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            subtitle: Text(
                              '${tc.category} • ${tc.assertionsPassed}/${tc.totalAssertions} assertions • ${tc.executionTimeMs}ms',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                            ),
                            trailing: IconButton(
                              icon: Icon(isExpanded ? Icons.expand_less : Icons.expand_more, size: 20),
                              onPressed: () {
                                setState(() {
                                  _expandedTestId = isExpanded ? null : tc.testId;
                                });
                              },
                            ),
                          ),
                          if (isExpanded)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              color: const Color(0xFF263238),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tc.message.isNotEmpty ? tc.message : 'No message generated.',
                                    style: const TextStyle(color: Color(0xFF80CBC4), fontSize: 11, fontFamily: 'monospace'),
                                  ),
                                  const SizedBox(height: 6),
                                  ...tc.logs.map((log) => Text(
                                        '❯ $log',
                                        style: const TextStyle(color: Colors.white70, fontSize: 11, fontFamily: 'monospace'),
                                      )),
                                ],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statBadge(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color)),
            Text(label, style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}
