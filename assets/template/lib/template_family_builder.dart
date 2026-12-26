import 'dart:math' as math;

// Native-Dart family catalogue and built-in slide composition engine.
// This module has no external reference-file or browser-template dependency.

const int nativeFamilySlideCount = 20;
const int nativeFamilyCount = 44;
const int nativeTemplateVariantCount = nativeFamilyCount * 4;

/// Stable, platform-independent visual profile for each subject family.
/// The family ID, not String.hashCode, is used so exports remain reproducible.
int _familyVisualProfile(String familyId) {
  int value = 17;
  for (final int codeUnit in familyId.codeUnits) {
    value = (value * 31 + codeUnit) % 7;
  }
  return value;
}

const Map<String, List<String>> _nativeFontAssets = <String, List<String>>{
  'AmitarSans': <String>['NotoSans-Regular.ttf', 'NotoSans-Bold.ttf'],
  'AmitarArabic': <String>['NotoSansArabic-Regular.ttf', 'NotoSansArabic-Bold.ttf'],
  'AmitarNaskh': <String>['NotoNaskhArabic-Regular.ttf', 'NotoNaskhArabic-Bold.ttf'],
  'AmitarSerif': <String>['NotoSerif-Regular.ttf', 'NotoSerif-Bold.ttf'],
  'AmitarMono': <String>['NotoSansMono-Regular.ttf', 'NotoSansMono-Bold.ttf'],
  'CloudPersian': <String>['CloudPersian-400.ttf', 'CloudPersian-500.ttf', 'CloudPersian-600.ttf', 'CloudPersian-700.ttf'],
  'CloudLatin': <String>['CloudLatin-400.ttf', 'CloudLatin-500.ttf', 'CloudLatin-600.ttf', 'CloudLatin-700.ttf'],
  'CloudTinos': <String>['CloudTinos-400.ttf', 'CloudTinos-700.ttf'],
  'CloudTinosItalic': <String>['CloudTinosItalic-400.ttf', 'CloudTinosItalic-700.ttf'],
  'CloudSymbolsOne': <String>['CloudSymbolsOne-400.ttf'],
  'CloudSymbolsTwo': <String>['CloudSymbolsTwo-400.ttf'],
};


const List<String> _slideRoles = <String>[
  'cover', 'summary', 'agenda', 'context', 'problem',
  'objectives', 'scope', 'methodology', 'framework', 'baseline',
  'findings', 'evidence', 'case', 'comparison', 'solution',
  'roadmap', 'risk', 'impact', 'recommendations', 'closing',
];

List<Map<String, Object?>> buildNativeTemplateBundles({
  required List<Map<String, Object?>> familySpecs,
}) {
  // Normalize the input list to the fixed product catalogue size. A missing
  // source record becomes a deterministic recovery family instead of making
  // every other built-in family disappear from the gallery.
  final List<Map<String, Object?>> normalizedSpecs = List<Map<String, Object?>>.generate(
    nativeFamilyCount,
    (int index) => index < familySpecs.length
        ? familySpecs[index]
        : <String, Object?>{
            'familyId': 'native-recovery-${(index + 1).toString().padLeft(2, '0')}',
            'nameFa': 'قالب بازیابی ${index + 1}',
            'nameEn': 'Recovery family ${index + 1}',
            'overviewFa': 'قالب بازیابی بومی برای حفظ دسترس‌پذیری گالری.',
            'overviewEn': 'A native recovery family that keeps the template gallery available.',
          },
    growable: false,
  );

  final List<Map<String, Object?>> result = <Map<String, Object?>>[];
  final Set<String> familyIds = <String>{};

  for (int familyIndex = 0; familyIndex < normalizedSpecs.length; familyIndex++) {
    final Map<String, Object?> sourceSpec = normalizedSpecs[familyIndex];
    final String sourceId = _stringValue(sourceSpec['familyId']);
    final String familyId = sourceId.isEmpty || familyIds.contains(sourceId)
        ? 'native-family-${(familyIndex + 1).toString().padLeft(2, '0')}'
        : sourceId;
    familyIds.add(familyId);
    final String sourceGroup = _stringValue(sourceSpec['familyGroupId']).trim();
    final String familyGroupId = RegExp(r'^[a-z0-9][a-z0-9_-]{1,63}$').hasMatch(sourceGroup)
        ? sourceGroup
        : familyId;
    final String nameFa = _stringValue(sourceSpec['nameFa']).trim().isEmpty
        ? 'خانوادهٔ قالب ${familyIndex + 1}' : _stringValue(sourceSpec['nameFa']);
    final String nameEn = _stringValue(sourceSpec['nameEn']).trim().isEmpty
        ? 'Template family ${familyIndex + 1}' : _stringValue(sourceSpec['nameEn']);
    final String overviewFa = _stringValue(sourceSpec['overviewFa']).trim().isEmpty
        ? 'قالب تخصصی خانوادهٔ $nameFa با اجزای مستقل و قابل ویرایش.' : _stringValue(sourceSpec['overviewFa']);
    final String overviewEn = _stringValue(sourceSpec['overviewEn']).trim().isEmpty
        ? 'A specialist $nameEn family with independent, editable objects.' : _stringValue(sourceSpec['overviewEn']);
    List<String> triplet(String key, String prefix) {
      final List<String> values = _stringList(sourceSpec[key]);
      if (values.length == 3 && values.every((String value) => value.trim().isNotEmpty)) return values;
      return List<String>.generate(3, (int index) => '$prefix ${index + 1}', growable: false);
    }
    final Map<String, Object?> spec = <String, Object?>{
      ...sourceSpec,
      'familyId': familyId,
      'familyGroupId': familyGroupId,
      'nameFa': nameFa,
      'nameEn': nameEn,
      'overviewFa': overviewFa,
      'overviewEn': overviewEn,
      'categoryFa': _stringValue(sourceSpec['categoryFa']).trim().isEmpty ? 'عمومی' : sourceSpec['categoryFa'],
      'categoryEn': _stringValue(sourceSpec['categoryEn']).trim().isEmpty ? 'General' : sourceSpec['categoryEn'],
      'dimensionsFa': triplet('dimensionsFa', 'بُعد تخصصی'),
      'dimensionsEn': triplet('dimensionsEn', 'Specialist dimension'),
      'metricsFa': triplet('metricsFa', 'معیار سنجش'),
      'metricsEn': triplet('metricsEn', 'Measurement metric'),
      'scenariosFa': triplet('scenariosFa', 'سناریوی کاربرد'),
      'scenariosEn': triplet('scenariosEn', 'Use-case scenario'),
      'risksFa': triplet('risksFa', 'ریسک و محدودیت'),
      'risksEn': triplet('risksEn', 'Risk and limitation'),
      'actionsFa': triplet('actionsFa', 'اقدام اجرایی'),
      'actionsEn': triplet('actionsEn', 'Practical action'),
    };
    // Build semantic slides and each visual mode independently. A malformed
    // family must be isolated; it must never abort initialization of the other
    // 43 families or leave the gallery with zero entries.
    List<Map<String, Object?>> slides;
    try {
      slides = _buildFamilySlides(spec, familyOrderIndex: familyIndex);
    } catch (_) {
      slides = _buildEmergencyFamilySlides(spec, familyOrderIndex: familyIndex);
    }
    if (slides.length != nativeFamilySlideCount) {
      slides = _buildEmergencyFamilySlides(spec, familyOrderIndex: familyIndex);
    }
    final String familyAccent = _validHex(spec['accent'], '#14B8A6');
    final List<Map<String, Object?>> variants = <Map<String, Object?>>[];

    for (final String theme in <String>['light', 'dark']) {
      final String background = _canvasForGroup(familyGroupId, theme);
      final String accent = theme == 'dark' ? _brightenHex(familyAccent, .22) : familyAccent;
      List<Map<String, Object?>> layouts;
      try {
        layouts = _buildNativeLayouts(
          familyId: familyId,
          familyGroupId: familyGroupId,
          theme: theme,
          accent: accent,
          background: background,
          familyOrderIndex: familyIndex,
        );
      } catch (_) {
        layouts = _buildEmergencyNativeLayouts(
          familyGroupId: familyGroupId,
          theme: theme,
          accent: accent,
          background: background,
          familyOrderIndex: familyIndex,
        );
      }
      if (layouts.length != nativeFamilySlideCount) {
        layouts = _buildEmergencyNativeLayouts(
          familyGroupId: familyGroupId,
          theme: theme,
          accent: accent,
          background: background,
          familyOrderIndex: familyIndex,
        );
      }
      for (final String language in <String>['fa', 'en']) {
        final String variantId = '$familyId-$language-$theme';
        variants.add(<String, Object?>{
          'id': variantId,
          'familyId': familyId,
          'nameFa': nameFa,
          'nameEn': nameEn,
          'descriptionFa': _stringValue(spec['overviewFa']),
          'descriptionEn': _stringValue(spec['overviewEn']),
          'categoryFa': _stringValue(spec['categoryFa']),
          'categoryEn': _stringValue(spec['categoryEn']),
          'background': background,
          'accent': accent,
          'secondary': theme == 'dark' ? '#1A3045' : '#EAF2F8',
          'textColor': theme == 'dark' ? '#F3F7FC' : '#172B43',
          'variant': theme,
          'dark': theme == 'dark',
          'languageCode': language,
          'layout': 'native-dart-family',
          'layoutEngine': 'native-family-layout-v1',
          'kind': 'cover',
          'directionFa': 'rtl',
          'directionEn': 'ltr',
          'fontAssets': _nativeFontAssets,
          'slideCount': nativeFamilySlideCount,
          'measuredLayouts': layouts,
          'fontFamilyFa': 'AmitarArabic',
          'fontFamilyEn': 'AmitarSans',
          'titleFontFamilyFa': 'AmitarNaskh',
          'titleFontFamilyEn': 'AmitarSans',
          'codeFontFamily': 'AmitarMono',
          'cardStyle': 'featureCard',
          'cardRadius': 24,
          'shapeRadius': 20,
          'borderWidth': 1,
          'shapeStyle': 'soft',
          'iconStyle': 'fluent-regular',
          'designTokens': <String, Object?>{
            'nativeDart': true,
            'derivedFamily': true,
            'familyGroupId': familyGroupId,
            'familyAccent': familyAccent,
            'visualProfile': _familyVisualProfile(familyId),
            'paletteId': _paletteForGroup(familyGroupId),
            'slideCount': nativeFamilySlideCount,
            'layoutEngine': 'native-family-layout-v1',
          },
          'familyVisualStyle': <String, Object?>{
            'layout': 'native-dart-family',
            'familyGroupId': familyGroupId,
            'familyAccent': familyAccent,
            'visualProfile': _familyVisualProfile(familyId),
            'theme': theme,
            'language': language,
          },
        });
      }
    }

    result.add(<String, Object?>{
      ...spec,
      'slides': slides,
      'variants': variants,
    });
  }

  // Every slot is represented, even when a family source needed recovery.
  // Duplicate IDs are normalized above, keeping all 44 cards addressable.
  if (result.length < nativeFamilyCount) {
    for (int index = result.length; index < nativeFamilyCount; index++) {
      final String id = 'native-recovery-${(index + 1).toString().padLeft(2, '0')}';
      if (familyIds.contains(id)) continue;
      final Map<String, Object?> fallbackSpec = <String, Object?>{
        'familyId': id,
        'familyGroupId': 'amitar-slides',
        'nameFa': 'قالب بازیابی ${index + 1}',
        'nameEn': 'Recovery family ${index + 1}',
        'overviewFa': 'قالب بازیابی بومی برای حفظ دسترس‌پذیری گالری.',
        'overviewEn': 'A native recovery family that keeps the template gallery available.',
        'dimensionsFa': <String>['ساختار', 'چیدمان', 'محتوا'],
        'dimensionsEn': <String>['Structure', 'Layout', 'Content'],
        'metricsFa': <String>['خوانایی', 'سازگاری', 'ویرایش‌پذیری'],
        'metricsEn': <String>['Readability', 'Compatibility', 'Editability'],
        'scenariosFa': <String>['طراحی', 'ویرایش', 'ارائه'],
        'scenariosEn': <String>['Design', 'Editing', 'Presentation'],
        'risksFa': <String>['تراکم', 'ناهماهنگی', 'دادهٔ ناقص'],
        'risksEn': <String>['Density', 'Inconsistency', 'Incomplete data'],
        'actionsFa': <String>['ساده‌سازی', 'بازبینی', 'اعتبارسنجی'],
        'actionsEn': <String>['Simplify', 'Review', 'Validate'],
      };
      result.add(<String, Object?>{
        ...fallbackSpec,
        'slides': _buildEmergencyFamilySlides(fallbackSpec, familyOrderIndex: index),
        'variants': <Map<String, Object?>>[
          for (final String theme in <String>['light', 'dark'])
            for (final String language in <String>['fa', 'en'])
              <String, Object?>{
                'id': '$id-$language-$theme', 'familyId': id,
                'nameFa': fallbackSpec['nameFa'], 'nameEn': fallbackSpec['nameEn'],
                'descriptionFa': fallbackSpec['overviewFa'], 'descriptionEn': fallbackSpec['overviewEn'],
                'categoryFa': 'عمومی', 'categoryEn': 'General',
                'background': _canvasForGroup('amitar-slides', theme),
                'accent': '#8B5CF6', 'secondary': theme == 'dark' ? '#1A3045' : '#EAF2F8',
                'textColor': theme == 'dark' ? '#F3F7FC' : '#172B43',
                'variant': theme, 'dark': theme == 'dark', 'languageCode': language,
                'layout': 'native-dart-family', 'kind': 'cover', 'directionFa': 'rtl', 'directionEn': 'ltr',
                'fontAssets': _nativeFontAssets, 'slideCount': nativeFamilySlideCount,
                'measuredLayouts': _buildEmergencyNativeLayouts(
                  familyGroupId: 'amitar-slides', theme: theme,
                  accent: '#8B5CF6', background: _canvasForGroup('amitar-slides', theme),
                  familyOrderIndex: index,
                ),
                'fontFamilyFa': 'AmitarArabic', 'fontFamilyEn': 'AmitarSans',
                'titleFontFamilyFa': 'AmitarNaskh', 'titleFontFamilyEn': 'AmitarSans',
                'codeFontFamily': 'AmitarMono', 'cardStyle': 'featureCard',
                'cardRadius': 24, 'shapeRadius': 20, 'borderWidth': 1,
                'shapeStyle': 'soft', 'iconStyle': 'fluent-regular',
                'designTokens': <String, Object?>{'nativeDart': true, 'familyGroupId': 'amitar-slides', 'paletteId': 'aurora-product'},
                'familyVisualStyle': <String, Object?>{'familyGroupId': 'amitar-slides', 'theme': theme, 'language': language},
              },
        ],
      });
      familyIds.add(id);
    }
  }
  return List<Map<String, Object?>>.unmodifiable(result.take(nativeFamilyCount));
}

