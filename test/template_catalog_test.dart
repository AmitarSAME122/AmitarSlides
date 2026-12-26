import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:amitar_slides/amitar_slides.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Set<String> subjectFamilyIds = <String>{
    'education_learning', 'technology_innovation', 'administration_management',
    'finance_management', 'accounting_audit', 'marketing_brand', 'sales_growth',
    'human_resources', 'project_management', 'operations_process',
    'strategy_leadership', 'entrepreneurship_startups', 'economics_trade',
    'banking_investment', 'healthcare_public_health', 'medicine_clinical_research',
    'science_research', 'engineering_manufacturing', 'civil_construction',
    'architecture_urban', 'energy_utilities', 'environment_sustainability',
    'agriculture_food', 'logistics_supply_chain', 'transport_mobility',
    'software_engineering', 'ai_data_science', 'cybersecurity_privacy',
    'cloud_infrastructure', 'network_telecom', 'product_design_ux',
    'media_communications', 'journalism_publishing', 'law_compliance',
    'public_admin_policy', 'real_estate_facilities', 'hospitality_tourism',
    'retail_ecommerce', 'customer_experience', 'nonprofit_social_impact',
    'arts_culture', 'sports_performance', 'events_production',
  };

  group('AmitarSlides subject-family catalogue', () {
    test('application startup loads the complete gallery and branded intro deck', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController controller = await AppController.create();
      addTearDown(controller.dispose);

      expect(controller.templates, hasLength(176));
      expect(controller.templates.map((TemplateDefinition item) => item.familyId).toSet(), hasLength(44));
      expect(controller.templateOutlines, hasLength(44));
      expect(controller.lastErrorDetails, isNull);
      expect(controller.document.slides, hasLength(20));
      expect(controller.document.slides.first.templateId, contains('amitar_slides_intro'));
      expect(controller.document.slides.last.title, isNotEmpty);
    });
    test('migrates an untouched generic autosave to the branded introduction deck', () async {
      final PresentationDocument generic = PresentationDocument.starter(isPersian: true);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'amitar.autosave': jsonEncode(generic.toJson()),
        'amitar.locale': 'fa',
      });
      final AppController controller = await AppController.create();
      addTearDown(controller.dispose);

      expect(controller.document.slides, hasLength(20));
      expect(controller.document.title, contains('AmitarSlides'));
      expect(controller.document.slides.first.templateId, contains('amitar_slides_intro'));
    });

    test('canonical Dart templates are rooted in assets/template', () {
      final Directory templateRoot = Directory('assets/template');
      final Directory familyRoot = Directory('assets/template/lib/families');
      expect(templateRoot.existsSync(), isTrue);
      expect(familyRoot.existsSync(), isTrue);
      expect(File('assets/template/lib/template_registry.dart').existsSync(), isTrue);
      expect(File('assets/template/lib/template_family_builder.dart').existsSync(), isTrue);
      // The public app library resolves a supported local Dart package URI.
      // Its authored source remains inside assets/template, not app lib/.
      expect(File('lib/amitar_slides.dart').existsSync(), isTrue);
      expect(File('assets/template/lib/families/family_catalog.dart').existsSync(), isTrue);
      expect(File('lib/native_template_registry.g.dart').existsSync(), isFalse);
      expect(Directory('lib/assets/template').existsSync(), isFalse);
      expect(Directory('tool').existsSync(), isFalse, reason: 'No auxiliary generator or verification scripts ship with the project.');

      final Set<String> coreDocumentationFiles = Directory('docs').listSync().whereType<File>()
        .where((File file) => file.path.endsWith('.md'))
        .map((File file) => file.uri.pathSegments.last)
        .toSet();
      expect(coreDocumentationFiles, <String>{
        'USER_GUIDE.fa.md', 'USER_GUIDE.md',
        'TEMPLATE_CATALOG.fa.md', 'TEMPLATE_CATALOG.md',
        'ARCHITECTURE.fa.md', 'ARCHITECTURE.md',
        'EXPORTS_AND_RELEASE.fa.md', 'EXPORTS_AND_RELEASE.md',
      });
      expect(File('README.fa.md').existsSync(), isTrue);
      expect(File('README.md').existsSync(), isTrue);

      expect(File('assets/template/pubspec.yaml').readAsStringSync(), contains('name: amitar_template_core'));
      expect(File('assets/template/pubspec.yaml').readAsStringSync(), contains('version: 1.0.0'));
      expect(Directory('assets/template/families').existsSync(), isFalse);
      expect(File('assets/template/template_registry.dart').existsSync(), isFalse);
      expect(File('pubspec.yaml').readAsStringSync(), contains('version: 1.0.0'));
      expect(File('pubspec.yaml').readAsStringSync(), contains('path: assets/template'));

      final String appSource = File('lib/amitar_slides.dart').readAsStringSync();
      expect(appSource, contains("import 'package:amitar_template_core/template_registry.dart' as native_templates;"));
      expect(appSource, contains("part 'tools/data_tools.dart';"));
      expect(appSource, contains("package:amitar_template_core/template_registry.dart"));
      final String registry = File('assets/template/lib/template_registry.dart').readAsStringSync();
      expect(registry, contains('nativeTemplateFamilySpecs'));
      expect(registry, contains('nativeTemplateVariantCount'));
      expect(registry, contains('buildNativeTemplateBundles'));
      expect(registry, contains('buildNativeRecoveryLayouts'));
      expect(registry, isNot(contains('Regenerate with:')));

      final String builder = File('assets/template/lib/template_family_builder.dart').readAsStringSync();
      expect(builder, contains('final int visualProfile = _familyVisualProfile(familyGroupId);'));
      expect(builder, contains('double lineHeight = 1.45'),
        reason: 'Template text-layout helpers must accept explicit line-height values.');
      expect(builder, isNot(contains('_contentSetForSlide')));
      expect(appSource, isNot(contains('allowImplicitScrolling:')),
        reason: 'InteractiveViewer must not receive unsupported named parameters.');
      expect(appSource, isNot(contains('renderHtmlPresentationToPdf(')),
        reason: 'The shared app library must not statically reference the IO-only HTML-to-PDF bridge on Web.');

      final List<File> familyFiles = familyRoot.listSync().whereType<File>().where((File file) =>
        file.path.endsWith('.dart') &&
        file.uri.pathSegments.last.startsWith('family_') &&
        file.uri.pathSegments.last != 'family_catalog.dart').toList();
      expect(familyFiles, hasLength(44));
      final String templateFiles = <String>[
        for (final File file in templateRoot.listSync(recursive: true).whereType<File>()) file.path,
      ].join('\n').toLowerCase();
      expect(templateFiles, isNot(contains('.html')));
      expect(templateFiles, isNot(contains('reference_sources')));
    });

    test('registers 43 broad subject categories plus the product introduction', () async {
      final List<TemplateDefinition> templates = await loadNativeTemplateCatalog();
      final Map<String, List<TemplateDefinition>> grouped = <String, List<TemplateDefinition>>{};
      expect(templates, hasLength(176));
      for (final TemplateDefinition template in templates) {
        grouped.putIfAbsent(template.familyId, () => <TemplateDefinition>[]).add(template);
        expect(template.languageCode, anyOf('fa', 'en'), reason: template.id);
        expect(template.variant, anyOf('light', 'dark'), reason: template.id);
        expect(template.categoryFa.trim(), isNotEmpty, reason: template.id);
        expect(template.categoryEn.trim(), isNotEmpty, reason: template.id);
        expect(template.descriptionFa.trim(), isNotEmpty, reason: template.id);
        expect(template.descriptionEn.trim(), isNotEmpty, reason: template.id);
        expect(template.directionFa, 'rtl', reason: template.id);
        expect(template.directionEn, 'ltr', reason: template.id);
        expect(template.measuredLayouts, hasLength(20), reason: template.id);
      }
      expect(grouped, hasLength(44));
      expect(grouped.keys.toSet().intersection(subjectFamilyIds), subjectFamilyIds);
      expect(grouped.values.map((List<TemplateDefinition> values) => values.first.categoryFa).toSet(), hasLength(44));
      expect(grouped.values.map((List<TemplateDefinition> values) => values.first.categoryEn).toSet(), hasLength(44));
      final Set<Object?> visualSystems = templates.map((TemplateDefinition item) => item.familyVisualStyle['familyGroupId']).toSet();
      expect(visualSystems, <Object?>{
        'learning_knowledge', 'business_organizations', 'public_law_health_social',
        'science_engineering_built', 'technology_digital_communications',
        'mobility_commerce_services', 'culture_performance', 'presentation_software',
      });
      final Set<Object?> profileIds = grouped.values.map((List<TemplateDefinition> entries) =>
        entries.first.familyVisualStyle['visualProfile']).toSet();
      expect(profileIds.length, greaterThanOrEqualTo(5), reason: 'Subject families need more than color-only visual differentiation.');
      for (final MapEntry<String, List<TemplateDefinition>> entry in grouped.entries) {
        final TemplateDefinition sample = entry.value.firstWhere((TemplateDefinition item) => item.languageCode == 'fa' && item.variant == 'dark');
        final List<Map<String, Object?>> visuals = (sample.measuredLayouts[1]['visuals'] as List).cast<Map<String, Object?>>();
        expect(visuals.any((Map<String, Object?> item) => (item['suffix'] as String? ?? '').startsWith('family-')),
          isTrue, reason: '${entry.key} is missing its subject-family vector motif.');
      }
      expect(grouped.keys, contains('amitar_slides_intro'));
      expect(grouped.keys, isNot(contains('wdr_measurement_db_ev')));
      expect(grouped.keys, isNot(contains('ik_levels_comparison')));
      expect(grouped.keys, isNot(contains('ip65_ip66_ip67_comparison')));
      for (final MapEntry<String, List<TemplateDefinition>> entry in grouped.entries) {
        expect(entry.value, hasLength(4), reason: entry.key);
        expect(
          entry.value.map((TemplateDefinition item) => '${item.languageCode}-${item.variant}').toSet(),
          <String>{'fa-light', 'fa-dark', 'en-light', 'en-dark'},
          reason: entry.key,
        );
        expect(entry.value.map((TemplateDefinition item) => item.id).toSet(), hasLength(4));
        expect(entry.value.map((TemplateDefinition item) => item.categoryEn).toSet(), hasLength(1));
        expect(entry.value.map((TemplateDefinition item) => item.categoryFa).toSet(), hasLength(1));
      }
    });

    test('every family has twenty bilingual, topic-specific slide outlines', () async {
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      expect(outlines, hasLength(44));
      for (final MapEntry<String, List<TemplateSlideOutline>> entry in outlines.entries) {
        expect(entry.value, hasLength(20), reason: entry.key);
        expect(entry.value.map((TemplateSlideOutline slide) => slide.index),
          List<int>.generate(20, (int i) => i + 1), reason: entry.key);
        expect(entry.value.map((TemplateSlideOutline slide) => slide.titleFa).toSet(), hasLength(20), reason: entry.key);
        expect(entry.value.map((TemplateSlideOutline slide) => slide.titleEn).toSet(), hasLength(20), reason: entry.key);
        expect(entry.value.map((TemplateSlideOutline slide) => slide.focusFa).toSet(), hasLength(20), reason: entry.key);
        expect(entry.value.map((TemplateSlideOutline slide) => slide.focusEn).toSet(), hasLength(20), reason: entry.key);
        for (final TemplateSlideOutline slide in entry.value) {
          expect(slide.titleFa, isNotEmpty);
          expect(slide.titleEn, isNotEmpty);
          expect(slide.purposeFa, isNotEmpty);
          expect(slide.purposeEn, isNotEmpty);
          expect(slide.pointsFa, hasLength(3));
          expect(slide.pointsEn, hasLength(3));
          expect(slide.detailsFa, hasLength(3));
          expect(slide.detailsEn, hasLength(3));
          expect(slide.speakerNoteFa, isNotEmpty);
          expect(slide.speakerNoteEn, isNotEmpty);
        }
      }
      expect(outlines['education_learning']!.first.titleFa, contains('آموزش'));
      expect(outlines['finance_management']!.map((TemplateSlideOutline s) =>
        '${s.titleEn} ${s.pointsEn.join(' ')}').join(' '), contains('budget'));
      expect(outlines['software_engineering']!.map((TemplateSlideOutline s) =>
        '${s.titleEn} ${s.pointsEn.join(' ')}').join(' '), contains('software'));
      final List<TemplateSlideOutline> intro = outlines['amitar_slides_intro']!;
      expect(intro.first.titleEn, contains('AmitarSlides'));
      expect(intro, hasLength(20));
      expect(intro.first.purposeFa, contains('محیط Flutter'));
      expect(intro[4].pointsEn, contains('SlideModel'));
      expect(intro[5].pointsFa, contains('۴۳ دستهٔ موضوعی'));
      expect(intro[10].purposeFa, contains('جهت و تراز'));
      expect(intro[15].purposeEn, contains('static presentation'));
      expect(intro[16].detailsEn[1], contains('Native hosts use HTML-to-PDF'));
      expect(intro.last.titleFa, contains('بسازید'));
      expect(intro.map((TemplateSlideOutline slide) => slide.speakerNoteFa).toSet(), hasLength(20));
    });

    test('every family can be previewed and applied through the editor gallery path', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController controller = await AppController.create();
      addTearDown(controller.dispose);

      final List<TemplateDefinition> faDarkFamilies = controller.templates
          .where((TemplateDefinition item) => item.languageCode == 'fa' && item.variant == 'dark')
          .toList(growable: false);
      expect(faDarkFamilies, hasLength(44));
      for (final TemplateDefinition template in faDarkFamilies) {
        final SlideModel preview = controller.createTemplatePreview(template, isPersian: true);
        expect(preview.templateId, template.id, reason: template.familyId);
        expect(preview.elements, isNotEmpty, reason: template.familyId);
        expect(preview.title, isNotEmpty, reason: template.familyId);
      }

      final TemplateDefinition finance = faDarkFamilies.singleWhere(
        (TemplateDefinition item) => item.familyId == 'finance_management',
      );
      await controller.applyTemplateDeck(finance, isPersian: true);
      expect(controller.document.slides, hasLength(20));
      expect(controller.document.slides.first.templateId, finance.id);
      expect(controller.document.slides.any((SlideModel slide) => slide.elements.any((SlideElement item) => item.type == 'chart' && item.shape == 'column')), isTrue);
      expect(controller.document.slides.any((SlideModel slide) => slide.elements.any((SlideElement item) => item.type == 'table')), isTrue);
      expect(controller.document.slides.any((SlideModel slide) => slide.elements.any((SlideElement item) => item.type == 'chart' && item.shape == 'line')), isTrue);

      // Inserted objects must remain native, selectable, and data-editable.
      controller.addChartElement('bar');
      final SlideElement chart = controller.selectedElement!;
      expect(chart.type, 'chart');
      final int originalChartRows = chart.text.trim().split('\n').length;
      controller.addChartDataPoint();
      expect(controller.selectedElement!.text.trim().split('\n').length, originalChartRows + 1);

      controller.addTableElement();
      final SlideElement table = controller.selectedElement!;
      expect(table.type, 'table');
      final int originalTableRows = table.text.trim().split('\n').length;
      controller.addTableRow();
      expect(controller.selectedElement!.text.trim().split('\n').length, originalTableRows + 1);
    });

    test('each family uses twenty distinct compositions, data objects, and transitions', () async {
      final List<TemplateDefinition> templates = await loadNativeTemplateCatalog();
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      final List<String> familyIds = templates.map((TemplateDefinition item) => item.familyId).toSet().toList();
      expect(familyIds, hasLength(44));
      final Set<String> sequenceSignatures = <String>{};
      final Set<String> layoutSequenceSignatures = <String>{};
      final Set<int> familyCompositionProfiles = <int>{};
      final Set<String> chartFrames = <String>{};
      final Set<String> tableFrames = <String>{};
      for (final String familyId in familyIds) {
        final List<TemplateSlideOutline> familyOutline = outlines[familyId]!;
        sequenceSignatures.add(familyOutline.map((TemplateSlideOutline slide) => slide.role).join('|'));
        final TemplateDefinition sample = templates.singleWhere((TemplateDefinition item) =>
          item.familyId == familyId && item.languageCode == 'fa' && item.variant == 'dark');
        layoutSequenceSignatures.add(sample.measuredLayouts.map((Map<String, Object?> slide) => slide['layoutType']).join('|'));
        familyCompositionProfiles.add((sample.measuredLayouts.first['familyCompositionProfile'] as num).toInt());
      }
      expect(sequenceSignatures, hasLength(44), reason: 'Every subject family must have its own presentation sequence.');
      expect(layoutSequenceSignatures, hasLength(44), reason: 'Each family must order its visual compositions independently.');
      expect(familyCompositionProfiles, hasLength(44), reason: 'Each family must own a unique proportional composition profile.');

      for (final String familyId in familyIds) {
        final TemplateDefinition template = templates.singleWhere((TemplateDefinition item) =>
          item.familyId == familyId && item.languageCode == 'fa' && item.variant == 'dark');
        final List<Map<String, Object?>> layouts = template.measuredLayouts;
        expect(layouts.map((Map<String, Object?> item) => item['layoutType']).toSet(), hasLength(20), reason: familyId);
        expect(layouts.map((Map<String, Object?> item) => item['transition']).toSet(), hasLength(20), reason: familyId);
        expect(layouts.every((Map<String, Object?> item) => item['slide'] is Map && item['visuals'] is List), isTrue, reason: familyId);
        expect(layouts.map((Map<String, Object?> item) => item['dataPresentation']).toSet().containsAll(<String>{'chart', 'table', 'graph'}), isTrue, reason: familyId);
        expect(layouts.any((Map<String, Object?> item) => item['dataPresentation'] == 'chart'), isTrue, reason: familyId);
        expect(layouts.any((Map<String, Object?> item) => item['dataPresentation'] == 'table'), isTrue, reason: familyId);
        expect(layouts.any((Map<String, Object?> item) => item['dataPresentation'] == 'graph'), isTrue, reason: familyId);
        expect(layouts.map((Map<String, Object?> item) => (item['cards'] as List).length).toSet().length, greaterThan(1), reason: familyId);

        // Decorative labels may overlap a card surface only when explicitly
        // marked (e.g. a quote glyph). They must never obscure the index/title/
        // body text or the slide title/purpose.
        bool overlaps(Map a, Map b) {
          final double ax = (a['x'] as num?)?.toDouble() ?? 0;
          final double ay = (a['y'] as num?)?.toDouble() ?? 0;
          final double aw = (a['w'] as num?)?.toDouble() ?? 0;
          final double ah = (a['h'] as num?)?.toDouble() ?? 0;
          final double bx = (b['x'] as num?)?.toDouble() ?? 0;
          final double by = (b['y'] as num?)?.toDouble() ?? 0;
          final double bw = (b['w'] as num?)?.toDouble() ?? 0;
          final double bh = (b['h'] as num?)?.toDouble() ?? 0;
          return math.min(ax + aw, bx + bw) - math.max(ax, bx) > 1 &&
              math.min(ay + ah, by + bh) - math.max(ay, by) > 1;
        }
        for (final Map<String, Object?> layout in layouts) {
          final List<Object?> cards = (layout['cards'] as List).cast<Object?>();
          final List<Object?> labels = (layout['labels'] as List? ?? const <Object?>[]).cast<Object?>();
          for (final Object? label in labels) {
            if (label is! Map || label['style'] is! Map) continue;
            final Map style = label['style'] as Map;
            for (final Object? card in cards) {
              if (card is! Map || card['card'] is! Map) continue;
              final Map frame = card['card'] as Map;
              final bool surfaceOverlap = overlaps(style, frame);
              expect(surfaceOverlap && label['allowCardOverlap'] != true, isFalse,
                reason: '$familyId/${layout['layoutType']}: decorative label overlaps a card surface.');
              if (surfaceOverlap && label['allowCardOverlap'] == true) {
                for (final String childKey in <String>['index', 'title', 'body']) {
                  final Object? child = card[childKey];
                  if (child is Map) {
                    expect(overlaps(style, child), isFalse,
                      reason: '$familyId/${layout['layoutType']}: allowed decorative labels must not cover $childKey copy.');
                  }
                }
              }
            }
          }
        }
        final Map<String, Object?> graphLayout = layouts.singleWhere(
          (Map<String, Object?> item) => item['layoutType'] == 'performance-line-graph',
        );
        expect(graphLayout['cards'], hasLength(2), reason: '$familyId graph slide must use its supporting side rail, not leave a blank panel.');
        final Map<String, Object?> chapterLayout = layouts.singleWhere(
          (Map<String, Object?> item) => item['layoutType'] == 'chapter-divider',
        );
        expect(chapterLayout['cards'], hasLength(2), reason: '$familyId chapter divider must contain two editorial cards.');

        final PresentationDocument deck = template.createDeck(
          'family-$familyId', isPersian: true, outline: outlines[familyId]!,
        );
        expect(deck.slides, hasLength(20), reason: familyId);
        expect(deck.slides.first.title, outlines[familyId]!.first.titleFa, reason: familyId);
        expect(deck.slides.last.title, outlines[familyId]!.last.titleFa, reason: familyId);
        final SlideModel chapterSlide = deck.slides.singleWhere((SlideModel slide) =>
          slide.elements.any((SlideElement element) => element.id.contains('chapter-band')));
        expect(chapterSlide.elements.where((SlideElement element) =>
          element.id.contains('-native-layout-card-') && element.id.endsWith('-surface')), hasLength(2),
          reason: '$familyId chapter divider must render both independent card surfaces into the actual slide.');
        expect(deck.slides.any((SlideModel slide) => slide.elements.any((SlideElement e) => e.type == 'chart' && e.shape == 'column')), isTrue, reason: '$familyId chart');
        expect(deck.slides.any((SlideModel slide) => slide.elements.any((SlideElement e) => e.type == 'table')), isTrue, reason: '$familyId table');
        expect(deck.slides.any((SlideModel slide) => slide.elements.any((SlideElement e) => e.type == 'chart' && e.shape == 'line')), isTrue, reason: '$familyId graph');
        final SlideElement deckChart = deck.slides.expand((SlideModel slide) => slide.elements)
          .singleWhere((SlideElement element) => element.type == 'chart' && element.shape == 'column');
        final SlideElement deckTable = deck.slides.expand((SlideModel slide) => slide.elements)
          .singleWhere((SlideElement element) => element.type == 'table');
        expect(deckChart.x, greaterThanOrEqualTo(0), reason: '$familyId chart left edge');
        expect(deckChart.y, greaterThanOrEqualTo(0), reason: '$familyId chart top edge');
        expect(deckChart.x + deckChart.width, lessThanOrEqualTo(deck.width + 1), reason: '$familyId chart right edge');
        expect(deckChart.y + deckChart.height, lessThanOrEqualTo(deck.height + 1), reason: '$familyId chart bottom edge');
        expect(deckTable.x, greaterThanOrEqualTo(0), reason: '$familyId table left edge');
        expect(deckTable.y, greaterThanOrEqualTo(0), reason: '$familyId table top edge');
        expect(deckTable.x + deckTable.width, lessThanOrEqualTo(deck.width + 1), reason: '$familyId table right edge');
        expect(deckTable.y + deckTable.height, lessThanOrEqualTo(deck.height + 1), reason: '$familyId table bottom edge');
        chartFrames.add('${deckChart.x.round()}|${deckChart.y.round()}|${deckChart.width.round()}|${deckChart.height.round()}');
        tableFrames.add('${deckTable.x.round()}|${deckTable.y.round()}|${deckTable.width.round()}|${deckTable.height.round()}');
        expect(deck.slides.length, 20, reason: '$familyId action plan');
        expect(deck.slides.every((SlideModel slide) => slide.transition != 'none' && slide.transitionDuration > 0), isTrue, reason: familyId);
        expect(deck.slides.expand((SlideModel slide) => slide.elements).every((SlideElement element) =>
          element.id.isNotEmpty && element.width > 0 && element.height > 0 &&
          element.x.isFinite && element.y.isFinite &&
          element.animation != 'none' && element.animationDuration > 0), isTrue, reason: '$familyId animated editable objects');
      }
      expect(chartFrames.length, greaterThanOrEqualTo(5), reason: 'Charts must follow distinct family composition profiles.');
      expect(tableFrames.length, greaterThanOrEqualTo(5), reason: 'Tables must follow distinct family composition profiles.');
    });

    test('RTL and LTR preserve mirrored reading order and localized content', () async {
      final List<TemplateDefinition> templates = await loadNativeTemplateCatalog();
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      for (final String familyId in <String>{'education_learning', 'finance_management', 'technology_innovation', 'amitar_slides_intro'}) {
        final TemplateDefinition fa = templates.singleWhere((TemplateDefinition item) =>
          item.familyId == familyId && item.languageCode == 'fa' && item.variant == 'dark');
        final TemplateDefinition en = templates.singleWhere((TemplateDefinition item) =>
          item.familyId == familyId && item.languageCode == 'en' && item.variant == 'dark');
        final PresentationDocument faDeck = fa.createDeck('rtl-$familyId', isPersian: true, outline: outlines[familyId]!);
        final PresentationDocument enDeck = en.createDeck('ltr-$familyId', isPersian: false, outline: outlines[familyId]!);
        expect(faDeck.slides.first.title, outlines[familyId]!.first.titleFa);
        expect(enDeck.slides.first.title, outlines[familyId]!.first.titleEn);
        final List<SlideElement> faCardTitles = faDeck.slides[1].elements.where((SlideElement e) =>
          e.type == 'text' && e.id.contains('card-') && e.id.endsWith('-title')).toList();
        final List<SlideElement> enCardTitles = enDeck.slides[1].elements.where((SlideElement e) =>
          e.type == 'text' && e.id.contains('card-') && e.id.endsWith('-title')).toList();
        expect(faCardTitles, hasLength(3));
        expect(enCardTitles, hasLength(3));
        expect(faCardTitles[0].x, greaterThan(faCardTitles[1].x));
        expect(faCardTitles[1].x, greaterThan(faCardTitles[2].x));
        expect(enCardTitles[0].x, lessThan(enCardTitles[1].x));
        expect(enCardTitles[1].x, lessThan(enCardTitles[2].x));
        final SlideElement faChart = faDeck.slides.expand((SlideModel slide) => slide.elements).singleWhere((SlideElement e) => e.type == 'chart' && e.shape == 'column');
        final SlideElement enChart = enDeck.slides.expand((SlideModel slide) => slide.elements).singleWhere((SlideElement e) => e.type == 'chart' && e.shape == 'column');
        expect(faChart.direction, 'rtl');
        expect(enChart.direction, 'ltr');
        expect(faChart.x, closeTo(1600 - enChart.x - enChart.width, .01),
            reason: '$familyId chart geometry must mirror for RTL.');
        final SlideElement faTable = faDeck.slides.expand((SlideModel slide) => slide.elements)
          .singleWhere((SlideElement e) => e.type == 'table');
        final SlideElement enTable = enDeck.slides.expand((SlideModel slide) => slide.elements)
          .singleWhere((SlideElement e) => e.type == 'table');
        expect(faTable.x, closeTo(1600 - enTable.x - enTable.width, .01),
            reason: '$familyId table geometry must mirror for RTL.');
        final SlideElement faTitle = faDeck.slides.first.elements.singleWhere((SlideElement e) => e.id.endsWith('-native-layout-title'));
        final SlideElement enTitle = enDeck.slides.first.elements.singleWhere((SlideElement e) => e.id.endsWith('-native-layout-title'));
        expect(faTitle.x, closeTo(1600 - enTitle.x - enTitle.width, .01),
            reason: '$familyId title geometry must mirror exactly once for RTL.');
        if (familyId == 'amitar_slides_intro') {
          for (final PresentationDocument deck in <PresentationDocument>[faDeck, enDeck]) {
            final List<SlideElement> browserCards = deck.slides[15].elements.where((SlideElement element) =>
              element.type == 'text' && element.id.contains('native-layout-card-') && element.id.endsWith('-title')).toList();
            expect(browserCards, hasLength(3), reason: 'The browser roadmap has three unique steps; duplicate lower-row cards must not be generated.');
            expect(browserCards.map((SlideElement element) => element.text).toSet(), hasLength(3));
          }
          for (final PresentationDocument coverDeck in <PresentationDocument>[faDeck, enDeck]) {
            final List<SlideElement> coverElements = coverDeck.slides.first.elements;
            final SlideElement orbit = coverElements.singleWhere((SlideElement element) => element.id.contains('cover-orbit'));
            final SlideElement purpose = coverElements.singleWhere((SlideElement element) => element.id.endsWith('-native-layout-purpose'));
            final bool overlap = purpose.x < orbit.x + orbit.width &&
              purpose.x + purpose.width > orbit.x &&
              purpose.y < orbit.y + orbit.height &&
              purpose.y + purpose.height > orbit.y;
            expect(overlap, isFalse, reason: 'The cover-purpose copy must not overlap the decorative orbit in either direction.');
          }
        }
      }
    });

    test('PowerPoint export keeps editable charts/tables and slide/object animation', () async {
      final List<TemplateDefinition> templates = await loadNativeTemplateCatalog();
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      final TemplateDefinition template = templates.singleWhere((TemplateDefinition item) =>
        item.id == 'finance_management-fa-dark');
      final PresentationDocument deck = template.createDeck(
        'finance-pptx-editability', isPersian: true, outline: outlines[template.familyId]!,
      );
      final int chartSlide = deck.slides.indexWhere((SlideModel slide) => slide.elements.any((SlideElement e) => e.type == 'chart' && e.shape == 'column'));
      final int tableSlide = deck.slides.indexWhere((SlideModel slide) => slide.elements.any((SlideElement e) => e.type == 'table'));
      final int graphSlide = deck.slides.indexWhere((SlideModel slide) => slide.elements.any((SlideElement e) => e.type == 'chart' && e.shape == 'line'));
      final Uint8List bytes = await PowerPointExportService().build(deck);
      final Archive archive = ZipDecoder().decodeBytes(bytes);
      final String chartXml = utf8.decode(archive.findFile('ppt/slides/slide${chartSlide + 1}.xml')!.content as List<int>);
      final String tableXml = utf8.decode(archive.findFile('ppt/slides/slide${tableSlide + 1}.xml')!.content as List<int>);
      final String graphXml = utf8.decode(archive.findFile('ppt/slides/slide${graphSlide + 1}.xml')!.content as List<int>);
      expect(chartXml, contains('native-layout-data-chart'));
      expect(chartXml, contains('<p:sp>'));
      expect(chartXml, contains('بودجه'));
      expect(chartXml, isNot(contains('<p:pic>')));
      expect(chartXml, contains('<p:animEffect'));
      expect(chartXml, contains('<p:wipe'));
      expect(tableXml, contains('native-layout-data-table'));
      expect(tableXml, contains('<a:tbl>'));
      expect(tableXml, contains('<a:tc>'));
      expect(tableXml, contains('rtl="1"'));
      expect(graphXml, contains('native-layout-data-graph'));
      expect(graphXml, contains('<p:animEffect'));
    });

    test('HTML export is static while preserving direction, per-object animation, and transitions', () async {
      final List<TemplateDefinition> templates = await loadNativeTemplateCatalog();
      final Map<String, List<TemplateSlideOutline>> outlines = await loadNativeTemplateOutlines();
      final TemplateDefinition template = templates.singleWhere((TemplateDefinition item) =>
        item.id == 'education_learning-fa-dark');
      final PresentationDocument deck = template.createDeck(
        'education-html-export', isPersian: true, outline: outlines[template.familyId]!,
      );
      final String html = HtmlExportService().build(deck, fontAssets: <String, Uint8List>{});
      expect(RegExp(r'<section class="slide"').allMatches(html), hasLength(20));
      expect(html, contains('data-type="shape"'));
      expect(html, contains('data-type="text"'));
      expect(html, contains('data-type="chart"'));
      expect(html, contains('data-type="table"'));
      expect(html, isNot(contains('contenteditable')));
      expect(html, isNot(contains('amitar-data-tools')));
      expect(html, isNot(contains('data-editable="true"')));
      expect(html, contains('data-static="true"'));
      expect(html, contains('beforeprint'));
      expect(html, contains('dir="rtl"'));
      expect(html, contains('data-animation='));
      expect(html, contains('data-transition='));
      expect(html, contains('آموزش'));
    });

    test('blank deck is independent of native templates and accepts native objects', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController controller = await AppController.create();
      addTearDown(controller.dispose);

      controller.createBlankPresentation();
      expect(controller.document.slides, hasLength(1));
      expect(controller.document.slides.single.templateId, 'blank');
      expect(controller.document.sourceTemplateId, isNull);
      expect(controller.document.slides.single.elements, isEmpty);
      controller.addTextElement();
      controller.addShapeElement('ellipse');
      controller.addCardElement();
      controller.addSymbolElement();
      controller.addTableElement();
      controller.addChartElement('line');
      expect(controller.document.slides.single.elements.map((SlideElement e) => e.type).toSet(),
        <String>{'text', 'shape', 'card', 'symbol', 'table', 'chart'});
      expect(controller.document.slides.single.elements.where((SlideElement e) => e.type == 'chart').single.shape, 'line');
      final String html = HtmlExportService().build(controller.document, fontAssets: <String, Uint8List>{});
      expect(html, contains('<section class="slide"'));
      expect(controller.document.templateSessionUncommitted, isFalse,
        reason: 'A new blank presentation is an independent editable project, not a built-in template mutation.');
    });

    test('built-in template edits remain transient and personal-template saves never overwrite built-ins', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController controller = await AppController.create();
      addTearDown(controller.dispose);
      final TemplateDefinition builtIn = controller.templates.singleWhere((TemplateDefinition item) =>
        item.familyId == 'education_learning' && item.languageCode == 'fa' && item.variant == 'dark');
      final int builtInSlideCount = builtIn.measuredLayouts.length;
      await controller.applyTemplateDeck(builtIn, isPersian: true);
      expect(controller.document.templateSessionUncommitted, isTrue);
      controller.addTextElement();
      expect(controller.document.templateSessionUncommitted, isTrue);
      controller.undo();
      expect(controller.document.templateSessionUncommitted, isTrue,
        reason: 'Undo must not accidentally convert a built-in template editing session into an autosaved project.');
      controller.redo();
      expect(controller.document.templateSessionUncommitted, isTrue,
        reason: 'Redo must retain the transient template session metadata.');
      final String unsavedHtml = HtmlExportService().build(controller.document, fontAssets: <String, Uint8List>{});
      expect(unsavedHtml, contains('<section class="slide"'));
      expect(controller.document.templateSessionUncommitted, isTrue,
        reason: 'Exporting a working template must not commit or overwrite the built-in source.');
      final Uint8List unsavedPowerPoint = await PowerPointExportService().build(controller.document);
      expect(unsavedPowerPoint.length, greaterThan(1024));
      expect(unsavedPowerPoint.take(2).toList(), <int>[0x50, 0x4B],
        reason: 'PPTX export must produce a valid ZIP package without saving the working template.');
      expect(controller.document.templateSessionUncommitted, isTrue,
        reason: 'PowerPoint export must not commit the temporary template session.');
      await controller.saveCurrentAsTemplate('My learning deck');
      expect(controller.document.templateSessionUncommitted, isTrue,
        reason: 'Saving a personal template must not implicitly save the active presentation project.');
      expect(controller.savedTemplates, hasLength(1));
      expect(controller.savedTemplates.single.name, 'My learning deck');
      expect(controller.templates.singleWhere((TemplateDefinition item) => item.id == builtIn.id).measuredLayouts,
        hasLength(builtInSlideCount), reason: 'Built-in templates stay immutable.');
      expect(controller.document.slides, hasLength(20));
      expect(controller.document.slides.last.title, isNotEmpty);
    });

    test('an unsaved built-in template editing session resets on the next launch', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController first = await AppController.create();
      final TemplateDefinition builtIn = first.templates.singleWhere((TemplateDefinition item) =>
        item.familyId == 'administration_management' && item.languageCode == 'fa' && item.variant == 'dark');
      await first.applyTemplateDeck(builtIn, isPersian: true);
      first.addTextElement();
      expect(first.document.templateSessionUncommitted, isTrue);
      first.dispose();

      final AppController reopened = await AppController.create();
      addTearDown(reopened.dispose);
      expect(reopened.document.title, contains('AmitarSlides'));
      expect(reopened.document.slides.first.templateId, contains('amitar_slides_intro'));
      expect(reopened.document.slides, hasLength(20));
      expect(reopened.document.slides.expand((SlideModel slide) => slide.elements)
          .where((SlideElement element) => element.text == 'TEXT'), isEmpty,
          reason: 'Changes to an uncommitted built-in template must not reappear after restart.');
    });

    test('an explicitly saved project snapshot reopens as a committed editable document', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController controller = await AppController.create();
      addTearDown(controller.dispose);
      final TemplateDefinition builtIn = controller.templates.singleWhere((TemplateDefinition item) =>
        item.familyId == 'education_learning' && item.languageCode == 'fa' && item.variant == 'dark');
      await controller.applyTemplateDeck(builtIn, isPersian: true);
      controller.addTextElement();
      final Map<String, Object?> projectFile = controller.document.toJson();
      expect(projectFile.containsKey('templateSessionUncommitted'), isFalse,
        reason: 'Temporary-session state is runtime metadata, not part of a saved .amslides project.');
      final PresentationDocument resumed = PresentationDocument.fromJson(projectFile);
      expect(resumed.templateSessionUncommitted, isFalse);
      expect(resumed.sourceTemplateId, builtIn.id);
      expect(resumed.slides, hasLength(20));
      expect(resumed.slides.first.elements, isNotEmpty);
    });

    test('saved personal templates are restored independently after app restart', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppController first = await AppController.create();
      final TemplateDefinition builtIn = first.templates.singleWhere((TemplateDefinition item) =>
        item.familyId == 'finance_management' && item.languageCode == 'en' && item.variant == 'light');
      await first.applyTemplateDeck(builtIn, isPersian: false);
      await first.saveCurrentAsTemplate('Finance working copy');
      first.dispose();

      final AppController reopened = await AppController.create();
      addTearDown(reopened.dispose);
      expect(reopened.savedTemplates, hasLength(1));
      expect(reopened.savedTemplates.single.name, 'Finance working copy');
      expect(reopened.document.title, contains('AmitarSlides'),
        reason: 'The uncommitted built-in editing session must not become an autosave recovery.');
      await reopened.applySavedTemplate(reopened.savedTemplates.single);
      expect(reopened.document.templateSessionUncommitted, isTrue);
      expect(reopened.document.slides, hasLength(20));
    });

    test('editor keyboard routing leaves Backspace and text shortcuts to focused text fields', () {
      final String source = File('lib/amitar_slides.dart').readAsStringSync();
      final int keyHandler = source.indexOf('KeyEventResult _handleEditorKey');
      expect(keyHandler, greaterThanOrEqualTo(0));
      final String keyCode = source.substring(keyHandler, source.indexOf('\n  }', keyHandler));
      expect(keyCode, contains('focusContext.widget is EditableText'));
      expect(keyCode, contains('key == LogicalKeyboardKey.backspace'));
      expect(keyCode, contains('interactiveControl'));
      expect(keyCode, contains('findAncestorWidgetOfExactType<Slider>()'));
      expect(keyCode, contains('findAncestorWidgetOfExactType<DropdownButton<dynamic>>()'));
      expect(keyCode, contains('LogicalKeyboardKey.delete'));
    });

    test('tools ribbon contains dedicated chart, table, and graph palettes', () {
      final String main = File('lib/amitar_slides.dart').readAsStringSync();
      final String tools = File('lib/tools/data_tools.dart').readAsStringSync();
      expect(main, contains("'ابزارها'"));
      expect(main, contains("'Tools'"));
      expect(main, contains('buildDataTools(context, c)'));
      expect(tools, contains("titleFa: 'پالت چارت‌ها'"));
      expect(tools, contains("titleFa: 'پالت جدول‌ها'"));
      expect(tools, contains("titleFa: 'پالت نمودارها و روند'"));
      expect(tools, contains('addChartElement'));
      expect(tools, contains('addTableElement'));
      expect(tools, contains('_editSelectedDataRows'));
      expect(tools, contains('ویرایش داده‌ها'));
      expect(tools, contains('addTableRow'));
      expect(tools, contains('addTableColumn'));
    });
  });
}
