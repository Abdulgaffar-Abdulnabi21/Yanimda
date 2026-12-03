import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yanimda_mobile/main.dart';

void main() {
  testWidgets('Yanimda uygulamasi olusturuluyor', (tester) async {
    await tester.pumpWidget(const YanimdaApp());

    final appFinder = find.byType(MaterialApp);

    expect(appFinder, findsOneWidget);

    final app = tester.widget<MaterialApp>(appFinder);

    expect(app.title, 'Yanımda');
  });
}