/// Each family keeps a recognizable cover, executive summary, agenda and
/// closing slide, but gets its own deterministic narrative order for the
/// sixteen body roles. The same order is applied to outlines and layouts.
List<int> _familySlideOrder(int familyOrderIndex) {
  const List<int> coprimeSteps = <int>[1, 3, 5, 7, 9, 11, 13, 15];
  final int safeIndex = familyOrderIndex.abs();
  final int offset = safeIndex % 16;
  final int step = coprimeSteps[(safeIndex ~/ 16) % coprimeSteps.length];
  return <int>[
    0, 1, 2,
    for (int bodyIndex = 0; bodyIndex < 16; bodyIndex++)
      3 + ((offset + (bodyIndex * step)) % 16),
    19,
  ];
}

List<Map<String, Object?>> _orderFamilyRecords(
  List<Map<String, Object?>> records,
  int familyOrderIndex, {
  bool preserveAuthoredOrder = false,
}) {
  if (records.length != nativeFamilySlideCount || preserveAuthoredOrder) return records;
  final List<int> order = _familySlideOrder(familyOrderIndex);
  return List<Map<String, Object?>>.generate(nativeFamilySlideCount, (int position) {
    final int sourceIndex = order[position];
    return <String, Object?>{
      ...records[sourceIndex],
      'index': position + 1,
      'sourceSlideIndex': sourceIndex + 1,
      'sequencePosition': position + 1,
    };
  }, growable: false);
}

/// Family-specific proportional composition keeps card groups from becoming
/// visually interchangeable while preserving their internal text geometry.
List<Map<String, Object?>> _applyFamilyCompositionProfile(
  List<Map<String, Object?>> layouts,
  int familyOrderIndex,
) {
  // Forty-four deterministic geometry profiles make each subject family
  // measurably distinct while keeping every element inside the 16:9 canvas.
  // The seven visual-profile motifs remain an independent art-direction layer.
  final int profileIndex = familyOrderIndex.abs() % nativeFamilyCount;
  final double profileColumn = (profileIndex % 11).toDouble();
  final double profileRow = (profileIndex ~/ 11).toDouble();
  final ({double sx, double sy, double dx, double dy}) profile = (
    sx: .96 + profileColumn * .0035,
    sy: .955 + profileRow * .011,
    dx: ((profileIndex * 7) % 9 - 4).toDouble(),
    dy: ((profileIndex * 5) % 7 - 3).toDouble(),
  );
  final List<Map<String, Object?>> output = <Map<String, Object?>>[];

  Map<String, Object?> transformStyle(Map<String, Object?> source, {double alternate = 1, double minY = 0}) {
    final Map<String, Object?> style = Map<String, Object?>.from(source);
    final double oldX = _numberValue(style['x'], 0);
    final double oldY = _numberValue(style['y'], 0);
    final double oldW = _numberValue(style['w'], 1);
    final double oldH = _numberValue(style['h'], 1);
    final double newW = (oldW * profile.sx).clamp(1.0, 1598.0).toDouble();
    final double newH = (oldH * profile.sy).clamp(1.0, 898.0).toDouble();
    final double newX = ((oldX + oldW / 2) - newW / 2 + profile.dx * alternate)
        .clamp(0.0, 1600.0 - newW).toDouble();
    final double newY = ((oldY + oldH / 2) - newH / 2 + profile.dy * alternate)
        .clamp(minY, 900.0 - newH).toDouble();
    style['x'] = newX;
    style['y'] = newY;
    style['w'] = newW;
    style['h'] = newH;
    if (style['fontSize'] is num) {
      style['fontSize'] = (_numberValue(style['fontSize'], 16) * math.min(profile.sx, profile.sy))
          .clamp(8.0, 96.0).toDouble();
    }
    if (style['borderRadius'] is num) {
      style['borderRadius'] = (_numberValue(style['borderRadius'], 0) * math.min(profile.sx, profile.sy))
          .clamp(0.0, 180.0).toDouble();
    }
    return style;
  }

  List<Object?> transformStyledEntries(Object? rawEntries, String styleKey) {
    if (rawEntries is! List) return <Object?>[];
    final List<Object?> transformed = <Object?>[];
    for (int entryIndex = 0; entryIndex < rawEntries.length; entryIndex++) {
      final Object? rawEntry = rawEntries[entryIndex];
      if (rawEntry is! Map) {
        transformed.add(rawEntry);
        continue;
      }
      final Map<String, Object?> entry = rawEntry.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
      final Object? rawStyle = entry[styleKey];
      if (rawStyle is Map) {
        final Map<String, Object?> style = rawStyle.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
        entry[styleKey] = transformStyle(style, alternate: entryIndex.isEven ? 1 : -1, minY: 0);
      }
      transformed.add(entry);
    }
    return transformed;
  }

  for (int slideIndex = 0; slideIndex < layouts.length; slideIndex++) {
    final Map<String, Object?> layout = Map<String, Object?>.from(layouts[slideIndex]);
    final Object? rawCards = layout['cards'];
    if (rawCards is List && rawCards.isNotEmpty) {
      final List<Object?> updatedCards = <Object?>[];
      for (int cardIndex = 0; cardIndex < rawCards.length; cardIndex++) {
        final Object? rawCard = rawCards[cardIndex];
        if (rawCard is! Map) {
          updatedCards.add(rawCard);
          continue;
        }
        final Map<String, Object?> item = rawCard.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
        final Object? rawFrame = item['card'];
        if (rawFrame is Map) {
          final Map<String, Object?> frame = rawFrame.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
          final double oldX = _numberValue(frame['x'], 0);
          final double oldY = _numberValue(frame['y'], 0);
          final double oldW = _numberValue(frame['w'], 1);
          final double oldH = _numberValue(frame['h'], 1);
          final double alternate = cardIndex.isEven ? 1 : -1;
          final double shiftX = profile.dx * alternate;
          final double shiftY = profile.dy * alternate;
          final double newW = (oldW * profile.sx).clamp(24.0, 1450.0).toDouble();
          final double newH = (oldH * profile.sy).clamp(24.0, 680.0).toDouble();
          final double newX = ((oldX + (oldW / 2)) - (newW / 2) + shiftX)
              .clamp(64.0, 1536.0 - newW).toDouble();
          final double newY = ((oldY + (oldH / 2)) - (newH / 2) + shiftY)
              .clamp(250.0, 770.0 - newH).toDouble();
          frame['x'] = newX;
          frame['y'] = newY;
          frame['w'] = newW;
          frame['h'] = newH;
          if (frame['borderRadius'] is num) {
            frame['borderRadius'] = (_numberValue(frame['borderRadius'], 0) * math.min(profile.sx, profile.sy))
                .clamp(0.0, 180.0).toDouble();
          }
          final Object? rawStripe = frame['before'];
          if (rawStripe is Map) {
            final Map<String, Object?> stripe = rawStripe.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
            stripe['top'] = (_numberValue(stripe['top'], 0) * profile.sy).clamp(0.0, newH).toDouble();
            stripe['width'] = (_numberValue(stripe['width'], 5) * profile.sx).clamp(1.0, 24.0).toDouble();
            stripe['height'] = (_numberValue(stripe['height'], oldH) * profile.sy).clamp(1.0, newH).toDouble();
            frame['before'] = stripe;
          }
          item['card'] = frame;

          for (final String childKey in <String>['index', 'title', 'body']) {
            final Object? rawChild = item[childKey];
            if (rawChild is! Map) continue;
            final Map<String, Object?> child = rawChild.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
            final double childWidth = (_numberValue(child['w'], oldW) * profile.sx)
                .clamp(8.0, newW).toDouble();
            final double childHeight = (_numberValue(child['h'], oldH) * profile.sy)
                .clamp(8.0, newH).toDouble();
            final double childInsetX = math.min(8.0, newW * .04);
            final double childInsetY = math.min(8.0, newH * .04);
            final double proposedChildX = newX + (_numberValue(child['x'], oldX) - oldX) * profile.sx;
            final double proposedChildY = newY + (_numberValue(child['y'], oldY) - oldY) * profile.sy;
            child['x'] = proposedChildX.clamp(
              newX + childInsetX,
              math.max(newX + childInsetX, newX + newW - childWidth - childInsetX),
            ).toDouble();
            child['y'] = proposedChildY.clamp(
              newY + childInsetY,
              math.max(newY + childInsetY, newY + newH - childHeight - childInsetY),
            ).toDouble();
            child['w'] = childWidth;
            child['h'] = childHeight;
            child['fontSize'] = (_numberValue(child['fontSize'], 16) * math.min(profile.sx, profile.sy))
                .clamp(8.0, 96.0).toDouble();
            item[childKey] = child;
          }
        }
        updatedCards.add(item);
      }
      layout['cards'] = updatedCards;
    }
    // Decoration, labels and the card grid share the same composition profile.
    // This prevents a resized card from becoming visually detached from its
    // associated vector accent and makes family proportions intentional.
    if (profileIndex != 0) {
      layout['visuals'] = transformStyledEntries(layout['visuals'], 'style');
      layout['labels'] = transformStyledEntries(layout['labels'], 'style');
      for (final String key in <String>['eyebrow', 'pageNumber', 'titleMark', 'title', 'purpose']) {
        final Object? rawStyle = layout[key];
        if (rawStyle is Map) {
          final Map<String, Object?> style = rawStyle.map<String, Object?>((dynamic k, dynamic v) => MapEntry<String, Object?>(k.toString(), v));
          layout[key] = transformStyle(style, minY: key == 'title' || key == 'purpose' ? 100 : 0);
        }
      }
      final Object? rawNote = layout['editableNote'];
      if (rawNote is Map) {
        final Map<String, Object?> note = rawNote.map<String, Object?>((dynamic k, dynamic v) => MapEntry<String, Object?>(k.toString(), v));
        for (final String key in <String>['panel', 'content']) {
          final Object? rawStyle = note[key];
          if (rawStyle is Map) {
            final Map<String, Object?> style = rawStyle.map<String, Object?>((dynamic k, dynamic v) => MapEntry<String, Object?>(k.toString(), v));
            note[key] = transformStyle(style, minY: 0);
          }
        }
        layout['editableNote'] = note;
      }
    }
    // Remove decorative text labels that collide with card content after the
    // family's geometry profile has been applied. Cards remain editable and
    // labels are not allowed to obscure their titles or body copy.
    final Object? rawLabels = layout['labels'];
    final Object? finalCards = layout['cards'];
    if (rawLabels is List && finalCards is List && rawLabels.isNotEmpty && finalCards.isNotEmpty) {
      final List<Object?> safeLabels = <Object?>[];
      for (final Object? rawLabel in rawLabels) {
        if (rawLabel is! Map) {
          safeLabels.add(rawLabel);
          continue;
        }
        final Object? rawLabelStyle = rawLabel['style'];
        if (rawLabelStyle is! Map) {
          safeLabels.add(rawLabel);
          continue;
        }
        final double lx = _numberValue(rawLabelStyle['x'], 0);
        final double ly = _numberValue(rawLabelStyle['y'], 0);
        final double lw = _numberValue(rawLabelStyle['w'], 0);
        final double lh = _numberValue(rawLabelStyle['h'], 0);
        bool overlapsCard = false;
        bool overlapsCardCopy = false;
        bool overlapsHeaderCopy = false;
        bool intersects(double ax, double ay, double aw, double ah,
            double bx, double by, double bw, double bh) {
          final double intersectionWidth = math.max(0.0, math.min(ax + aw, bx + bw) - math.max(ax, bx));
          final double intersectionHeight = math.max(0.0, math.min(ay + ah, by + bh) - math.max(ay, by));
          return intersectionWidth > 1 && intersectionHeight > 1;
        }
        for (final Object? rawCard in finalCards) {
          if (rawCard is! Map) continue;
          final Object? rawFrame = rawCard['card'];
          if (rawFrame is! Map) continue;
          final double cx = _numberValue(rawFrame['x'], 0);
          final double cy = _numberValue(rawFrame['y'], 0);
          final double cw = _numberValue(rawFrame['w'], 0);
          final double ch = _numberValue(rawFrame['h'], 0);
          if (intersects(lx, ly, lw, lh, cx, cy, cw, ch)) {
            overlapsCard = true;
            // Labels explicitly allowed to sit on a card surface (e.g. a
            // quotation glyph) still may never cover the card's index, title,
            // or body copy. This is the safeguard that prevents decorative
            // text from hiding real slide content in HTML, PDF and PPTX.
            for (final String childKey in <String>['index', 'title', 'body']) {
              final Object? rawChild = rawCard[childKey];
              if (rawChild is! Map) continue;
              final double tx = _numberValue(rawChild['x'], 0);
              final double ty = _numberValue(rawChild['y'], 0);
              final double tw = _numberValue(rawChild['w'], 0);
              final double th = _numberValue(rawChild['h'], 0);
              if (intersects(lx, ly, lw, lh, tx, ty, tw, th)) {
                overlapsCardCopy = true;
                break;
              }
            }
          }
        }
        for (final String headerKey in <String>['title', 'purpose']) {
          final Object? rawHeader = layout[headerKey];
          if (rawHeader is! Map) continue;
          final double hx = _numberValue(rawHeader['x'], 0);
          final double hy = _numberValue(rawHeader['y'], 0);
          final double hw = _numberValue(rawHeader['w'], 0);
          final double hh = _numberValue(rawHeader['h'], 0);
          if (intersects(lx, ly, lw, lh, hx, hy, hw, hh)) {
            overlapsHeaderCopy = true;
            break;
          }
        }
        final bool intentionalSurfaceOverlap = rawLabel['allowCardOverlap'] == true;
        if (!overlapsCardCopy && !overlapsHeaderCopy &&
            (!overlapsCard || intentionalSurfaceOverlap)) {
          safeLabels.add(rawLabel);
        }
      }
      layout['labels'] = safeLabels;
    }
    layout['familyCompositionProfile'] = profileIndex;
    output.add(layout);
  }
  return output;
}

