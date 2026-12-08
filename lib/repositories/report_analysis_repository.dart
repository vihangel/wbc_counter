import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wbc_counter/models/report_ai_analysis_model.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';

class InsufficientReportCredits implements Exception {
  const InsufficientReportCredits();
}

/// Calls the `analyze-report` Supabase Edge Function — same server-side
/// pattern as PredictionRepository (see
/// supabase/functions/analyze-report/index.ts): the Gemini key, the
/// prompt and the credit check/deduction all live server-side.
class ReportAnalysisRepository {
  final _client = Supabase.instance.client;

  Future<ReportAiAnalysis> analyze({
    required String reportText,
    required int totalWbcCount,
    int? patientAge,
    required String languageCode,
  }) async {
    await AuthRepository().ensureSignedIn();
    try {
      final response = await _client.functions.invoke(
        'analyze-report',
        body: {
          'reportText': reportText,
          'totalWbcCount': totalWbcCount,
          if (patientAge != null) 'patientAge': patientAge,
          'languageCode': languageCode,
        },
      );

      return ReportAiAnalysis.fromJson(response.data);
    } on FunctionException catch (e) {
      if (e.status == 402) throw const InsufficientReportCredits();
      throw Exception((e.details is Map ? e.details['error'] : null) ??
          'Falha ao consultar a IA (${e.status}).');
    }
  }
}
