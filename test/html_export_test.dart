import 'dart:convert';
import 'dart:typed_data';

import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';

int _exportedSlideTagCount(String html) => RegExp(
  r'<section\b(?=[^>]*\bclass="slide(?:\s[^"]*)?")[^>]*>',
  caseSensitive: false,
).allMatches(html).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HTML export', () {
    test('font family quotes do not terminate HTML inline style attributes', () {
      final PresentationDocument document = PresentationDocument.starter(isPersian: true);
      final String html = HtmlExportService().build(document);

      expect(html, contains("font-family:'AmitarArabic'"));
      expect(html, isNot(contains('font-family:"AmitarArabic"')));
      expect(html, contains('font-size:'));
    });

    test('standalone HTML retains independent native slide objects while PDF renders page snapshots', () async {
      final PresentationDocument document = PresentationDocument(
        id: 'html-canvas-fallback',
        title: 'Canvas fallback',
        width: 640,
        height: 360,
        locale: 'en',
        slides: <SlideModel>[
          SlideModel(
            id: 'canvas-slide',
            title: 'Canvas slide',
            background: '#10243B',
            elements: <SlideElement>[
              const SlideElement(
                id: 'canvas-title', type: 'text', x: 40, y: 35, width: 560, height: 90,
                text: 'Canvas-rendered output', fontSize: 42, bold: true,
                textColor: '#FFFFFF', fontFamily: 'Aptos',
              ),
              const SlideElement(
                id: 'canvas-shape', type: 'shape', shape: 'upDownArrow',
                x: 240, y: 160, width: 120, height: 150, fill: '#397DEB',
              ),
            ],
          ),
        ],
      );

      final List<Uint8List> snapshots = await PdfExportService().renderSlides(document);
      final String html = HtmlExportService().build(document);

      expect(snapshots, hasLength(1));
      expect(snapshots.single.lengthInBytes, greaterThan(100));
      expect(html, isNot(contains('class="rendered-slide"')));
      expect(html, contains('data-type="text"'));
      expect(html, isNot(contains('id="structure"')));
      expect(html, contains('.toolbar button#print{width:29px;height:29px;font-size:15px'));
      expect(html, contains('id="prev"'));
      expect(html, contains('id="next"'));
      expect(html, isNot(contains('id="notes-toggle"')));
      expect(html, isNot(contains('class="rendered-slide"')));
    });

    test('static export has no edit controls and restores all slides after browser printing', () {
      final PresentationDocument document = PresentationDocument(
        id: 'static-print-lifecycle', title: 'Static print lifecycle', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[
          SlideModel(id: 'print-one', title: 'یک', background: '#FFFFFF'),
          SlideModel(id: 'print-two', title: 'دو', background: '#F2F4F7'),
        ],
      );
      final String html = HtmlExportService().build(document);
      expect(html, isNot(contains('contenteditable=')));
      expect(html, isNot(contains('data-editable="true"')));
      expect(html, isNot(contains('fitAllSlides')));
      expect(html, isNot(contains('beforeprint')));
      expect(html, contains('async function prepareForPrint()'));
      expect(html, contains('document.fonts.ready'));
      expect(html, contains('await new Promise(resolve=>requestAnimationFrame'));
      expect(html, contains("slide.classList.toggle('active',active)"));
      expect(html, contains('@page{size:13.3333333333in 7.5000000000in;margin:0}'));
      expect(html, contains('.slide[dir=rtl]{direction:rtl!important;unicode-bidi:isolate!important}'));
      expect(html, contains('.slide [dir=rtl]{direction:rtl!important;unicode-bidi:isolate!important}'));
      expect(html, contains('break-after:page!important'));
      expect(_exportedSlideTagCount(html), 2);
      expect(RegExp(r'<section class="slide active"').allMatches(html), hasLength(1));
    });

    test('16:9 HTML export uses independent percentage-positioned slides for print', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-16x9-export', title: '16:9 output', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[
          SlideModel(id: 'html-one', title: 'یک', background: '#FFFFFF', elements: <SlideElement>[
            const SlideElement(id: 'rtl-one', type: 'text', x: 123.456789, y: 90.123456, width: 500.987654, height: 120.987654, text: 'متن راست‌چین', direction: 'rtl', alignment: 'right'),
          ]),
          SlideModel(id: 'html-two', title: 'دو', background: '#F6F7FF'),
        ],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('--ratio:1600.0000000000 / 900.0000000000'));
      expect(html, contains('@page{size:13.3333333333in 7.5000000000in;margin:0}'));
      expect(html, contains('break-after:page!important'));
      expect(html, contains('position:relative!important'));
      expect(html, contains('width:7.716049312500%;top:10.013717333333%;'));
      expect(RegExp(r'<section class="slide(?: active)?"').allMatches(html), hasLength(2));
    });

    test('embeds bundled font faces in the standalone HTML and keeps only compact navigation controls', () {
      final PresentationDocument document = PresentationDocument.starter(isPersian: true);
      final Map<String, Uint8List> fonts = <String, Uint8List>{
        'AmitarArabic-400': Uint8List.fromList(<int>[0, 1, 0, 0, 1, 2, 3]),
        'AmitarArabic-700': Uint8List.fromList(<int>[0, 1, 0, 0, 4, 5, 6]),
        'AmitarSans-400': Uint8List.fromList(<int>[0, 1, 0, 0, 7, 8, 9]),
      };
      final String html = HtmlExportService().build(document, fontAssets: fonts);
      expect(html, contains("@font-face{font-family:'AmitarArabic';font-style:normal;font-weight:400"));
      expect(html, contains('data:font/ttf;base64,AAEAAAECAw=='));
      expect(html, contains("font-family:'AmitarArabic'"));
      expect(html, contains('id="prev"'));
      expect(html, contains('id="next"'));
      expect(html, contains('id="print"'));
      expect(html, isNot(contains('id="save-html"')));
      expect(html, isNot(contains('id="edit-text"')));
      expect(html, isNot(contains('id="notes-toggle"')));
      expect(html, isNot(contains('id="slide-list"')));
    });

    test('preserves sub-micropixel object geometry and physical text alignment in every direction', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-precision-rtl-ltr-alignment', title: 'Geometry and alignment', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[SlideModel(id: 'precision-slide', title: 'Precision', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'rtl-physical-left', type: 'text', x: 123.456789, y: 234.123456, width: 333.987654, height: 98.765432,
            text: 'این متن فارسی عمداً چپ‌چین است', direction: 'rtl', alignment: 'left'),
          const SlideElement(id: 'ltr-physical-right', type: 'text', x: 500.123456, y: 300.654321, width: 320.987654, height: 90.123456,
            text: 'This English text is intentionally right aligned', direction: 'ltr', alignment: 'right'),
          const SlideElement(id: 'rtl-center', type: 'text', x: 900.123456, y: 420.654321, width: 300.987654, height: 80.123456,
            text: 'متن وسط‌چین', direction: 'rtl', alignment: 'center'),
        ])],
      );
      final String html = HtmlExportService().build(document);
      final String expectedLeft = (123.456789 / 1600 * 100).toStringAsFixed(12);
      final String expectedTop = (234.123456 / 900 * 100).toStringAsFixed(12);
      final String expectedWidth = (333.987654 / 1600 * 100).toStringAsFixed(12);
      expect(html, contains('left:$expectedLeft%;top:$expectedTop%;width:$expectedWidth%;'));
      expect(html, contains('dir="rtl" style="display:block;width:100%;max-width:100%;box-sizing:border-box;direction:rtl;unicode-bidi:isolate;text-align:left;'));
      expect(html, contains('dir="ltr" style="display:block;width:100%;max-width:100%;box-sizing:border-box;direction:ltr;unicode-bidi:isolate;text-align:right;'));
      expect(html, contains('text-align:center;line-height:'));
      PdfExportService.validateHtmlDeck(html, expectedSlideCount: 1, locale: 'fa');
    });

    test('preserves per-element font weight, letter spacing and line height in HTML', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-typography', title: 'Typography', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[
          SlideModel(id: 'typography-slide', title: 'Typography', background: '#FFFFFF', elements: <SlideElement>[
            const SlideElement(
              id: 'rtl-typography', type: 'text', x: 80, y: 80, width: 1000, height: 180,
              text: 'آزمون ترازبندی و فاصلهٔ خطوط', direction: 'rtl', alignment: 'right',
              fontFamily: 'AmitarArabic', fontSize: 28, fontWeight: 800,
              lineHeight: 1.58, letterSpacing: 1.25,
            ),
          ]),
        ],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('line-height:1.58'));
      expect(html, contains('font-weight:800'));
      expect(html, contains('letter-spacing:0.078125000000cqw;'));
      expect(html, contains('dir="rtl"'));
      expect(html.contains('document.fonts.ready'), isTrue);
      PdfExportService.validateHtmlDeck(html, expectedSlideCount: 1, locale: 'fa-IR');
    });

    test('creates a self-contained deck and escapes slide text', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.title = 'Demo <Deck> & "Slides"';
      document.slides.first.elements.add(SlideElement(
        id: 'embedded-image',
        type: 'image',
        x: 10,
        y: 10,
        width: 100,
        height: 100,
        imageData: base64Encode(<int>[137, 80, 78, 71]),
        imageMime: 'image/png',
      ));

      final String html = HtmlExportService().build(document);
      expect(html, contains('Demo &lt;Deck&gt; &amp; "Slides"'));
      expect(html, isNot(contains('class="rendered-slide"')));
      expect(html, contains("document.querySelectorAll('.slide')"));
      expect(html, isNot(contains('Demo <Deck>')));
    });

    test('exports only the exact edited document supplied to the renderer', () {
      final PresentationDocument document = PresentationDocument(
        id: 'user-authored-deck',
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
                fill: '#00000000',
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

      final String html = HtmlExportService().build(document);
      expect(_exportedSlideTagCount(html), 1);
      expect(html, contains('<title>Quarterly product review</title>'));
      expect(html, contains('Quarterly product results — approved draft'));
      expect(html, contains('Active users: 18,420'));
      expect(html, isNot(contains('Welcome to AmitarSlides')));
      expect(html, isNot(contains('From first idea to a beautifully designed presentation')));
      expect(html, isNot(contains('template-gallery')));
    });

    test('renders each visible slide as its own print page using the saved per-slide layout', () async {
      final PresentationDocument document = PresentationDocument(
        id: 'per-slide-print-layout',
        title: 'Page-by-page presentation',
        width: 1600,
        height: 900,
        locale: 'fa',
        slides: <SlideModel>[
          SlideModel(id: 'page-one', title: 'صفحهٔ اول', background: '#112233', elements: <SlideElement>[
            const SlideElement(id: 'page-one-title', type: 'text', x: 80, y: 70, width: 700, height: 120, text: 'چیدمان نخست', direction: 'rtl', alignment: 'right'),
          ]),
          SlideModel(id: 'page-two', title: 'صفحهٔ دوم', background: '#334455', elements: <SlideElement>[
            const SlideElement(id: 'page-two-card', type: 'card', x: 400, y: 230, width: 600, height: 300, text: 'کارت با موقعیت و اندازهٔ ذخیره‌شده', fill: '#DDEEFF'),
          ]),
          SlideModel(id: 'hidden-page', title: 'پنهان', background: '#FFFFFF', hidden: true),
        ],
      );
      final List<Uint8List> snapshots = await PdfExportService().renderSlides(document);
      final String html = HtmlExportService().build(document);
      expect(snapshots, hasLength(2));
      expect(_exportedSlideTagCount(html), 2);
      expect(html, isNot(contains('class="rendered-slide"')));
      expect(html, contains('data-type="text"'));
      expect(html, contains('data-type="card"'));
      expect(html, contains('page-break-after:always'));
      expect(html, contains('break-after:page'));
      expect(html, isNot(contains('hidden-page')));
    });


    test('Persian document direction remains RTL even when its title is Latin', () {
      final PresentationDocument document = PresentationDocument(
        id: 'mixed-script-rtl-direction', title: 'Mixed script title', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[
          SlideModel(id: 'mixed-script-slide', title: 'Product roadmap', background: '#FFFFFF', elements: <SlideElement>[
            const SlideElement(id: 'latin-heading', type: 'text', x: 80, y: 70, width: 900, height: 100,
              text: 'AmitarSlides roadmap', direction: 'ltr', alignment: 'left'),
            const SlideElement(id: 'persian-body', type: 'text', x: 80, y: 200, width: 900, height: 130,
              text: 'برنامهٔ توسعه و مسیر محصول', direction: 'rtl', alignment: 'right'),
          ]),
        ],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('<html lang="fa" dir="rtl">'));
      expect(html, contains('<section class="slide active" dir="rtl"'));
      expect(html, contains('dir="ltr"'));
      expect(html, contains('dir="rtl"'));
    });

    test('chart category labels wrap into two SVG lines instead of colliding', () {
      final PresentationDocument document = PresentationDocument(
        id: 'chart-label-wrapping', title: 'Chart labels', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[
          SlideModel(id: 'chart-label-slide', title: 'نمودار', background: '#FFFFFF', elements: <SlideElement>[
            const SlideElement(
              id: 'wrapped-line-chart', type: 'chart', shape: 'line', x: 100, y: 180, width: 1300, height: 560,
              direction: 'rtl', fontSize: 18,
              text: 'خروجی، ارائه و سازگاری چندسکویی | 64\nقالب‌های موضوعی و محتوای تخصصی | 41\nطراحی و ویرایش اسلاید | 87',
            ),
          ]),
        ],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('<tspan x="'));
      expect(html, contains('unicode-bidi="plaintext"'));
      expect(html, contains('خروجی، ارائه و'));
    });

    test('exports a full 20-slide template deck in the selected document language', () async {
      final List<TemplateDefinition> templates = await loadNativeTemplateCatalog();
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      final TemplateDefinition template = templates.singleWhere((TemplateDefinition item) => item.id == 'pitch-deck-light-en');
      final PresentationDocument document = template.createDeck(
        'html-template-test',
        isPersian: false,
        outline: outlines[template.familyId]!,
      );
      final String html = HtmlExportService().build(document);
      expect(document.slides, hasLength(20));
      expect(document.locale, 'en');
      expect(_exportedSlideTagCount(html), 20);
      expect(html, contains('lang="en" dir="ltr"'));
      expect(html, contains('Slide'));
      expect(html, contains('class="slide-art"'));
      expect(html, isNot(contains('class="rendered-slide"')));
      expect(html, contains('data-type="table"'));
      expect(html, contains('data-type="card"'));
      expect(html, contains('.toolbar{direction:inherit;'));
      expect(html, contains('id="prev"'));
      expect(html, contains('id="next"'));
      expect(html, contains('id="print"'));
      expect(html, isNot(contains('id="save-html"')));
      expect(html, isNot(contains('id="edit-text"')));
      expect(html, isNot(contains('id="notes-toggle"')));
      expect(html, isNot(contains('id="slide-list"')));
    });

    test('rejects empty documents and invalid slide geometry with controlled format errors', () {
      final PresentationDocument empty = PresentationDocument.starter();
      empty.slides.clear();
      expect(() => HtmlExportService().build(empty), throwsFormatException);

      final PresentationDocument invalid = PresentationDocument.starter();
      invalid.width = 1600;
      invalid.height = 100;
      expect(() => HtmlExportService().build(invalid), throwsFormatException);
    });


    test('does not export a hidden slide when every slide is hidden', () {
      final PresentationDocument document = PresentationDocument.starter();
      for (final SlideModel slide in document.slides) { slide.hidden = true; }
      expect(() => HtmlExportService().build(document), throwsFormatException);
    });

    test('sanitizes CSS color values from an untrusted project file', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.slides.first.background = 'red;}</style><script>alert(1)</script>';

      final String html = HtmlExportService().build(document);
      expect(html, contains('background:transparent'));
      expect(html, isNot(contains('red;}</style>')));
      expect(html, isNot(contains('<script>alert(1)</script>')));
    });

    test('animation is immutable and changed through copyWith', () {
      const SlideElement original = SlideElement(
        id: 'immutable-animation',
        type: 'text',
        x: 20,
        y: 20,
        width: 300,
        height: 80,
        text: 'Animation',
      );
      final SlideElement animated = original.copyWith(animation: 'pulse');
      expect(original.animation, 'none');
      expect(animated.animation, 'pulse');
      expect(animated.id, original.id);
    });

    test('applies slide transitions and object animations safely', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.slides.first.transition = 'zoom';
      document.slides.first.transitionDuration = 1.1;
      final SlideElement animated = document.slides.first.elements.first.copyWith(animation: 'pulse', animationDuration: 1.5);
      document.slides.first.elements[0] = animated;

      final String html = HtmlExportService().build(document);
      expect(html, contains('data-transition="zoom"'));
      expect(html, contains('data-duration="1.10"'));
      expect(html, contains('data-animation="pulse"'));
      expect(html, contains('data-duration="1.5"'));
      expect(html, contains('--object-duration:1.5s'));

      final SlideElement customDuration = animated.copyWith(animationDuration: 8.25);
      document.slides.first.elements[0] = customDuration;
      final String customHtml = HtmlExportService().build(document);
      expect(customHtml, contains('data-duration="8.25"'));
      expect(customHtml, contains('--object-duration:8.25s'));
      expect(html, contains('.obj[data-animation]{animation-duration:var(--object-duration,3s)!important}'));
      expect(html, contains('@media(prefers-reduced-motion:reduce)'));
      expect(html, contains('window.print()'));
      expect(html, contains('@page{size:13.3333333333in 7.5000000000in;margin:0}'));
      expect(html, contains('break-after:page'));
      expect(html, contains('aspect-ratio:var(--ratio)'));
      expect(html, isNot(contains('height:100vh;aspect-ratio:auto')));
    });

    test('missing image payloads mirror the editor icon and do not inject placeholder copy', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.slides.first.elements.add(const SlideElement(
        id: 'missing-image', type: 'image', x: 12, y: 14, width: 160, height: 90,
      ));
      final String html = HtmlExportService().build(document);
      expect(html, contains('data-type="image"'));
      expect(html, contains('<svg'));
      expect(html, contains('<path'));
      expect(html, contains('rgba(0,0,0,.12)'));
      expect(html, isNot(contains('Image unavailable')));
    });

    test('HTML export rejects oversized tables instead of silently dropping cells', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.slides.first.elements.add(SlideElement(
        id: 'html-large-table', type: 'table', x: 0, y: 0, width: 500, height: 300,
        text: List<String>.generate(101, (int i) => 'row $i').join('\n'),
      ));
      expect(() => HtmlExportService().build(document), throwsFormatException);
    });

    test('standalone HTML always preserves editable DOM objects and rejects no content through rasterization', () {
      final PresentationDocument document = PresentationDocument.starter();
      final String html = HtmlExportService().build(document);
      expect(html, contains('<section class="slide active"'));
      expect(html, contains('data-type="text"'));
      expect(html, contains('class="slide-art"'));
      expect(html, isNot(contains('class="rendered-slide"')));
      expect(html, contains('.toolbar button#print{width:29px;height:29px;font-size:15px'));
      expect(html, contains('id="prev"'));
      expect(html, contains('id="next"'));
      expect(html, contains('id="print"'));
      expect(html, isNot(contains('id="notes-toggle"')));
    });

    test('standalone HTML preserves independent RTL/LTR paragraphs and vector objects', () {
      final PresentationDocument document = PresentationDocument(
        id: 'native-semantics', title: 'Mixed direction', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[SlideModel(id: 'semantic-slide', title: 'اسلاید', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'rtl-heading', type: 'text', x: 10, y: 10, width: 200, height: 60, text: 'عنوان فارسی', direction: 'rtl', zIndex: 2),
          const SlideElement(id: 'vector-shape', type: 'shape', x: 30, y: 90, width: 100, height: 80, shape: 'star'),
          const SlideElement(id: 'ltr-copy', type: 'text', x: 10, y: 180, width: 200, height: 60, text: 'English heading', direction: 'ltr', zIndex: 3),
        ])],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('dir="rtl"'));
      expect(html, contains('dir="ltr"'));
      expect(html, contains('عنوان فارسی'));
      expect(html, contains('English heading'));
      expect(html, contains('<svg'));
      expect(html, isNot(contains('class="rendered-slide"')));
    });

    test('standalone HTML keeps content cards as native text-card DOM layouts', () {
      final PresentationDocument document = PresentationDocument(
        id: 'card-html-native', title: 'Content card', width: 1280, height: 720, locale: 'en',
        slides: <SlideModel>[SlideModel(id: 'card-slide', title: 'Card slide', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(
            id: 'metric-card', type: 'card', shape: 'metricCard', x: 120, y: 100,
            width: 520, height: 320, text: 'Quarterly revenue\nRevenue increased by 18 percent',
            fill: '#183A63', textColor: '#FFFFFF', direction: 'ltr',
          ),
        ])],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('data-type="card"'));
      expect(html, contains('data-card-style="metricCard"'));
      expect(html, contains('class="card-title"'));
      expect(html, contains('Quarterly revenue'));
      expect(html, contains('class="card-body"'));
      expect(html, contains('Revenue increased by 18 percent'));
      expect(html, isNot(contains('class="rendered-slide"')));
    });

    test('print page dimensions follow a custom slide aspect ratio', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.width = 1200;
      document.height = 1200;
      final String html = HtmlExportService().build(document);
      expect(html, contains('@page{size:13.3333333333in 13.3333333333in;margin:0}'));
      expect(html, contains('aspect-ratio:var(--ratio)'));
    });

    test('new transition and object animation effects are included in standalone HTML', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.slides.first.transition = 'checker';
      document.slides.first.transitionDuration = 2.0;
      document.slides.first.elements.first = document.slides.first.elements.first.copyWith(animation: 'reveal');
      final String html = HtmlExportService().build(document);
      expect(html, contains('data-transition="checker"'));
      expect(html, contains('data-animation="reveal"'));
      expect(html, contains('slideChecker'));
      expect(html, contains('objectReveal'));
    });

    test('renders all fifty supported vector shapes', () {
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
      ];

      final PresentationDocument document = PresentationDocument.starter();
      for (final SlideModel slide in document.slides) {
        slide.elements.removeWhere((SlideElement element) => element.type == 'shape');
      }
      for (int index = 0; index < shapes.length; index++) {
        document.slides.first.elements.add(SlideElement(
          id: 'shape-$index',
          type: 'shape',
          shape: shapes[index],
          x: 10 + index * 3,
          y: 12 + index * 3,
          width: 90,
          height: 70,
          fill: '#397DEB',
          borderColor: '#153B85',
          borderWidth: 2,
        ));
      }

      final String html = HtmlExportService().build(document);
      expect(
        RegExp('<svg viewBox="0 0 100 100"').allMatches(html).length,
        shapes.length,
      );
      expect(html, contains('M50 92 C10 64 5 18 30 9'));
      expect(html, contains('M6 6H94V70H62'));
    });

    test('text cards export as rectangular content containers with adaptive typography', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-small-card', title: 'Small card', width: 1200, height: 900,
        slides: <SlideModel>[
          SlideModel(id: 'small-card', title: 'Small card', background: '#FFFFFF', elements: <SlideElement>[
            const SlideElement(id: 'tiny-card', type: 'card', shape: 'speechBubble', x: 8, y: 8, width: 20, height: 16,
              text: 'Tiny card\nDescription', opacity: .38, radius: 200, borderWidth: 140),
          ]),
        ],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('data-card-style="classic"'));
      expect(html, contains('class="card-surface"'));
      expect(html, contains('class="card-title"'));
      expect(html, contains('class="card-body"'));
      expect(html, contains('opacity:0.38'));
      expect(html, isNot(contains('card-shape')));
      expect(html, isNot(contains('Image unavailable')));
    });

    test('HTML export isolates automatic RTL and LTR runs and exports native SVG shape geometry', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-rtl-ltr-shapes', title: 'Bilingual geometry', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[SlideModel(id: 'bilingual', title: 'بومی‌سازی', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'rtl', type: 'text', x: 40, y: 40, width: 500, height: 100, text: 'متن فارسی - 123', direction: 'auto'),
          const SlideElement(id: 'ltr', type: 'text', x: 40, y: 160, width: 500, height: 100, text: 'English text - 456', direction: 'auto'),
          const SlideElement(id: 'svg-shape', type: 'shape', shape: 'star12', x: 700, y: 120, width: 280, height: 240, fill: '#397DEB', borderColor: '#173A63', borderWidth: 3),
        ])],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('dir="rtl"'));
      expect(html, contains('dir="ltr"'));
      expect(html, contains('data-type="shape"'));
      expect(html, contains('<svg viewBox="0 0 100 100" preserveAspectRatio="none"'));
      expect(html, contains('fill-rule="evenodd"'));
      expect(html, contains('M'));
    });

    test('native HTML isolates Persian and Latin paragraphs inside the same slide', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-bidi-isolation', title: 'Mixed direction', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[SlideModel(id: 'bidi-slide', title: 'جهت نوشتار', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'mixed-copy', type: 'text', x: 50, y: 50, width: 1000, height: 180,
            text: 'عنوان فارسی\nProduct roadmap 2027\nنسخهٔ ۳۷', direction: 'auto', alignment: 'start'),
        ])],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('dir="rtl"'));
      expect(html, contains('dir="ltr"'));
      expect(html, contains('unicode-bidi:isolate'));
      expect(html, contains('Product roadmap 2027'));
      expect(html, contains('نسخهٔ ۳۷'));
      expect(html, isNot(contains('class="rendered-slide"')));
    });

    test('explicit RTL direction is retained even when paragraph content begins with Latin text', () {
      final PresentationDocument document = PresentationDocument(
        id: 'html-explicit-rtl', title: 'Explicit direction', width: 1600, height: 900, locale: 'fa',
        slides: <SlideModel>[SlideModel(id: 'explicit-rtl-slide', title: 'جهت صریح', background: '#FFFFFF', elements: <SlideElement>[
          const SlideElement(id: 'explicit-rtl-latin', type: 'text', x: 80, y: 80, width: 900, height: 120, text: 'Product roadmap 2027', direction: 'rtl', alignment: 'start'),
        ])],
      );
      final String html = HtmlExportService().build(document);
      expect(html, contains('dir="rtl"'));
      expect(html, contains('direction:rtl;unicode-bidi:isolate'));
      expect(html, contains('Product roadmap 2027'));
    });

  });
}