double _numberValue(Object? value, double fallback) =>
    value is num && value.isFinite ? value.toDouble() : fallback;

List<Map<String, Object?>> _buildEmergencyFamilySlides(Map<String, Object?> spec, {int familyOrderIndex = 0}) {
  final String fa = _stringValue(spec['nameFa']).isEmpty ? 'قالب تخصصی' : _stringValue(spec['nameFa']);
  final String en = _stringValue(spec['nameEn']).isEmpty ? 'Specialist template' : _stringValue(spec['nameEn']);
  List<String> list(String key, String prefix) {
    final List<String> values = _stringList(spec[key]).where((String item) => item.trim().isNotEmpty).take(3).toList();
    while (values.length < 3) {
      values.add('$prefix ${values.length + 1}');
    }
    return values;
  }
  final List<String> dimensionsFa = list('dimensionsFa', 'بُعد تخصصی');
  final List<String> dimensionsEn = list('dimensionsEn', 'Specialist dimension');
  final List<String> metricsFa = list('metricsFa', 'معیار سنجش');
  final List<String> metricsEn = list('metricsEn', 'Measurement metric');
  final List<String> scenariosFa = list('scenariosFa', 'سناریوی کاربرد');
  final List<String> scenariosEn = list('scenariosEn', 'Use-case scenario');
  final List<String> risksFa = list('risksFa', 'ریسک و محدودیت');
  final List<String> risksEn = list('risksEn', 'Risk and limitation');
  final List<String> actionsFa = list('actionsFa', 'اقدام اجرایی');
  final List<String> actionsEn = list('actionsEn', 'Practical action');
  final List<String> titlesFa = _stringList(spec['slideTitlesFa']);
  final List<String> titlesEn = _stringList(spec['slideTitlesEn']);
  final List<String> focusFa = _stringList(spec['slideFocusFa']);
  final List<String> focusEn = _stringList(spec['slideFocusEn']);
  const List<String> roles = <String>[
    'cover', 'summary', 'context', 'scope', 'framework', 'methodology', 'baseline',
    'comparison', 'findings', 'case', 'objectives', 'solution', 'evidence', 'risk',
    'impact', 'framework', 'roadmap', 'recommendations', 'evidence', 'closing',
  ];
  final List<Map<String, Object?>> slides = List<Map<String, Object?>>.generate(nativeFamilySlideCount, (int i) {
    final List<String> pointSetFa = switch (i) {
      1 || 6 || 9 || 10 || 17 => metricsFa,
      3 || 8 || 11 || 12 => scenariosFa,
      4 || 13 || 16 => risksFa,
      7 || 14 || 15 || 18 || 19 => actionsFa,
      _ => dimensionsFa,
    };
    final List<String> pointSetEn = switch (i) {
      1 || 6 || 9 || 10 || 17 => metricsEn,
      3 || 8 || 11 || 12 => scenariosEn,
      4 || 13 || 16 => risksEn,
      7 || 14 || 15 || 18 || 19 => actionsEn,
      _ => dimensionsEn,
    };
    final List<String> pointsFa = List<String>.generate(3, (int j) => pointSetFa[(i + j) % 3]);
    final List<String> pointsEn = List<String>.generate(3, (int j) => pointSetEn[(i + j) % 3]);
    final String titleFa = i < titlesFa.length && titlesFa[i].trim().isNotEmpty
        ? titlesFa[i] : (i == 0 ? fa : '$fa · بخش ${i + 1}');
    final String titleEn = i < titlesEn.length && titlesEn[i].trim().isNotEmpty
        ? titlesEn[i] : (i == 0 ? en : '$en · Section ${i + 1}');
    final String focusFaText = i < focusFa.length && focusFa[i].trim().isNotEmpty
        ? focusFa[i] : 'تمرکز تخصصی $fa: ${pointsFa[0]}';
    final String focusEnText = i < focusEn.length && focusEn[i].trim().isNotEmpty
        ? focusEn[i] : 'Specialist focus for $en: ${pointsEn[0]}';
    final List<String> detailsFa = List<String>.generate(3, (int j) =>
      'در $fa، «${pointsFa[j]}» را با «${metricsFa[(i + j) % 3]}» بسنجید؛ سناریوی «${scenariosFa[(i + j) % 3]}» و ریسک «${risksFa[(i + j) % 3]}» را در تصمیم ثبت کنید.');
    final List<String> detailsEn = List<String>.generate(3, (int j) =>
      'For $en, evaluate “${pointsEn[j]}” with “${metricsEn[(i + j) % 3]}”; document “${scenariosEn[(i + j) % 3]}” and “${risksEn[(i + j) % 3]}” in the decision.');
    return <String, Object?>{
      'index': i + 1,
      'role': roles[i],
      'titleFa': titleFa,
      'titleEn': titleEn,
      'purposeFa': i == 0 ? _stringValue(spec['overviewFa']) : '$focusFaText؛ این بخش به تصمیم و اقدام تخصصی در $fa پیوند می‌خورد.',
      'purposeEn': i == 0 ? _stringValue(spec['overviewEn']) : '$focusEnText. This section connects the subject to a practical decision in $en.',
      'focusFa': focusFaText,
      'focusEn': focusEnText,
      'pointsFa': pointsFa,
      'pointsEn': pointsEn,
      'detailsFa': detailsFa,
      'detailsEn': detailsEn,
      'speakerNoteFa': 'یادداشت ارائه‌دهنده: «$focusFaText» را با معیارها، سناریوها، ریسک‌ها و اقدام‌های مرتبط توضیح دهید.',
      'speakerNoteEn': 'Speaker note: explain “$focusEnText” using the related metrics, scenarios, risks, and actions.',
      'directionFa': 'rtl', 'directionEn': 'ltr', 'canvasWidth': 1600, 'canvasHeight': 900,
    };
  }, growable: false);
  return _orderFamilyRecords(slides, familyOrderIndex);
}

