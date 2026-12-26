import 'package:flutter_test/flutter_test.dart';
import 'package:amitar_slides/amitar_slides.dart';

Future<List<TemplateDefinition>> _loadTemplateCatalog() => loadNativeTemplateCatalog();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('AmitarSlides document model', () {
    test('starter document round-trips through JSON', () {
      final document = PresentationDocument.starter();
      final restored = PresentationDocument.fromJson(document.toJson());
      expect(restored.title, document.title);
      expect(restored.slides.length, document.slides.length);
      expect(restored.slides.first.elements.first.text, document.slides.first.elements.first.text);
    });

    test('Persian starter slides accept new elements after template localization', () {
      final PresentationDocument document = PresentationDocument.starter(isPersian: true);
      final SlideModel slide = document.slides.first;
      final int before = slide.elements.length;
      const SlideElement verticalArrow = SlideElement(
        id: 'vertical-arrow-regression',
        type: 'shape',
        x: 80,
        y: 80,
        width: 220,
        height: 180,
        shape: 'upDownArrow',
        fill: '#397DEB',
      );

      expect(() => slide.elements.add(verticalArrow), returnsNormally);
      expect(slide.elements, hasLength(before + 1));
      expect(slide.elements.last.shape, 'upDownArrow');
    });

    test('first-run fallback is a complete editable 20-slide product introduction in both locales', () {
      final PresentationDocument fa = PresentationDocument.starter(isPersian: true);
      final PresentationDocument en = PresentationDocument.starter(isPersian: false);
      expect(fa.slides, hasLength(20));
      expect(en.slides, hasLength(20));
      expect(fa.slides.first.title, contains('خوش آمدید'));
      expect(en.slides.first.title, contains('Welcome'));
      expect(fa.slides.every((SlideModel slide) => slide.elements.isNotEmpty), isTrue);
      expect(en.slides.every((SlideModel slide) => slide.elements.isNotEmpty), isTrue);
      expect(fa.slides.every((SlideModel slide) => slide.elements.every((SlideElement element) => element.locked == false)), isTrue);
      final SlideElement faTitle = fa.slides.first.elements.firstWhere((SlideElement element) => element.id == 'welcome-title');
      final SlideElement enTitle = en.slides.first.elements.firstWhere((SlideElement element) => element.id == 'welcome-title');
      expect(faTitle.direction, 'rtl');
      expect(faTitle.alignment, 'start');
      expect(faTitle.fontFamily, 'AmitarArabic');
      expect(enTitle.direction, 'ltr');
      expect(enTitle.alignment, 'start');
      expect(enTitle.fontFamily, 'AmitarSans');
      expect(fa.slides.every((SlideModel slide) => slide.elements.where((SlideElement e) => e.type == 'card').every((SlideElement e) => e.fontFamily == 'AmitarArabic')), isTrue);
    });

    test('text direction inference distinguishes Persian, English, and neutral text', () {
      expect(amitarInferTextDirection('متن فارسی', preferPersian: true), 'rtl');
      expect(amitarInferTextDirection('English heading', preferPersian: false), 'ltr');
      expect(amitarInferTextDirection('12345', preferPersian: true), 'rtl');
      expect(amitarInferTextDirection('12345', preferPersian: false), 'ltr');
    });

    test('automatic text alignment preserves Persian right anchoring across export renderers', () {
      expect(amitarResolveTextAlignment('left', 'auto', 'متن فارسی و English', preferPersian: false), 'right');
      expect(amitarResolveTextAlignment('left', 'auto', 'English heading', preferPersian: false), 'left');
      expect(amitarResolveTextAlignment('left', 'rtl', '12345', preferPersian: false), 'right');
      expect(amitarResolveTextAlignment('left', 'ltr', 'متن فارسی', preferPersian: true), 'left');
      expect(amitarResolveTextAlignment('center', 'rtl', 'متن فارسی'), 'center');
      expect(amitarResolveTextAlignment('start', 'rtl', 'متن فارسی'), 'start');
      expect(amitarResolveTextAlignment('start', 'ltr', 'English text'), 'start');
      expect(amitarResolveTextAlignment('right', 'rtl', 'متن فارسی'), 'right', reason: 'Explicit physical right alignment remains explicit.');
      expect(amitarResolveTextAlignment('left', 'rtl', 'متن فارسی'), 'right', reason: 'Legacy left defaults become the RTL start edge.');
    });

    test('element visibility is persisted and old projects default to visible', () {
      final SlideElement hidden = const SlideElement(
        id: 'hidden-object', type: 'shape', x: 20, y: 30, width: 100, height: 80, visible: false,
      );
      expect(SlideElement.fromJson(hidden.toJson()).visible, isFalse);
      final Map<String, Object?> legacy = <String, Object?>{
        'id': 'legacy-visible', 'type': 'text', 'x': 0, 'y': 0, 'width': 100, 'height': 50,
      };
      expect(SlideElement.fromJson(legacy).visible, isTrue);
    });

    test('object animation duration defaults to three seconds and preserves custom millisecond values', () {
      final SlideElement defaultElement = SlideElement.fromJson(<String, Object?>{
        'id': 'duration-default', 'type': 'text', 'x': 0, 'y': 0, 'width': 100, 'height': 50, 'animation': 'fade',
      });
      expect(defaultElement.animationDuration, 3.0);

      const SlideElement original = SlideElement(
        id: 'duration-source', type: 'shape', x: 0, y: 0, width: 100, height: 80, animation: 'fade',
      );
      final SlideElement adjusted = original.copyWith(animationDuration: 2.74);
      expect(adjusted.animationDuration, 2.74);
      expect(SlideElement.fromJson(adjusted.toJson()).animationDuration, 2.74);
      expect(original.copyWith(animationDuration: 0.1).animationDuration, 0.1);
      expect(original.copyWith(animationDuration: 0.0).animationDuration, 0.0);
      expect(original.copyWith(animationDuration: 8.25).animationDuration, 8.25);
      expect(original.copyWith(animationDuration: 12.375).animationDuration, 12.375);
      expect(amitarAnimationDurationPresets, hasLength(33));
      expect(amitarAnimationDurationPresets.first, 0.0);
      expect(amitarAnimationDurationPresets.last, 8.0);
      for (int index = 1; index < amitarAnimationDurationPresets.length; index++) {
        expect(amitarAnimationDurationPresets[index] - amitarAnimationDurationPresets[index - 1], 0.25);
      }
    });


    test('new vector shape IDs and structural card layouts survive project JSON round-trip', () {
      const List<String> shapes = <String>[
        'rightTriangle', 'isoscelesTriangle', 'donut', 'pieWedge', 'shield',
        'notchedRectangle', 'leftChevron', 'stripedRightArrow', 'wedgeEllipseCallout', 'arcDown',
      ];
      const List<String> cardStyles = <String>[
        'plainCard', 'roundedCard', 'letterCard', 'scrollCard', 'titleCard',
        'sidebarCard', 'twoColumnCard', 'twoRowCard', 'newspaperCard', 'ticketCard',
        'tabbedCard', 'foldedCard', 'frameCard', 'quoteLargeCard', 'timelineRailCard',
        'statsGridCard', 'mediaCard', 'noteCard', 'checklistCard', 'bannerCard',
      ];
      final List<SlideElement> elements = <SlideElement>[
        for (final String shape in shapes)
          SlideElement(id: 'shape-$shape', type: 'shape', x: 10, y: 10, width: 80, height: 60, shape: shape),
        for (final String style in cardStyles)
          SlideElement(id: 'card-$style', type: 'card', x: 10, y: 10, width: 80, height: 60, shape: style),
      ];
      final PresentationDocument original = PresentationDocument(
        id: 'catalog-round-trip', title: 'Catalog', width: 1280, height: 720,
        slides: <SlideModel>[SlideModel(id: 'catalog-slide', title: 'Catalog', background: '#FFFFFF', elements: elements)],
      );
      final PresentationDocument restored = PresentationDocument.fromJson(original.toJson());
      final List<SlideElement> restoredElements = restored.slides.single.elements;
      expect(restoredElements.map((SlideElement element) => element.shape).toList(), <String>[...shapes, ...cardStyles]);
    });

    test('all supported slide transitions and element animations survive model parsing', () {
      const List<String> transitions = <String>[
        'none', 'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal',
        'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide', 'drop', 'swirl',
      ];
      const List<String> animations = <String>[
        'none', 'fade', 'slide', 'pulse', 'rotate', 'bounce', 'zoom', 'blur', 'drop',
        'wipe', 'glow', 'float', 'elastic', 'typewriter', 'swing', 'flip', 'pop',
        'stretch', 'reveal', 'drift', 'wave',
      ];
      for (final String transition in transitions) {
        final SlideModel slide = SlideModel.fromJson(<String, Object?>{
          'id': 'transition-$transition',
          'title': 'Transition $transition',
          'background': '#FFFFFF',
          'transition': transition,
          'elements': <Object?>[],
        });
        expect(slide.transition, transition, reason: 'Transition $transition should be supported.');
      }
      for (final String animation in animations) {
        final SlideElement element = SlideElement.fromJson(<String, Object?>{
          'id': 'animation-$animation',
          'type': 'text',
          'x': 10,
          'y': 10,
          'width': 200,
          'height': 60,
          'animation': animation,
        });
        expect(element.animation, animation, reason: 'Element animation $animation should be supported.');
      }
    });

    test('unknown format is rejected', () {
      expect(() => PresentationDocument.fromJson(<String, Object?>{'format':'other','slides':<Object?>[]}), throwsFormatException);
    });

    test('an imported deck always retains at least one visible slide', () {
      final Map<String, Object?> source = PresentationDocument.starter().toJson();
      source['slides'] = (source['slides'] as List<Object?>).map((Object? value) {
        final Map<String, Object?> slide = Map<String, Object?>.from(value! as Map);
        slide['hidden'] = true;
        return slide;
      }).toList();
      final PresentationDocument imported = PresentationDocument.fromJson(source);
      expect(imported.slides.any((SlideModel slide) => !slide.hidden), isTrue);
    });

    test('project parsing clamps untrusted values and sanitizes colors and enums', () {
      final Map<String, Object?> source = <String, Object?>{
        'format': 'amitar-slides',
        'formatVersion': 1,
        'title': '<script>unsafe</script>',
        'paletteId': 'not-a-palette',
        'width': double.infinity,
        'height': -500,
        'locale': 'xx',
        'slides': <Object?>[
          <String, Object?>{
            'id': 'slide-unsafe',
            'background': 'red; background:url(javascript:alert(1))',
            'transition': 'execute-script',
            'elements': <Object?>[
              <String, Object?>{
                'id': 'same-id',
                'type': 'script',
                'x': double.nan,
                'y': -90000,
                'width': -1,
                'height': 999999,
                'fill': 'url(javascript:alert(1))',
                'textColor': '#112233',
                'alignment': 'script',
                'direction': 'script',
                'animation': 'execute-script',
                'text': 'safe text',
              },
              <String, Object?>{'id': 'same-id', 'type': 'text', 'text': 'second'},
            ],
          },
        ],
      };

      final PresentationDocument document = PresentationDocument.fromJson(source);
      final SlideModel slide = document.slides.single;
      expect(document.paletteId, 'aurora');
      expect(document.locale, 'fa');
      expect(document.width, 1600);
      expect(document.height, 900);
      expect(slide.background, '#F7F9FF');
      expect(slide.transition, 'fade');
      expect(slide.elements.first.type, 'text');
      expect(slide.elements.first.fill, '#FFFFFF');
      expect(slide.elements.first.animation, 'none');
      expect(slide.elements.first.width, 24);
      expect(slide.elements.map((SlideElement e) => e.id).toSet(), hasLength(2));
    });

    test('oversized project structures are rejected instead of silently truncated', () {
      final List<Object?> tooManySlides = List<Object?>.generate(501, (int index) => <String, Object?>{
        'id': 's$index', 'title': 'Slide', 'background': '#FFFFFF', 'elements': <Object?>[],
      });
      expect(
        () => PresentationDocument.fromJson(<String, Object?>{'format': 'amitar-slides', 'slides': tooManySlides}),
        throwsFormatException,
      );
    });


    test('all bundled vector shape identifiers survive safe project parsing', () {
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
      for (final String shape in shapes) {
        final SlideElement element = SlideElement.fromJson(<String, Object?>{
          'id': 'shape-$shape',
          'type': 'shape',
          'shape': shape,
          'width': 140,
          'height': 100,
        });
        expect(element.shape, shape, reason: 'Shape $shape should remain supported.');
      }
    });

    test('new document palette identifiers survive project JSON round-trip', () {
      final Map<String, Object?> json = PresentationDocument.starter().toJson();
      json['paletteId'] = 'teal';
      final PresentationDocument restored = PresentationDocument.fromJson(json);
      expect(restored.paletteId, 'teal');
      json['paletteId'] = 'amber';
      expect(PresentationDocument.fromJson(json).paletteId, 'amber');
    });

    test('extreme custom slide aspect ratios normalize to the standard widescreen ratio', () {
      final Map<String, Object?> source = PresentationDocument.starter().toJson();
      source['width'] = 10000;
      source['height'] = 160;
      final PresentationDocument document = PresentationDocument.fromJson(source);
      expect(document.width, 1600);
      expect(document.height, 900);
    });

    test('all 172 manifest template variants create populated slides with unique element IDs', () async {
      final Set<String> supportedShapes = <String>{'rectangle', 'roundedRectangle', 'circle', 'ellipse', 'triangle', 'diamond', 'pentagon', 'hexagon', 'heptagon', 'octagon', 'decagon', 'dodecagon', 'star4', 'star', 'star6', 'star8', 'star12', 'star16', 'heart', 'teardrop', 'arrow', 'leftArrow', 'upArrow', 'downArrow', 'leftRightArrow', 'upDownArrow', 'quadArrow', 'bentArrow', 'uTurnArrow', 'chevron', 'speechBubble', 'callout', 'cloud', 'cloudCallout', 'parallelogram', 'trapezoid', 'cross', 'plus', 'rightAngle', 'line', 'cube', 'cylinder', 'can', 'wave', 'doubleWave', 'arc', 'leftBrace', 'rightBrace', 'leftBracket', 'rightBracket'};
      final List<TemplateDefinition> templates = await _loadTemplateCatalog();
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      expect(templates, hasLength(172));
      for (final TemplateDefinition template in templates) {
        final List<TemplateSlideOutline> sourceOutline = outlines[template.familyId]!;
        final SlideModel faSlide = template.createSlideFromOutlines('check-${template.id}', 0, isPersian: true, outline: sourceOutline.first);
        final SlideModel enSlide = template.createSlideFromOutlines('check-en-${template.id}', 0, isPersian: false, outline: sourceOutline.first);
        expect(faSlide.elements.length, greaterThanOrEqualTo(5), reason: '${template.id} should create useful content.');
        expect(enSlide.elements.length, greaterThanOrEqualTo(5), reason: '${template.id} should create useful English content.');
        expect(faSlide.elements.map((SlideElement e) => e.id).toSet(), hasLength(faSlide.elements.length), reason: '${template.id} contains duplicate Persian element IDs.');
        expect(enSlide.elements.map((SlideElement e) => e.id).toSet(), hasLength(enSlide.elements.length), reason: '${template.id} contains duplicate English element IDs.');
        for (final SlideElement element in <SlideElement>[...faSlide.elements, ...enSlide.elements].where((SlideElement item) => item.type == 'shape')) {
          expect(supportedShapes, contains(element.shape), reason: '${template.id} generated unsupported shape ${element.shape}.');
        }
        expect(faSlide.background, matches(RegExp(r'^#[0-9A-F]{6}([0-9A-F]{2})?$')));
      }
    });

    test('duplicated slides receive fresh slide and element identifiers', () {
      final SlideModel source = PresentationDocument.starter().slides.first;
      final SlideModel duplicate = source.duplicate('slide-copy-test');
      final Set<String> sourceIds = source.elements.map((SlideElement e) => e.id).toSet();
      final Set<String> duplicateIds = duplicate.elements.map((SlideElement e) => e.id).toSet();
      expect(duplicate.id, isNot(source.id));
      expect(duplicateIds, hasLength(duplicate.elements.length));
      expect(sourceIds.intersection(duplicateIds), isEmpty);
      expect(duplicate.elements.every((SlideElement e) => e.id.startsWith('slide-copy-test-element-')), isTrue);
    });

    test('HTML export resolves automatic text direction and scales fonts with the slide', () {
      final PresentationDocument document = PresentationDocument.starter();
      document.slides.first.elements.add(const SlideElement(
        id: 'test-ltr', type: 'text', x: 100, y: 700, width: 600, height: 70,
        text: 'A clear English heading', fontSize: 34, direction: 'auto',
      ));
      document.slides.first.elements.add(const SlideElement(
        id: 'test-rtl', type: 'text', x: 100, y: 780, width: 600, height: 70,
        text: 'عنوان فارسی', fontSize: 34, direction: 'auto',
      ));
      final String html = HtmlExportService().build(document);
      expect(html, contains('dir="ltr"'));
      expect(html, contains('dir="rtl"'));
      expect(html, contains('cqw'));
      expect(html, contains('container-type:inline-size'));
    });

    test('element copyWith preserves untouched values', () {
      const SlideElement element = SlideElement(id:'one',type:'text',x:10,y:20,width:300,height:80,text:'Hello',fontSize:24,bold:true);
      final SlideElement changed = element.copyWith(x: 44);
      expect(changed.id, 'one');
      expect(changed.x, 44);
      expect(changed.text, 'Hello');
      expect(changed.bold, isTrue);

      final SlideElement rekeyed = element.copyWith(id: 'one-copy', y: 88);
      expect(rekeyed.id, 'one-copy');
      expect(rekeyed.x, element.x);
      expect(rekeyed.y, 88);
      expect(rekeyed.text, element.text);
      expect(rekeyed.bold, element.bold);
    });
  });

  test('the built-in welcome deck describes the current ribbon, canvas toolbar, and side inspector', () {
    final PresentationDocument starter = PresentationDocument.starter(isPersian: true);
    String elementText(String slideId, String elementId) => starter.slides
        .singleWhere((SlideModel slide) => slide.id == slideId)
        .elements
        .singleWhere((SlideElement element) => element.id == elementId)
        .text;

    expect(elementText('welcome-workspace', 'workspace-subtitle'), contains('جمع یا باز کنید'));
    expect(elementText('welcome-workspace', 'workspace-footer'), contains('نوار زبانه‌ها'));
    expect(elementText('welcome-canvas', 'canvas-note'), contains('نوار ابزار بوم'));
    expect(elementText('welcome-layers', 'layers-subtitle'), contains('کنار بوم'));
    expect(elementText('welcome-layers', 'layers-footer'), contains('بدون انتخاب عنصر'));
    expect(elementText('welcome-themes', 'themes-action'), contains('صفحهٔ آکریلیک مستقل'));
    expect(elementText('welcome-platform', 'platform-os'), contains('Android، Windows و Web'));
  });

  test('the built-in welcome deck numbers every slide in its footer', () {
    final PresentationDocument starter = PresentationDocument.starter(isPersian: true);
    expect(starter.slides, isNotEmpty);
    for (int index = 0; index < starter.slides.length; index++) {
      final List<SlideElement> numbers = starter.slides[index].elements
          .where((SlideElement element) => element.id.endsWith('-page-number'))
          .toList();
      expect(numbers, hasLength(1), reason: 'starter slide ${index + 1}');
      expect(numbers.single.locked, isTrue);
    }
  });

}
