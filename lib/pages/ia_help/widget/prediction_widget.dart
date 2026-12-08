import 'package:intl/intl.dart';
import 'package:wbc_counter/generated/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wbc_counter/bloc/theme/theme_bloc.dart';
import 'package:wbc_counter/models/predicition_model.dart';

class PredictionWidget extends StatelessWidget {
  final Prediction prediction;

  const PredictionWidget({super.key, required this.prediction});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.read<ThemeAppBloc>().theme == ThemeMode.light
            ? Colors.white
            : const Color.fromARGB(255, 42, 42, 42),
        borderRadius: BorderRadius.circular(8.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha((0.1 * 255).toInt()),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 0),
      padding: const EdgeInsets.all(15.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            prediction.className,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(S.of(context).predictionConfidence(
              NumberFormat.decimalPercentPattern(
                      locale: Localizations.localeOf(context).toLanguageTag(),
                      decimalDigits: 2)
                  .format(prediction.confidence))),
          const SizedBox(height: 5),
          Text(prediction.description),
          if (prediction.possibleDeformation != null) ...[
            const SizedBox(height: 8),
            Text(
              S
                  .of(context)
                  .predictionDeformation(prediction.possibleDeformation!),
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: Colors.deepOrange),
            ),
          ],
          if (prediction.resemblesAlso.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              S
                  .of(context)
                  .predictionResembles(prediction.resemblesAlso.join(", ")),
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ],
      ),
    );
  }
}