List<Map<String, Object?>> _buildEmergencyNativeLayouts({
  required String familyGroupId,
  required String theme,
  required String accent,
  required String background,
  int familyOrderIndex = 0,
}) {
  final bool dark = theme == 'dark';
  final int visualProfile = _familyVisualProfile(familyGroupId);
  final String surface = dark ? '#142B40' : '#FFFFFF';
  final String surfaceAlt = dark ? '#1A344C' : '#EDF4FA';
  final String foreground = dark ? '#F3F7FC' : '#172B43';
  final String muted = dark ? '#B5C7D8' : '#526B82';
  final String outline = dark ? '#34516B' : '#D9E5EF';
  final String backgroundGradient = _gradientForGroup(familyGroupId, background, accent, dark);
  final double recoveryRadiusAdjustment = switch (familyGroupId) {
    'learning_knowledge' => 5,
    'business_organizations' => -5,
    'public_law_health_social' => 2,
    'science_engineering_built' => -8,
    'technology_digital_communications' => -2,
    'mobility_commerce_services' => 7,
    'culture_performance' => 10,
    _ => 0,
  };
  const List<String> layoutTypes = <String>[
    'cover-hero', 'executive-kpis', 'agenda-rail', 'context-split', 'problem-callouts',
    'objective-milestones', 'data-column-chart', 'comparison-table', 'evidence-quote',
    'case-study-split', 'process-timeline', 'solution-feature', 'performance-line-graph',
    'risk-matrix', 'chapter-divider', 'implementation-roadmap', 'control-checklist',
    'impact-feature', 'action-plan-table', 'closing-hero',
  ];
  const List<String> transitions = <String>[
    'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal',
    'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide',
    'drop', 'swirl', 'curtain', 'checker',
  ];

  Map<String, Object?> shape(double x, double y, double w, double h, String fill, {
    String border = '#00000000', double borderWidth = 0, double radius = 20,
  }) => <String, Object?>{
    'x': x, 'y': y, 'w': w, 'h': h, 'fill': fill,
    'borderColor': border, 'borderWidth': borderWidth,
    'borderRadius': radius, 'opacity': 1,
  };
  Map<String, Object?> text(double x, double y, double w, double h, double size, String color, {
    int weight = 700,
    String align = 'start',
    double lineHeight = 1.45,
  }) => <String, Object?>{
    'x': x,
    'y': y,
    'w': w,
    'h': h,
    'fontSize': size,
    'weight': weight,
    'color': color,
    'align': align,
    'lineHeight': lineHeight,
    'opacity': 1,
  };
  Map<String, Object?> card(double x, double y, double w, double h, int index, {
    String? fill, double radius = 20,
  }) {
    final bool compact = h < 190;
    final bool veryCompact = h < 140;
    final bool narrow = w < 280;
    final double inset = veryCompact ? 12 : (narrow ? 14 : 20);
    final double titleTop = compact ? (veryCompact ? 27 : (narrow ? 28 : 36)) : 48;
    final double titleHeight = compact ? (veryCompact ? 24 : (narrow ? 42 : 30)) : 48;
    final double bodyTop = titleTop + titleHeight + (compact ? 4 : 9);
    final double bodyHeight = math.max(26.0, h - bodyTop - inset).toDouble();
    return <String, Object?>{
      'card': shape(x, y, w, h, fill ?? surface, border: outline, borderWidth: 1, radius: (radius + recoveryRadiusAdjustment).clamp(8, 42).toDouble()),
      'index': text(x + inset, y + (compact ? 7 : 14), w - inset * 2, compact ? 19 : 26, compact ? 10 : 14, accent, weight: 850),
      'title': text(x + inset, y + titleTop, w - inset * 2, titleHeight, veryCompact ? 15.5 : (narrow ? 15.8 : (compact ? 16 : 24)), foreground, weight: 800),
      'body': text(x + inset, y + bodyTop, w - inset * 2, bodyHeight, veryCompact ? 11.2 : (compact ? 11.4 : 16), muted, weight: 450),
    };
  }

  final List<Map<String, Object?>> layouts = List<Map<String, Object?>>.generate(nativeFamilySlideCount, (int i) {
    final List<Map<String, Object?>> cards = <Map<String, Object?>>[];
    final List<Map<String, Object?>> visuals = <Map<String, Object?>>[];
    final List<Map<String, Object?>> labels = <Map<String, Object?>>[];
    String dataPresentation = 'cards';
    String chartType = 'column';
    double noteY = 0;

    switch (i) {
      case 0: // Cover.
        cards.add(card(118, 380, 930, 300, 0, radius: 32));
        visuals.add(<String, Object?>{'suffix': 'cover-ring', 'shape': 'ellipse', 'style': shape(1110, 130, 350, 350, surfaceAlt, radius: 175)});
        visuals.add(<String, Object?>{'suffix': 'cover-core', 'shape': 'ellipse', 'style': shape(1200, 220, 170, 170, accent, radius: 85)});
        break;
      case 1:
        for (int j = 0; j < 3; j++) {
          cards.add(card(112 + j * 478, 390, 420, 238, j, fill: j == 1 ? surfaceAlt : surface, radius: 26));
        }
        noteY = 690;
        break;
      case 2:
        visuals.add(<String, Object?>{'suffix': 'agenda-rail', 'shape': 'roundedRectangle', 'style': shape(245, 365, 6, 330, outline, radius: 3)});
        for (int j = 0; j < 3; j++) {
          final double y = 350 + j * 142;
          visuals.add(<String, Object?>{'suffix': 'agenda-node-$j', 'shape': 'ellipse', 'style': shape(223, y + 28, 50, 50, accent, radius: 25)});
          cards.add(card(330, y, 1135 - j * 45, 124, j, fill: j == 1 ? surfaceAlt : surface, radius: 18));
        }
        break;
      case 3:
        cards.add(card(112, 370, 820, 350, 0, radius: 26));
        cards.add(card(970, 370, 518, 165, 1, fill: surfaceAlt, radius: 24));
        cards.add(card(970, 555, 518, 165, 2, radius: 24));
        break;
      case 4:
        cards.add(card(112, 390, 850, 320, 0, radius: 24));
        cards.add(card(1000, 390, 488, 145, 1, fill: surfaceAlt, radius: 24));
        cards.add(card(1000, 565, 488, 145, 2, radius: 24));
        visuals.add(<String, Object?>{'suffix': 'problem-diamond', 'shape': 'diamond', 'style': shape(1428, 310, 44, 44, accent, radius: 5)});
        break;
      case 5:
        visuals.add(<String, Object?>{'suffix': 'milestone-rule', 'shape': 'roundedRectangle', 'style': shape(160, 405, 1280, 6, outline, radius: 3)});
        for (int j = 0; j < 3; j++) {
          final double x = 112 + j * 478;
          visuals.add(<String, Object?>{'suffix': 'milestone-$j', 'shape': 'ellipse', 'style': shape(x + 184, 382, 48, 48, accent, radius: 24)});
          cards.add(card(x, 455, 420, 255, j, fill: j == 1 ? surfaceAlt : surface, radius: 22));
        }
        break;
      case 6:
        dataPresentation = 'chart';
        chartType = 'column';
        visuals.add(<String, Object?>{'suffix': 'chart-accent', 'shape': 'roundedRectangle', 'style': shape(112, 380, 14, 340, accent, radius: 7)});
        noteY = 752;
        break;
      case 7:
        dataPresentation = 'table';
        visuals.add(<String, Object?>{'suffix': 'table-frame', 'shape': 'roundedRectangle', 'style': shape(112, 374, 1376, 372, surface, border: outline, borderWidth: 1.3, radius: 20)});
        noteY = 758;
        break;
      case 8:
        cards.add(card(112, 390, 700, 330, 0, fill: surfaceAlt, radius: 28));
        cards.add(card(850, 390, 638, 150, 1, radius: 22));
        cards.add(card(850, 570, 638, 150, 2, fill: surfaceAlt, radius: 22));
        labels.add(<String, Object?>{'allowCardOverlap': true, 'style': text(150, 420, 90, 60, 54, accent, weight: 900), 'textFa': '«', 'textEn': '“'});
        break;
      case 9:
        cards.add(card(112, 380, 610, 340, 0, radius: 26));
        cards.add(card(770, 380, 718, 160, 1, fill: surfaceAlt, radius: 22));
        cards.add(card(770, 560, 718, 160, 2, radius: 22));
        break;
      case 10:
        visuals.add(<String, Object?>{'suffix': 'process-line', 'shape': 'roundedRectangle', 'style': shape(250, 520, 1100, 8, surfaceAlt, radius: 4)});
        for (int j = 0; j < 3; j++) {
          final double x = 112 + j * 478;
          visuals.add(<String, Object?>{'suffix': 'process-node-$j', 'shape': 'ellipse', 'style': shape(x + 175, 495, 60, 60, accent, radius: 30)});
          cards.add(card(x, 590, 420, 155, j, fill: j == 1 ? surfaceAlt : surface, radius: 20));
        }
        break;
      case 11:
        cards.add(card(112, 372, 900, 360, 0, radius: 30));
        cards.add(card(1050, 372, 438, 170, 1, fill: surfaceAlt, radius: 22));
        cards.add(card(1050, 562, 438, 170, 2, radius: 22));
        visuals.add(<String, Object?>{'suffix': 'solution-rail', 'shape': 'roundedRectangle', 'style': shape(1020, 385, 7, 330, accent, radius: 4)});
        break;
      case 12:
        dataPresentation = 'graph';
        chartType = 'line';
        visuals.add(<String, Object?>{'suffix': 'graph-side-panel', 'shape': 'roundedRectangle', 'style': shape(112, 390, 235, 330, surfaceAlt, border: outline, borderWidth: 1, radius: 22)});
        cards.add(card(112, 390, 235, 150, 0, fill: surface, radius: 18));
        cards.add(card(112, 560, 235, 160, 1, fill: surfaceAlt, radius: 18));
        noteY = 752;
        break;
      case 13:
        cards.add(card(112, 376, 660, 160, 0, fill: surfaceAlt, radius: 18));
        cards.add(card(816, 376, 672, 160, 1, radius: 18));
        cards.add(card(112, 562, 660, 160, 2, radius: 18));
        visuals.add(<String, Object?>{'suffix': 'risk-quadrant', 'shape': 'roundedRectangle', 'style': shape(816, 562, 672, 160, accent, radius: 18)});
        break;
      case 14:
        visuals.add(<String, Object?>{'suffix': 'chapter-band', 'shape': 'roundedRectangle', 'style': shape(0, 330, 1600, 360, surfaceAlt, radius: 0)});
        visuals.add(<String, Object?>{'suffix': 'chapter-bar', 'shape': 'roundedRectangle', 'style': shape(112, 382, 14, 250, accent, radius: 7)});
        visuals.add(<String, Object?>{'suffix': 'chapter-ring', 'shape': 'ellipse', 'style': shape(1180, 345, 270, 270, '#00000000', border: accent, borderWidth: 9, radius: 135)});
        cards.add(card(390, 385, 340, 250, 0, fill: surface, radius: 22));
        cards.add(card(770, 385, 340, 250, 1, fill: surfaceAlt, radius: 22));
        labels.add(<String, Object?>{'style': text(1210, 438, 210, 80, 62, accent, weight: 900, align: 'center'), 'textFa': '۰۲', 'textEn': '02'});
        break;
      case 15:
        visuals.add(<String, Object?>{'suffix': 'roadmap-path', 'shape': 'roundedRectangle', 'style': shape(190, 555, 1220, 6, outline, radius: 3)});
        for (int j = 0; j < 3; j++) {
          final double x = 112 + j * 478;
          visuals.add(<String, Object?>{'suffix': 'roadmap-node-$j', 'shape': 'ellipse', 'style': shape(x + 178, 528, 58, 58, accent, radius: 29)});
          cards.add(card(x, 390, 420, 115, j, radius: 18));
          cards.add(card(x, 610, 420, 120, j + 3, fill: surfaceAlt, radius: 18));
        }
        break;
      case 16:
        for (int j = 0; j < 3; j++) {
          final double y = 365 + j * 126;
          visuals.add(<String, Object?>{'suffix': 'check-$j', 'shape': 'ellipse', 'style': shape(130, y + 27, 38, 38, surfaceAlt, border: accent, borderWidth: 2, radius: 19)});
          cards.add(card(195, y, 1293, 112, j, fill: j == 1 ? surfaceAlt : surface, radius: 16));
        }
        break;
      case 17:
        cards.add(card(112, 380, 560, 330, 0, fill: surfaceAlt, radius: 28));
        cards.add(card(710, 380, 778, 150, 1, radius: 22));
        cards.add(card(710, 558, 778, 152, 2, fill: surfaceAlt, radius: 22));
        break;
      case 18:
        dataPresentation = 'table';
        visuals.add(<String, Object?>{'suffix': 'action-table-accent', 'shape': 'roundedRectangle', 'style': shape(112, 370, 1376, 9, accent, radius: 4)});
        noteY = 758;
        break;
      case 19:
        visuals.add(<String, Object?>{'suffix': 'closing-ring', 'shape': 'ellipse', 'style': shape(1040, 210, 440, 440, surfaceAlt, radius: 220)});
        cards.add(card(160, 360, 920, 330, 0, radius: 30));
        labels.add(<String, Object?>{'style': text(1110, 505, 310, 80, 36, accent, weight: 850, align: 'center'), 'textFa': 'سپاس از همراهی شما', 'textEn': 'THANK YOU'});
        break;
    }

    final double titleY = i == 0 || i == 14 || i == 19 ? 128 : 142;
    final double titleSize = i == 0 || i == 14 || i == 19 ? 58 : 44;
    return <String, Object?>{
      'index': i + 1,
      'layoutType': layoutTypes[i],
      'transition': transitions[i],
      'transitionDuration': .55 + ((i % 4) * .12),
      'dataPresentation': dataPresentation,
      'chartType': chartType,
      'visualProfile': visualProfile,
      'theme': <String, Object?>{'background': background},
      'slide': <String, Object?>{
        'w': 1600, 'h': 900, 'background': background,
        'backgroundImage': i == 0 || i == 14 || i == 19 ? '' : backgroundGradient, 'borderRadius': 0, 'boxShadow': '',
      },
      'visuals': visuals,
      'labels': labels,
      'orbs': i == 0 || i == 14 || i == 19 ? <Object?>[] : <Object?>[
        <String, Object?>{...shape(1320, -135, 320, 320, surfaceAlt, radius: 160), 'shape': 'ellipse', 'opacity': .35},
      ],
      'eyebrow': text(112, i == 0 ? 66 : 60, 1180, 30, 15, accent, weight: 800),
      'pageNumber': text(1360, i == 0 ? 66 : 60, 125, 32, 16, muted, align: 'center'),
      'titleMark': shape(i == 0 ? 150 : 112, titleY - 18, 84, 8, accent, radius: 4),
      'title': text(i == 0 ? 150 : 112, i == 19 ? 170 : titleY, i == 0 ? 900 : (i == 19 ? 1190 : 1376), 84, titleSize, foreground, weight: 900),
      'purpose': i == 0
          ? text(150, 252, 900, 104, 18, muted, weight: 450, align: 'start', lineHeight: 1.5)
          : text(116, titleY + 92, 1368, 76, 19, muted, weight: 450),
      'cards': cards,
      'editableNote': noteY > 0 ? <String, Object?>{
        'panel': shape(140, noteY, 1320, 54, surfaceAlt, border: outline, borderWidth: .8, radius: 14),
        'content': text(164, noteY + 10, 1272, 34, 14, muted, weight: 650),
        'textContent': 'NATIVE EDITABLE ELEMENTS',
      } : <String, Object?>{},
      'footer': <String, Object?>{'x': 112, 'y': 846, 'w': 1376, 'h': 2, 'borderTopWidth': i == 0 || i == 19 ? 0 : 1.1, 'borderTopColor': outline},
      'footerChildren': i == 0 || i == 19 ? <Object?>[] : <Object?>[
        text(112, 858, 500, 24, 12, muted),
        text(920, 858, 568, 24, 12, muted, weight: 550, align: 'end'),
      ],
    };
  }, growable: false);
  return _applyFamilyCompositionProfile(
    _orderFamilyRecords(layouts, familyOrderIndex), familyOrderIndex,
  );
}

