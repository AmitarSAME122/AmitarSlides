import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PowerPoint export contains only the exact user-edited document', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'user-authored-pptx',
      title: 'Quarterly product review',
      width: 1280,
      height: 720,
      locale: 'en',
      slides: <SlideModel>[
        SlideModel(
          id: 'user-slide-001',
          title: 'Product results',
          background: '#13243A',
          elements: <SlideElement>[
            const SlideElement(
              id: 'user-heading',
              type: 'text',
              x: 72,
              y: 64,
              width: 980,
              height: 112,
              text: 'Quarterly product results — approved draft',
              textColor: '#FFFFFF',
              fontSize: 42,
              bold: true,
            ),
            const SlideElement(
              id: 'user-metric-card',
              type: 'card',
              shape: 'hexagon',
              x: 120,
              y: 250,
              width: 420,
              height: 260,
              text: 'Active users: 18,420',
              fill: '#2469B2',
              textColor: '#FFFFFF',
            ),
          ],
        ),
      ],
    );

    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    final String appXml = utf8.decode(package.findFile('docProps/app.xml')!.content as List<int>);
    final String presentationXml = utf8.decode(package.findFile('ppt/presentation.xml')!.content as List<int>);

    expect(appXml, contains('<Slides>1</Slides>'));
    expect(slideXml, contains('Quarterly product results'));
    expect(slideXml, contains('Active users: 18,420'));
    expect(slideXml, contains('name="user-heading"'));
    expect(slideXml, contains('name="user-metric-card"'));
    expect(package.findFile('ppt/slides/slide2.xml'), isNull);
    expect(presentationXml, isNot(contains('Welcome to AmitarSlides')));
  });

  test('PowerPoint cards export as editable style, title and body parts with gradient and shadow', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-editable-card-detail',
      title: 'Card fidelity',
      width: 1600,
      height: 900,
      locale: 'en',
      slides: <SlideModel>[
        SlideModel(id: 'card-fidelity-slide', title: 'Card fidelity', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(
            id: 'styled-card',
            type: 'card',
            shape: 'headerBand',
            x: 180,
            y: 170,
            width: 720,
            height: 440,
            text: 'Executive summary\nRevenue grew 18 percent while customer retention remained stable.',
            fill: '#F1F5FC',
            fillGradient: 'linear-gradient(135deg, #F1F5FC, #DCE8FA)',
            boxShadow: 'rgba(0, 0, 0, 0.20) 0px 8px 24px',
            textColor: '#142D47',
            borderColor: '#397DEB',
            borderWidth: 2,
            fontSize: 24,
            radius: 22,
            direction: 'ltr',
            alignment: 'left',
          ),
        ]),
      ],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('name="styled-card-surface"'));
    expect(slideXml, contains('name="styled-card-header-band"'));
    expect(slideXml, contains('name="styled-card-title"'));
    expect(slideXml, contains('name="styled-card-body"'));
    expect(slideXml, contains('Executive summary'));
    expect(slideXml, contains('Revenue grew 18 percent'));
    expect(slideXml, contains('<a:gradFill'));
    expect(slideXml, contains('<a:outerShdw'));
    expect(RegExp(r'<p:sp>').allMatches(slideXml).length, greaterThan(3));
  });

  test('PowerPoint maps each visible saved slide layout to one independent PPTX slide', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-page-per-slide',
      title: 'Per-slide layouts',
      width: 1600,
      height: 900,
      locale: 'fa',
      slides: <SlideModel>[
        SlideModel(id: 'ppt-page-one', title: 'مقدمه', background: '#112233', elements: <SlideElement>[
          const SlideElement(id: 'ppt-title-one', type: 'text', x: 90, y: 80, width: 900, height: 120, text: 'اسلاید اول', direction: 'rtl', alignment: 'right'),
        ]),
        SlideModel(id: 'ppt-page-two', title: 'نتیجه', background: '#334455', elements: <SlideElement>[
          const SlideElement(id: 'ppt-card-two', type: 'card', x: 350, y: 220, width: 640, height: 320, text: 'چیدمان سفارشی اسلاید دوم', fill: '#DDEEFF'),
        ]),
        SlideModel(id: 'ppt-hidden', title: 'پنهان', background: '#FFFFFF', hidden: true),
      ],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(bytes);
    expect(package.files.where((ArchiveFile file) => file.name.contains('wysiwyg')), isEmpty);
    expect(package.findFile('ppt/media/slide1_wysiwyg.png'), isNull);
    expect(package.findFile('ppt/media/slide2_wysiwyg.png'), isNull);
    expect(package.findFile('ppt/slides/slide1.xml'), isNotNull);
    expect(package.findFile('ppt/slides/slide2.xml'), isNotNull);
    expect(package.findFile('ppt/slides/slide3.xml'), isNull);
    final String first = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    final String second = utf8.decode(package.findFile('ppt/slides/slide2.xml')!.content as List<int>);
    expect(first, contains('اسلاید اول'));
    expect(second, contains('چیدمان سفارشی اسلاید دوم'));
  });

  test('PowerPoint export creates a valid Open XML package and preserves slide ratio', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-test',
      title: 'PPTX test',
      width: 1200,
      height: 800,
      locale: 'en',
      slides: <SlideModel>[
        SlideModel(
          id: 'one',
          title: 'One',
          background: '#FFFFFF',
          transition: 'curtain',
          transitionDuration: 1.25,
          elements: <SlideElement>[
            const SlideElement(
              id: 'heading',
              type: 'text',
              x: 60,
              y: 70,
              width: 800,
              height: 120,
              text: 'PowerPoint export',
              fontSize: 54,
              bold: true,
              animation: 'pop',
            ),
            const SlideElement(
              id: 'editable-vector',
              type: 'shape',
              shape: 'roundedRectangle',
              x: 70,
              y: 230,
              width: 320,
              height: 180,
              fill: '#336699',
              borderColor: '#173A63',
              borderWidth: 3,
            ),
            const SlideElement(
              id: 'rtl-label',
              type: 'text',
              x: 440,
              y: 230,
              width: 500,
              height: 100,
              text: 'آزمایش متن فارسی',
              direction: 'rtl',
              alignment: 'right',
              fontSize: 34,
              fontWeight: 700,
              lineHeight: 1.58,
              letterSpacing: .6,
            ),
            const SlideElement(
              id: 'editable-table',
              type: 'table',
              x: 60,
              y: 460,
              width: 900,
              height: 260,
              text: 'نام | مقدار\nاول | ۱۰\nدوم | ۲۰',
              direction: 'rtl',
              fill: '#EFF4FA',
              borderColor: '#9CB7DA',
              borderWidth: 1,
            ),
          ],
        ),
      ],
    );

    final Uint8List pptx = await PowerPointExportService().build(document);
    expect(pptx.length, greaterThan(1000));
    expect(pptx.take(4).toList(), <int>[0x50, 0x4B, 0x03, 0x04]);

    final Archive package = ZipDecoder().decodeBytes(pptx);
    final ArchiveFile? contentTypes = package.findFile('[Content_Types].xml');
    final ArchiveFile? presentation = package.findFile('ppt/presentation.xml');
    final ArchiveFile? slide = package.findFile('ppt/slides/slide1.xml');
    final ArchiveFile? theme = package.findFile('ppt/theme/theme1.xml');
    final ArchiveFile? presentationRels = package.findFile('ppt/_rels/presentation.xml.rels');
    final ArchiveFile? image = package.findFile('ppt/media/slide1.png');
    expect(contentTypes, isNotNull);
    expect(presentation, isNotNull);
    expect(slide, isNotNull);
    expect(theme, isNotNull);
    expect(presentationRels, isNotNull);
    final String themeXml = utf8.decode(theme!.content as List<int>);
    final String presentationRelsXml = utf8.decode(presentationRels!.content as List<int>);
    expect(presentationRelsXml, isNot(contains('/theme')),
        reason: 'Theme must be inherited through the slide master, not referenced twice from the presentation part.');
    expect(RegExp(r'<a:effectStyle>').allMatches(themeXml).length, 3);
    expect(RegExp(r'<a:solidFill>').allMatches(themeXml).length, greaterThan(3));
    final String masterRelsXml = utf8.decode(package.findFile('ppt/slideMasters/_rels/slideMaster1.xml.rels')!.content as List<int>);
    expect(masterRelsXml, contains('Target="../theme/theme1.xml"'));
    expect(presentationRelsXml, isNot(contains('/theme')));
    expect(image, isNull); // The slide must not be flattened into a full-slide bitmap.

    final String presentationXml = utf8.decode(presentation!.content as List<int>);
    // The exporter uses a 13 1/3 inch width and derives height from 1200:800.
    expect(presentationXml, contains('cx="12192000" cy="8128000"'));

    final String slideXml = utf8.decode(slide!.content as List<int>);
    expect(slideXml, contains('<p:sp>'));
    expect(slideXml, contains('<a:t xml:space="preserve">PowerPoint export</a:t>'));
    // Canvas pixels are converted to points using the physical slide width:
    // 54 px on a 1200 px canvas at 13 1/3 inches is 43.2 pt.
    expect(slideXml, contains('sz="4320"'));
    expect(slideXml, contains('lang="en-US"'));
    expect(slideXml, contains('lang="fa-IR"'));
    expect(slideXml, contains('rtl="1"'));
    expect(slideXml, contains('آزمایش متن فارسی'));
    expect(slideXml, contains('<a:spcPct val="158000"/>'));
    expect(slideXml, contains(' b="1"'));
    expect(slideXml, contains('editable-vector'));
    expect(slideXml, contains('<a:custGeom>'));
    expect(slideXml, contains('<a:pathLst>'));
    expect(slideXml, contains('<a:moveTo><a:pt'));
    expect(RegExp(r'<a:tc>').allMatches(slideXml).length, 6);
    expect(slideXml, contains('<p:graphicFrame>'));
    expect(slideXml, contains('uri="http://schemas.openxmlformats.org/drawingml/2006/table"'));
    expect(slideXml, contains('<a:tbl>'));
    expect(slideXml, contains('<a:tc>'));
    expect(slideXml, contains('نام'));
    expect(slideXml, contains('اول'));
    expect(slideXml, contains('rtl="1"'));
    expect(slideXml, contains('<p:cNvSpPr txBox="1"/>'));
    expect(RegExp(r'<p:sp>').allMatches(slideXml).length, greaterThan(2));
    expect(slideXml, isNot(contains('<p:pic>')));
    expect(slideXml, contains('<p:transition'));
    expect(slideXml, contains('p14:dur="1250"'));
    expect(slideXml, contains('mc:AlternateContent'));
    expect(slideXml, contains('<p:timing>'));
    expect(slideXml, contains('<p:animEffect transition="in" filter="plus(out)">'));
    expect(slideXml, contains('<p:spTgt spid="2"/>'));
    expect(slideXml.indexOf('<p:transition'), lessThan(slideXml.indexOf('<p:timing>')));
  });

  test('PowerPoint never places a full-slide raster over editable native elements', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-native-editable', title: 'Native editable', width: 1280, height: 720, locale: 'en',
      slides: <SlideModel>[SlideModel(
        id: 'native-slide', title: 'Native', background: '#FFFFFF',
        elements: <SlideElement>[
          const SlideElement(id: 'native-heading', type: 'text', x: 30, y: 30, width: 400, height: 80, text: 'Editable text'),
          const SlideElement(id: 'native-shape', type: 'shape', shape: 'ellipse', x: 460, y: 80, width: 100, height: 100, fill: '#397DEB'),
          const SlideElement(id: 'native-table', type: 'table', x: 30, y: 160, width: 700, height: 240, text: 'Header A | Header B\nA1 | B1', fill: '#E8EEF8', borderColor: '#397DEB'),
        ],
      )],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('name="native-heading"'));
    expect(slideXml, contains('name="native-shape"'));
    expect(slideXml, contains('name="native-table"'));
    expect(slideXml, contains('<p:graphicFrame>'));
    expect(slideXml, isNot(contains('Editor WYSIWYG snapshot')));
    expect(slideXml, isNot(contains('delete this image to reveal editable objects underneath')));
    expect(archive.files.where((ArchiveFile file) => file.name.contains('wysiwyg')), isEmpty);
    expect(archive.files.where((ArchiveFile file) => file.name.startsWith('ppt/media/')), isEmpty);
  });

  test('PowerPoint canvas coordinates map proportionally to a true 16:9 slide', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-percent-geometry', title: 'Proportional geometry', width: 1600, height: 900, locale: 'fa',
      slides: <SlideModel>[SlideModel(id: 'geometry-slide', title: 'Geometry', background: '#FFFFFF', elements: <SlideElement>[
        const SlideElement(id: 'fractional-object', type: 'text', x: 800, y: 450, width: 400, height: 180,
          text: 'مختصات درصدی', direction: 'rtl', alignment: 'center'),
      ])],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String presentation = utf8.decode(archive.findFile('ppt/presentation.xml')!.content as List<int>);
    final String slide = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(presentation, contains('<p:sldSz cx="12192000" cy="6858000"/>'));
    // 50%, 50%, 25%, 20% of the 16:9 canvas become exact proportional EMUs.
    expect(slide, contains('<a:off x="6096000" y="3429000"/>'));
    expect(slide, contains('<a:ext cx="3048000" cy="1371600"/>'));
  });

  test('PowerPoint text boxes use preset geometry so Office and LibreOffice render text', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-text-geometry-compatibility',
      title: 'Text geometry compatibility',
      width: 1600,
      height: 900,
      locale: 'fa',
      slides: <SlideModel>[
        SlideModel(id: 'text-geometry-slide', title: 'Text geometry', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'text-one', type: 'text', x: 40, y: 40, width: 500, height: 100, text: 'متن فارسی و English'),
          const SlideElement(id: 'card-one', type: 'card', x: 80, y: 180, width: 520, height: 240, text: 'کارت قابل ویرایش', fontSize: 28),
          const SlideElement(id: 'arrow-label', type: 'shape', shape: 'rightArrow', x: 700, y: 200, width: 300, height: 120, text: 'مرحلهٔ بعد', fill: '#397DEB'),
        ]),
      ],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    final List<String> shapesWithText = RegExp(r'<p:sp>(.*?)</p:sp>', dotAll: true)
        .allMatches(slideXml)
        .map((RegExpMatch match) => match.group(1)!)
        .where((String shape) => shape.contains('<p:txBody>'))
        .toList(growable: false);
    expect(shapesWithText, hasLength(3));
    for (final String shape in shapesWithText) {
      expect(shape, isNot(contains('<a:custGeom>')));
      expect(shape, contains('<a:prstGeom prst='));
      expect(shape, contains('<a:t xml:space="preserve">'));
    }
    expect(slideXml, contains('متن فارسی و English'));
    expect(slideXml, contains('مرحلهٔ بعد'));
  });

  test('PowerPoint preserves off-centre CSS radial-gradient focal points', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-radial-gradient-position', title: 'Radial gradient position', width: 1600, height: 900, locale: 'en',
      slides: <SlideModel>[
        SlideModel(id: 'radial-slide', title: 'Radial', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(
            id: 'radial-background', type: 'shape', shape: 'rectangle',
            x: 0, y: 0, width: 1600, height: 900,
            fillGradient: 'radial-gradient(circle at 88% 12%, #20397DEB 0%, #00000000 34%)',
          ),
        ]),
      ],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('<a:fillToRect l="88000" t="12000" r="12000" b="88000"/>'));
    // CSS explicitly ends its colour transition at 34%. The remaining area
    // must stay transparent instead of stretching that colour to the edge.
    expect(slideXml, contains('<a:gs pos="34000"><a:srgbClr val="000000"><a:alpha val="0"/></a:srgbClr></a:gs>'));
    expect(slideXml, contains('<a:gs pos="100000"><a:srgbClr val="000000"><a:alpha val="0"/></a:srgbClr></a:gs>'));
  });

  test('PowerPoint keeps background, missing-image placeholder and animated object IDs unique', () async {
    const String tinyPng = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/zxoAAAAASUVORK5CYII=';
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-shape-id-order', title: 'Layered editable slide', width: 1280, height: 720, locale: 'en',
      slides: <SlideModel>[SlideModel(
        id: 'layered-slide', title: 'Layered', background: '#FFFFFF', backgroundImageData: tinyPng,
        elements: <SlideElement>[
          const SlideElement(id: 'missing-image', type: 'image', x: 20, y: 20, width: 120, height: 80),
          const SlideElement(id: 'animated-after-placeholder', type: 'shape', shape: 'ellipse', x: 180, y: 40, width: 90, height: 90, animation: 'fade'),
        ],
      )],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    final List<String> shapeIds = RegExp(r'<p:cNvPr id="(\d+)"').allMatches(slideXml)
        .map((RegExpMatch match) => match.group(1)!)
        .toList(growable: false);
    expect(shapeIds.toSet(), hasLength(shapeIds.length));
    expect(slideXml, contains('name="slide-background-image"'));
    expect(slideXml, contains('name="missing-image"'));
    expect(slideXml, contains('name="animated-after-placeholder"'));
    expect(slideXml, contains('<p:spTgt spid="6"/>'));
  });

  test('PowerPoint preserves each object animation duration in PresentationML timing', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-animation-duration', title: 'Animation duration', width: 1280, height: 720, locale: 'en',
      slides: <SlideModel>[SlideModel(
        id: 'duration-slide', title: 'Duration', background: '#FFFFFF',
        elements: <SlideElement>[
          const SlideElement(id: 'half-second', type: 'shape', shape: 'rectangle', x: 20, y: 20, width: 80, height: 80, animation: 'fade', animationDuration: 0.5),
          const SlideElement(id: 'three-seconds', type: 'shape', shape: 'ellipse', x: 120, y: 20, width: 80, height: 80, animation: 'zoom', animationDuration: 3.0),
          const SlideElement(id: 'five-seconds', type: 'shape', shape: 'star', x: 220, y: 20, width: 80, height: 80, animation: 'wave', animationDuration: 5.0),
        ],
      )],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('dur="500"'));
    expect(slideXml, contains('dur="3000"'));
    expect(slideXml, contains('dur="5000"'));
  });

  test('all 20 object animation presets map to supported native PresentationML filters', () async {
    const List<String> animations = <String>[
      'fade', 'slide', 'pulse', 'rotate', 'bounce', 'zoom', 'blur', 'drop', 'wipe', 'glow',
      'float', 'elastic', 'typewriter', 'swing', 'flip', 'pop', 'stretch', 'reveal', 'drift', 'wave',
    ];
    const List<String> supportedFilters = <String>[
      'fade', 'slide(fromBottom)', 'circle(in)', 'wheel(4)', 'strips(downLeft)', 'box(in)', 'dissolve',
      'wipe(down)', 'wipe(right)', 'plus(in)', 'slide(fromTop)', 'wedge', 'blinds(horizontal)',
      'wheel(2)', 'diamond(in)', 'plus(out)', 'box(out)', 'wipe(up)', 'slide(fromRight)', 'checkerboard(across)',
    ];
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-all-animations', title: 'Animation mapping', width: 1600, height: 900, locale: 'en',
      slides: <SlideModel>[SlideModel(
        id: 'animations', title: 'Animations', background: '#FFFFFF',
        elements: <SlideElement>[
          for (int index = 0; index < animations.length; index++)
            SlideElement(id: 'animation-$index', type: 'shape', shape: 'rectangle', x: 10 + index * 2, y: 10, width: 40, height: 40, animation: animations[index]),
        ],
      )],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    for (final String filter in supportedFilters) {
      expect(slideXml, contains('filter="$filter"'), reason: 'Missing Office filter $filter');
    }
    expect(RegExp(r'<p:animEffect transition="in"').allMatches(slideXml).length, 20);
  });

  test('all 20 slide transition presets serialize only schema-defined PresentationML children', () async {
    const List<String> transitions = <String>[
      'fade', 'slide', 'push', 'zoom', 'dissolve', 'flip', 'wipe', 'reveal', 'cover', 'uncover',
      'rotate', 'blur', 'cube', 'split', 'flash', 'glide', 'drop', 'swirl', 'curtain', 'checker',
    ];
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-all-transitions', title: 'Transition mapping', width: 1600, height: 900, locale: 'en',
      slides: <SlideModel>[
        for (int index = 0; index < transitions.length; index++)
          SlideModel(id: 'transition-$index', title: transitions[index], background: '#FFFFFF', transition: transitions[index]),
      ],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    const Set<String> schemaChildren = <String>{
      'blinds', 'checker', 'circle', 'comb', 'cover', 'cut', 'diamond', 'dissolve', 'fade',
      'newsflash', 'plus', 'pull', 'push', 'random', 'randomBar', 'split', 'strips', 'wedge', 'wheel', 'wipe', 'zoom',
    };
    for (int index = 1; index <= transitions.length; index++) {
      final String slideXml = utf8.decode(archive.findFile('ppt/slides/slide$index.xml')!.content as List<int>);
      final List<RegExpMatch> matches = RegExp(r'<p:transition[^>]*>(.*?)</p:transition>', dotAll: true).allMatches(slideXml).toList();
      expect(matches, hasLength(2), reason: 'Each transition must include modern and fallback forms.');
      for (final RegExpMatch match in matches) {
        final String body = match.group(1)!;
        final String? child = RegExp(r'<p:([A-Za-z0-9]+)').firstMatch(body)?.group(1);
        expect(child, isNotNull);
        expect(schemaChildren, contains(child), reason: 'Invalid transition child in ${transitions[index - 1]}: $child');
      }
      expect(slideXml, isNot(contains('<p:uncover')));
    }
  });

  test('PowerPoint export retains pictures as independent editable picture objects', () async {
    const String onePixelPng = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/xqkAAAAASUVORK5CYII=';
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-image-test', title: 'Picture test', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'Image', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'editable-picture', type: 'image', x: 100, y: 100, width: 400, height: 300, imageData: onePixelPng, imageFit: 'contain'),
        ]),
      ],
    );
    final Uint8List pptx = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(pptx);
    final ArchiveFile? media = package.findFile('ppt/media/slide1_image1.png');
    final ArchiveFile? slide = package.findFile('ppt/slides/slide1.xml');
    final ArchiveFile? rels = package.findFile('ppt/slides/_rels/slide1.xml.rels');
    expect(media, isNotNull);
    expect(slide, isNotNull);
    expect(rels, isNotNull);
    final String slideXml = utf8.decode(slide!.content as List<int>);
    final String relXml = utf8.decode(rels!.content as List<int>);
    expect(slideXml, contains('<p:pic>'));
    expect(slideXml, contains('r:embed="rId2"'));
    expect(relXml, contains('Target="../media/slide1_image1.png"'));
  });

  test('PowerPoint keeps cloud-callout as an editable custom DrawingML path', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-custom-shape', title: 'Custom shape', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'cloud-callout', type: 'shape', shape: 'cloudCallout', x: 100, y: 100, width: 500, height: 350, fill: '#DDEBFF', borderColor: '#2869CE', borderWidth: 2),
        ]),
      ],
    );
    final Uint8List pptx = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(pptx);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('<a:custGeom>'));
    expect(slideXml, contains('<a:path w="100000" h="100000"'));
    expect(slideXml, contains('<a:pt x="48000" y="96000"/>'));
  });

  test('PowerPoint export rejects invalid element geometry with a controlled error', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'invalid-geometry', title: 'Invalid geometry', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'bad-element', type: 'shape', x: double.nan, y: 10, width: 100, height: 80),
        ]),
      ],
    );
    await expectLater(PowerPointExportService().build(document), throwsFormatException);
  });

  test('PowerPoint export sanitizes XML text while preserving ordinary punctuation', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'xml-safety', title: 'عنوان <A> & "B" \u0001', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'safe-text', type: 'text', x: 10, y: 10, width: 300, height: 80, text: 'A < B & C > D \u0001'),
        ]),
      ],
    );
    final Uint8List pptx = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(pptx);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    final String coreXml = utf8.decode(package.findFile('docProps/core.xml')!.content as List<int>);
    expect(slideXml, contains('A &lt; B &amp; C &gt; D'));
    expect(coreXml, contains('عنوان &lt;A&gt; &amp; &quot;B&quot;'));
    expect(slideXml.codeUnits, isNot(contains(0x01)));
    expect(coreXml.codeUnits, isNot(contains(0x01)));
  });

  test('PowerPoint export rejects oversized tables instead of silently truncating them', () async {
    final String tooManyRows = List<String>.generate(101, (int index) => 'row $index').join('\n');
    final PresentationDocument rowDocument = PresentationDocument(
      id: 'too-many-rows', title: 'Rows', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          SlideElement(id: 'large-table', type: 'table', x: 0, y: 0, width: 1000, height: 700, text: tooManyRows),
        ]),
      ],
    );
    await expectLater(PowerPointExportService().build(rowDocument), throwsFormatException);

    final String tooManyColumns = List<String>.generate(21, (int index) => 'c$index').join('|');
    final PresentationDocument columnDocument = PresentationDocument(
      id: 'too-many-columns', title: 'Columns', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          SlideElement(id: 'wide-table', type: 'table', x: 0, y: 0, width: 1000, height: 700, text: tooManyColumns),
        ]),
      ],
    );
    await expectLater(PowerPointExportService().build(columnDocument), throwsFormatException);
  });

  test('PowerPoint export preserves stable z-order for native editable objects', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'z-order', title: 'Z order', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'top-layer', type: 'shape', x: 0, y: 0, width: 200, height: 100, zIndex: 8),
          const SlideElement(id: 'bottom-layer', type: 'shape', x: 0, y: 0, width: 200, height: 100, zIndex: 1),
        ]),
      ],
    );
    final Uint8List pptx = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(pptx);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml.indexOf('name="bottom-layer"'), lessThan(slideXml.indexOf('name="top-layer"')));
  });

  test('PowerPoint keeps template backplates behind content and exports the slide border', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'template-layer-order',
      title: 'Template layer order',
      width: 1600,
      height: 900,
      locale: 'en',
      slides: <SlideModel>[
        SlideModel(
          id: 'layer-slide',
          title: 'Layered slide',
          background: '#123ABC',
          canvasBorderColor: '#D04A66',
          canvasBorderWidth: 8,
          canvasRadius: 18,
          elements: <SlideElement>[
            const SlideElement(
              id: 'foreground-content', type: 'shape', shape: 'rectangle',
              x: 150, y: 120, width: 420, height: 180,
              fill: '#EEDD11', zIndex: -100,
            ),
            const SlideElement(
              id: 'template-backplate', type: 'shape', shape: 'rectangle',
              x: 0, y: 0, width: 1600, height: 900,
              fill: '#00AA55', zIndex: 100,
              isBackgroundLayer: true,
            ),
          ],
        ),
      ],
    );

    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive archive = ZipDecoder().decodeBytes(bytes);
    final ArchiveFile slideFile = archive.findFile('ppt/slides/slide1.xml')!;
    final String slideXml = utf8.decode(slideFile.content as List<int>);
    final int templateBackplatePosition = slideXml.indexOf('srgbClr val="00AA55"');
    final int foregroundPosition = slideXml.indexOf('srgbClr val="EEDD11"');
    final int borderPosition = slideXml.indexOf('srgbClr val="D04A66"');

    expect(templateBackplatePosition, greaterThanOrEqualTo(0));
    expect(foregroundPosition, greaterThan(templateBackplatePosition));
    expect(borderPosition, greaterThan(foregroundPosition));
    expect(slideXml, contains('prst="roundRect"'));
  });

  test('PowerPoint export rejects unsupported aspect ratios safely', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'invalid-ratio',
      title: 'Invalid ratio',
      width: 1600,
      height: 100,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF'),
      ],
    );
    await expectLater(
      PowerPointExportService().build(document),
      throwsFormatException,
    );
  });
  test('PowerPoint preserves custom element animation durations to millisecond precision', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'custom-duration', title: 'Custom duration', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'custom-animation', type: 'shape', shape: 'rectangle', x: 20, y: 20,
            width: 200, height: 120, animation: 'fade', animationDuration: 8.25),
        ]),
      ],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('dur="8250"'));
  });


  test('PowerPoint honours an explicit RTL paragraph direction for Latin text', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pptx-explicit-rtl', title: 'Explicit RTL', width: 1600, height: 900, locale: 'fa',
      slides: <SlideModel>[SlideModel(id: 'rtl-slide', title: 'RTL', background: '#FFFFFF', elements: <SlideElement>[
        const SlideElement(id: 'rtl-latin-label', type: 'text', x: 80, y: 80, width: 900, height: 120, text: 'Product roadmap 2027', direction: 'rtl', alignment: 'start'),
      ])],
    );
    final Uint8List bytes = await PowerPointExportService().build(document);
    final Archive package = ZipDecoder().decodeBytes(bytes);
    final String slideXml = utf8.decode(package.findFile('ppt/slides/slide1.xml')!.content as List<int>);
    expect(slideXml, contains('algn="r" rtl="1"'));
    expect(slideXml, contains('Product roadmap 2027'));
  });

}
