import 'package:wbc_counter/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:wbc_counter/models/report_ai_analysis_model.dart';

class ReportAiAnalysisWidget extends StatelessWidget {
  final ReportAiAnalysis analysis;

  const ReportAiAnalysisWidget({super.key, required this.analysis});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.deepPurple.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome,
                    color: Colors.deepPurple, size: 20),
                const SizedBox(width: 8),
                Text(
                  S.of(context).aiAnalysis,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.deepPurple),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(analysis.summary),
            if (analysis.possibleFindings.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(S.of(context).possibleFindings,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              ...analysis.possibleFindings.map(
                (f) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RichText(
                    text: TextSpan(
                      style: DefaultTextStyle.of(context).style,
                      children: [
                        TextSpan(
                          text: '${f.finding}: ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(text: f.explanation),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (analysis.possibleMisidentifications.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(S.of(context).possibleCellConfusions,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              ...analysis.possibleMisidentifications.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RichText(
                    text: TextSpan(
                      style: DefaultTextStyle.of(context).style,
                      children: [
                        TextSpan(
                          text: '${m.cellA} × ${m.cellB}: ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(text: m.reason),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              S.of(context).aiEducationalDisclaimer,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
