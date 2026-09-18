import 'package:cloud_functions/cloud_functions.dart';
import 'package:wbc_counter/models/report_ai_analysis_model.dart';

/// Calls the `analyzeReport` Cloud Function — same server-side pattern as
/// PredictionRepository (see functions/src/analyzeReport.ts): the Gemini
/// key, the prompt and the credit check/deduction all live server-side.
class ReportAnalysisRepository {
  final _functions =
      FirebaseFunctions.instanceFor(region: 'southamerica-east1');

  Future<ReportAiAnalysis> analyze({
    required String reportText,
    required int totalWbcCount,
    int? patientAge,
    required String languageCode,
  }) async {
    final callable = _functions.httpsCallable('analyzeReport');

    try {
      final result = await callable.call<Map<String, dynamic>>({
        'reportText': reportText,
        'totalWbcCount': totalWbcCount,
        if (patientAge != null) 'patientAge': patientAge,
        'languageCode': languageCode,
      });

      return ReportAiAnalysis.fromJson(result.data);
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Falha ao consultar a IA (${e.code}).');
    }
  }
}
