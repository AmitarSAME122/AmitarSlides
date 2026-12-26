import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:amitar_slides/amitar_slides.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('compact colour and catalog tiles use the configured tile height', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final List<RibbonCommand> commands = <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.color_24_regular, labelFa: 'متن', labelEn: 'Text',
        previewColor: const Color(0xFF336699), isColorPickerButton: true, onPressed: () {}),
      RibbonCommand(icon: FluentIcons.shapes_24_regular, labelFa: 'مربع', labelEn: 'Square',
        shapePreview: 'rectangle', onPressed: () {}),
      RibbonCommand(labelFa: 'فقط متن', labelEn: 'Text only', onPressed: () {}),
    ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: 860, height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'اندازهٔ ابزار', titleEn: 'Tile geometry', commands: commands),
      ]),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Square'), findsOneWidget);
    expect(find.text('Text only'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('catalog cells and spacing are no longer compressed', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: 1480, height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'اشکال', titleEn: 'Shapes', commands: <RibbonCommand>[
          for (int index = 0; index < 12; index++)
            RibbonCommand(icon: Icons.widgets_outlined, shapePreview: 'rectangle', labelFa: 'شکل $index', labelEn: 'Shape $index', onPressed: () {}),
        ]),
      ]),
    ))));
    await tester.pumpAndSettle();
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(delegate.crossAxisSpacing, 8);
    expect(delegate.mainAxisSpacing, 8);
    expect(delegate.mainAxisExtent, greaterThanOrEqualTo(30));
    final Size toolSize = tester.getSize(find.byTooltip('Shape 0'));
    expect(toolSize.width, greaterThanOrEqualTo(70));
    expect(toolSize.height, greaterThanOrEqualTo(30));
    expect(tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-Shapes'))).height, greaterThan(145));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tool tiles adapt to symbol-only, text-only and combined content', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 860, height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'نمایش پویا', titleEn: 'Adaptive tiles', commands: <RibbonCommand>[
          RibbonCommand(icon: Icons.widgets_outlined, labelFa: 'نماد و متن', labelEn: 'Symbol and text', onPressed: () {}),
          RibbonCommand(icon: Icons.star_outline, labelFa: 'فقط نماد', labelEn: 'Symbol only', iconOnly: true, onPressed: () {}),
          RibbonCommand(labelFa: 'فقط متن', labelEn: 'Text only', onPressed: () {}),
        ]),
      ]),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Symbol and text'), findsOneWidget);
    expect(find.text('Text only'), findsOneWidget);
    expect(find.text('Symbol only'), findsNothing);
    expect(find.byIcon(Icons.widgets_outlined), findsOneWidget);
    expect(find.byIcon(Icons.star_outline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large ribbon groups use three columns and move extra controls into More', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = -1;
    final List<RibbonCommand> commands = List<RibbonCommand>.generate(14, (int index) => RibbonCommand(
      icon: FluentIcons.shapes_24_regular,
      labelFa: 'ابزار ${index + 1}',
      labelEn: 'Tool ${index + 1}',
      onPressed: () => selected = index,
    ), growable: false);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 340, height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'ابزارهای شکل', titleEn: 'Shape tools', commands: commands),
      ]),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Shape tools'), findsOneWidget);
    expect(find.text('Tool 1'), findsOneWidget);
    expect(find.text('Tool 9'), findsOneWidget);
    expect(find.text('Tool 10'), findsNothing);
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(find.byType(PopupMenuButton<int>), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<int>));
    await tester.pumpAndSettle();
    expect(find.text('Tool 10'), findsOneWidget);
    expect(find.text('Tool 14'), findsOneWidget);
    await tester.tap(find.text('Tool 10'));
    await tester.pumpAndSettle();
    expect(selected, 9);
    expect(tester.takeException(), isNull);
  });


  testWidgets('tall ribbon groups expose nine well-sized controls in three columns and three rows without overflow', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final List<RibbonCommand> commands = List<RibbonCommand>.generate(12, (int index) => RibbonCommand(
      icon: FluentIcons.shapes_24_regular,
      labelFa: 'ابزار ${index + 1}',
      labelEn: 'Tool ${index + 1}',
      onPressed: () {},
    ));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 1480, height: 200,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'ابزارها', titleEn: 'Tools', commands: commands),
      ]),
    ))));
    await tester.pumpAndSettle();
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(find.text('Tool 9'), findsOneWidget);
    expect(find.text('Tool 10'), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-Tools'))).height, lessThanOrEqualTo(162));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tool palettes start at two columns, expand to three and cap at nine visible items', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> pumpCommands(int count) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 1060, height: 190,
        child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
          RibbonGroupData(titleFa: 'ابزارها', titleEn: 'Tools', commands: List<RibbonCommand>.generate(count, (int index) => RibbonCommand(
            icon: Icons.tune_rounded, labelFa: 'ابزار ${index + 1}', labelEn: 'Tool ${index + 1}', onPressed: () {}))),
        ]),
      ))));
      await tester.pumpAndSettle();
    }
    await pumpCommands(4);
    GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount, 2);
    expect(find.text('Tool 4'), findsOneWidget);
    await pumpCommands(18);
    grid = tester.widget<GridView>(find.byType(GridView).first);
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount, 3);
    expect((grid.childrenDelegate as SliverChildBuilderDelegate).estimatedChildCount, 9);
    expect(find.byTooltip('Show additional tools'), findsOneWidget);
    expect(find.text('Show additional tools'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short ribbon stacks value controls inside a scrollable bounded group', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(520, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final List<RibbonCommand> values = List<RibbonCommand>.generate(8, (int index) => RibbonCommand(
      icon: FluentIcons.text_t_24_regular,
      labelFa: 'مقدار ${index + 1}',
      labelEn: 'Value ${index + 1}',
      valueText: '${index + 1}',
      onPressed: () {},
      onValueSubmitted: (_) {},
    ));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 500, height: 150,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'مقادیر', titleEn: 'Values', commands: values),
      ]),
    ))));
    await tester.pumpAndSettle();
    final Finder group = find.byKey(const ValueKey<String>('ribbon-group-Values'));
    expect(group, findsOneWidget);
    expect(tester.getSize(group).height, lessThanOrEqualTo(138));
    expect(find.text('Value 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ribbon exposes horizontal scrolling when grouped tool palettes exceed the viewport', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final List<RibbonGroupData> groups = <RibbonGroupData>[
      for (int group = 0; group < 5; group++)
        RibbonGroupData(titleFa: 'گروه ${group + 1}', titleEn: 'Group ${group + 1}', commands: <RibbonCommand>[
          for (int index = 0; index < 6; index++)
            RibbonCommand(icon: Icons.tune_rounded, labelFa: 'ابزار $index', labelEn: 'Tool $index', onPressed: () {}),
        ]),
    ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 400, height: 190,
      child: RibbonPanel(isPersian: false, groups: groups),
    ))));
    await tester.pumpAndSettle();
    final Finder horizontalScroll = find.byWidgetPredicate(
      (Widget widget) => widget is SingleChildScrollView && widget.scrollDirection == Axis.horizontal,
    );
    expect(horizontalScroll, findsOneWidget);
    expect(find.byType(Scrollbar), findsOneWidget);
    final Scrollbar scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
    expect(scrollbar.thumbVisibility, isTrue);
    expect(scrollbar.trackVisibility, isTrue);
    final ScrollConfiguration configuration = tester.widget<ScrollConfiguration>(find.ancestor(
      of: horizontalScroll,
      matching: find.byType(ScrollConfiguration),
    ).first);
    expect(configuration.behavior.dragDevices.contains(ui.PointerDeviceKind.mouse), isTrue);
    final ScrollableState state = tester.state<ScrollableState>(find.descendant(of: horizontalScroll, matching: find.byType(Scrollable)));
    expect(state.position.maxScrollExtent, greaterThan(0));
    await tester.drag(horizontalScroll, const Offset(-300, 0), kind: ui.PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(state.position.pixels, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('small groups retain natural width and leave spare ribbon space unused', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 240));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 860, height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'متن', titleEn: 'Text', commands: <RibbonCommand>[
          RibbonCommand(icon: FluentIcons.text_t_24_regular, labelFa: 'متن', labelEn: 'Text', onPressed: () {}),
          RibbonCommand(icon: FluentIcons.text_bold_24_regular, labelFa: 'پررنگ', labelEn: 'Bold', onPressed: () {}),
        ]),
      ]),
    ))));
    await tester.pumpAndSettle();
    final Size groupSize = tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-Text')));
    expect(groupSize.width, lessThan(270));
    expect(groupSize.width, greaterThan(110));
    expect(tester.takeException(), isNull);
  });

  testWidgets('touch-mode ribbon retains large targets without vertical overflow', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 290));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final List<RibbonCommand> commands = List<RibbonCommand>.generate(14, (int index) => RibbonCommand(
      icon: FluentIcons.accessibility_24_regular, labelFa: 'ابزار ${index + 1}', labelEn: 'Tool ${index + 1}', onPressed: () {},
    ));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 340, height: 195,
      child: RibbonPanel(isPersian: true, touchMode: true, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'ابزارها', titleEn: 'Tools', commands: commands),
      ]),
    ))));
    await tester.pumpAndSettle();
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(find.byType(PopupMenuButton<int>), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long Persian and English palette titles receive wider two-line captions without overflow', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1600, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 1560, height: 190,
      child: RibbonPanel(isPersian: true, groups: <RibbonGroupData>[
        RibbonGroupData(
          titleFa: 'تنظیمات پیشرفتهٔ ظاهر، رنگ و ویژگی‌های اختصاصی اسلاید',
          titleEn: 'Advanced slide appearance, colour and detailed presentation settings',
          commands: <RibbonCommand>[
            RibbonCommand(icon: FluentIcons.color_24_regular, labelFa: 'انتخاب', labelEn: 'Choose', onPressed: () {}),
          ],
        ),
      ]),
    ))));
    await tester.pumpAndSettle();
    final Size group = tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-Advanced slide appearance, colour and detailed presentation settings')));
    expect(group.width, lessThanOrEqualTo(420));
    expect(group.width, greaterThan(250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('colour picker stays as one ribbon button and opens through its action', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 240));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    bool opened = false;
    final List<RibbonCommand> commands = <RibbonCommand>[
      RibbonCommand(icon: FluentIcons.color_24_regular, previewColor: const Color(0xFF2869CE),
        isColorPickerButton: true, iconOnly: true, labelFa: 'انتخاب رنگ…', labelEn: 'Choose color…',
        onPressed: () => opened = true),
    ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 860, height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'رنگ متن', titleEn: 'Text color', commands: commands),
      ]),
    ))));
    await tester.pumpAndSettle();
    final Finder group = find.byKey(const ValueKey<String>('ribbon-group-Text color'));
    expect(tester.getSize(group).width, lessThan(130));
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 1);
    expect((grid.childrenDelegate as SliverChildBuilderDelegate).estimatedChildCount, 1);
    expect(find.byKey(const ValueKey<String>('ribbon-Text color-0')), findsOneWidget);
    expect(find.text('Choose color…'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('ribbon-Text color-0')));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('four color actions stay adjacent in one unified palette group', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? appliedTarget;
    final List<RibbonCommand> colorCommands = <RibbonCommand>[
      for (final (String target, Color color) in <(String, Color)>[
        ('Text', const Color(0xFF172033)),
        ('Fill', const Color(0xFF2869CE)),
        ('Outline', const Color(0xFF326FCE)),
        ('Background', const Color(0xFFFFFFFF)),
      ])
        RibbonCommand(
          icon: FluentIcons.color_24_regular,
          labelFa: target,
          labelEn: target,
          previewColor: color,
          isColorPickerButton: true,
          iconOnly: true,
          onPressed: () => appliedTarget = target,
        ),
    ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: 960,
      height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'رنگ‌های عنصر', titleEn: 'Element colors', commands: colorCommands, colorControlGroup: true),
      ]),
    ))));
    await tester.pumpAndSettle();

    final Finder group = find.byKey(const ValueKey<String>('ribbon-group-Element colors'));
    expect(tester.getSize(group).width, lessThan(300));
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
    expect((grid.childrenDelegate as SliverChildBuilderDelegate).estimatedChildCount, 4);
    for (int index = 0; index < 4; index++) {
      expect(find.byKey(ValueKey<String>('ribbon-Element colors-$index')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey<String>('ribbon-Element colors-3')));
    await tester.pumpAndSettle();
    expect(appliedTarget, 'Background');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home and Design keep all four enabled color controls in one atomic group', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(1500, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final List<Widget Function(BuildContext, AppController)> builders = <Widget Function(BuildContext, AppController)>[
      buildHomeTools,
      buildDesignTools,
    ];
    for (final Widget Function(BuildContext, AppController) buildTools in builders) {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: Builder(builder: (BuildContext context) => buildTools(context, controller)),
      )));
      await tester.pumpAndSettle();

      final Finder group = find.byKey(const ValueKey<String>('ribbon-group-Element colors'));
      expect(group, findsOneWidget);
      final RibbonPanel panel = tester.widget<RibbonPanel>(find.byType(RibbonPanel));
      final RibbonGroupData colors = panel.groups.singleWhere((RibbonGroupData value) => value.colorControlGroup);
      expect(panel.groups.first.colorControlGroup, isTrue, reason: 'All four roles must be grouped at the leading edge of Home and Design.');
      expect(panel.groups.where((RibbonGroupData value) => value.colorControlGroup), hasLength(1));
      expect(panel.groups.expand((RibbonGroupData value) => value.commands).where((RibbonCommand value) => value.isColorPickerButton), hasLength(4),
          reason: 'No fifth/orphan color picker may remain in another group.');
      expect(colors.commands, hasLength(4));
      expect(colors.commands.map((RibbonCommand value) => value.labelEn), <String>['Text', 'Fill', 'Outline', 'Background']);
      expect(colors.commands.every((RibbonCommand value) => value.enabled), isTrue,
          reason: 'Without a selected object, the first three controls set the defaults for subsequently inserted elements.');
      final GridView grid = tester.widget<GridView>(find.descendant(of: group, matching: find.byType(GridView)));
      final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 2);
      expect((grid.childrenDelegate as SliverChildBuilderDelegate).estimatedChildCount, 4);
      for (int index = 0; index < 4; index++) {
        final Finder tile = find.byKey(ValueKey<String>('ribbon-Element colors-$index'));
        expect(tile, findsOneWidget);
        final Finder ink = find.descendant(of: tile, matching: find.byType(InkWell));
        expect(tester.widget<InkWell>(ink.first).onTap, isNotNull);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('real animation ribbon labels preserve exact 0.25-second increments', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.localeCode = 'en';
    controller.addShapeElement('rectangle');
    await tester.binding.setSurfaceSize(const Size(1500, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: Builder(builder: (BuildContext context) => buildAnimationTools(context, controller)),
    )));
    await tester.pumpAndSettle();
    expect(find.byTooltip('0.25 seconds'), findsOneWidget);
    expect(find.byTooltip('0.75 seconds'), findsOneWidget);
    expect(find.text('0.25'), findsOneWidget);
    await tester.tap(find.byTooltip('0.25 seconds'));
    await tester.pumpAndSettle();
    expect(controller.selectedElement?.animationDuration, .25);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animation duration presets expose 0–8 seconds in quarter steps and remain selectable', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    double? selectedSeconds;
    final List<double> presets = List<double>.generate(33, (int index) => index * 0.25, growable: false);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: 1160,
      height: 190,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'مدت انیمیشن', titleEn: 'Animation duration', commands: <RibbonCommand>[
          for (final double seconds in presets)
            RibbonCommand(icon: Icons.timer_outlined, labelFa: '${seconds.toStringAsFixed(1)} ثانیه', labelEn: '${seconds.toStringAsFixed(1)} seconds', samplePreview: seconds.toStringAsFixed(1), sampleFontSize: 12.5, iconOnly: true, onPressed: () => selectedSeconds = seconds),
        ]),
      ]),
    ))));
    await tester.pumpAndSettle();
    final GridView grid = tester.widget<GridView>(find.byType(GridView).first);
    final SliverGridDelegateWithFixedCrossAxisCount delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(find.text('0.0'), findsOneWidget);
    expect(find.text('8.0'), findsNothing, reason: 'Later presets are available from the More menu, not all forced into the compact ribbon.');
    await tester.tap(find.byKey(const ValueKey<String>('ribbon-Animation duration-5')));
    await tester.pumpAndSettle();
    expect(selectedSeconds, 1.25);
    expect(tester.takeException(), isNull);
  });

  testWidgets('animation ribbon accepts custom durations outside the 0..8 preset grid', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    controller.addShapeElement('diamond');
    final String selectedId = controller.selectedElementId!;
    await tester.binding.setSurfaceSize(const Size(1500, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: Builder(builder: (BuildContext context) => buildAnimationTools(context, controller)),
    )));
    await tester.pumpAndSettle();
    final Finder customCommand = find.byTooltip('Custom duration');
    expect(customCommand, findsOneWidget);
    await tester.tap(customCommand);
    await tester.pumpAndSettle();
    final Finder customField = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    expect(customField, findsOneWidget);
    await tester.enterText(customField, '12.375');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(controller.selectedElementId, selectedId);
    expect(controller.selectedElement?.animationDuration, 12.375);
    expect(tester.takeException(), isNull);
  });

  testWidgets('card palettes expose two groups and a More menu for remaining designs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppController controller = await AppController.create();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(1500, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: Builder(builder: (BuildContext context) => buildCardTools(context, controller)),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('ribbon-group-Core and content cards')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ribbon-group-Advanced and structural cards')), findsOneWidget);
    expect(find.byTooltip('نمایش گزینه‌های بیشتر'), findsNWidgets(2));
    expect(find.text('بیشتر'), findsNothing);
    expect(find.text('More'), findsNothing);
    final RibbonPanel panel = tester.widget<RibbonPanel>(find.byType(RibbonPanel));
    final List<RibbonGroupData> catalogues = panel.groups.where((RibbonGroupData group) => group.commands.every((RibbonCommand command) => command.cardPreview != null)).toList();
    expect(catalogues, hasLength(2));
    expect(catalogues[0].commands, hasLength(25));
    expect(catalogues[1].commands, hasLength(25));
    await tester.tap(find.byTooltip('نمایش گزینه‌های بیشتر').first);
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<int>), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shape previews are smaller and text-card previews are separate rectangular layouts', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 260));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(width: 1060, height: 210,
      child: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
        RibbonGroupData(titleFa: 'شکل‌ها', titleEn: 'Shapes', commands: <RibbonCommand>[
          for (int index = 0; index < 10; index++)
            RibbonCommand(icon: FluentIcons.shapes_24_regular, shapePreview: 'hexagon', iconOnly: true,
              labelFa: 'شکل ${index + 1}', labelEn: 'Shape ${index + 1}', onPressed: () {}),
        ]),
        RibbonGroupData(titleFa: 'کارت‌ها', titleEn: 'Cards', commands: <RibbonCommand>[
          for (int index = 0; index < 10; index++)
            RibbonCommand(icon: FluentIcons.card_ui_24_regular, cardPreview: 'classic', iconOnly: true,
              labelFa: 'کارت ${index + 1}', labelEn: 'Card ${index + 1}', onPressed: () {}),
        ]),
        RibbonGroupData(titleFa: 'عمومی', titleEn: 'General', commands: <RibbonCommand>[
          for (int index = 0; index < 10; index++)
            RibbonCommand(icon: FluentIcons.card_ui_24_regular, labelFa: 'فرمان ${index + 1}', labelEn: 'Command ${index + 1}', onPressed: () {}),
        ]),
      ]),
    ))));
    await tester.pumpAndSettle();
    final double shapeWidth = tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-Shapes'))).width;
    final double cardWidth = tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-Cards'))).width;
    final double normalWidth = tester.getSize(find.byKey(const ValueKey<String>('ribbon-group-General'))).width;
    expect(shapeWidth, lessThan(normalWidth));
    expect(cardWidth, lessThan(normalWidth));
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shape, colour, font and numeric value previews render as distinct controls', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 240));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RibbonPanel(isPersian: false, groups: <RibbonGroupData>[
      RibbonGroupData(titleFa: 'نمایش ابزار', titleEn: 'Tool previews', commands: <RibbonCommand>[
        RibbonCommand(icon: FluentIcons.shapes_24_regular, shapePreview: 'diamond', labelFa: 'لوزی', labelEn: 'Diamond', onPressed: () {}),
        RibbonCommand(icon: FluentIcons.color_24_regular, previewColor: const Color(0xFF397DEB), labelFa: 'آبی', labelEn: 'Blue', onPressed: () {}),
        RibbonCommand(icon: FluentIcons.text_font_24_regular, samplePreview: 'Aa', sampleFontFamily: 'Tahoma', labelFa: 'قلم', labelEn: 'Font', onPressed: () {}),
        RibbonCommand(icon: FluentIcons.text_t_24_regular, labelFa: 'اندازه', labelEn: 'Size', valueText: '32', onPressed: () {}, onValueSubmitted: (_) {}),
      ]),
    ]))));
    await tester.pumpAndSettle();
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text('Diamond'), findsOneWidget);
    expect(find.text('Blue'), findsOneWidget);
    expect(find.text('Font'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });



}
