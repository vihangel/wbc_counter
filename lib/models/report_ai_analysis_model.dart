import 'package:hive/hive.dart';

part 'report_ai_analysis_model.g.dart';

@HiveType(typeId: 4)
class PossibleFinding {
  @HiveField(0)
  final String finding;
  @HiveField(1)
  final String explanation;

  PossibleFinding({required this.finding, required this.explanation});

  factory PossibleFinding.fromJson(Map<String, dynamic> json) =>
      PossibleFinding(
        finding: json['finding'] as String,
        explanation: json['explanation'] as String,
      );
}

@HiveType(typeId: 5)
class PossibleMisidentification {
  @HiveField(0)
  final String cellA;
  @HiveField(1)
  final String cellB;
  @HiveField(2)
  final String reason;

  PossibleMisidentification({
    required this.cellA,
    required this.cellB,
    required this.reason,
  });

  factory PossibleMisidentification.fromJson(Map<String, dynamic> json) =>
      PossibleMisidentification(
        cellA: json['cellA'] as String,
        cellB: json['cellB'] as String,
        reason: json['reason'] as String,
      );
}

@HiveType(typeId: 6)
class ReportAiAnalysis {
  @HiveField(0)
  final String summary;
  @HiveField(1)
  final List<PossibleFinding> possibleFindings;
  @HiveField(2)
  final List<PossibleMisidentification> possibleMisidentifications;

  ReportAiAnalysis({
    required this.summary,
    required this.possibleFindings,
    required this.possibleMisidentifications,
  });

  factory ReportAiAnalysis.fromJson(Map<String, dynamic> json) =>
      ReportAiAnalysis(
        summary: json['summary'] as String,
        possibleFindings: (json['possibleFindings'] as List<dynamic>)
            .map((e) => PossibleFinding.fromJson(e as Map<String, dynamic>))
            .toList(),
        possibleMisidentifications:
            (json['possibleMisidentifications'] as List<dynamic>)
                .map((e) => PossibleMisidentification.fromJson(
                    e as Map<String, dynamic>))
                .toList(),
      );
}
