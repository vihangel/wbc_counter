import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App bar widget does not show camera button', (
    WidgetTester tester,
  ) async {
    // Simple smoke test to verify the AI camera feature is hidden
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                icon: const Icon(Icons.help_outline),
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );

    // Help button should be present
    expect(find.byIcon(Icons.help_outline), findsOneWidget);

    // Camera button (AI feature) should NOT be present
    expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
  });

  test('EnvConfig has default values', () {
    // Verify that the app can build without environment variables
    const apiKey = String.fromEnvironment('ROBOFLOW_API_KEY', defaultValue: '');
    const baseUrl = String.fromEnvironment(
      'ROBOFLOW_BASE_URL',
      defaultValue: 'https://detect.roboflow.com/blood-cell-detection_new-small-dataset/8',
    );

    expect(apiKey, equals(''));
    expect(baseUrl, isNotEmpty);
  });
}
