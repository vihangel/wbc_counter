import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:wbc_counter/models/predicition_model.dart';

/// Calls the `analyzeCellImage` Cloud Function — the Gemini call itself,
/// the API key and the credit check/deduction all happen server-side (see
/// functions/src/analyzeCellImage.ts). The client never talks to Gemini
/// directly, so the API key can't be extracted from the app binary.
class PredictionRepository {
  final _functions =
      FirebaseFunctions.instanceFor(region: 'southamerica-east1');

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
    final callable = _functions.httpsCallable('analyzeCellImage');

    try {
      final result = await callable.call<Map<String, dynamic>>({
        'imageBase64': base64Encode(imageData),
        'mimeType': _mimeTypeFor(type),
        'languageCode': languageCode,
      });

      final predictionsJson = result.data['predictions'] as List<dynamic>;
      return predictionsJson
          .map((json) => Prediction.fromJson(json as Map<String, dynamic>))
          .toList();
    } on FirebaseFunctionsException catch (e) {
      throw Exception(e.message ?? 'Falha ao consultar a IA (${e.code}).');
    }
  }
}