/// Public recovery builder used by the app when it must reconstruct a single
/// corrupted variant without ever falling back to repeated generic slides.
List<Map<String, Object?>> buildNativeRecoveryLayouts({
  required String familyGroupId,
  required String theme,
  required String accent,
  required String background,
  int familyOrderIndex = 0,
}) => _buildEmergencyNativeLayouts(
  familyGroupId: familyGroupId,
  theme: theme,
  accent: accent,
  background: background,
  familyOrderIndex: familyOrderIndex,
);

List<Map<String, Object?>> _buildFamilySlides(Map<String, Object?> spec, {required int familyOrderIndex}) {
  final String nameFa = _stringValue(spec['nameFa']);
  final String nameEn = _stringValue(spec['nameEn']);
  final String overviewFa = _stringValue(spec['overviewFa']);
  final String overviewEn = _stringValue(spec['overviewEn']);
  final List<String> dimensionsFa = _stringList(spec['dimensionsFa']);
  final List<String> dimensionsEn = _stringList(spec['dimensionsEn']);
  final List<String> metricsFa = _stringList(spec['metricsFa']);
  final List<String> metricsEn = _stringList(spec['metricsEn']);
  final List<String> scenariosFa = _stringList(spec['scenariosFa']);
  final List<String> scenariosEn = _stringList(spec['scenariosEn']);
  final List<String> risksFa = _stringList(spec['risksFa']);
  final List<String> risksEn = _stringList(spec['risksEn']);
  final List<String> actionsFa = _stringList(spec['actionsFa']);
  final List<String> actionsEn = _stringList(spec['actionsEn']);
  final List<String> authoredTitlesFa = _stringList(spec['slideTitlesFa']);
  final List<String> authoredTitlesEn = _stringList(spec['slideTitlesEn']);
  final List<String> authoredFocusFa = _stringList(spec['slideFocusFa']);
  final List<String> authoredFocusEn = _stringList(spec['slideFocusEn']);
  final List<String> authoredPurposesFa = _stringList(spec['slidePurposesFa']);
  final List<String> authoredPurposesEn = _stringList(spec['slidePurposesEn']);
  final List<List<String>> authoredPointsFa = _stringMatrix(spec['slidePointsFa']);
  final List<List<String>> authoredPointsEn = _stringMatrix(spec['slidePointsEn']);
  final List<List<String>> authoredDetailsFa = _stringMatrix(spec['slideDetailsFa']);
  final List<List<String>> authoredDetailsEn = _stringMatrix(spec['slideDetailsEn']);
  final List<String> authoredSpeakerNotesFa = _stringList(spec['speakerNotesFa']);
  final List<String> authoredSpeakerNotesEn = _stringList(spec['speakerNotesEn']);
  if (<List<String>>[
    dimensionsFa, dimensionsEn, metricsFa, metricsEn, scenariosFa,
    scenariosEn, risksFa, risksEn, actionsFa, actionsEn,
  ].any((List<String> values) => values.length != 3)) {
    throw FormatException('Family $nameFa must declare three bilingual dimensions, metrics, scenarios, risks, and actions.');
  }
  if (authoredTitlesFa.length != nativeFamilySlideCount ||
      authoredTitlesEn.length != nativeFamilySlideCount ||
      authoredFocusFa.length != nativeFamilySlideCount ||
      authoredFocusEn.length != nativeFamilySlideCount) {
    throw FormatException('Family $nameFa must declare twenty bilingual slide titles and focus statements.');
  }
  void validateOptionalTextList(List<String> values, String field) {
    if (values.isNotEmpty && values.length != nativeFamilySlideCount) {
      throw FormatException('Family $nameFa field $field must contain twenty entries when supplied.');
    }
  }
  void validateOptionalMatrix(List<List<String>> values, String field) {
    if (values.isNotEmpty && (values.length != nativeFamilySlideCount ||
        values.any((List<String> row) => row.length != 3 || row.any((String item) => item.trim().isEmpty)))) {
      throw FormatException('Family $nameFa field $field must contain twenty rows of three non-empty strings.');
    }
  }
  validateOptionalTextList(authoredPurposesFa, 'slidePurposesFa');
  validateOptionalTextList(authoredPurposesEn, 'slidePurposesEn');
  validateOptionalTextList(authoredSpeakerNotesFa, 'speakerNotesFa');
  validateOptionalTextList(authoredSpeakerNotesEn, 'speakerNotesEn');
  validateOptionalMatrix(authoredPointsFa, 'slidePointsFa');
  validateOptionalMatrix(authoredPointsEn, 'slidePointsEn');
  validateOptionalMatrix(authoredDetailsFa, 'slideDetailsFa');
  validateOptionalMatrix(authoredDetailsEn, 'slideDetailsEn');

  final List<Map<String, Object?>> slides = <Map<String, Object?>>[];
  for (int i = 0; i < nativeFamilySlideCount; i++) {
    final List<String> focusSetFa = switch (i) {
      1 || 9 || 10 || 17 => metricsFa,
      3 || 11 || 12 => scenariosFa,
      4 || 16 => risksFa,
      7 || 14 || 15 || 18 || 19 => actionsFa,
      _ => dimensionsFa,
    };
    final List<String> focusSetEn = switch (i) {
      1 || 9 || 10 || 17 => metricsEn,
      3 || 11 || 12 => scenariosEn,
      4 || 16 => risksEn,
      7 || 14 || 15 || 18 || 19 => actionsEn,
      _ => dimensionsEn,
    };
    final List<String> supportFa = i == 16 ? risksFa : (i == 15 || i == 18 || i == 19 ? actionsFa : metricsFa);
    final List<String> supportEn = i == 16 ? risksEn : (i == 15 || i == 18 || i == 19 ? actionsEn : metricsEn);
    final List<String> pointTitlesFa = authoredPointsFa.length == nativeFamilySlideCount
        ? authoredPointsFa[i]
        : List<String>.generate(3, (int j) => focusSetFa[(i + j) % 3]);
    final List<String> pointTitlesEn = authoredPointsEn.length == nativeFamilySlideCount
        ? authoredPointsEn[i]
        : List<String>.generate(3, (int j) => focusSetEn[(i + j) % 3]);
    final List<String> detailsFa = authoredDetailsFa.length == nativeFamilySlideCount
        ? authoredDetailsFa[i]
        : List<String>.generate(3, (int j) => _detailFa(
            nameFa,
            pointTitlesFa[j],
            supportFa[(i + j) % 3],
            scenariosFa[(i + j) % 3],
            risksFa[(i + j) % 3],
            actionsFa[(i + j) % 3],
            i,
            j,
          ));
    final List<String> detailsEn = authoredDetailsEn.length == nativeFamilySlideCount
        ? authoredDetailsEn[i]
        : List<String>.generate(3, (int j) => _detailEn(
            nameEn,
            pointTitlesEn[j],
            supportEn[(i + j) % 3],
            scenariosEn[(i + j) % 3],
            risksEn[(i + j) % 3],
            actionsEn[(i + j) % 3],
            i,
            j,
          ));
    final String titleFa = authoredTitlesFa[i].trim();
    final String titleEn = authoredTitlesEn[i].trim();
    final String focusFa = authoredFocusFa[i].trim();
    final String focusEn = authoredFocusEn[i].trim();
    final String purposeFa = authoredPurposesFa.length == nativeFamilySlideCount
        ? authoredPurposesFa[i]
        : (i == 0
            ? overviewFa
            : '$focusFa؛ این بخش نشان می‌دهد چگونه این موضوع در حوزهٔ «$nameFa» به تصمیم، اجرا و نتیجهٔ قابل سنجش تبدیل می‌شود.');
    final String purposeEn = authoredPurposesEn.length == nativeFamilySlideCount
        ? authoredPurposesEn[i]
        : (i == 0
            ? overviewEn
            : '$focusEn. This section explains how it becomes a measurable decision, delivery activity, or outcome in $nameEn.');
    final String noteFa = authoredSpeakerNotesFa.length == nativeFamilySlideCount
        ? authoredSpeakerNotesFa[i]
        : 'یادداشت ارائه‌دهنده: دربارهٔ «$focusFa» با تکیه بر «${pointTitlesFa[0]}»، «${pointTitlesFa[1]}» و «${pointTitlesFa[2]}» توضیح دهید؛ فرض‌ها و شواهد را از هم جدا نگه دارید.';
    final String noteEn = authoredSpeakerNotesEn.length == nativeFamilySlideCount
        ? authoredSpeakerNotesEn[i]
        : 'Speaker note: develop “$focusEn” through “${pointTitlesEn[0]}”, “${pointTitlesEn[1]}”, and “${pointTitlesEn[2]}”; distinguish assumptions from evidence.';

    slides.add(<String, Object?>{
      'index': i + 1,
      'role': _slideRoles[i],
      'titleFa': titleFa,
      'titleEn': titleEn,
      'purposeFa': purposeFa,
      'purposeEn': purposeEn,
      'focusFa': focusFa,
      'focusEn': focusEn,
      'pointsFa': pointTitlesFa,
      'pointsEn': pointTitlesEn,
      'detailsFa': detailsFa,
      'detailsEn': detailsEn,
      'speakerNoteFa': noteFa,
      'speakerNoteEn': noteEn,
      'directionFa': 'rtl',
      'directionEn': 'ltr',
      'canvasWidth': 1600,
      'canvasHeight': 900,
    });
  }
  return List<Map<String, Object?>>.unmodifiable(
    _orderFamilyRecords(
      slides,
      familyOrderIndex,
      preserveAuthoredOrder: spec['preserveAuthoredOrder'] == true,
    ),
  );
}

