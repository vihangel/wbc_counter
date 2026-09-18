import 'package:equatable/equatable.dart';

class CreditsStatus extends Equatable {
  final bool isSubscriber;
  final int creditsRemaining;
  final String? planProductId;
  final DateTime? expiresAt;

  const CreditsStatus({
    required this.isSubscriber,
    required this.creditsRemaining,
    this.planProductId,
    this.expiresAt,
  });

  static const empty = CreditsStatus(isSubscriber: false, creditsRemaining: 0);

  bool get hasCredits => creditsRemaining > 0;

  @override
  List<Object?> get props =>
      [isSubscriber, creditsRemaining, planProductId, expiresAt];
}
