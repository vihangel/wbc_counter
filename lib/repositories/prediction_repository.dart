import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wbc_counter/repositories/auth_repository.dart';
import 'package:wbc_counter/models/predicition_model.dart';

class InsufficientImageCredits implements Exception {
  const InsufficientImageCredits();
}

/// Calls the `analyze-cell-image` Supabase Edge Function — the Gemini
/// call itself, the API key and the credit check/deduction all happen
/// server-side (see supabase/functions/analyze-cell-image/index.ts). The
/// client never talks to Gemini directly, so the API key can't be
/// extracted from the app binary.
class PredictionRepository {
  final _client = Supabase.instance.client;

  String _mimeTypeFor(String type) {
    final extension = type.split('/').last.toLowerCase();
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }

  Future<List<Prediction>> fetchPredictions(
      Uint8List imageData, String type, String languageCode) async {
    await AuthRepository().ensureSignedIn();
    try {
      final response = await _client.functions.invoke(
        'analyze-cell-image',
        body: {
          'imageBase64': base64Encode(imageData),
          'mimeType': _mimeTypeFor(type),
          'languageCode': languageCode,
        },
      );

      final predictionsJson = response.data['predictions'] as List<dynamic>;
      return predictionsJson
          .map((json) => Prediction.fromJson(json as Map<String, dynamic>))
          .toList();
    } on FunctionException catch (e) {
      if (e.status == 402) throw const InsufficientImageCredits();
      throw Exception((e.details is Map ? e.details['error'] : null) ??
          'Falha ao consultar a IA (${e.status}).');
    }
  }
}