List<Map<String, Object?>> _buildNativeLayouts({
  required String familyId,
  required String familyGroupId,
  required String theme,
  required String accent,
  required String background,
  required int familyOrderIndex,
}) {
  final bool dark = theme == 'dark';
  final String panel = dark ? '#10263A' : '#FFFFFF';
  final String panelAlt = dark ? '#142E44' : '#EDF4FA';
  final String primaryText = dark ? '#F3F7FC' : '#172B43';
  final String secondaryText = dark ? '#B5C7D8' : '#526B82';
  final String outline = dark ? '#2A4862' : '#D8E4EE';
  final String accentSoft = _withAlpha(accent, dark ? 0x28 : 0x20);
  final String gradient = _gradientForGroup(familyGroupId, background, accent, dark);
  final int visualProfile = _familyVisualProfile(familyId);
  final double profileRadiusAdjustment = <double>[-5, -2, 1, 4, 7, 0, 3][visualProfile];
  final double familyRadiusAdjustment = switch (familyGroupId) {
    'learning_knowledge' => 5,
    'business_organizations' => -5,
    'public_law_health_social' => 2,
    'science_engineering_built' => -8,
    'technology_digital_communications' => -2,
    'mobility_commerce_services' => 7,
    'culture_performance' => 10,
    _ => 0,
  };
  const List<String> transitions = <String>[
    'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal',
    'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide',
    'drop', 'swirl', 'curtain', 'checker',
  ];

  Map<String, Object?> shape(double x, double y, double w, double h, String fill, {
    String border = '#00000000', double borderWidth = 0, double radius = 20,
    String? shadow,
  }) => <String, Object?>{
    'x': x, 'y': y, 'w': w, 'h': h, 'fill': fill,
    'borderColor': border, 'borderWidth': borderWidth,
    'borderRadius': radius, 'opacity': 1,
    ...?(shadow == null ? null : <String, Object?>{'boxShadow': shadow}),
  };

  Map<String, Object?> text(double x, double y, double w, double h, {
    double size = 20, int weight = 400, String? color,
    String align = 'start', double lineHeight = 1.45,
  }) => <String, Object?>{
    'x': x, 'y': y, 'w': w, 'h': h, 'fontSize': size,
    'weight': weight, 'color': color ?? primaryText,
    'align': align, 'lineHeight': lineHeight, 'opacity': 1,
  };

  Map<String, Object?> card(double x, double y, double w, double h, int index, {
    String? fill, double radius = 20, bool stripe = true,
  }) {
    final bool compact = h < 190;
    final bool veryCompact = h < 140;
    final bool narrow = w < 280;
    final double inset = compact ? (veryCompact ? 12 : 14) : (narrow ? 14 : 24);
    final double titleTop = compact ? (veryCompact ? 27 : (narrow ? 28 : 35)) : 57;
    final double titleHeight = compact
        ? (veryCompact ? 24.0 : (narrow ? 42.0 : math.max(24.0, math.min(30.0, h * .23)).toDouble()))
        : math.min(64.0, h * .26).toDouble();
    final double bodyTop = titleTop + titleHeight + (compact ? 4 : 11);
    final double bodyHeight = math.max(26.0, h - bodyTop - inset).toDouble();
    return <String, Object?>{
      'card': <String, Object?>{
        ...shape(x, y, w, h, fill ?? panel, border: outline, borderWidth: visualProfile.isEven ? 1.1 : 1.45,
          radius: (radius + familyRadiusAdjustment + profileRadiusAdjustment).clamp(6, 48).toDouble(),
          shadow: dark
            ? '0 ${12 + visualProfile}px ${26 + visualProfile * 2}px #00000035'
            : '0 ${8 + visualProfile}px ${20 + visualProfile * 2}px #29476612'),
        if (stripe) 'before': <String, Object?>{
          'left': 0, 'top': compact ? 12 : 18, 'width': 5,
          'height': math.max(12.0, h - (compact ? 24 : 36)).toDouble(),
          'backgroundColor': accent, 'borderRadius': 5, 'opacity': .92,
        },
      },
      'index': text(x + inset, y + (compact ? 8 : 18), w - inset * 2, compact ? 22 : 30,
        size: veryCompact ? 10.5 : (compact ? 11.2 : 15), weight: 850, color: accent),
      'title': text(x + inset, y + titleTop, w - inset * 2, titleHeight,
        size: veryCompact ? 15.5 : (narrow ? 15.8 : (compact ? 16.8 : 23)), weight: 800, color: primaryText, lineHeight: 1.24),
      'body': text(x + inset, y + bodyTop, w - inset * 2, bodyHeight,
        size: veryCompact ? 11.2 : (compact ? 11.4 : 16), weight: 450, color: secondaryText, lineHeight: compact ? 1.28 : 1.42),
    };
  }

  final List<Map<String, Object?>> layouts = <Map<String, Object?>>[];
  for (int index = 0; index < nativeFamilySlideCount; index++) {
    final int pattern = index;
    final List<Map<String, Object?>> cards = <Map<String, Object?>>[];
    final List<Map<String, Object?>> visuals = <Map<String, Object?>>[];
    final List<Map<String, Object?>> labels = <Map<String, Object?>>[];
    final double titleY = pattern == 0 || pattern == 14 || pattern == 19 ? 128 : 142;
    final double titleSize = pattern == 0 || pattern == 14 || pattern == 19 ? 58 : 44;
    final double purposeY = titleY + (pattern == 0 ? 112 : 86);
    String dataPresentation = 'cards';
    String chartType = 'column';
    double noteY = 790;
    double titleWidth = 1376;
    double titleX = 112;

    switch (pattern) {
      case 0: // Cover: editorial hero, oversized number and brand-like geometry.
        cards.add(card(118, 390, 930, 300, 0, radius: 32, stripe: false));
        visuals.add(<String, Object?>{'suffix': 'cover-orbit', 'shape': 'ellipse', 'style': shape(1110, 130, 360, 360, accentSoft, radius: 180)});
        visuals.add(<String, Object?>{'suffix': 'cover-orbit-core', 'shape': 'ellipse', 'style': shape(1200, 220, 180, 180, accent, radius: 90)});
        visuals.add(<String, Object?>{'suffix': 'cover-bar', 'shape': 'roundedRectangle', 'style': shape(118, 730, 780, 10, accent, radius: 5)});
        noteY = 0;
        titleX = 150;
        titleWidth = 900;
        break;
      case 1: // Executive summary: three horizontal KPI-like cards.
        cards.add(card(112, 390, 420, 238, 0, radius: 26));
        cards.add(card(590, 390, 420, 238, 1, fill: panelAlt, radius: 26));
        cards.add(card(1068, 390, 420, 238, 2, radius: 26));
        for (int j = 0; j < 3; j++) {
          visuals.add(<String, Object?>{'suffix': 'summary-dot-$j', 'shape': 'ellipse', 'style': shape(440 + j * 478, 660, 18, 18, accent, radius: 9)});
        }
        noteY = 700;
        break;
      case 2: // Agenda: vertical chapter rail and staggered section blocks.
        visuals.add(<String, Object?>{'suffix': 'agenda-rail', 'shape': 'roundedRectangle', 'style': shape(248, 360, 6, 330, outline, radius: 3)});
        for (int j = 0; j < 3; j++) {
          final double y = 350 + j * 142;
          visuals.add(<String, Object?>{'suffix': 'agenda-node-$j', 'shape': 'ellipse', 'style': shape(226, y + 26, 50, 50, accent, radius: 25)});
          cards.add(card(330, y, 1135 - (j * 45), 134, j, fill: j == 1 ? panelAlt : panel, radius: 18));
        }
        noteY = 0;
        break;
      case 3: // Context: asymmetrical two-column split.
        cards.add(card(112, 370, 820, 350, 0, radius: 26));
        cards.add(card(970, 370, 518, 165, 1, fill: panelAlt, radius: 24));
        cards.add(card(970, 555, 518, 165, 2, radius: 24));
        noteY = 0;
        break;
      case 4: // Problem: warning band plus a focused side callout.
        cards.add(card(112, 390, 850, 320, 0, radius: 24));
        cards.add(card(1000, 390, 488, 145, 1, fill: accentSoft, radius: 24));
        cards.add(card(1000, 565, 488, 145, 2, radius: 24));
        visuals.add(<String, Object?>{'suffix': 'problem-marker', 'shape': 'diamond', 'style': shape(1430, 312, 44, 44, accent, radius: 5)});
        noteY = 0;
        break;
      case 5: // Objectives: three milestone columns with a top progress rule.
        visuals.add(<String, Object?>{'suffix': 'objective-rule', 'shape': 'roundedRectangle', 'style': shape(160, 405, 1280, 6, outline, radius: 3)});
        for (int j = 0; j < 3; j++) {
          final double x = 112 + j * 478;
          visuals.add(<String, Object?>{'suffix': 'objective-node-$j', 'shape': 'ellipse', 'style': shape(x + 184, 382, 48, 48, accent, radius: 24)});
          cards.add(card(x, 455, 420, 255, j, fill: j == 1 ? panelAlt : panel, radius: 22));
        }
        noteY = 0;
        break;
      case 6: // Metrics chart.
        dataPresentation = 'chart';
        chartType = 'column';
        visuals.add(<String, Object?>{'suffix': 'chart-accent-top', 'shape': 'roundedRectangle', 'style': shape(112, 380, 14, 340, accent, radius: 7)});
        noteY = 752;
        break;
      case 7: // Comparison table.
        dataPresentation = 'table';
        visuals.add(<String, Object?>{'suffix': 'table-frame', 'shape': 'roundedRectangle', 'style': shape(112, 374, 1376, 372, panel, border: outline, borderWidth: 1.3, radius: 20)});
        noteY = 758;
        break;
      case 8: // Findings: large quote/evidence panel and two insight cards.
        cards.add(card(112, 390, 700, 330, 0, fill: accentSoft, radius: 28, stripe: false));
        cards.add(card(850, 390, 638, 150, 1, radius: 22));
        cards.add(card(850, 570, 638, 150, 2, fill: panelAlt, radius: 22));
        visuals.add(<String, Object?>{'suffix': 'evidence-quote-mark', 'shape': 'ellipse', 'style': shape(160, 420, 56, 56, accent, radius: 28)});
        noteY = 0;
        break;
      case 9: // Case study: left narrative and right step-by-step flow.
        cards.add(card(112, 380, 610, 340, 0, radius: 26));
        for (int j = 0; j < 2; j++) {
          final double y = 380 + j * 178;
          cards.add(card(770, y, 718, 160, j + 1, fill: j == 0 ? panelAlt : panel, radius: 22));
        }
        noteY = 0;
        break;
      case 10: // Process: horizontal connected stages.
        visuals.add(<String, Object?>{'suffix': 'process-line', 'shape': 'roundedRectangle', 'style': shape(250, 520, 1100, 8, accentSoft, radius: 4)});
        for (int j = 0; j < 3; j++) {
          final double x = 112 + j * 478;
          visuals.add(<String, Object?>{'suffix': 'process-node-$j', 'shape': 'ellipse', 'style': shape(x + 175, 495, 60, 60, accent, radius: 30)});
          cards.add(card(x, 590, 420, 155, j, fill: j == 1 ? panelAlt : panel, radius: 20));
        }
        noteY = 0;
        break;
      case 11: // Method / solution: a large feature panel with vertical rail.
        cards.add(card(112, 372, 900, 360, 0, radius: 30, stripe: false));
        cards.add(card(1050, 372, 438, 170, 1, fill: panelAlt, radius: 22));
        cards.add(card(1050, 562, 438, 170, 2, radius: 22));
        visuals.add(<String, Object?>{'suffix': 'solution-rail', 'shape': 'roundedRectangle', 'style': shape(1020, 385, 7, 330, accent, radius: 4)});
        noteY = 0;
        break;
      case 12: // Line graph with two supporting metric cards in the side rail.
        dataPresentation = 'graph';
        chartType = 'line';
        visuals.add(<String, Object?>{'suffix': 'graph-side-panel', 'shape': 'roundedRectangle', 'style': shape(112, 390, 235, 330, panelAlt, border: outline, borderWidth: 1, radius: 22)});
        cards.add(card(112, 390, 235, 150, 0, fill: panel, radius: 18, stripe: false));
        cards.add(card(112, 560, 235, 160, 1, fill: panelAlt, radius: 18, stripe: false));
        noteY = 752;
        break;
      case 13: // Risk matrix: asymmetric 2x2 with clear quadrant anchors.
        cards.add(card(112, 376, 660, 160, 0, fill: panelAlt, radius: 18));
        cards.add(card(816, 376, 672, 160, 1, radius: 18));
        cards.add(card(112, 562, 660, 160, 2, radius: 18));
        visuals.add(<String, Object?>{'suffix': 'risk-matrix-corner', 'shape': 'roundedRectangle', 'style': shape(816, 562, 672, 160, accentSoft, radius: 18)});
        noteY = 0;
        break;
      case 14: // Chapter divider: chapter marker, two editorial highlights and a clear visual anchor.
        visuals.add(<String, Object?>{'suffix': 'chapter-band', 'shape': 'roundedRectangle', 'style': shape(0, 330, 1600, 360, accentSoft, radius: 0)});
        visuals.add(<String, Object?>{'suffix': 'chapter-left-bar', 'shape': 'roundedRectangle', 'style': shape(112, 382, 14, 250, accent, radius: 7)});
        visuals.add(<String, Object?>{'suffix': 'chapter-ring', 'shape': 'ellipse', 'style': shape(1180, 345, 270, 270, '#00000000', border: accent, borderWidth: 9, radius: 135)});
        cards.add(card(390, 385, 340, 250, 0, fill: panel, radius: 22, stripe: false));
        cards.add(card(770, 385, 340, 250, 1, fill: panelAlt, radius: 22, stripe: false));
        labels.add(<String, Object?>{'style': text(1210, 438, 210, 80, size: 62, weight: 900, color: accent, align: 'center'), 'textFa': '۰۲', 'textEn': '02'});
        noteY = 0;
        break;
      case 15: // Roadmap: three milestones on a path.
        visuals.add(<String, Object?>{'suffix': 'roadmap-path', 'shape': 'roundedRectangle', 'style': shape(190, 555, 1220, 6, outline, radius: 3)});
        for (int j = 0; j < 3; j++) {
          final double x = 112 + j * 478;
          visuals.add(<String, Object?>{'suffix': 'roadmap-node-$j', 'shape': 'ellipse', 'style': shape(x + 178, 528, 58, 58, accent, radius: 29)});
          cards.add(card(x, 390, 420, 115, j, radius: 18));
          cards.add(card(x, 610, 420, 120, j, fill: panelAlt, radius: 18, stripe: false));
        }
        noteY = 0;
        break;
      case 16: // Risk and control checklist.
        for (int j = 0; j < 3; j++) {
          final double y = 365 + j * 126;
          visuals.add(<String, Object?>{'suffix': 'check-icon-$j', 'shape': 'ellipse', 'style': shape(130, y + 27, 38, 38, accentSoft, border: accent, borderWidth: 2, radius: 19)});
          cards.add(card(195, y, 1293, 104, j, fill: j == 1 ? panelAlt : panel, radius: 16, stripe: false));
        }
        noteY = 0;
        break;
      case 17: // Impact: one large number / two supporting tiles.
        cards.add(card(112, 380, 560, 330, 0, fill: accentSoft, radius: 28, stripe: false));
        cards.add(card(710, 380, 778, 150, 1, radius: 22));
        cards.add(card(710, 558, 778, 152, 2, fill: panelAlt, radius: 22));
        noteY = 0;
        break;
      case 18: // Action-plan table.
        dataPresentation = 'table';
        visuals.add(<String, Object?>{'suffix': 'action-table-accent', 'shape': 'roundedRectangle', 'style': shape(112, 370, 1376, 9, accent, radius: 4)});
        noteY = 758;
        break;
      case 19: // Closing: concise next-step panel and strong closing signature.
        visuals.add(<String, Object?>{'suffix': 'closing-wash', 'shape': 'roundedRectangle', 'style': <String, Object?>{
          'x': 0, 'y': 0, 'w': 1600, 'h': 900, 'fill': '#00000000',
          'backgroundImage': gradient, 'borderColor': '#00000000', 'borderWidth': 0,
          'borderRadius': 0, 'opacity': 1,
        }});
        visuals.add(<String, Object?>{'suffix': 'closing-circle', 'shape': 'ellipse', 'style': shape(1040, 210, 440, 440, accentSoft, radius: 220)});
        cards.add(card(160, 360, 920, 330, 0, radius: 30, stripe: false));
        labels.add(<String, Object?>{'style': text(1110, 505, 310, 80, size: 36, weight: 850, color: accent, align: 'center'), 'textFa': 'سپاس از همراهی شما', 'textEn': 'THANK YOU'});
        noteY = 0;
        titleWidth = 1160;
        break;
      default:
        cards.add(card(112, 390, 420, 240, 0));
    }

    final double actualPurposeY = pattern == 0 ? 252 : (pattern == 14 ? 250 : purposeY);
    final double actualPurposeH = pattern == 0 ? 104 : (pattern == 19 ? 82 : 76);
    final double actualTitleY = pattern == 19 ? 170 : titleY;
    final double actualTitleSize = pattern == 19 ? 56 : titleSize;
    final double headerY = pattern == 0 ? 66 : 60;

    // Seven distinct subject identities. These are native editable vector
    // motifs, not raster decorations, and remain consistent within a family.
    switch (familyGroupId) {
      case 'learning_knowledge':
        visuals.add(<String, Object?>{'suffix': 'family-book-left', 'shape': 'roundedRectangle', 'style': shape(1510, 94, 24, 34, accentSoft, border: accent, borderWidth: 1, radius: visualProfile.isEven ? 4 : 9)});
        visuals.add(<String, Object?>{'suffix': 'family-book-right', 'shape': 'roundedRectangle', 'style': shape(1536, 94, 24, 34, panelAlt, border: outline, borderWidth: 1, radius: visualProfile.isEven ? 4 : 9)});
        break;
      case 'business_organizations':
        for (int j = 0; j < 3; j++) {
          visuals.add(<String, Object?>{'suffix': 'family-business-bar-$j', 'shape': 'roundedRectangle', 'style': shape(1508 + j * 18, 124 - (j * 10), 12, 12 + j * 10, accent, radius: visualProfile.isEven ? 2 : 6)});
        }
        break;
      case 'public_law_health_social':
        visuals.add(<String, Object?>{'suffix': 'family-civic-rail', 'shape': 'roundedRectangle', 'style': shape(1530, 88, 4, 45, outline, radius: 2)});
        for (int j = 0; j < 3; j++) {
          visuals.add(<String, Object?>{'suffix': 'family-civic-node-$j', 'shape': 'ellipse', 'style': shape(1521, 88 + j * 18, 22, 22, j == 1 ? accent : panelAlt, border: accent, borderWidth: 1, radius: 11)});
        }
        break;
      case 'science_engineering_built':
        visuals.add(<String, Object?>{'suffix': 'family-science-grid', 'shape': 'gridPattern', 'style': shape(1510, 92, 48, 42, '#00000000', border: accentSoft, borderWidth: 2, radius: 3)});
        break;
      case 'technology_digital_communications':
        visuals.add(<String, Object?>{'suffix': 'family-network-link-a', 'shape': 'roundedRectangle', 'style': shape(1519, 108, 36, 3, accent, radius: 2)});
        visuals.add(<String, Object?>{'suffix': 'family-network-link-b', 'shape': 'roundedRectangle', 'style': shape(1535, 96, 3, 32, accent, radius: 2)});
        for (int j = 0; j < 3; j++) {
          visuals.add(<String, Object?>{'suffix': 'family-network-node-$j', 'shape': 'ellipse', 'style': shape(1510 + j * 20, j == 1 ? 91 : 116, 14, 14, j == 1 ? panelAlt : accent, border: accent, borderWidth: 1, radius: 7)});
        }
        break;
      case 'mobility_commerce_services':
        visuals.add(<String, Object?>{'suffix': 'family-route-line', 'shape': 'roundedRectangle', 'style': shape(1508, 110, 54, 4, accent, radius: 2)});
        for (int j = 0; j < 3; j++) {
          visuals.add(<String, Object?>{'suffix': 'family-route-stop-$j', 'shape': 'ellipse', 'style': shape(1506 + j * 24, 101, 22, 22, j == 1 ? panelAlt : accent, border: accent, borderWidth: 1.2, radius: 11)});
        }
        break;
      case 'culture_performance':
        visuals.add(<String, Object?>{'suffix': 'family-culture-orbit', 'shape': 'ellipse', 'style': shape(1510, 88, 48, 48, '#00000000', border: accent, borderWidth: 3, radius: 24)});
        visuals.add(<String, Object?>{'suffix': 'family-culture-core', 'shape': 'ellipse', 'style': shape(1523, 101, 22, 22, accentSoft, border: accent, borderWidth: 1, radius: 11)});
        break;
      default:
        visuals.add(<String, Object?>{'suffix': 'family-product-layers', 'shape': 'roundedRectangle', 'style': shape(1510, 92, 46, 34, accentSoft, border: accent, borderWidth: 1, radius: 9)});
        break;
    }

    layouts.add(<String, Object?>{
      'index': index + 1,
      'layoutType': <String>[
        'cover-hero', 'executive-kpis', 'agenda-rail', 'context-split', 'problem-callouts',
        'objective-milestones', 'data-column-chart', 'comparison-table', 'evidence-quote',
        'case-study-split', 'process-timeline', 'solution-feature', 'performance-line-graph',
        'risk-matrix', 'chapter-divider', 'implementation-roadmap', 'control-checklist',
        'impact-feature', 'action-plan-table', 'closing-hero',
      ][pattern],
      'transition': transitions[pattern],
      'transitionDuration': .55 + ((pattern % 4) * .12),
      'dataPresentation': dataPresentation,
      'chartType': chartType,
      'theme': <String, Object?>{'background': background},
      'slide': <String, Object?>{
        'w': 1600, 'h': 900, 'background': background,
        'backgroundImage': pattern == 19 ? '' : gradient,
        'backgroundSize': 'auto', 'backgroundPosition': '0% 0%',
        'backgroundRepeat': 'no-repeat', 'borderRadius': 0,
        'boxShadow': '',
      },
      'visuals': visuals,
      'labels': labels,
      'orbs': pattern == 0 || pattern == 14 || pattern == 19 ? <Object?>[] : <Object?>[
        if (familyGroupId == 'science_engineering_built' || familyGroupId == 'technology_digital_communications')
          <String, Object?>{...shape(1280, -112, 320, 320, '#00000000', border: accentSoft, borderWidth: 2, radius: 22), 'shape': 'gridPattern', 'opacity': .38}
        else if (familyGroupId == 'mobility_commerce_services') ...<Object?>[
          <String, Object?>{...shape(1220, -90, 300, 300, accentSoft, radius: 150), 'shape': 'ellipse', 'opacity': .35},
          <String, Object?>{...shape(1295, 58, 160, 8, accent, radius: 4), 'shape': 'roundedRectangle', 'opacity': .75},
        ]
        else if (familyGroupId == 'culture_performance') ...<Object?>[
          <String, Object?>{...shape(1280, -120, 330, 330, accentSoft, radius: 165), 'shape': 'ellipse', 'opacity': .42},
          <String, Object?>{...shape(1350, -48, 190, 190, '#00000000', border: accent, borderWidth: 4, radius: 95), 'shape': 'ellipse', 'opacity': .65},
        ]
        else <String, Object?>{...shape(1320, -135, 320, 320, accentSoft, radius: familyGroupId == 'business_organizations' ? 26 : 160), 'shape': familyGroupId == 'business_organizations' ? 'roundedRectangle' : 'ellipse', 'opacity': .42},
      ],
      'eyebrow': text(112, headerY, 1180, 30, size: 15, weight: 800, color: accent),
      'pageNumber': text(1360, headerY, 125, 32, size: 16, weight: 750, color: secondaryText, align: 'center'),
      'titleMark': pattern == 0 || pattern == 14 || pattern == 19
          ? shape(titleX, actualTitleY - 18, 84, 8, accent, radius: 4)
          : shape(112, actualTitleY - 16, 54, 6, accent, radius: 3),
      'title': text(titleX, actualTitleY, titleWidth, 84, size: actualTitleSize, weight: 900, color: primaryText, lineHeight: 1.18),
      'purpose': pattern == 0
          ? text(150, actualPurposeY, 900, actualPurposeH, size: 18, weight: 450, color: secondaryText, align: 'start', lineHeight: 1.5)
          : text(116, actualPurposeY, 1368, actualPurposeH, size: 19, weight: 450, color: secondaryText, lineHeight: 1.55),
      'cards': cards,
      'editableNote': noteY > 0 ? <String, Object?>{
        'panel': shape(140, noteY, 1320, 54, panelAlt, border: outline, borderWidth: .8, radius: 14),
        'content': text(164, noteY + 10, 1272, 34, size: 14, weight: 650, color: secondaryText),
        'textContent': 'NATIVE EDITABLE ELEMENTS',
      } : <String, Object?>{},
      'footer': <String, Object?>{
        'x': 112, 'y': 846, 'w': 1376, 'h': 2,
        'borderTopWidth': pattern == 0 || pattern == 19 ? 0 : 1.1,
        'borderTopColor': outline,
      },
      'footerChildren': pattern == 0 || pattern == 19 ? <Object?>[] : <Object?>[
        text(112, 858, 500, 24, size: 12, weight: 700, color: secondaryText),
        text(920, 858, 568, 24, size: 12, weight: 550, color: secondaryText, align: 'end'),
      ],
    });
  }
  return List<Map<String, Object?>>.unmodifiable(
    _applyFamilyCompositionProfile(
      _orderFamilyRecords(
        layouts,
        familyOrderIndex,
        preserveAuthoredOrder: familyId == 'amitar_slides_intro',
      ),
      familyOrderIndex,
    ),
  );
}

