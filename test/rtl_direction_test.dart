import 'package:amitar_slides/amitar_slides.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('paragraph widget honours explicit RTL even when its text starts with Latin characters', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 420,
          child: AmitarParagraphText(
            text: 'Product roadmap 2027',
            direction: 'rtl',
            alignment: 'start',
            style: TextStyle(fontSize: 18),
          ),
        ),
      ),
    ));

    final Text rendered = tester.widget<Text>(find.text('Product roadmap 2027'));
    expect(rendered.textDirection, TextDirection.rtl);
    expect(rendered.textAlign, TextAlign.start);
    expect(tester.takeException(), isNull);
  });

  testWidgets('automatic direction remains first-strong-character based for mixed documents', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: SizedBox(
        width: 420,
        child: AmitarParagraphText(
          text: 'English heading 2027',
          direction: 'auto',
          style: TextStyle(fontSize: 18),
        ),
      ),
    ));
    final Text rendered = tester.widget<Text>(find.text('English heading 2027'));
    expect(rendered.textDirection, TextDirection.ltr);
  });
}
