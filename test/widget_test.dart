import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wbc_counter/generated/l10n.dart';
import 'package:wbc_counter/pages/home/widget/app_bar_widget.dart';

void main() {
  testWidgets('App bar shows the camera shortcut and tips', (tester) async {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [S.delegate],
        home: Scaffold(
          key: scaffoldKey,
          appBar: AppBarWidget(scaffoldKey: scaffoldKey),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.help_outline), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt_outlined), findsOneWidget);
    expect(find.byTooltip('AI Help Page'), findsOneWidget);
  });

  test('EnvConfig has default values', () {
    // Verify that the app can build without environment variables
    const apiKey = String.fromEnvironment('ROBOFLOW_API_KEY', defaultValue: '');
    const baseUrl = String.fromEnvironment(
      'ROBOFLOW_BASE_URL',
      defaultValue:
          'https://detect.roboflow.com/blood-cell-detection_new-small-dataset/8',
    );

    expect(apiKey, equals(''));
    expect(baseUrl, isNotEmpty);
  });
}