String _detailFa(String family, String point, String metric, String scenario, String risk, String action, int slide, int index) {
  return switch ((slide + index) % 4) {
    0 => 'در $family، «$point» باید با «$metric» و در شرایط قابل تکرار سنجیده شود؛ دامنهٔ نتیجه را دقیق ثبت کنید.',
    1 => 'در سناریوی «$scenario»، «$point» بر کیفیت تصمیم اثر می‌گذارد؛ برای کنترل ریسک «$risk»، اقدام «$action» را اجرا کنید.',
    2 => '«$point» را از فرض اولیه تا خروجی نهایی ردیابی کنید و تغییر «$metric» را در کنار محدودیت‌های محیط بررسی کنید.',
    _ => 'برای کاربرد «$family»، معیار «$metric» را همراه با شواهد، شرایط اجرا و اقدام اصلاحی «$action» گزارش کنید.',
  };
}

String _detailEn(String family, String point, String metric, String scenario, String risk, String action, int slide, int index) {
  return switch ((slide + index) % 4) {
    0 => 'For $family, “$point” should be evaluated using “$metric” under repeatable conditions; document the scope of the result.',
    1 => 'In the “$scenario” scenario, “$point” affects decision quality. Address “$risk” by applying “$action”.',
    2 => 'Trace “$point” from the initial assumption to the final outcome, and review “$metric” against the operating constraints.',
    _ => 'For $family, report “$metric” with evidence, execution conditions, and the corrective action “$action”.',
  };
}

