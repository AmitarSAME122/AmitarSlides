import 'dart:convert';
import 'dart:typed_data';

import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PDF export validates the same standalone static HTML deck and compact controls', () {
    final PresentationDocument document = PresentationDocument.starter(isPersian: true);
    final String html = HtmlExportService().build(document);
    expect(
      () => PdfExportService.validateHtmlDeck(
        html,
        expectedSlideCount: document.slides.where((SlideModel slide) => !slide.hidden).length,
        locale: 'fa',
      ),
      returnsNormally,
    );
    expect(html, contains('data-type="text"'));
    expect(html, contains('data-type="shape"'));
    expect(html, contains('id="prev"'));
    expect(html, contains('id="next"'));
    expect(html, contains('id="print"'));
    expect(html, isNot(contains('id="slide-list"')));
    expect(html, contains('.slide,.slide.active{display:block!important;position:relative!important;'));
    expect(html, contains('break-after:page!important'));
    expect(html, contains('.slide:last-of-type{break-after:auto!important;page-break-after:auto!important}'));
    expect(
      () => PdfExportService.validateHtmlDeck(html.replaceFirst('break-after:page!important', ''), expectedSlideCount: 20, locale: 'fa'),
      throwsFormatException,
    );
    expect(
      () => PdfExportService.validateHtmlDeck(html, expectedSlideCount: 19, locale: 'fa'),
      throwsFormatException,
    );
    expect(
      () => PdfExportService.validateHtmlDeck(html.replaceFirst('id="print"', 'id="removed"'), expectedSlideCount: 20, locale: 'fa'),
      throwsFormatException,
    );
  });

  test('HTML export places native template backplates below slide content and preserves slide border', () {
    final PresentationDocument document = PresentationDocument(
      id: 'html-template-layer-order',
      title: 'HTML layer order',
      width: 1600,
      height: 900,
      locale: 'en',
      slides: <SlideModel>[
        SlideModel(
          id: 'html-layer-slide',
          title: 'Layered slide',
          background: '#123ABC',
          canvasBorderColor: '#D04A66',
          canvasBorderWidth: 8,
          canvasRadius: 18,
          elements: <SlideElement>[
            const SlideElement(
              id: 'html-foreground-content', type: 'shape',
              x: 150, y: 120, width: 420, height: 180,
              fill: '#EEDD11', zIndex: -100,
            ),
            const SlideElement(
              id: 'html-template-backplate', type: 'shape',
              x: 0, y: 0, width: 1600, height: 900,
              fill: '#00AA55', zIndex: 100,
              isBackgroundLayer: true,
            ),
          ],
        ),
      ],
    );

    final String html = HtmlExportService().build(document);
    final int backplatePosition = html.indexOf('id="html-template-backplate"');
    final int foregroundPosition = html.indexOf('id="html-foreground-content"');
    expect(html, contains('background:#123ABC'));
    expect(html, contains('border:0.500000000000cqw solid #D04A66'));
    expect(backplatePosition, greaterThanOrEqualTo(0));
    expect(foregroundPosition, greaterThan(backplatePosition));
  });

  test('Persian PDF direction follows the first strong character and document locale', () async {
    expect(amitarInferTextDirection('متن فارسی با توضیح English که از فارسی طولانی‌تر است', preferPersian: false), 'rtl');
    expect(amitarInferTextDirection('English opening before متن فارسی', preferPersian: true), 'ltr');
    expect(amitarInferTextDirection('۱۲۳۴۵۶ !!!', preferPersian: true), 'rtl');

    final PresentationDocument document = PresentationDocument(
      id: 'pdf-persian-rtl', title: 'آزمون خروجی فارسی', width: 1200, height: 800, locale: 'fa',
      slides: <SlideModel>[SlideModel(id: 'fa-slide', title: 'عنوان فارسی', background: '#FFFFFF', elements: <SlideElement>[
        const SlideElement(id: 'rtl-heading', type: 'text', x: 50, y: 40, width: 1000, height: 120,
          text: 'عنوان فارسی برای آزمون RTL در PDF و English identifier', alignment: 'right', direction: 'auto', fontSize: 44, bold: true, fontFamily: 'Tahoma'),
        const SlideElement(id: 'rtl-body', type: 'text', x: 50, y: 180, width: 1000, height: 180,
          text: 'این یک پاراگراف فارسی است که شامل English words و شماره ۱۲۳ است تا جهت متن در خروجی حفظ شود.', alignment: 'right', direction: 'auto', fontSize: 30, fontFamily: 'Tahoma'),
        const SlideElement(id: 'rtl-table', type: 'table', x: 60, y: 390, width: 900, height: 260,
          text: 'نام | مقدار\nآمیتار | ۱۲۳\nزبان | فارسی و English', alignment: 'center', direction: 'auto', fontSize: 24, fontFamily: 'Tahoma'),
      ])],
    );
    final Uint8List bytes = await PdfExportService().build(document);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(1200));
  });


  test('HTML-to-PDF export falls back to the native slide renderer when host printing is unavailable', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-html-fallback',
      title: 'HTML to PDF fallback',
      width: 1600,
      height: 900,
      locale: 'fa',
      slides: <SlideModel>[
        SlideModel(
          id: 'fallback-slide',
          title: 'خروجی فارسی',
          background: '#F5F7FC',
          elements: <SlideElement>[
            const SlideElement(
              id: 'fallback-heading', type: 'text', x: 80, y: 70,
              width: 1100, height: 120,
              text: 'عنوان فارسی همراه English label',
              direction: 'rtl', alignment: 'right', fontSize: 44,
              fontFamily: 'AmitarArabic', bold: true,
            ),
            const SlideElement(
              id: 'fallback-shape', type: 'shape', shape: 'roundedRectangle',
              x: 120, y: 260, width: 540, height: 300, fill: '#397DEB',
              radius: 28,
            ),
            const SlideElement(
              id: 'fallback-table', type: 'table', x: 720, y: 260,
              width: 760, height: 300,
              text: 'شاخص | مقدار\nزمان | ۱۲۳\nکیفیت | ۹۵',
              direction: 'rtl', alignment: 'right',
            ),
          ],
        ),
      ],
    );
    final String html = HtmlExportService().build(document);
    final Uint8List bytes = await PdfExportService().buildFromHtml(document, html: html);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(1200));
    expect(ascii.decode(bytes.sublist(bytes.length - 32), allowInvalid: true), contains('%%EOF'));
  });

  test('PDF export rejects a document whose slides are all hidden', () async {
    final PresentationDocument document = PresentationDocument.starter();
    for (final SlideModel slide in document.slides) { slide.hidden = true; }
    expect(() => PdfExportService().build(document), throwsFormatException);
  });
  test('PDF export builds a landscape document from visible editable slide content', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-render-test',
      title: 'PDF render test',
      width: 1200,
      height: 800,
      locale: 'en',
      slides: <SlideModel>[
        SlideModel(
          id: 'visible', title: 'Visible slide', background: '#F4F7FC',
          elements: <SlideElement>[
            const SlideElement(id: 'heading', type: 'text', x: 70, y: 60, width: 700, height: 110, text: 'PDF export fidelity', fontSize: 48, bold: true),
            const SlideElement(id: 'vector', type: 'shape', shape: 'hexagon', x: 90, y: 240, width: 300, height: 220, fill: '#397DEB', borderColor: '#173A63', borderWidth: 3),
            const SlideElement(id: 'table', type: 'table', x: 440, y: 240, width: 650, height: 260, text: 'Item | Value\nA | 10\nB | 20', borderColor: '#9CB7DA', borderWidth: 1),
          ],
        ),
        SlideModel(id: 'hidden', title: 'Hidden slide', background: '#FFFFFF', hidden: true),
      ],
    );

    final bytes = await PdfExportService().build(document);
    expect(bytes.length, greaterThan(1000));
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });

  test('PDF export accepts caller-supplied raster snapshots', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-snapshot', title: 'Rendered snapshot', width: 1600, height: 900,
      slides: <SlideModel>[SlideModel(id: 'slide-1', title: 'One', background: '#FFFFFF')],
    );
    const String tinyPng = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/zxoAAAAASUVORK5CYII=';
    final bytes = await PdfExportService().build(document, renderedSlides: <Uint8List>[Uint8List.fromList(base64Decode(tinyPng))]);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });

  test('PDF export rejects oversized tables instead of silently dropping rows', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-large-table', title: 'Large table', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          SlideElement(id: 'large-table', type: 'table', x: 10, y: 10, width: 900, height: 600,
            text: List<String>.generate(101, (int i) => 'row $i').join('\n')),
        ]),
      ],
    );
    await expectLater(PdfExportService().build(document), throwsFormatException);
  });

  test('PDF export keeps empty image elements visible as placeholders', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-empty-image', title: 'Missing image', width: 1600, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'one', title: 'One', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'image', type: 'image', x: 10, y: 10, width: 400, height: 240),
        ]),
      ],
    );
    final bytes = await PdfExportService().build(document);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });


  test('printer paper selection uses a standard physical form', () {
    final PdfPageFormat landscape = PdfExportService.printPaperFormatFor(width: 1600, height: 900);
    final PdfPageFormat portrait = PdfExportService.printPaperFormatFor(width: 900, height: 1600);
    expect(landscape.width, greaterThan(landscape.height));
    expect(portrait.height, greaterThan(portrait.width));
    expect(landscape.width, closeTo(PdfPageFormat.a4.height, .01));
    expect(portrait.width, closeTo(PdfPageFormat.a4.width, .01));
    expect(() => PdfExportService.printPaperFormatFor(width: 0, height: 900), throwsFormatException);
  });

  test('PDF export safely renders sub-unit image and shape geometry', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-sub-unit-geometry', title: 'Sub-unit geometry', width: 1200, height: 900,
      slides: <SlideModel>[SlideModel(id: 'tiny-elements', title: 'Tiny', background: '#FFFFFF', elements: <SlideElement>[
        const SlideElement(id: 'tiny-image', type: 'image', x: 10, y: 10, width: .5, height: .5),
        const SlideElement(id: 'tiny-card', type: 'card', shape: 'cloud', x: 20, y: 20, width: .8, height: .6, text: 'Tiny', fontSize: 24),
        const SlideElement(id: 'tiny-table', type: 'table', x: 30, y: 30, width: 1.2, height: .9, text: 'A|B\n1|2'),
      ])],
    );
    final Uint8List bytes = await PdfExportService().build(document);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });

  test('PDF export rejects invalid document aspect ratios with a controlled error', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-invalid-ratio', title: 'Invalid ratio', width: 1600, height: 100,
      slides: <SlideModel>[SlideModel(id: 'one', title: 'One', background: '#FFFFFF')],
    );
    await expectLater(PdfExportService().build(document), throwsFormatException);
  });

  test('PDF export safely handles narrow cards, tiny text boxes and dense table cells', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-narrow-layouts', title: 'Narrow layouts', width: 1200, height: 900,
      slides: <SlideModel>[
        SlideModel(id: 'narrow-slide', title: 'Narrow objects', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'tiny-card', type: 'card', shape: 'chevron', x: 8, y: 8, width: 18, height: 16,
            text: 'Narrow card text', fontSize: 44, radius: 500, borderWidth: 140, opacity: .7),
          const SlideElement(id: 'tiny-text', type: 'text', x: 34, y: 8, width: 8, height: 12, text: 'Text', fontSize: 90),
          SlideElement(id: 'dense-table', type: 'table', x: 8, y: 40, width: 36, height: 24,
            text: List<String>.generate(8, (int row) => List<String>.generate(12, (int column) => '$row:$column').join(' | ')).join('\n'),
            fontSize: 20, borderWidth: 2),
        ]),
      ],
    );
    final Uint8List bytes = await PdfExportService().build(document);
    expect(bytes.length, greaterThan(512));
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });

  test('PDF creates one print page per visible slide and preserves each slide background snapshot', () async {
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-one-page-per-slide',
      title: 'Page-by-page',
      width: 1600,
      height: 900,
      locale: 'fa',
      slides: <SlideModel>[
        SlideModel(id: 'first-page', title: 'اول', background: '#123456', elements: <SlideElement>[
          const SlideElement(id: 'first-heading', type: 'text', x: 50, y: 60, width: 700, height: 100, text: 'صفحهٔ نخست', direction: 'rtl', alignment: 'right'),
        ]),
        SlideModel(id: 'second-page', title: 'دوم', background: '#654321', elements: <SlideElement>[
          const SlideElement(id: 'second-shape', type: 'shape', shape: 'roundedRectangle', x: 400, y: 250, width: 500, height: 250, fill: '#9ACDEF'),
        ]),
        SlideModel(id: 'hidden-page', title: 'پنهان', background: '#FFFFFF', hidden: true),
      ],
    );
    final List<Uint8List> snapshots = await PdfExportService().renderSlides(document);
    expect(snapshots, hasLength(2));
    final Uint8List bytes = await PdfExportService().build(document, renderedSlides: snapshots);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    final String pdfSource = latin1.decode(bytes, allowInvalid: true);
    final int pageObjects = RegExp(r'/Type\s*/Page\b').allMatches(pdfSource).length;
    expect(pageObjects, 2, reason: 'One independent PDF page must be generated for each visible slide.');
  });

  test('PDF raster renderer handles the extended vector shapes and structural card layouts', () async {
    const List<String> shapes = <String>[
      'rectangle',
      'roundedRectangle',
      'circle',
      'ellipse',
      'triangle',
      'diamond',
      'pentagon',
      'hexagon',
      'heptagon',
      'octagon',
      'decagon',
      'dodecagon',
      'star4',
      'star',
      'star6',
      'star8',
      'star12',
      'star16',
      'heart',
      'teardrop',
      'arrow',
      'leftArrow',
      'upArrow',
      'downArrow',
      'leftRightArrow',
      'upDownArrow',
      'quadArrow',
      'bentArrow',
      'uTurnArrow',
      'chevron',
      'speechBubble',
      'callout',
      'cloud',
      'cloudCallout',
      'parallelogram',
      'trapezoid',
      'cross',
      'plus',
      'rightAngle',
      'line',
      'cube',
      'cylinder',
      'can',
      'wave',
      'doubleWave',
      'arc',
      'leftBrace',
      'rightBrace',
      'leftBracket',
      'rightBracket',
      'rightTriangle',
      'isoscelesTriangle',
      'parallelogramWide',
      'trapezoidWide',
      'hexagonFlat',
      'octagonFlat',
      'pentagonFlat',
      'diamondTall',
      'kite',
      'shield',
      'homePlate',
      'notchedRectangle',
      'snipRoundRectangle',
      'frame',
      'plaque',
      'donut',
      'pie',
      'pieWedge',
      'moon',
      'sun',
      'lightningBolt',
      'smileyFace',
      'noSymbol',
      'irregularSeal1',
      'irregularSeal2',
      'leftChevron',
      'rightChevron',
      'upChevron',
      'downChevron',
      'doubleChevron',
      'notchedRightArrow',
      'stripedRightArrow',
      'circularArrow',
      'leftCircularArrow',
      'leftRightRibbon',
      'ribbon',
      'notchedPentagon',
      'downArrowCallout',
      'upArrowCallout',
      'rectCallout',
      'wedgeRectCallout',
      'wedgeRoundRectCallout',
      'wedgeEllipseCallout',
      'leftRightCallout',
      'bracketPair',
      'bracePair',
      'leftRightBracket',
      'leftRightBrace',
      'arcUp',
      'arcDown',
    ];
    const List<String> cardStyles = <String>[
      'classic',
      'topAccent',
      'sideStart',
      'sideEnd',
      'headerBand',
      'footerBand',
      'splitPanel',
      'quotePanel',
      'badgeCorner',
      'stepCard',
      'metricCard',
      'metricSplit',
      'iconBadge',
      'iconPanel',
      'outlineCard',
      'doubleOutline',
      'insetPanel',
      'cornerRibbon',
      'titleRule',
      'pillHeader',
      'timelineCard',
      'featureCard',
      'compareCard',
      'highlightCard',
      'minimalCard',
      'softPanel',
      'layeredCard',
      'labelRail',
      'bottomRule',
      'stackedCard',
      'plainCard',
      'roundedCard',
      'letterCard',
      'scrollCard',
      'titleCard',
      'sidebarCard',
      'twoColumnCard',
      'twoRowCard',
      'newspaperCard',
      'ticketCard',
      'tabbedCard',
      'foldedCard',
      'frameCard',
      'quoteLargeCard',
      'timelineRailCard',
      'statsGridCard',
      'mediaCard',
      'noteCard',
      'checklistCard',
      'bannerCard',
    ];
    final List<SlideElement> elements = <SlideElement>[];
    for (int index = 0; index < shapes.length; index++) {
      final int row = index ~/ 10;
      final int column = index % 10;
      elements.add(SlideElement(
        id: 'pdf-shape-$index', type: 'shape', shape: shapes[index],
        x: 8 + column * 158, y: 8 + row * 174, width: 140, height: 130,
        fill: '#397DEB', borderColor: '#173A63', borderWidth: 2,
        opacity: .35 + (index % 6) * .1,
      ));
    }
    for (int index = 0; index < cardStyles.length; index++) {
      elements.add(SlideElement(
        id: 'pdf-card-$index', type: 'card', shape: cardStyles[index],
        x: 20 + index * 155, y: 730, width: 140, height: 145,
        text: 'Card $index', fontSize: 18, fill: '#E8F0FF',
        textColor: '#20365E', borderColor: '#C6D9FA', borderWidth: 1,
        opacity: .45 + (index % 5) * .1,
      ));
    }
    final PresentationDocument document = PresentationDocument(
      id: 'pdf-all-vector-shapes', title: 'All vector shapes',
      width: 1600, height: 900,
      slides: <SlideModel>[SlideModel(
        id: 'vector-catalog', title: 'Vector catalog', background: '#FFFFFF',
        elements: elements,
      )],
    );

    final Uint8List bytes = await PdfExportService().build(document);
    expect(bytes.length, greaterThan(2048));
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });


}
