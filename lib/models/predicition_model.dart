import 'package:equatable/equatable.dart';

class Prediction extends Equatable {
  final String className;
  final double confidence;
  final String description;
  final String? possibleDeformation;
  final List<String> resemblesAlso;

  const Prediction({
    required this.className,
    required this.confidence,
    required this.description,
    this.possibleDeformation,
    this.resemblesAlso = const [],
  });

  @override
  List<Object?> get props =>
      [className, confidence, description, possibleDeformation, resemblesAlso];

  factory Prediction.fromJson(Map<String, dynamic> json) {
    return Prediction(
      className: json['className'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      description: json['description'] as String? ?? '',
      possibleDeformation: json['possibleDeformation'] as String?,
      resemblesAlso: (json['resemblesAlso'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );
  }
}