String _paletteForGroup(String familyGroupId) => switch (familyGroupId) {
  'learning_knowledge' => 'mint-learning',
  'business_organizations' => 'executive-sapphire',
  'public_law_health_social' => 'civic-teal',
  'science_engineering_built' => 'precision-graphite',
  'technology_digital_communications' => 'electric-indigo',
  'mobility_commerce_services' => 'route-coral',
  'culture_performance' => 'creative-plum',
  'presentation_software' => 'aurora-product',
  _ => 'azure-professional',
};

String _canvasForGroup(String familyGroupId, String theme) {
  final bool dark = theme == 'dark';
  return switch (familyGroupId) {
    'learning_knowledge' => dark ? '#10261F' : '#F3FAF6',
    'business_organizations' => dark ? '#101F35' : '#F4F7FC',
    'public_law_health_social' => dark ? '#0D282B' : '#F1FAF8',
    'science_engineering_built' => dark ? '#1A202B' : '#F4F6F9',
    'technology_digital_communications' => dark ? '#161831' : '#F5F5FF',
    'mobility_commerce_services' => dark ? '#2B1D25' : '#FFF6F2',
    'culture_performance' => dark ? '#26172F' : '#FBF5FF',
    'presentation_software' => dark ? '#0A1024' : '#F6F7FF',
    _ => dark ? '#081A2B' : '#F5F9FE',
  };
}

String _gradientForGroup(String familyGroupId, String background, String accent, bool dark) {
  final String transparentAccent = _withAlpha(accent, dark ? 0x28 : 0x20);
  final String secondary = switch (familyGroupId) {
    'learning_knowledge' => dark ? '#18382D' : '#E5F4EB',
    'business_organizations' => dark ? '#1B3455' : '#E7EFFB',
    'public_law_health_social' => dark ? '#164044' : '#DDF3EF',
    'science_engineering_built' => dark ? '#293746' : '#E7EDF2',
    'technology_digital_communications' => dark ? '#2B2852' : '#EAE9FF',
    'mobility_commerce_services' => dark ? '#4A2A36' : '#FFE9E0',
    'culture_performance' => dark ? '#43264E' : '#F4E7FA',
    'presentation_software' => dark ? '#171B3B' : '#ECEEFF',
    _ => dark ? '#122D49' : '#E9F2FB',
  };
  return 'radial-gradient(circle at 88% 12%, $transparentAccent 0%, #00000000 34%), linear-gradient(135deg, $background 0%, $secondary 100%)';
}

String _withAlpha(String color, int alpha) {
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(color)) return color;
  return '#${alpha.toRadixString(16).padLeft(2, '0')}${color.substring(1)}';
}

String _stringValue(Object? value) => value is String ? value : '';

List<String> _stringList(Object? value) => value is List
    ? value.whereType<String>().toList(growable: false)
    : const <String>[];

List<List<String>> _stringMatrix(Object? value) => value is List
    ? value
        .whereType<List>()
        .map((List row) => row.whereType<String>().toList(growable: false))
        .toList(growable: false)
    : const <List<String>>[];

String _brightenHex(String hex, double amount) {
  final String normalized = _validHex(hex, '#14B8A6').substring(1);
  final int red = int.parse(normalized.substring(0, 2), radix: 16);
  final int green = int.parse(normalized.substring(2, 4), radix: 16);
  final int blue = int.parse(normalized.substring(4, 6), radix: 16);
  int blend(int channel) => (channel + (255 - channel) * amount).round().clamp(0, 255).toInt();
  return '#${blend(red).toRadixString(16).padLeft(2, '0')}${blend(green).toRadixString(16).padLeft(2, '0')}${blend(blue).toRadixString(16).padLeft(2, '0')}'.toUpperCase();
}

String _validHex(Object? value, String fallback) =>
    value is String && RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(value) ? value.toUpperCase() : fallback;
