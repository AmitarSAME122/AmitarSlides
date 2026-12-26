import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('unified ribbon background control opens the shared floating color picker',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(1120, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox.expand(
          child: Builder(builder: (BuildContext context) => buildHomeTools(context, controller)),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final Finder paletteButton = find.byKey(const ValueKey<String>('ribbon-Element colors-3'));
    await tester.ensureVisible(paletteButton);
    await tester.tap(paletteButton);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(find.byTooltip('#172033'), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(4));

    await tester.tap(find.byTooltip('#172033'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();

    expect(controller.currentSlide.background.toUpperCase(), '#172033');
    expect(tester.takeException(), isNull);
  });
  testWidgets('unified background control opens the full acrylic 30-color gallery',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(1120, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox.expand(
      child: Builder(builder: (BuildContext context) => buildHomeTools(context, controller)),
    ))));
    await tester.pumpAndSettle();

    final Finder paletteButton = find.byKey(const ValueKey<String>('ribbon-Element colors-3'));
    await tester.ensureVisible(paletteButton);
    await tester.tap(paletteButton);
    await tester.pumpAndSettle();
    expect(find.text('More'), findsOneWidget);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('All colors'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsWidgets);

    await tester.tap(find.byTooltip('#F5C542'));
    await tester.pumpAndSettle();
    expect(find.text('Color picker'), findsOneWidget);
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(controller.currentSlide.background.toUpperCase(), '#F5C542');
    expect(tester.takeException(), isNull);
  });

}
