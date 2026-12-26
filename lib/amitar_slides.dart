import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb, debugPrint;
import 'package:flutter/gestures.dart';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart' as file_selector;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences/util/legacy_to_async_migration_util.dart';
import 'package:xml/xml.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/html_pdf_renderer_stub.dart'
    if (dart.library.js_interop) 'services/html_pdf_renderer_web.dart'
    if (dart.library.io) 'services/html_pdf_renderer_io.dart' as html_pdf_renderer;
import 'package:amitar_template_core/template_registry.dart' as native_templates;



part 'tools/animation_tools.dart';
part 'tools/arrange_tools.dart';
part 'tools/card_tools.dart';
part 'tools/design_tools.dart';
part 'tools/home_tools.dart';
part 'tools/image_tools.dart';
part 'tools/insert_tools.dart';
part 'tools/ribbon_widgets.dart';
part 'tools/shape_tools.dart';
part 'tools/slide_tools.dart';
part 'tools/slideshow_tools.dart';
part 'tools/text_tools.dart';
part 'tools/transitions_tools.dart';
part 'tools/view_tools.dart';
part 'tools/review_tools.dart';
part 'tools/data_tools.dart';

// ============================================================================
// INLINE DOMAIN MODELS AND CROSS-PLATFORM SERVICES
// Models, file I/O, history compression, HTML, PDF and editable PPTX services
// live in this library by project layout contract. Tool UI remains in lib/tools.
// ============================================================================

class PickedImageData {
  const PickedImageData({
    required this.name,
    required this.extension,
    required this.bytes,
  });

  final String name;
  final String? extension;
  final Uint8List bytes;
}

String amitarInferTextDirection(String text, {required bool preferPersian}) {
  // Resolve the paragraph base direction from the first strong character.
  // Counting all letters can flip a Persian sentence to LTR merely because it
  // contains a longer Latin product name or URL later in the same paragraph.
  for (final int rune in text.runes) {
    final bool rtl = (rune >= 0x0590 && rune <= 0x08FF) ||
        (rune >= 0xFB1D && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF);
    if (rtl) return 'rtl';
    final bool latin = (rune >= 0x0041 && rune <= 0x005A) ||
        (rune >= 0x0061 && rune <= 0x007A) ||
        (rune >= 0x00C0 && rune <= 0x02AF) ||
        (rune >= 0x0370 && rune <= 0x058F);
    if (latin) return 'ltr';
  }
  return preferPersian ? 'rtl' : 'ltr';
}

/// Width allocation for the three-column mobile editor. These values affect
/// only the side docks and the viewport; the slide document remains 1600×900.
({double slides, double properties}) amitarMobileDockWidths(double viewportWidth) {
  final double width = viewportWidth.isFinite ? math.max(0.0, viewportWidth).toDouble() : 0.0;
  if (width <= 0) return (slides: 0.0, properties: 0.0);
  final double minimumCanvas = width < 390 ? 88.0 : 104.0;
  final double requestedSlides = (width * .295).clamp(106.0, 132.0).toDouble();
  final double requestedProperties = (width * .46).clamp(165.0, 198.0).toDouble();
  final double slides = math.min(requestedSlides, math.max(0.0, width - minimumCanvas - 160.0)).toDouble();
  final double properties = math.min(requestedProperties, math.max(0.0, width - minimumCanvas - slides)).toDouble();
  return (slides: slides, properties: properties);
}

/// The phone preview may extend slightly beyond the viewport and pan, but the
/// logical document dimensions and saved element coordinates never change.
double amitarMobileSlidePreviewScale(double rawFitScale) =>
    (rawFitScale * 1.08).clamp(.0001, 1.0).toDouble();

const List<String> _amitarFontFallback = <String>[
  'AmitarArabic',
  'AmitarNaskh',
  'AmitarSans',
  'AmitarSerif',
  'AmitarMono',
];

const List<String> _amitarFontAssetNames = <String>[
  'NotoSans-Regular.ttf',
  'NotoSans-Bold.ttf',
  'NotoSansArabic-Regular.ttf',
  'NotoSansArabic-Bold.ttf',
  'NotoNaskhArabic-Regular.ttf',
  'NotoNaskhArabic-Bold.ttf',
  'NotoSerif-Regular.ttf',
  'NotoSerif-Bold.ttf',
  'NotoSansMono-Regular.ttf',
  'NotoSansMono-Bold.ttf',
  'CloudPersian-400.ttf',
  'CloudPersian-500.ttf',
  'CloudPersian-600.ttf',
  'CloudPersian-700.ttf',
  'CloudLatin-400.ttf',
  'CloudLatin-500.ttf',
  'CloudLatin-600.ttf',
  'CloudLatin-700.ttf',
  'CloudTinos-400.ttf',
  'CloudTinos-700.ttf',
  'CloudTinosItalic-400.ttf',
  'CloudTinosItalic-700.ttf',
  'CloudSymbolsOne-400.ttf',
  'CloudSymbolsTwo-400.ttf',
];

String _safeBase64Payload(Object? value, {required int maxLength}) {
  final String candidate = _boundedString(value, '', maxLength);
  if (candidate.isEmpty) return '';
  if (candidate.length % 4 != 0 || !RegExp(r'^[A-Za-z0-9+/]*={0,2}$').hasMatch(candidate)) return '';
  return candidate;
}

String _safeFontFamily(Object? value, [String fallback = 'AmitarSans']) {
  String canonicalFallback() {
    final String lowerFallback = fallback.trim().toLowerCase();
    if (lowerFallback == 'amitararabic') return 'AmitarArabic';
    if (lowerFallback == 'amitarnaskh') return 'AmitarNaskh';
    if (lowerFallback == 'amitarserif') return 'AmitarSerif';
    if (lowerFallback == 'amitarmono') return 'AmitarMono';
    return 'AmitarSans';
  }

  if (value is! String) return canonicalFallback();
  final String cleaned = value
      .replaceAll(RegExp(r'[\r\n\x00-\x1F{}<>;"\\/]'), '')
      .trim();
  if (cleaned.isEmpty || cleaned.length > 80) return canonicalFallback();
  final String normalized = cleaned.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  if (const <String>{'amitararabic', 'notosansarabic', 'vazirmatn', 'vazir', 'tahoma', 'iransansx', 'iranyekan', 'dana', 'estedad', 'peyda', 'sahel', 'shabnam', 'samim', 'bmitra', 'bnazanin', 'byekan', 'byekanbakh', 'bhoma', 'broya', 'bzar'}.contains(normalized)) {
    return 'AmitarArabic';
  }
  if (const <String>{'amitarnaskh', 'notonaskharabic', 'amiri', 'notonastaliqurdu', 'bnazanin', 'bzar'}.contains(normalized)) {
    return 'AmitarNaskh';
  }
  if (const <String>{'amitarserif', 'notoserif', 'georgia', 'cambria', 'timesnewroman', 'playfairdisplay', 'notoserifarabic', 'notoserifpersian'}.contains(normalized)) {
    return 'AmitarSerif';
  }
  if (const <String>{'amitarmono', 'notosansmono', 'consolas', 'cascadiacode', 'couriernew', 'robotomono'}.contains(normalized)) {
    return 'AmitarMono';
  }
  if (normalized == 'cloudpersian') return 'CloudPersian';
  if (normalized == 'cloudlatin') return 'CloudLatin';
  if (normalized == 'cloudtinos') return 'CloudTinos';
  if (normalized == 'cloudtinositalic') return 'CloudTinosItalic';
  if (normalized == 'cloudsymbolone') return 'CloudSymbolsOne';
  if (normalized == 'cloudsymbolstwo') return 'CloudSymbolsTwo';
  if (const <String>{'amitarsans', 'notosans', 'aptos', 'aptosdisplay', 'arial', 'arialblack', 'bahnschrift', 'calibri', 'candara', 'centurygothic', 'helvetica', 'inter', 'lato', 'montserrat', 'opensans', 'oswald', 'poppins', 'roboto', 'segoeui', 'verdana', 'notosanspersian'}.contains(normalized)) {
    return 'AmitarSans';
  }
  // Never persist a host-only font name: documents remain deterministic across
  // Android, Windows, and Web even when opened on a machine with no user fonts.
  return canonicalFallback();
}

String _fontFamilyForLocale(bool isPersian, {bool title = false, bool serif = false}) {
  if (serif) return isPersian ? 'AmitarNaskh' : 'AmitarSerif';
  if (title) return isPersian ? 'AmitarNaskh' : 'AmitarSans';
  return isPersian ? 'AmitarArabic' : 'AmitarSans';
}


const List<(String, String, String)> _amitarShapeOptions = <(String, String, String)>[
  ('rectangle', 'مستطیل', 'Rectangle'),
  ('roundedRectangle', 'مستطیل گوشه\u200cگرد', 'Rounded rectangle'),
  ('circle', 'دایره', 'Circle'),
  ('ellipse', 'بیضی', 'Ellipse'),
  ('triangle', 'مثلث', 'Triangle'),
  ('rightTriangle', 'مثلث قائم\u200cالزاویه', 'Right triangle'),
  ('isoscelesTriangle', 'مثلث متساوی\u200cالساقین', 'Isosceles triangle'),
  ('diamond', 'لوزی', 'Diamond'),
  ('pentagon', 'پنج\u200cضلعی', 'Pentagon'),
  ('hexagon', 'شش\u200cضلعی', 'Hexagon'),
  ('heptagon', 'هفت\u200cضلعی', 'Heptagon'),
  ('octagon', 'هشت\u200cضلعی', 'Octagon'),
  ('decagon', 'ده\u200cضلعی', 'Decagon'),
  ('dodecagon', 'دوازده\u200cضلعی', 'Dodecagon'),
  ('parallelogram', 'متوازی\u200cالأضلاع', 'Parallelogram'),
  ('trapezoid', 'ذوزنقه', 'Trapezoid'),
  ('parallelogramWide', 'متوازی\u200cالأضلاع عریض', 'Wide parallelogram'),
  ('trapezoidWide', 'ذوزنقه عریض', 'Wide trapezoid'),
  ('hexagonFlat', 'شش\u200cضلعی تخت', 'Flat hexagon'),
  ('octagonFlat', 'هشت\u200cضلعی تخت', 'Flat octagon'),
  ('pentagonFlat', 'پنج\u200cضلعی تخت', 'Flat pentagon'),
  ('diamondTall', 'لوزی کشیده', 'Tall diamond'),
  ('kite', 'بادبادک', 'Kite'),
  ('shield', 'سپر', 'Shield'),
  ('homePlate', 'صفحه پنج\u200cضلعی', 'Home plate'),
  ('arrow', 'فلش راست', 'Right arrow'),
  ('leftArrow', 'فلش چپ', 'Left arrow'),
  ('upArrow', 'فلش بالا', 'Up arrow'),
  ('downArrow', 'فلش پایین', 'Down arrow'),
  ('leftRightArrow', 'فلش دوطرفه', 'Left-right arrow'),
  ('upDownArrow', 'فلش عمودی', 'Up-down arrow'),
  ('quadArrow', 'فلش چهارجهته', 'Quad arrow'),
  ('bentArrow', 'فلش خمیده', 'Bent arrow'),
  ('uTurnArrow', 'فلش دوربرگردان', 'U-turn arrow'),
  ('chevron', 'شورون', 'Chevron'),
  ('leftChevron', 'شورون چپ', 'Left chevron'),
  ('rightChevron', 'شورون راست', 'Right chevron'),
  ('upChevron', 'شورون بالا', 'Up chevron'),
  ('downChevron', 'شورون پایین', 'Down chevron'),
  ('doubleChevron', 'شورون دوتایی', 'Double chevron'),
  ('notchedRightArrow', 'فلش راست فرورفته', 'Notched right arrow'),
  ('stripedRightArrow', 'فلش راست خط\u200cدار', 'Striped right arrow'),
  ('circularArrow', 'فلش چرخشی راست', 'Circular arrow'),
  ('leftCircularArrow', 'فلش چرخشی چپ', 'Left circular arrow'),
  ('downArrowCallout', 'فلش پایین با کادر', 'Down-arrow callout'),
  ('upArrowCallout', 'فلش بالا با کادر', 'Up-arrow callout'),
  ('rectCallout', 'کادر مستطیلی گفت\u200cوگو', 'Rectangular callout'),
  ('wedgeRectCallout', 'کادر مستطیلی دنباله\u200cدار', 'Wedge rectangular callout'),
  ('wedgeRoundRectCallout', 'کادر گوشه\u200cگرد دنباله\u200cدار', 'Wedge round-rect callout'),
  ('wedgeEllipseCallout', 'کادر بیضی دنباله\u200cدار', 'Wedge ellipse callout'),
  ('speechBubble', 'گفت\u200cوگو', 'Speech bubble'),
  ('callout', 'کال\u200cاوت', 'Callout'),
  ('cloud', 'ابر', 'Cloud'),
  ('cloudCallout', 'ابر گفت\u200cوگو', 'Cloud callout'),
  ('leftRightCallout', 'کادر دوطرفه', 'Left-right callout'),
  ('line', 'خط', 'Line'),
  ('arc', 'کمان', 'Arc'),
  ('arcUp', 'کمان رو به بالا', 'Arc up'),
  ('arcDown', 'کمان رو به پایین', 'Arc down'),
  ('leftBrace', 'آکولاد چپ', 'Left brace'),
  ('rightBrace', 'آکولاد راست', 'Right brace'),
  ('leftBracket', 'کروشه چپ', 'Left bracket'),
  ('rightBracket', 'کروشه راست', 'Right bracket'),
  ('bracketPair', 'دو کروشه', 'Bracket pair'),
  ('bracePair', 'دو آکولاد', 'Brace pair'),
  ('leftRightBracket', 'کروشه دوطرفه', 'Left-right bracket'),
  ('leftRightBrace', 'آکولاد دوطرفه', 'Left-right brace'),
  ('rightAngle', 'زاویه راست', 'Right angle'),
  ('wave', 'موج', 'Wave'),
  ('doubleWave', 'موج دوتایی', 'Double wave'),
  ('cube', 'مکعب', 'Cube'),
  ('cylinder', 'استوانه', 'Cylinder'),
  ('can', 'قوطی', 'Can'),
  ('frame', 'قاب توخالی', 'Frame'),
  ('plaque', 'لوح', 'Plaque'),
  ('star4', 'ستاره چهارپر', '4-point star'),
  ('star', 'ستاره پنج\u200cپر', '5-point star'),
  ('star6', 'ستاره شش\u200cپر', '6-point star'),
  ('star8', 'ستاره هشت\u200cپر', '8-point star'),
  ('star12', 'ستاره دوازده\u200cپر', '12-point star'),
  ('star16', 'ستاره شانزده\u200cپر', '16-point star'),
  ('heart', 'قلب', 'Heart'),
  ('teardrop', 'قطره', 'Teardrop'),
  ('cross', 'صلیب', 'Cross'),
  ('plus', 'علامت جمع', 'Plus'),
  ('notchedRectangle', 'مستطیل فرورفته', 'Notched rectangle'),
  ('snipRoundRectangle', 'مستطیل گوشه\u200cبریده', 'Snip-round rectangle'),
  ('donut', 'حلقه', 'Donut'),
  ('pie', 'دایره برشی', 'Pie'),
  ('pieWedge', 'قطاع دایره', 'Pie wedge'),
  ('moon', 'ماه', 'Moon'),
  ('sun', 'خورشید', 'Sun'),
  ('lightningBolt', 'صاعقه', 'Lightning bolt'),
  ('smileyFace', 'صورت خندان', 'Smiley face'),
  ('noSymbol', 'علامت ممنوع', 'No symbol'),
  ('irregularSeal1', 'مهر نامنظم یک', 'Irregular seal 1'),
  ('irregularSeal2', 'مهر نامنظم دو', 'Irregular seal 2'),
  ('leftRightRibbon', 'ریبون دوطرفه', 'Left-right ribbon'),
  ('ribbon', 'روبان', 'Ribbon'),
  ('notchedPentagon', 'پنج\u200cضلعی فرورفته', 'Notched pentagon'),
];

final Set<String> _amitarShapeIds = _amitarShapeOptions.map((option) => option.$1).toSet();
const Set<String> _amitarOpenShapeIds = <String>{'line', 'arc', 'leftBrace', 'rightBrace', 'leftBracket', 'rightBracket', 'bracketPair', 'bracePair', 'leftRightBracket', 'leftRightBrace', 'arcUp', 'arcDown'};

const List<(String, String)> _amitarShapePaletteNames = <(String, String)>[
  ('اشکال هندسی پایه', 'Basic geometric shapes'),
  ('فلش‌ها و کادرهای راهنما', 'Arrows and callouts'),
  ('نمودارها و اتصال‌دهنده‌ها', 'Diagrams and connectors'),
  ('نمادها و شکل‌های تزئینی', 'Symbols and decorative shapes'),
];

/// Content cards have their own structural catalogue. Each ID selects a distinct
/// surface path, decoration system, or multi-region layout, independently of
/// the vector-shape catalogue.
const List<(String, String, String)> _amitarCardStyleOptions = <(String, String, String)>[
  ('classic', 'کلاسیک', 'Classic'),
  ('topAccent', 'نوار بالایی', 'Top accent'),
  ('sideStart', 'نوار کناری آغاز', 'Leading rail'),
  ('sideEnd', 'نوار کناری پایان', 'Trailing rail'),
  ('headerBand', 'سربرگ رنگی', 'Header band'),
  ('footerBand', 'پاورقی رنگی', 'Footer band'),
  ('splitPanel', 'پنل دو‌بخشی', 'Split panel'),
  ('quotePanel', 'نقل‌قول', 'Quote panel'),
  ('badgeCorner', 'نشان گوشه', 'Corner badge'),
  ('stepCard', 'مرحله‌ای', 'Step card'),
  ('metricCard', 'آماری', 'Metric card'),
  ('metricSplit', 'آمار دو‌بخشی', 'Split metric'),
  ('iconBadge', 'نشان دایره‌ای', 'Icon badge'),
  ('iconPanel', 'پنل نماد', 'Icon panel'),
  ('outlineCard', 'کادر خطی', 'Outline card'),
  ('doubleOutline', 'کادر دولایه', 'Double outline'),
  ('insetPanel', 'پنل داخلی', 'Inset panel'),
  ('cornerRibbon', 'ریبون گوشه', 'Corner ribbon'),
  ('titleRule', 'خط زیر عنوان', 'Title rule'),
  ('pillHeader', 'عنوان کپسولی', 'Pill header'),
  ('timelineCard', 'زمان‌بندی', 'Timeline card'),
  ('featureCard', 'ویژگی برجسته', 'Feature card'),
  ('compareCard', 'مقایسه‌ای', 'Comparison card'),
  ('highlightCard', 'تأکیدی', 'Highlight card'),
  ('minimalCard', 'مینیمال', 'Minimal card'),
  ('softPanel', 'سطح نرم', 'Soft panel'),
  ('layeredCard', 'لایه‌ای', 'Layered card'),
  ('labelRail', 'برچسب کناری', 'Label rail'),
  ('bottomRule', 'خط پایانی', 'Bottom rule'),
  ('stackedCard', 'چیدمان پشته‌ای', 'Stacked card'),
  ('plainCard', 'کارت ساده', 'Plain card'),
  ('roundedCard', 'کارت گوشه‌گرد', 'Rounded card'),
  ('letterCard', 'کارت نامه‌ای', 'Letter card'),
  ('scrollCard', 'کارت طوماری', 'Scroll card'),
  ('titleCard', 'کارت عنوان‌دار', 'Title card'),
  ('sidebarCard', 'کارت سایدباردار', 'Sidebar card'),
  ('twoColumnCard', 'کارت دو ستونه', 'Two-column card'),
  ('twoRowCard', 'کارت دو ردیفه', 'Two-row card'),
  ('newspaperCard', 'کارت روزنامه‌ای', 'Newspaper card'),
  ('ticketCard', 'کارت بلیت', 'Ticket card'),
  ('tabbedCard', 'کارت زبانه‌دار', 'Tabbed card'),
  ('foldedCard', 'کارت تاخورده', 'Folded card'),
  ('frameCard', 'کارت قاب‌دار', 'Framed card'),
  ('quoteLargeCard', 'کارت نقل‌قول بزرگ', 'Large quote card'),
  ('timelineRailCard', 'کارت خط زمان', 'Timeline rail card'),
  ('statsGridCard', 'کارت جدول آماری', 'Stats grid card'),
  ('mediaCard', 'کارت رسانه‌ای', 'Media card'),
  ('noteCard', 'کارت یادداشت', 'Note card'),
  ('checklistCard', 'کارت فهرست کارها', 'Checklist card'),
  ('bannerCard', 'کارت بنری', 'Banner card'),
];

final Set<String> _amitarCardStyleIds = _amitarCardStyleOptions.map((option) => option.$1).toSet();

String _normalizeCardStyle(String value) {
  if (_amitarCardStyleIds.contains(value)) return value;
  // Migrate old projects that stored a vector silhouette as a card style.
  if (value == 'rectangle') return 'minimalCard';
  if (value == 'roundedRectangle') return 'classic';
  return 'classic';
}

int _cardStyleIndex(String value) {
  final int index = _amitarCardStyleOptions.indexWhere((option) => option.$1 == value);
  return index < 0 ? 0 : index;
}

String _cardStyleLabel(String value, bool fa) {
  for (final (String id, String labelFa, String labelEn) in _amitarCardStyleOptions) {
    if (id == value) return fa ? labelFa : labelEn;
  }
  return fa ? 'کلاسیک' : 'Classic';
}

(String, String) _splitCardText(String value) {
  final List<String> lines = value.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  if (lines.isEmpty) return ('', '');
  final String title = lines.first.trim();
  final String body = lines.skip(1).join('\n').trim();
  return (title, body);
}

class PresentationDocument {
  PresentationDocument({
    required this.id,
    required this.title,
    required List<SlideModel> slides,
    this.paletteId = 'aurora',
    this.width = 1600,
    this.height = 900,
    this.locale = 'fa',
    this.version = 1,
    this.sourceTemplateId,
    this.templateSessionUncommitted = false,
  }) : slides = List<SlideModel>.of(slides, growable: true);

  final String id;
  String title;
  /// An owned, growable collection. Native template families may build their
  /// authored slide sequence with `growable: false`; keeping that source list
  /// directly made every structural edit (insert/remove/reorder) throw
  /// `UnsupportedError`. Copying at the document boundary makes the document
  /// the single mutable owner while leaving the canonical template untouched.
  final List<SlideModel> slides;
  String paletteId;
  double width;
  double height;
  String locale;
  int version;
  String? sourceTemplateId;
  /// Runtime-only transaction flag. It is intentionally not serialized: a
  /// saved .amslides file is always a committed, resumable project.
  bool templateSessionUncommitted;

  Map<String, Object?> toJson() => <String, Object?>{
        'format': 'amitar-slides',
        'formatVersion': version,
        'id': id,
        'title': title,
        'paletteId': paletteId,
        'width': width,
        'height': height,
        'locale': locale,
        if (sourceTemplateId != null && sourceTemplateId!.isNotEmpty) 'sourceTemplateId': sourceTemplateId,
        'slides': slides.map((SlideModel s) => s.toJson()).toList(),
      };

  factory PresentationDocument.fromJson(Map<String, Object?> json) {
    if (json['format'] != 'amitar-slides') {
      throw const FormatException('Unsupported AmitarSlides project format.');
    }
    final int formatVersion = json['formatVersion'] is num ? (json['formatVersion'] as num).toInt() : 1;
    if (formatVersion != 1) {
      throw FormatException('Unsupported project version: $formatVersion.');
    }
    final Object? rawSlides = json['slides'];
    if (rawSlides is! List) {
      throw const FormatException('Project slides are missing or invalid.');
    }
    if (rawSlides.isEmpty || rawSlides.length > 500) {
      throw const FormatException('A project must contain between 1 and 500 slides.');
    }
    final List<SlideModel> slides = <SlideModel>[];
    int totalImagePayloadLength = 0;
    final Set<String> slideIds = <String>{};
    for (int index = 0; index < rawSlides.length; index++) {
      final Object? item = rawSlides[index];
      if (item is! Map) continue;
      final Map<String, Object?> slideJson = item.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
      SlideModel slide = SlideModel.fromJson(slideJson);
      if (!slideIds.add(slide.id)) {
        final String uniqueId = 'slide-${index + 1}-${DateTime.now().microsecondsSinceEpoch}';
        slide = SlideModel(
          id: uniqueId, title: slide.title, background: slide.background,
          templateId: slide.templateId, transition: slide.transition,
          transitionDuration: slide.transitionDuration, hidden: slide.hidden,
          speakerNotes: slide.speakerNotes,
          backgroundImageData: slide.backgroundImageData,
          canvasRadius: slide.canvasRadius,
          canvasShadow: slide.canvasShadow,
          canvasBorderColor: slide.canvasBorderColor,
          canvasBorderWidth: slide.canvasBorderWidth,
          templateSlideIndex: slide.templateSlideIndex,
          elements: slide.elements,
        );
        slideIds.add(uniqueId);
      }
      totalImagePayloadLength += slide.backgroundImageData.length;
      totalImagePayloadLength += slide.elements.fold<int>(0, (int total, SlideElement element) => total + element.imageData.length);
      if (totalImagePayloadLength > 48 * 1024 * 1024) {
        throw const FormatException('The total embedded image and template-background payload in a project cannot exceed 48 MB.');
      }
      slides.add(slide);
    }
    if (slides.isEmpty) throw const FormatException('The project does not contain valid slides.');
    if (slides.every((SlideModel slide) => slide.hidden)) {
      slides.first.hidden = false;
    }

    double dimension(Object? value, double fallback) {
      if (value is num) {
        final double parsed = value.toDouble();
        if (parsed.isFinite && parsed >= 160 && parsed <= 10000) return parsed;
      }
      return fallback;
    }

    double width = dimension(json['width'], 1600);
    double height = dimension(json['height'], 900);
    final double aspectRatio = width / height;
    if (!aspectRatio.isFinite || aspectRatio < .25 || aspectRatio > 4) {
      width = 1600;
      height = 900;
    }
    final String requestedLocale = json['locale'] is String ? json['locale'] as String : 'fa';
    final String rawTitle = _boundedString(json['title'], 'Untitled presentation', 256).trim();
    final String rawPalette = _boundedString(json['paletteId'], 'aurora', 40);
    const Set<String> allowedPalettes = <String>{
      'aurora', 'ocean', 'violet', 'sunset', 'forest', 'winter', 'spring', 'autumn',
      'rose', 'summer', 'nowruz', 'yalda', 'newyear', 'corporate', 'monochrome',
      'midnight', 'mint', 'berry', 'amber', 'slate', 'lavender', 'crimson', 'teal',
    };
    return PresentationDocument(
      id: _safeIdentifier(json['id'], 'amitar-project'),
      title: rawTitle.isEmpty ? 'Untitled presentation' : rawTitle,
      slides: slides,
      paletteId: allowedPalettes.contains(rawPalette) ? rawPalette : 'aurora',
      width: width,
      height: height,
      locale: requestedLocale == 'en' ? 'en' : 'fa',
      version: formatVersion,
      sourceTemplateId: json['sourceTemplateId'] is String ? (json['sourceTemplateId'] as String).trim() : null,
      templateSessionUncommitted: false,
    );
  }

  factory PresentationDocument.starter({bool isPersian = true}) {
    final String title = isPersian ? 'ارائهٔ جدید' : 'New presentation';
    final SlideModel slide = SlideModel(
      id: 'starter-slide',
      title: title,
      background: '#F4F7FB',
      templateId: isPersian ? 'amitar_slides_intro-fa-light' : 'amitar_slides_intro-en-light',
      elements: <SlideElement>[
        SlideElement(
          id: 'starter-title',
          type: 'text',
          x: 120,
          y: 120,
          width: 1360,
          height: 150,
          text: title,
          fontSize: 56,
          fontWeight: 800,
          bold: true,
          fontFamily: isPersian ? 'CloudPersian' : 'CloudLatin',
          textColor: '#142D47',
          alignment: isPersian ? 'right' : 'left',
          direction: isPersian ? 'rtl' : 'ltr',
          zIndex: 1,
        ),
        SlideElement(
          id: 'starter-subtitle',
          type: 'text',
          x: 120,
          y: 300,
          width: 1360,
          height: 90,
          text: isPersian ? 'محتوای خود را وارد کنید و از قالب‌های بومی AmitarSlides استفاده کنید.' : 'Add your content and choose a native AmitarSlides template.',
          fontSize: 26,
          fontFamily: isPersian ? 'CloudPersian' : 'CloudLatin',
          textColor: '#526B84',
          alignment: isPersian ? 'right' : 'left',
          direction: isPersian ? 'rtl' : 'ltr',
          zIndex: 2,
        ),
      ],
    );
    return PresentationDocument(
      id: 'amitar-project-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      slides: <SlideModel>[slide],
      paletteId: 'aurora',
      width: 1600,
      height: 900,
      locale: isPersian ? 'fa' : 'en',
    );
  }
}

// ============================================================================
// MODELS — slide element
// ============================================================================

/// Ribbon presets cover the full 0–8 second range in quarter-second steps.
/// Custom values remain unrestricted by this preset list (up to the model's
/// safety ceiling of one hour).
final List<double> amitarAnimationDurationPresets = List<double>.generate(
  33,
  (int index) => index * 0.25,
  growable: false,
);
final List<double> amitarInspectorAnimationDurationPresets = List<double>.generate(33, (int index) => index * 0.25, growable: false);

double normalizeAnimationDuration(Object? value) {
  final double requested = value is num && value.toDouble().isFinite ? value.toDouble() : 3.0;
  // Ribbon and inspector share the same 0..8s quarter-step preset grid.
  // Both also accept arbitrary values, including values outside that grid.
  // Keep millisecond precision for file interoperability and animation timing.
  final double bounded = requested.clamp(0.0, 3600.0).toDouble();
  return (bounded * 1000).round() / 1000;
}

String _formatAnimationSeconds(double seconds) => seconds.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');

bool _isLegacyTemplateBackgroundElementId(String id) {
  const List<String> backgroundSuffixes = <String>[
    '-native-layout-slide-background-grid',
    '-native-layout-slide-background-layer-',
    '-native-layout-slide-wash',
    '-native-layout-orb-',
    '-native-layout-header-rule',
  ];
  return backgroundSuffixes.any(id.contains);
}

/// Shared visual ordering for the editor and every export backend. Template
/// backplates stay below the editor grid, then normal editable objects follow
/// their user-controlled z-index.
int _compareSlideVisualLayers(SlideElement a, SlideElement b) {
  final int layerOrder = (a.isBackgroundLayer ? 0 : 1).compareTo(b.isBackgroundLayer ? 0 : 1);
  return layerOrder == 0 ? a.zIndex.compareTo(b.zIndex) : layerOrder;
}

class SlideElement {
  const SlideElement({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.text = '',
    this.fill = '#FFFFFF',
    this.textColor = '#172033',
    this.borderColor = '#00000000',
    this.fontSize = 34,
    this.fontWeight = 0,
    this.lineHeight = 0,
    this.letterSpacing = 0,
    this.fontFamily = 'AmitarSans',
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.alignment = 'left',
    this.direction = 'auto',
    this.shape = 'rectangle',
    this.imageData = '',
    this.imageMime = 'image/png',
    this.imageFit = 'cover',
    this.opacity = 1,
    this.radius = 18,
    this.radiusTopLeft = -1,
    this.radiusTopRight = -1,
    this.radiusBottomRight = -1,
    this.radiusBottomLeft = -1,
    this.fillGradient = '',
    this.fillGradientSize = 'auto',
    this.fillGradientPosition = '0% 0%',
    this.fillGradientRepeat = 'repeat',
    this.boxShadow = '',
    this.borderWidth = 0,
    this.animation = 'none',
    this.animationDuration = 3.0,
    this.locked = false,
    this.visible = true,
    this.rotation = 0,
    this.zIndex = 0,
    this.isBackgroundLayer = false,
  });

  final String id;
  final String type; // text | image | shape | card | table | chart | icon
  final double x;
  final double y;
  final double width;
  final double height;
  final String text;
  final String fill;
  final String textColor;
  final String borderColor;
  final double fontSize;
  /// Explicit CSS-like weight (100..900); zero keeps the legacy bold flag.
  final int fontWeight;
  /// Unitless line-height multiplier; zero keeps the renderer default.
  final double lineHeight;
  /// Additional tracking in logical pixels, matching CSS letter-spacing.
  final double letterSpacing;
  final String fontFamily;
  final bool bold;
  final bool italic;
  final bool underline;
  final String alignment;
  final String direction;
  final String shape;
  final String imageData; // base64 payload for portable .amslides projects
  final String imageMime;
  final String imageFit;
  final double opacity;
  final double radius;
  final double radiusTopLeft;
  final double radiusTopRight;
  final double radiusBottomRight;
  final double radiusBottomLeft;
  /// CSS-compatible gradient and shadow values retained for native rendering and export.
  final String fillGradient;
  /// Per-layer CSS background geometry for native gradient objects.
  final String fillGradientSize;
  final String fillGradientPosition;
  final String fillGradientRepeat;
  final String boxShadow;
  final double borderWidth;
  final String animation;
  final double animationDuration;
  final bool locked;
  final bool visible;
  final double rotation;
  final int zIndex;
  /// True for native template backplates and decorative background vectors.
  /// The editor renders these below the grid and foreground slide content.
  final bool isBackgroundLayer;

  SlideElement copyWith({
    String? id,
    String? type,
    double? x,
    double? y,
    double? width,
    double? height,
    String? text,
    String? fill,
    String? textColor,
    String? borderColor,
    double? fontSize,
    int? fontWeight,
    double? lineHeight,
    double? letterSpacing,
    String? fontFamily,
    bool? bold,
    bool? italic,
    bool? underline,
    String? alignment,
    String? direction,
    String? shape,
    String? imageData,
    String? imageMime,
    String? imageFit,
    double? opacity,
    double? radius,
    double? radiusTopLeft,
    double? radiusTopRight,
    double? radiusBottomRight,
    double? radiusBottomLeft,
    String? fillGradient,
    String? fillGradientSize,
    String? fillGradientPosition,
    String? fillGradientRepeat,
    String? boxShadow,
    double? borderWidth,
    String? animation,
    double? animationDuration,
    bool? locked,
    bool? visible,
    double? rotation,
    int? zIndex,
    bool? isBackgroundLayer,
  }) {
    return SlideElement(
      id: id ?? this.id,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      text: text ?? this.text,
      fill: fill ?? this.fill,
      textColor: textColor ?? this.textColor,
      borderColor: borderColor ?? this.borderColor,
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      lineHeight: lineHeight ?? this.lineHeight,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      fontFamily: fontFamily ?? this.fontFamily,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      alignment: alignment ?? this.alignment,
      direction: direction ?? this.direction,
      shape: shape ?? this.shape,
      imageData: imageData ?? this.imageData,
      imageMime: imageMime ?? this.imageMime,
      imageFit: imageFit ?? this.imageFit,
      opacity: opacity ?? this.opacity,
      radius: radius ?? this.radius,
      radiusTopLeft: radiusTopLeft ?? this.radiusTopLeft,
      radiusTopRight: radiusTopRight ?? this.radiusTopRight,
      radiusBottomRight: radiusBottomRight ?? this.radiusBottomRight,
      radiusBottomLeft: radiusBottomLeft ?? this.radiusBottomLeft,
      fillGradient: fillGradient ?? this.fillGradient,
      fillGradientSize: fillGradientSize ?? this.fillGradientSize,
      fillGradientPosition: fillGradientPosition ?? this.fillGradientPosition,
      fillGradientRepeat: fillGradientRepeat ?? this.fillGradientRepeat,
      boxShadow: boxShadow ?? this.boxShadow,
      borderWidth: borderWidth ?? this.borderWidth,
      animation: animation ?? this.animation,
      animationDuration: animationDuration == null ? this.animationDuration : normalizeAnimationDuration(animationDuration),
      locked: locked ?? this.locked,
      visible: visible ?? this.visible,
      rotation: rotation ?? this.rotation,
      zIndex: zIndex ?? this.zIndex,
      isBackgroundLayer: isBackgroundLayer ?? this.isBackgroundLayer,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'type': type,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'text': text,
        'fill': fill,
        'textColor': textColor,
        'borderColor': borderColor,
        'fontSize': fontSize,
        'fontWeight': fontWeight,
        'lineHeight': lineHeight,
        'letterSpacing': letterSpacing,
        'fontFamily': fontFamily,
        'bold': bold,
        'italic': italic,
        'underline': underline,
        'alignment': alignment,
        'direction': direction,
        'shape': shape,
        'imageData': imageData,
        'imageMime': imageMime,
        'imageFit': imageFit,
        'opacity': opacity,
        'radius': radius,
        'radiusTopLeft': radiusTopLeft,
        'radiusTopRight': radiusTopRight,
        'radiusBottomRight': radiusBottomRight,
        'radiusBottomLeft': radiusBottomLeft,
        'fillGradient': fillGradient,
        'fillGradientSize': fillGradientSize,
        'fillGradientPosition': fillGradientPosition,
        'fillGradientRepeat': fillGradientRepeat,
        'boxShadow': boxShadow,
        'borderWidth': borderWidth,
        'animation': animation,
        'animationDuration': animationDuration,
        'locked': locked,
        'visible': visible,
        'rotation': rotation,
        'zIndex': zIndex,
        'isBackgroundLayer': isBackgroundLayer,
      };

  factory SlideElement.fromJson(Map<String, Object?> json) {
    const Set<String> allowedTypes = <String>{'text', 'image', 'shape', 'card', 'table', 'chart', 'icon'};
    const Set<String> allowedAnimations = <String>{'none', 'fade', 'slide', 'pulse', 'rotate', 'bounce', 'zoom', 'blur', 'drop', 'wipe', 'glow', 'float', 'elastic', 'typewriter', 'swing', 'flip', 'pop', 'stretch', 'reveal', 'drift', 'wave'};
    const Set<String> allowedMimes = <String>{'image/png', 'image/jpeg', 'image/webp', 'image/gif', 'image/bmp'};
    final String requestedType = _boundedString(json['type'], 'text', 20);
    final String requestedShape = _boundedString(json['shape'], 'rectangle', 24);
    final String requestedAnimation = _boundedString(json['animation'], 'none', 24);
    final String requestedMime = _boundedString(json['imageMime'], 'image/png', 40).toLowerCase();
    String imageData = _boundedString(json['imageData'], '', 36 * 1024 * 1024);
    if (imageData.isNotEmpty && (imageData.length % 4 != 0 || !RegExp(r'^[A-Za-z0-9+/]*={0,2}$').hasMatch(imageData))) {
      imageData = '';
    }
    return SlideElement(
      id: _safeIdentifier(json['id'], 'element-${DateTime.now().microsecondsSinceEpoch}'),
      type: allowedTypes.contains(requestedType) ? requestedType : 'text',
      x: _finiteNumber(json['x'], 80, min: -10000, max: 10000),
      y: _finiteNumber(json['y'], 80, min: -10000, max: 10000),
      width: _finiteNumber(json['width'], 500, min: 24, max: 10000),
      height: _finiteNumber(json['height'], 120, min: 24, max: 10000),
      text: _boundedString(json['text'], '', 10000),
      fill: _safeColorValue(json['fill'], '#FFFFFF'),
      textColor: _safeColorValue(json['textColor'], '#172033'),
      borderColor: _safeColorValue(json['borderColor'], '#00000000'),
      fontSize: _finiteNumber(json['fontSize'], 34, min: 6, max: 250),
      fontWeight: _finiteNumber(json['fontWeight'], 0, min: 0, max: 900).round(),
      lineHeight: _finiteNumber(json['lineHeight'], 0, min: 0, max: 4),
      letterSpacing: _finiteNumber(json['letterSpacing'], 0, min: -20, max: 40),
      fontFamily: _safeFontFamily(json['fontFamily']),
      bold: json['bold'] == true,
      italic: json['italic'] == true,
      underline: json['underline'] == true,
      alignment: const <String>{'left', 'center', 'right', 'justify', 'start', 'end'}.contains(json['alignment']) ? json['alignment'] as String : 'left',
      direction: const <String>{'auto', 'rtl', 'ltr'}.contains(json['direction']) ? json['direction'] as String : 'auto',
      shape: requestedType == 'card'
          ? _normalizeCardStyle(requestedShape)
          : (requestedType == 'chart'
              ? (const <String>{'column', 'bar', 'line'}.contains(requestedShape) ? requestedShape : 'column')
              : ((_amitarShapeIds.contains(requestedShape) || requestedShape == 'gridPattern')
                  ? requestedShape
                  : 'rectangle')),
      imageData: imageData,
      imageMime: allowedMimes.contains(requestedMime) ? requestedMime : 'image/png',
      imageFit: json['imageFit'] == 'contain' ? 'contain' : 'cover',
      opacity: _finiteNumber(json['opacity'], 1, min: 0, max: 1),
      radius: _finiteNumber(json['radius'], 18, min: 0, max: 300),
      radiusTopLeft: _finiteNumber(json['radiusTopLeft'], -1, min: -1, max: 300),
      radiusTopRight: _finiteNumber(json['radiusTopRight'], -1, min: -1, max: 300),
      radiusBottomRight: _finiteNumber(json['radiusBottomRight'], -1, min: -1, max: 300),
      radiusBottomLeft: _finiteNumber(json['radiusBottomLeft'], -1, min: -1, max: 300),
      fillGradient: _boundedString(json['fillGradient'], '', 4096),
      fillGradientSize: _boundedString(json['fillGradientSize'], 'auto', 256),
      fillGradientPosition: _boundedString(json['fillGradientPosition'], '0% 0%', 256),
      fillGradientRepeat: _boundedString(json['fillGradientRepeat'], 'repeat', 128),
      boxShadow: _boundedString(json['boxShadow'], '', 1024),
      borderWidth: _finiteNumber(json['borderWidth'], 0, min: 0, max: 80),
      animation: allowedAnimations.contains(requestedAnimation) ? requestedAnimation : 'none',
      animationDuration: normalizeAnimationDuration(json['animationDuration']),
      locked: json['locked'] == true,
      visible: json['visible'] != false,
      rotation: _finiteNumber(json['rotation'], 0, min: -3600, max: 3600),
      zIndex: json['zIndex'] is num ? (json['zIndex'] as num).toInt().clamp(-10000, 10000).toInt() : 0,
      isBackgroundLayer: json['isBackgroundLayer'] == true ||
          (json['isBackgroundLayer'] == null && _isLegacyTemplateBackgroundElementId(_safeIdentifier(json['id'], ''))),
    );
  }

  bool get hasImage => type == 'image' && imageData.isNotEmpty;
  Uint8List imageBytes() => imageData.isEmpty ? Uint8List(0) : base64Decode(imageData);
}

// ============================================================================
// MODELS — slide model
// ============================================================================

SlideElement _templatePageNumber(String id, int current, int total, {required bool persian, int zIndex = 100000}) {
  final String currentText = _localizeDigits(current.toString().padLeft(2, '0'), persian);
  final String totalText = _localizeDigits(total.toString().padLeft(2, '0'), persian);
  return SlideElement(
    id: id,
    type: 'text',
    x: persian ? 60 : 1450,
    y: 842,
    width: 90,
    height: 28,
    text: '$currentText / $totalText',
    fontSize: 16,
    fontFamily: _fontFamilyForLocale(persian),
    bold: true,
    textColor: '#75849A',
    alignment: 'center',
    direction: 'ltr',
    fill: '#00000000',
    animation: 'fade',
    animationDuration: .55,
    locked: false,
    zIndex: zIndex,
  );
}

class SlideModel {
  SlideModel({
    required this.id,
    required this.title,
    required this.background,
    this.templateId = 'aurora',
    this.transition = 'fade',
    this.transitionDuration = 0.9,
    this.hidden = false,
    this.speakerNotes = '',
    this.backgroundImageData = '',
    this.canvasRadius = 0,
    this.canvasShadow = '',
    this.canvasBorderColor = '#00000000',
    this.canvasBorderWidth = 0,
    this.templateSlideIndex = -1,
    List<SlideElement>? elements,
  }) : elements = List<SlideElement>.of(
          elements ?? const <SlideElement>[],
          growable: true,
        );

  final String id;
  String title;
  String background;
  String templateId;
  String transition;
  double transitionDuration;
  bool hidden;
  String speakerNotes;
  /// Optional user-inserted background layer (base64 PNG/WebP). All foreground
  /// text, cards and vector shapes remain independent editable elements.
  String backgroundImageData;
  /// Outer-canvas presentation properties for the editable slide.
  double canvasRadius;
  String canvasShadow;
  String canvasBorderColor;
  double canvasBorderWidth;
  /// Zero-based index of this slide's authored layout within its template family.
  /// -1 denotes a legacy/blank slide whose position must be inferred.
  int templateSlideIndex;
  final List<SlideElement> elements;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'title': title,
        'background': background,
        'templateId': templateId,
        'transition': transition,
        'transitionDuration': transitionDuration,
        'hidden': hidden,
        'speakerNotes': speakerNotes,
        'backgroundImageData': backgroundImageData,
        'canvasRadius': canvasRadius,
        'canvasShadow': canvasShadow,
        'canvasBorderColor': canvasBorderColor,
        'canvasBorderWidth': canvasBorderWidth,
        'templateSlideIndex': templateSlideIndex,
        'elements': elements.map((SlideElement e) => e.toJson()).toList(),
      };

  factory SlideModel.fromJson(Map<String, Object?> json) {
    final Object? rawElements = json['elements'];
    if (rawElements is List && rawElements.length > 500) {
      throw const FormatException('A slide cannot contain more than 500 elements.');
    }
    final List<SlideElement> elements = <SlideElement>[];
    final Set<String> elementIds = <String>{};
    if (rawElements is List) {
      for (int index = 0; index < rawElements.length; index++) {
        final Object? item = rawElements[index];
        if (item is! Map) continue;
        final Map<String, Object?> elementJson = item.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
        SlideElement element = SlideElement.fromJson(elementJson);
        if (!elementIds.add(element.id)) {
          final String uniqueId = 'element-${index + 1}-${DateTime.now().microsecondsSinceEpoch}';
          element = SlideElement(
            id: uniqueId, type: element.type, x: element.x, y: element.y,
            width: element.width, height: element.height, text: element.text,
            fill: element.fill, textColor: element.textColor, borderColor: element.borderColor,
            fontSize: element.fontSize, fontWeight: element.fontWeight, lineHeight: element.lineHeight,
            letterSpacing: element.letterSpacing, fontFamily: element.fontFamily, bold: element.bold, italic: element.italic,
            underline: element.underline, alignment: element.alignment, direction: element.direction,
            shape: element.shape, imageData: element.imageData, imageMime: element.imageMime,
            imageFit: element.imageFit, opacity: element.opacity, radius: element.radius,
            radiusTopLeft: element.radiusTopLeft, radiusTopRight: element.radiusTopRight,
            radiusBottomRight: element.radiusBottomRight, radiusBottomLeft: element.radiusBottomLeft,
            fillGradient: element.fillGradient, fillGradientSize: element.fillGradientSize,
            fillGradientPosition: element.fillGradientPosition, fillGradientRepeat: element.fillGradientRepeat,
            boxShadow: element.boxShadow,
            borderWidth: element.borderWidth, animation: element.animation, locked: element.locked,
            rotation: element.rotation, visible: element.visible, zIndex: element.zIndex,
            isBackgroundLayer: element.isBackgroundLayer,
          );
          elementIds.add(uniqueId);
        }
        elements.add(element);
      }
    }
    const Set<String> allowedTransitions = <String>{'none', 'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal', 'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide', 'drop', 'swirl', 'curtain', 'checker'};
    final String transition = _boundedString(json['transition'], 'fade', 24);
    return SlideModel(
      id: _safeIdentifier(json['id'], 'slide-${DateTime.now().microsecondsSinceEpoch}'),
      title: _boundedString(json['title'], 'Slide', 256),
      background: _safeColorValue(json['background'], '#F7F9FF'),
      templateId: _safeIdentifier(json['templateId'], 'custom'),
      transition: allowedTransitions.contains(transition) ? transition : 'fade',
      transitionDuration: _finiteNumber(json['transitionDuration'], 0.9, min: 0.1, max: 5),
      hidden: json['hidden'] == true,
      speakerNotes: _boundedString(json['speakerNotes'], '', 6000),
      backgroundImageData: _safeBase64Payload(json['backgroundImageData'], maxLength: 12 * 1024 * 1024),
      canvasRadius: _finiteNumber(json['canvasRadius'], 0, min: 0, max: 200),
      canvasShadow: _boundedString(json['canvasShadow'], '', 1024),
      canvasBorderColor: _safeColorValue(json['canvasBorderColor'], '#00000000'),
      canvasBorderWidth: _finiteNumber(json['canvasBorderWidth'], 0, min: 0, max: 80),
      templateSlideIndex: json['templateSlideIndex'] is num ? (json['templateSlideIndex'] as num).toInt().clamp(-1, 119).toInt() : -1,
      elements: elements,
    );
  }

  SlideModel duplicate(String newId) {
    final SlideModel copy = SlideModel.fromJson(toJson());
    return SlideModel(
      id: newId,
      title: '$title (Copy)',
      background: copy.background,
      templateId: copy.templateId,
      transition: copy.transition,
      transitionDuration: copy.transitionDuration,
      hidden: false,
      speakerNotes: copy.speakerNotes,
      backgroundImageData: copy.backgroundImageData,
      canvasRadius: copy.canvasRadius,
      canvasShadow: copy.canvasShadow,
      canvasBorderColor: copy.canvasBorderColor,
      canvasBorderWidth: copy.canvasBorderWidth,
      templateSlideIndex: copy.templateSlideIndex,
      // A duplicate is an exact visual copy. A positional offset can push
      // edge-aligned template objects outside the slide and makes duplicate
      // fidelity dependent on the current aspect ratio.
      elements: copy.elements.asMap().entries
          .map((MapEntry<int, SlideElement> entry) {
            // Template renderers intentionally use semantic ID suffixes such
            // as -title, -page-number and -speaker-notes-panel, plus the
            // -native-layout- marker. Prefix each duplicate with a fresh slide
            // ID while retaining a bounded tail of its original identity.
            // This keeps IDs unique without breaking template-aware rendering
            // or page-number refresh after duplication.
            final String originalId = entry.value.id;
            final String semanticTail = originalId.length > 72
                ? originalId.substring(originalId.length - 72)
                : originalId;
            return entry.value.copyWith(
              id: '$newId-element-${entry.key + 1}-$semanticTail',
            );
          })
          .toList(),
    );
  }
}

// ============================================================================

class SavedTemplate {
  const SavedTemplate({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.document,
    this.embeddedFonts = const <String, String>{},
    this.fontLicenseText = '',
  });

  final String id;
  final String name;
  final String createdAt;
  final Map<String, Object?> document;
  final Map<String, String> embeddedFonts;
  final String fontLicenseText;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': 'amitar-template-package',
    'version': 1,
    'id': id,
    'name': name,
    'createdAt': createdAt,
    'document': document,
    'fontManifest': <String, Object?>{
      'families': _defaultTemplateFontAssets.keys.toList(growable: false),
      'license': 'SIL Open Font License 1.1',
      'licenseFile': 'assets/fonts/OFL-1.1.txt',
      'format': 'ttf-base64',
    },
    if (embeddedFonts.isNotEmpty) 'embeddedFonts': embeddedFonts,
    if (fontLicenseText.isNotEmpty) 'fontLicenseText': fontLicenseText,
  };

  factory SavedTemplate.fromJson(Map<String, Object?> json) {
    if (json['format'] != 'amitar-template-package' || json['version'] != 1) {
      throw const FormatException('Unsupported AmitarSlides template package.');
    }
    final Object? rawDocument = json['document'];
    if (rawDocument is! Map) throw const FormatException('Template document is missing.');
    final Map<String, Object?> document = rawDocument.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
    // Validate and normalize the embedded presentation before accepting it.
    PresentationDocument.fromJson(document);
    final Map<String, String> embeddedFonts = <String, String>{};
    final Object? rawFonts = json['embeddedFonts'];
    if (rawFonts is Map) {
      int totalFontBytes = 0;
      const Set<String> allowedFontFiles = <String>{
        'NotoSans-Regular.ttf', 'NotoSans-Bold.ttf',
        'NotoSansArabic-Regular.ttf', 'NotoSansArabic-Bold.ttf',
        'NotoNaskhArabic-Regular.ttf', 'NotoNaskhArabic-Bold.ttf',
        'NotoSerif-Regular.ttf', 'NotoSerif-Bold.ttf',
        'NotoSansMono-Regular.ttf', 'NotoSansMono-Bold.ttf',
        'CloudPersian-400.ttf', 'CloudPersian-500.ttf', 'CloudPersian-600.ttf', 'CloudPersian-700.ttf',
        'CloudLatin-400.ttf', 'CloudLatin-500.ttf', 'CloudLatin-600.ttf', 'CloudLatin-700.ttf',
        'CloudTinos-400.ttf', 'CloudTinos-700.ttf', 'CloudTinosItalic-400.ttf', 'CloudTinosItalic-700.ttf',
        'CloudSymbolsOne-400.ttf', 'CloudSymbolsTwo-400.ttf',
      };
      for (final MapEntry<Object?, Object?> entry in rawFonts.entries) {
        final String fileName = entry.key.toString();
        if (!allowedFontFiles.contains(fileName) || entry.value is! String) continue;
        final String encoded = entry.value as String;
        if (encoded.length > 8 * 1024 * 1024 || encoded.length % 4 != 0) {
          throw const FormatException('An embedded template font is invalid or too large.');
        }
        final Uint8List bytes = base64Decode(encoded);
        totalFontBytes += bytes.length;
        if (totalFontBytes > 20 * 1024 * 1024 || bytes.length < 12 ||
            !(bytes[0] == 0x00 && bytes[1] == 0x01 && bytes[2] == 0x00 && bytes[3] == 0x00) &&
            !(bytes[0] == 0x4F && bytes[1] == 0x54 && bytes[2] == 0x54 && bytes[3] == 0x4F)) {
          throw const FormatException('Embedded template font data failed validation.');
        }
        embeddedFonts[fileName] = encoded;
      }
    }
    return SavedTemplate(
      id: _safeIdentifier(json['id'], 'saved-template-${DateTime.now().microsecondsSinceEpoch}'),
      name: _boundedString(json['name'], 'قالب ذخیره‌شده', 100),
      createdAt: _boundedString(json['createdAt'], DateTime.now().toIso8601String(), 40),
      document: document,
      embeddedFonts: embeddedFonts,
      fontLicenseText: json['fontLicenseText'] is String && (json['fontLicenseText'] as String).length <= 16000
          ? json['fontLicenseText'] as String
          : '',
    );
  }
}


class HistoryCompressionService {
  static String decodeBase64Gzip(String encoded, {required int maxOutputBytes}) {
    final Uint8List compressed = base64Decode(encoded);
    final Uint8List expanded = const GZipDecoder().decodeBytes(
      compressed,
      verify: true,
      maxOutputSize: maxOutputBytes,
    );
    if (expanded.lengthInBytes > maxOutputBytes) {
      throw FormatException('Expanded data exceeds $maxOutputBytes bytes.');
    }
    return utf8.decode(expanded);
  }

  static String encodeStringGzipBase64(String value, {int level = 6}) {
    final Uint8List compressed = const GZipEncoder().encodeBytes(utf8.encode(value), level: level);
    return base64Encode(compressed);
  }
}

List<List<String>> _parseExportTableRows(SlideElement element) {
  final List<String> rawRows = element.text.split('\n');
  if (rawRows.length > 100) {
    throw FormatException('Table "${element.id}" exceeds the 100-row export limit; no rows were silently discarded.');
  }
  final List<List<String>> rows = rawRows
      .map((String row) => row.split('|').map((String cell) => cell.trim()).toList())
      .toList(growable: false);
  if (rows.any((List<String> row) => row.length > 20)) {
    throw FormatException('Table "${element.id}" exceeds the 20-column export limit; no columns were silently discarded.');
  }
  return rows;
}

class _ChartDataPoint {
  const _ChartDataPoint(this.label, this.value);
  final String label;
  final double value;
}

String _normalizeChartNumericToken(String source) {
  const String persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  const String arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  final StringBuffer normalized = StringBuffer();
  for (final int rune in source.runes) {
    final String character = String.fromCharCode(rune);
    final int faIndex = persianDigits.indexOf(character);
    final int arIndex = arabicDigits.indexOf(character);
    if (faIndex >= 0) {
      normalized.write(faIndex);
    } else if (arIndex >= 0) {
      normalized.write(arIndex);
    } else if (character == '٫') {
      normalized.write('.');
    } else if (character == '٬' || character == '،' || character == ' ') {
      continue;
    } else if (character == '−') {
      normalized.write('-');
    } else {
      normalized.write(character);
    }
  }
  return normalized.toString().replaceAll(',', '.');
}

List<_ChartDataPoint> _parseChartDataText(String source) {
  final List<_ChartDataPoint> points = <_ChartDataPoint>[];
  final List<String> lines = source.replaceAll('\r', '').split('\n');
  for (final String line in lines) {
    if (line.trim().isEmpty) continue;
    final List<String> cells = line.contains('|')
        ? line.split('|').map((String cell) => cell.trim()).toList(growable: false)
        : (line.contains('\t')
            ? line.split('\t').map((String cell) => cell.trim()).toList(growable: false)
            : <String>[]);
    if (cells.length < 2 || cells.first.isEmpty) continue;
    final String numericToken = _normalizeChartNumericToken(cells[1]);
    final double? value = double.tryParse(numericToken);
    if (value == null || !value.isFinite || value.abs() > 1e12) continue;
    points.add(_ChartDataPoint(cells.first.substring(0, math.min(80, cells.first.length).toInt()), value));
    if (points.length >= 24) break;
  }
  return List<_ChartDataPoint>.unmodifiable(points);
}

String _htmlResolveTextDirection(String requested, String text) {
  if (requested == 'rtl' || requested == 'ltr') return requested;
  return amitarInferTextDirection(text, preferPersian: false);
}

/// Export alignment follows the physical alignment selected by the user.
/// `start` and `end` are logical; explicit `left` and `right` stay physical in RTL.
String _exportResolveTextAlignment(
  String requestedAlignment,
  String requestedDirection,
  String text, {
  bool preferPersian = false,
}) {
  final String direction = _pdfResolveTextDirection(
    requestedDirection,
    text,
    preferPersian: preferPersian,
  );
  switch (requestedAlignment) {
    case 'left':
    case 'right':
    case 'center':
    case 'justify':
      return requestedAlignment;
    case 'start':
      return direction == 'rtl' ? 'right' : 'left';
    case 'end':
      return direction == 'rtl' ? 'left' : 'right';
    default:
      return direction == 'rtl' ? 'right' : 'left';
  }
}

const double _htmlPdfPageWidthInches = 13.3333333333;

/// CSS-pixel values are expressed as a fraction of the slide container so
/// borders, insets, radii and gaps scale with the presentation canvas.
String _htmlLogicalPixels(double value, double slideWidth) {
  if (!value.isFinite || !slideWidth.isFinite || slideWidth <= 0) return '0cqw';
  // Keep internal dimensions tied to the slide's inline size. Twelve decimal
  // places preserve sub-micropixel proportions after conversion to print points.
  return '${(value / slideWidth * 100).toStringAsFixed(12)}cqw';
}

String _htmlScaleCssPixels(String css, double slideWidth) {
  return css.replaceAllMapped(RegExp(r'(-?\d+(?:\.\d+)?)px'), (Match match) {
    final double value = double.tryParse(match.group(1) ?? '') ?? 0;
    return _htmlLogicalPixels(value, slideWidth);
  });
}

class HtmlExportService {
  String build(
    PresentationDocument document, {
    Map<String, Uint8List> fontAssets = const <String, Uint8List>{},
  }) {
    if (document.slides.isEmpty) throw const FormatException('There are no slides to export.');
    if (!document.width.isFinite || !document.height.isFinite || document.width <= 0 || document.height <= 0) {
      throw const FormatException('HTML export requires valid slide dimensions.');
    }
    final double aspectRatio = document.width / document.height;
    if (!aspectRatio.isFinite || aspectRatio < .25 || aspectRatio > 4) {
      throw const FormatException('HTML export requires a slide aspect ratio between 1:4 and 4:1.');
    }
    final List<SlideModel> exportSlides = document.slides.where((SlideModel slide) => !slide.hidden).toList(growable: false);
    if (exportSlides.isEmpty) throw const FormatException('There are no visible slides to export.');
    // Standalone HTML is always generated from the editable slide model.
    // Raster snapshots are reserved for PDF printing and are never accepted
    // as a substitute for the slide's independent DOM/SVG objects.
    final bool isPersian = document.locale.toLowerCase().startsWith('fa');
    final String slides = exportSlides.asMap().entries
        .map((MapEntry<int, SlideModel> entry) => _slide(
              entry.value,
              document.width,
              document.height,
              preferPersian: isPersian,
              initialActive: entry.key == 0,
            ))
        .join('\n');
    final String ratio = '${document.width.toStringAsFixed(10)} / ${document.height.toStringAsFixed(10)}';
    final String maxSlideWidthVh = (92 * document.width / document.height).toStringAsFixed(8);
    // CSS page dimensions are derived from the document ratio. A 13 1/3 inch
    // width maps to the 960 pt PowerPoint/PDF reference width; no page scaling
    // or post-print fit is applied to individual objects.
    const double printPageWidthInches = _htmlPdfPageWidthInches;
    final String printPageWidthText = printPageWidthInches.toStringAsFixed(10);
    final String printPageHeightInches = (printPageWidthInches * document.height / document.width).toStringAsFixed(10);
    final String htmlLocale = isPersian ? 'fa' : 'en';
    final String previousLabel = isPersian ? 'اسلاید قبلی' : 'Previous slide';
    final String nextLabel = isPersian ? 'اسلاید بعدی' : 'Next slide';
    final String printLabel = isPersian ? 'چاپ / PDF' : 'Print / PDF';
    final String baseFontFamily = isPersian ? 'AmitarArabic' : 'AmitarSans';
    final bool firstSlideDark = _slideThemeColor(exportSlides.first.background).computeLuminance() < .42;
    final String exportCanvas = firstSlideDark ? '#101827' : '#E8EDF3';
    final String exportColorScheme = firstSlideDark ? 'dark' : 'light';
    final String templateExportThemeCss = '''
/* Each slide is an independent page. Screen mode shows exactly one page;
   print mode returns every page to normal document flow. */
html,body{font-synthesis:none;font-kerning:normal;text-rendering:optimizeLegibility}
.deck{position:relative;display:block;width:100%;height:100dvh;min-height:100vh;padding:clamp(10px,2.5vw,24px);overflow:hidden}
.slide{display:none;position:absolute;inset:0;margin:auto;background-repeat:no-repeat;background-size:cover;background-position:center}
.slide.active{display:block}
.obj{font-kerning:normal;font-synthesis:none;font-variant-ligatures:common-ligatures;text-rendering:geometricPrecision;unicode-bidi:isolate}
[dir=rtl]{direction:rtl;unicode-bidi:isolate}
[dir=ltr]{direction:ltr;unicode-bidi:isolate}
.obj[data-type=text]{overflow-wrap:anywhere;word-break:normal;unicode-bidi:isolate}
.obj[data-type=table]{font-variant-numeric:tabular-nums;unicode-bidi:isolate}
.obj[data-type=shape]{transform-origin:center}
.toolbar{background:rgba(20,30,44,.84);border-color:rgba(255,255,255,.2);box-shadow:0 8px 26px rgba(0,0,0,.2)}
.toolbar button{background:rgba(70,84,104,.82);border-color:rgba(255,255,255,.22)}
.toolbar button:hover:not(:disabled){filter:brightness(1.14)}
@media(max-width:680px){.deck{padding:0}.slide{border-radius:0!important}.toolbar{bottom:max(7px,env(safe-area-inset-bottom))}}
''';
    final String printGeometryCss = '''
@page{size:${printPageWidthText}in ${printPageHeightInches}in;margin:0}
@media print {
  html,body{display:block!important;width:${printPageWidthText}in!important;min-width:${printPageWidthText}in!important;height:auto!important;min-height:0!important;margin:0!important;padding:0!important;overflow:visible!important;background:#fff!important;-webkit-print-color-adjust:exact!important;print-color-adjust:exact!important}
  body{direction:${isPersian ? 'rtl' : 'ltr'}!important;orphans:1;widows:1}
  .deck{display:block!important;position:static!important;box-sizing:border-box!important;width:${printPageWidthText}in!important;min-width:${printPageWidthText}in!important;max-width:none!important;height:auto!important;min-height:0!important;margin:0!important;padding:0!important;overflow:visible!important;transform:none!important;contain:none!important}
  .slide,.slide.active{display:block!important;position:relative!important;inset:auto!important;float:none!important;clear:both!important;vertical-align:top!important;box-sizing:border-box!important;width:${printPageWidthText}in!important;min-width:${printPageWidthText}in!important;max-width:none!important;height:${printPageHeightInches}in!important;min-height:${printPageHeightInches}in!important;max-height:${printPageHeightInches}in!important;aspect-ratio:auto!important;margin:0!important;padding:0!important;box-shadow:none!important;overflow:hidden!important;break-before:auto!important;break-inside:avoid-page!important;break-after:page!important;page-break-inside:avoid!important;page-break-after:always!important;-webkit-print-color-adjust:exact!important;print-color-adjust:exact!important}
  .slide:last-of-type{break-after:auto!important;page-break-after:auto!important}
  .slide[dir=rtl]{direction:rtl!important;unicode-bidi:isolate!important}
  .slide[dir=ltr]{direction:ltr!important;unicode-bidi:isolate!important}
  .slide,.slide *,.slide *::before,.slide *::after{animation:none!important;transition:none!important;caret-color:transparent!important}
  .slide [dir=rtl]{direction:rtl!important;unicode-bidi:isolate!important}
  .slide [dir=ltr]{direction:ltr!important;unicode-bidi:isolate!important}
  .slide .obj{position:absolute!important;box-sizing:border-box!important;max-width:none!important}
  .toolbar{display:none!important}
  .obj,.obj *{font-synthesis:none;font-kerning:normal;print-color-adjust:exact!important;-webkit-print-color-adjust:exact!important}
}
''';
    final String embeddedFontCss = fontAssets.entries.map((MapEntry<String, Uint8List> entry) {
      final int separator = entry.key.lastIndexOf('-');
      if (separator <= 0 || entry.value.isEmpty) return '';
      final String family = entry.key.substring(0, separator).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      if (family.isEmpty) return '';
      final String candidateWeight = entry.key.substring(separator + 1);
      final String weight = const <String>{'400', '500', '600', '700'}.contains(candidateWeight) ? candidateWeight : '400';
      final bool italicFace = family.toLowerCase().endsWith('italic');
      final String cssFamily = italicFace ? family.substring(0, family.length - 'Italic'.length) : family;
      final String style = italicFace ? 'italic' : 'normal';
      return "@font-face{font-family:'$cssFamily';font-style:$style;font-weight:$weight;font-display:swap;src:url(data:font/ttf;base64,${base64Encode(entry.value)}) format('truetype');}";
    }).where((String rule) => rule.isNotEmpty).join('\n');
    final String html = """<!doctype html>
<html lang="$htmlLocale" dir="${isPersian ? 'rtl' : 'ltr'}">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="generator" content="AmitarSlides">
<title>${_escape(document.title)}</title>
<style>
$embeddedFontCss
:root{color-scheme:$exportColorScheme;--ratio:$ratio;--accent:#397DEB;--motion-duration:.9s}*{box-sizing:border-box}html,body{margin:0;width:100%;height:100%;min-height:100%;background:$exportCanvas;color:${firstSlideDark ? '#F3F6FB' : '#172033'};font-family:'$baseFontFamily','AmitarNaskh','AmitarSans',sans-serif;font-synthesis:none;font-kerning:normal;text-rendering:optimizeLegibility;overflow:hidden}.deck{position:relative;height:100dvh;min-height:100vh;display:block;overflow:hidden;padding:clamp(10px,2.5vw,24px)}.slide{display:none;position:absolute;inset:0;margin:auto;width:min(94vw,${maxSlideWidthVh}vh);aspect-ratio:var(--ratio);overflow:hidden;border-radius:20px;box-shadow:0 24px 80px #0008;transform-origin:center;container-type:inline-size;isolation:isolate}.slide.active{display:block}.slide-art{position:absolute;inset:0;width:100%;height:100%;display:block;z-index:0;pointer-events:none}.obj{position:absolute;z-index:1;box-sizing:border-box;white-space:pre-wrap;overflow:hidden;transform-origin:center;will-change:opacity,filter;line-height:1.35}.obj[data-type=card]{box-shadow:0 7px 16px #0002}.obj[data-animation]{animation-duration:var(--object-duration,3s)!important}.obj[data-animation=typewriter]{animation-timing-function:steps(18,end)}.obj[data-type=text][dir=rtl],.obj[data-type=card][dir=rtl]{line-height:1.58}.slide.active.is-entering[data-transition="fade"]{animation:slideFade var(--motion-duration) ease both}.slide.active.is-entering[data-transition="slide"]{animation:slideMove var(--motion-duration) cubic-bezier(.2,.75,.25,1) both}.slide.active.is-entering[data-transition="zoom"]{animation:slideZoom var(--motion-duration) ease both}.slide.active.is-entering[data-transition="dissolve"]{animation:slideDissolve var(--motion-duration) ease both}.slide.active.is-entering[data-transition="push"]{animation:slidePush var(--motion-duration) ease both}.slide.active.is-entering[data-transition="flip"]{animation:slideFlip var(--motion-duration) ease both}.slide.active.is-entering[data-transition="wipe"]{animation:slideWipe var(--motion-duration) ease both}.slide.active.is-entering[data-transition="reveal"]{animation:slideReveal var(--motion-duration) ease both}.slide.active.is-entering[data-transition="cover"]{animation:slideCover var(--motion-duration) ease both}.slide.active.is-entering[data-transition="uncover"]{animation:slideUncover var(--motion-duration) ease both}.slide.active.is-entering[data-transition="rotate"]{animation:slideRotate var(--motion-duration) ease both}.slide.active.is-entering[data-transition="blur"]{animation:slideBlur var(--motion-duration) ease both}.slide.active.is-entering[data-transition="cube"]{animation:slideCube var(--motion-duration) ease both}.slide.active.is-entering[data-transition="split"]{animation:slideSplit var(--motion-duration) ease both}.slide.active.is-entering[data-transition="flash"]{animation:slideFlash var(--motion-duration) ease both}.slide.active.is-entering[data-transition="glide"]{animation:slideGlide var(--motion-duration) ease both}.slide.active.is-entering[data-transition="drop"]{animation:slideDrop var(--motion-duration) cubic-bezier(.2,.75,.25,1) both}.slide.active.is-entering[data-transition="swirl"]{animation:slideSwirl var(--motion-duration) ease both}.slide.active.is-entering[data-transition="curtain"]{animation:slideCurtain var(--motion-duration) ease both}.slide.active.is-entering[data-transition="checker"]{animation:slideChecker var(--motion-duration) steps(8,end) both}.slide.active.is-entering[data-transition="randomBar"]{animation:slideRandomBars var(--motion-duration) steps(7,end) both}.slide.active.is-entering .obj[data-animation="fade"]{animation:objectFade .55s ease both}.slide.active.is-entering .obj[data-animation="slide"]{animation:objectSlide .65s cubic-bezier(.2,.75,.25,1) both}.slide.active.is-entering .obj[data-animation="pulse"]{animation:objectPulse 1.2s ease both}.slide.active.is-entering .obj[data-animation="bounce"]{animation:objectBounce .7s ease both}.slide.active.is-entering .obj[data-animation="rotate"]{animation:objectRotate .7s ease both}.slide.active.is-entering .obj[data-animation="zoom"]{animation:objectZoom .65s ease both}.slide.active.is-entering .obj[data-animation="blur"]{animation:objectBlur .65s ease both}.slide.active.is-entering .obj[data-animation="drop"]{animation:objectDrop .7s cubic-bezier(.2,.75,.25,1) both}.slide.active.is-entering .obj[data-animation="wipe"]{animation:objectWipe .65s ease both}.slide.active.is-entering .obj[data-animation="glow"]{animation:objectGlow .9s ease both}.slide.active.is-entering .obj[data-animation="float"]{animation:objectFloat .7s ease both}.slide.active.is-entering .obj[data-animation="elastic"]{animation:objectElastic .9s cubic-bezier(.2,.75,.25,1) both}.slide.active.is-entering .obj[data-animation="typewriter"]{animation:objectTypewriter 1.1s steps(18,end) both}.slide.active.is-entering .obj[data-animation="swing"]{animation:objectSwing 1.1s ease both}.slide.active.is-entering .obj[data-animation="flip"]{animation:objectFlip 1.1s ease both}.slide.active.is-entering .obj[data-animation="pop"]{animation:objectPop .85s cubic-bezier(.2,.75,.25,1) both}.slide.active.is-entering .obj[data-animation="stretch"]{animation:objectStretch .95s ease both}.slide.active.is-entering .obj[data-animation="reveal"]{animation:objectReveal 1s ease both}.slide.active.is-entering .obj[data-animation="drift"]{animation:objectDrift .85s ease both}.slide.active.is-entering .obj[data-animation="wave"]{animation:objectWave 1.1s ease both}.toolbar{direction:inherit;position:fixed;z-index:50;left:50%;right:auto;bottom:8px;transform:translateX(-50%);display:flex;justify-content:center;align-items:center;gap:5px;padding:4px 7px;min-height:34px;border:1px solid #ffffff24;border-radius:999px;background:#111b2bd9;box-shadow:0 6px 22px #0005;backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px)}.toolbar button{display:grid;place-items:center;width:28px;height:28px;min-width:28px;margin:0;padding:0;border:1px solid #ffffff26;color:#fff;background:#23334d;border-radius:50%;font:inherit;font-size:17px;line-height:1;cursor:pointer}.toolbar button#print{width:29px;height:29px;font-size:15px}.toolbar button svg{width:15px;height:15px;display:block;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}.toolbar button:focus-visible{outline:2px solid #8BC5FF;outline-offset:2px}.toolbar button:disabled{opacity:.42;cursor:not-allowed}.counter{align-self:center;min-width:44px;text-align:center;color:#c8d6ed;font-size:11px;font-variant-numeric:tabular-nums}.slide img{width:100%;height:100%;display:block;max-width:100%}.slide img.slide-background-image{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;pointer-events:none;z-index:0}.slide .sr-only{position:absolute!important;width:1px!important;height:1px!important;padding:0!important;margin:-1px!important;overflow:hidden!important;clip:rect(0,0,0,0)!important;white-space:nowrap!important;border:0!important}.slide svg{width:100%;height:100%}@keyframes slideFade{from{opacity:0}to{opacity:1}}@keyframes slideMove{from{opacity:0;translate:5% 0}to{opacity:1;translate:0 0}}@keyframes slideZoom{from{opacity:0;scale:.92}to{opacity:1;scale:1}}@keyframes slideDissolve{from{opacity:0;filter:blur(12px)}to{opacity:1;filter:blur(0)}}@keyframes slidePush{from{opacity:0;translate:0 7%}to{opacity:1;translate:0 0}}@keyframes slideFlip{from{opacity:0;rotate:y -12deg}to{opacity:1;rotate:y 0deg}}@keyframes slideWipe{from{opacity:0;clip-path:inset(0 100% 0 0)}to{opacity:1;clip-path:inset(0 0 0 0)}}@keyframes slideReveal{from{opacity:.2;clip-path:circle(0 at 50% 50%)}to{opacity:1;clip-path:circle(75% at 50% 50%)}}@keyframes slideCover{from{translate:100% 0}to{translate:0 0}}@keyframes slideUncover{from{opacity:.1;scale:1.05}to{opacity:1;scale:1}}@keyframes slideRotate{from{opacity:0;rotate:-8deg;scale:.9}to{opacity:1;rotate:0;scale:1}}@keyframes slideBlur{from{opacity:0;filter:blur(18px)}to{opacity:1;filter:none}}@keyframes slideCube{from{opacity:0;transform:perspective(900px) rotateY(-30deg) translateX(5%)}to{opacity:1;transform:perspective(900px) rotateY(0) translateX(0)}}@keyframes slideSplit{from{clip-path:inset(0 48%);opacity:.2}to{clip-path:inset(0);opacity:1}}@keyframes slideFlash{0%{opacity:.1;filter:brightness(2)}55%{opacity:1;filter:brightness(1.25)}100%{filter:none}}@keyframes slideGlide{from{opacity:0;translate:8% 4%;scale:.96}to{opacity:1;translate:0 0;scale:1}}@keyframes slideDrop{from{opacity:0;translate:0 -9%}70%{opacity:1;translate:0 1%}to{translate:0 0}}@keyframes slideSwirl{from{opacity:0;rotate:-45deg;scale:.72}to{opacity:1;rotate:0;scale:1}}@keyframes slideCurtain{from{opacity:.7;clip-path:inset(0 50%)}to{opacity:1;clip-path:inset(0)}}@keyframes slideChecker{from{opacity:.1;clip-path:inset(0 48% 0 48%)}to{opacity:1;clip-path:inset(0)}}@keyframes slideRandomBars{from{opacity:.15;clip-path:inset(0 0 100% 0)}to{opacity:1;clip-path:inset(0)}}@keyframes objectFade{from{opacity:0}to{opacity:1}}@keyframes objectSlide{from{opacity:0;clip-path:inset(0 100% 0 0)}to{opacity:1;clip-path:inset(0 0 0 0)}}@keyframes objectPulse{0%{opacity:.5;filter:brightness(1.25)}60%{opacity:1;filter:brightness(1.08)}100%{opacity:1;filter:none}}@keyframes objectBounce{0%{opacity:0;translate:0 18px}65%{opacity:1;translate:0 -4px}100%{translate:0 0}}@keyframes objectRotate{from{opacity:0;filter:blur(4px)}to{opacity:1;filter:none}}@keyframes objectZoom{from{opacity:0;scale:.55}to{opacity:1;scale:1}}@keyframes objectBlur{from{opacity:0;filter:blur(14px)}to{opacity:1;filter:none}}@keyframes objectDrop{from{opacity:0;translate:0 -28px}to{opacity:1;translate:0 0}}@keyframes objectWipe{from{clip-path:inset(0 100% 0 0);opacity:0}to{clip-path:inset(0);opacity:1}}@keyframes objectGlow{0%{opacity:0;filter:brightness(1.8) blur(8px)}60%{opacity:1;filter:brightness(1.2)}100%{filter:none}}@keyframes objectFloat{from{opacity:0;translate:0 18px}to{opacity:1;translate:0 0}}@keyframes objectElastic{0%{opacity:0;scale:.6}70%{opacity:1;scale:1.08}100%{scale:1}}@keyframes objectTypewriter{from{clip-path:inset(0 100% 0 0)}to{clip-path:inset(0)}}@keyframes objectSwing{0%{opacity:0;rotate:-14deg}55%{opacity:1;rotate:5deg}100%{rotate:0}}@keyframes objectFlip{from{opacity:0;transform:perspective(600px) rotateY(85deg)}to{opacity:1;transform:perspective(600px) rotateY(0)}}@keyframes objectPop{0%{opacity:0;scale:.45}72%{opacity:1;scale:1.12}100%{scale:1}}@keyframes objectStretch{0%{opacity:0;scale:.6 1.15}70%{opacity:1;scale:1.05 .98}100%{scale:1 1}}@keyframes objectReveal{from{opacity:0;clip-path:circle(0 at 50% 50%)}to{opacity:1;clip-path:circle(75% at 50% 50%)}}@keyframes objectDrift{from{opacity:0;translate:-34px 14px}to{opacity:1;translate:0 0}}@keyframes objectWave{0%{opacity:0;rotate:0deg;translate:0 10px}50%{opacity:1;rotate:3deg;translate:0 -10px}100%{rotate:0deg;translate:0 0}}@media(prefers-reduced-motion:reduce){*,*::before,*::after{animation-duration:.001ms!important;animation-iteration-count:1!important;scroll-behavior:auto!important}}
$templateExportThemeCss
$printGeometryCss
</style></head><body><main class="deck">$slides</main>
<div class="toolbar" role="toolbar" aria-label="Presentation controls"><button id="prev" type="button" aria-label="$previousLabel" title="$previousLabel">${isPersian ? '›' : '‹'}</button><span class="counter" id="counter" aria-live="polite"></span><button id="next" type="button" aria-label="$nextLabel" title="$nextLabel">${isPersian ? '‹' : '›'}</button><button id="print" type="button" aria-label="$printLabel" title="$printLabel"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 8V3h10v5M6 17H4a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2h-2M7 14h10v7H7z"/></svg></button></div>
<script>(()=>{'use strict';
const slides=Array.from(document.querySelectorAll('.slide'));
const counter=document.getElementById('counter');
const previous=document.getElementById('prev');
const next=document.getElementById('next');
const printButton=document.getElementById('print');
const rtl=document.documentElement.dir==='rtl';
const reduced=window.matchMedia&&window.matchMedia('(prefers-reduced-motion: reduce)').matches;
let index=Math.max(0,slides.findIndex(slide=>slide.classList.contains('active')));
const forward=rtl?'ArrowLeft':'ArrowRight';
const backward=rtl?'ArrowRight':'ArrowLeft';
function show(nextIndex){
  if(!slides.length)return;
  index=Math.max(0,Math.min(slides.length-1,nextIndex));
  slides.forEach((slide,i)=>{
    const active=i===index;
    slide.classList.toggle('active',active);
    slide.classList.remove('is-entering');
    slide.setAttribute('aria-hidden',active?'false':'true');
    if(active&&!reduced){
      slide.style.setProperty('--motion-duration',Math.max(.1,Math.min(5,Number(slide.dataset.duration)||.9))+'s');
      void slide.offsetWidth;
      slide.classList.add('is-entering');
    }
  });
  if(counter)counter.textContent=(index+1).toLocaleString(document.documentElement.lang)+' / '+slides.length.toLocaleString(document.documentElement.lang);
  if(previous)previous.disabled=index===0;
  if(next)next.disabled=index===slides.length-1;
}
if(previous)previous.addEventListener('click',()=>show(index-1));
if(next)next.addEventListener('click',()=>show(index+1));
async function prepareForPrint(){
  if(document.fonts&&document.fonts.ready){try{await document.fonts.ready;}catch(_){}}
  await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
  window.print();
}
if(printButton)printButton.addEventListener('click',()=>{prepareForPrint().catch(()=>window.print());});
document.addEventListener('keydown',event=>{
  if(event.defaultPrevented||event.altKey||event.ctrlKey||event.metaKey)return;
  if(['INPUT','TEXTAREA','SELECT'].includes(event.target&&event.target.tagName))return;
  if([forward,'ArrowDown','PageDown',' '].includes(event.key)){event.preventDefault();show(index+1);}
  else if([backward,'ArrowUp','PageUp'].includes(event.key)){event.preventDefault();show(index-1);}
  else if(event.key==='Home'){event.preventDefault();show(0);}
  else if(event.key==='End'){event.preventDefault();show(slides.length-1);}
});
let touchStart=null;
document.addEventListener('touchstart',event=>{if(event.touches&&event.touches.length===1)touchStart={x:event.touches[0].clientX,y:event.touches[0].clientY};},{passive:true});
document.addEventListener('touchend',event=>{
  if(!touchStart||!event.changedTouches||!event.changedTouches.length){touchStart=null;return;}
  const dx=event.changedTouches[0].clientX-touchStart.x;
  const dy=event.changedTouches[0].clientY-touchStart.y;
  touchStart=null;
  if(Math.abs(dx)<48||Math.abs(dx)<Math.abs(dy)*1.25)return;
  show(dx<0?(rtl?index-1:index+1):(rtl?index+1:index-1));
},{passive:true});
window.addEventListener('afterprint',()=>show(index));
show(index);
})();</script>
</body></html>""";
    if (utf8.encode(html).length > 128 * 1024 * 1024) {
      throw const FormatException('The standalone HTML export exceeds 128 MB. Reduce embedded media or split the presentation.');
    }
    return html;
  }

  String _speakerNotesTemplate(SlideModel slide) {
    if (slide.speakerNotes.trim().isEmpty) return '';
    final String noteDirection = slide.speakerNotes.runes.any((int rune) =>
        (rune >= 0x0590 && rune <= 0x08FF) || (rune >= 0xFB1D && rune <= 0xFEFF)) ? 'rtl' : 'ltr';
    return '<template class="speaker-notes-content"><p dir="$noteDirection">${_escape(slide.speakerNotes)}</p></template>';
  }

  String _slide(SlideModel slide, double slideWidth, double slideHeight, {required bool preferPersian, bool initialActive = false}) {
    final List<SlideElement> elements = slide.elements.where((SlideElement e) => e.visible && e.x.isFinite && e.y.isFinite && e.width.isFinite && e.height.isFinite && e.width > 0 && e.height > 0).toList()..sort(_compareSlideVisualLayers);
    final String body = elements.map((SlideElement element) => _element(element, slideWidth, slideHeight)).join('\n');
    const Set<String> transitions = <String>{'none', 'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal', 'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide', 'drop', 'swirl', 'curtain', 'checker'};
    final String transition = transitions.contains(slide.transition) ? slide.transition : 'fade';
    final double duration = slide.transitionDuration.isFinite ? slide.transitionDuration.clamp(.1, 5) : .9;
    final String notesTemplate = _speakerNotesTemplate(slide);
    // The page direction belongs to the presentation language, not to the
    // first title's detected language. Individual text runs keep their own
    // explicit direction, so a Latin product name inside an RTL deck does not
    // flip the slide's print geometry or table flow.
    final String slideDirection = preferPersian ? 'rtl' : 'ltr';
    final String templateBackground = _backgroundImageMarkup(slide.backgroundImageData);
    final bool hasNativeTemplateLayout = slide.elements.any((SlideElement element) => element.id.contains('-native-layout-'));
    final String vectorArtwork = templateBackground.isEmpty && !hasNativeTemplateLayout ? _templateBackdropSvg(slide, slideWidth, slideHeight) : '';
    final Color slideAccentColor = _slideTemplateAccent(slide);
    final String slideAccent = '#${(slideAccentColor.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, '0')}';
    final String templateFamily = _slideTemplateFamilyId(slide);
    final double canvasRadius = slide.canvasRadius.isFinite && slide.canvasRadius > 0 ? slide.canvasRadius.clamp(0, 200).toDouble() : 7;
    final String canvasShadow = slide.canvasShadow.isEmpty ? '' : 'box-shadow:${_htmlScaleCssPixels(slide.canvasShadow, slideWidth)};';
    final double canvasBorderWidth = slide.canvasBorderWidth.isFinite ? slide.canvasBorderWidth.clamp(0, 80).toDouble() : 0;
    final String canvasBorder = canvasBorderWidth > 0 && slide.canvasBorderColor != '#00000000'
        ? 'border:${_htmlLogicalPixels(canvasBorderWidth, slideWidth)} solid ${_cssColor(slide.canvasBorderColor)};box-sizing:border-box;'
        : 'border:0 solid transparent;box-sizing:border-box;';
    final String activeClass = initialActive ? ' active' : '';
    final String ariaHidden = initialActive ? 'false' : 'true';
    return '<section class="slide$activeClass" dir="$slideDirection" aria-hidden="$ariaHidden" data-template-family="${_escape(templateFamily)}" data-transition="$transition" data-duration="${duration.toStringAsFixed(6)}" style="--slide-accent:$slideAccent;background:${_cssColor(slide.background)};border-radius:${_htmlLogicalPixels(canvasRadius, slideWidth)};$canvasBorder$canvasShadow">$templateBackground$vectorArtwork$body$notesTemplate</section>';
  }

  /// Native SVG equivalent of the Dart template backdrop painter. It is a
  /// decorative vector layer; all titles, tables, cards and chart objects stay
  /// as independent editable HTML elements above it.
  String _templateBackdropSvg(SlideModel slide, double width, double height) {
    final String family = _slideTemplateFamilyId(slide);
    final Color accentColor = _slideTemplateAccent(slide);
    final String accent = '#${(accentColor.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, '0')}';
    final bool rtl = slide.elements.any((SlideElement element) => (element.id.endsWith('-title') || element.id.endsWith('-native-layout-title')) && element.direction == 'rtl');
    final bool engineering = family == 'engineering-process' || family == 'engineering';
    final bool blueprint = family == 'architecture-blueprint' || family == 'architecture';
    final bool terminal = family == 'terminal-ink' || family == 'developer-live-lab';
    final bool observatory = family == 'data-observatory';
    final bool paper = family == 'paper-lab';
    final bool graph = family == 'graphify-network';
    final bool orbTheme = engineering || family == 'studio-presenter' || family == 'amitar-welcome' || family == 'spatial-keynote' ||
        family == 'infinite-canvas' || family == 'immersive-scroll-story' ||
        family == 'ai-network' || family == 'travel-culture';
    final String safeId = '$family-${slide.id}'.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
    final String washId = 'wash-$safeId';
    final StringBuffer defs = StringBuffer()
      ..write('<linearGradient id="$washId" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="$accent" stop-opacity=".07"/><stop offset=".55" stop-color="$accent" stop-opacity="0"/><stop offset="1" stop-color="$accent" stop-opacity="0"/></linearGradient>');
    final StringBuffer layers = StringBuffer()..write('<rect width="100%" height="100%" fill="url(#$washId)"/>');
    if (engineering || blueprint || terminal || observatory) {
      final int gap = blueprint ? 26 : (terminal ? 28 : (observatory ? 32 : 24));
      final String gridId = 'grid-$safeId';
      defs.write('<pattern id="$gridId" width="$gap" height="$gap" patternUnits="userSpaceOnUse"><path d="M $gap 0 H 0 V $gap" fill="none" stroke="#8aa0b5" stroke-opacity=".11" stroke-width="1"/></pattern>');
      layers.write('<rect width="100%" height="100%" fill="url(#$gridId)"/>');
    } else if (paper) {
      const int gap = 34;
      final String paperId = 'paper-$safeId';
      defs.write('<pattern id="$paperId" width="100%" height="$gap" patternUnits="userSpaceOnUse"><path d="M 0 0 H $width" stroke="$accent" stroke-opacity=".075" stroke-width="1"/></pattern>');
      layers.write('<rect width="100%" height="100%" fill="url(#$paperId)"/>');
    } else if (graph) {
      final String dotsId = 'dots-$safeId';
      defs.write('<pattern id="$dotsId" width="42" height="42" patternUnits="userSpaceOnUse"><circle cx="20" cy="20" r="1.35" fill="$accent" fill-opacity=".17"/><circle cx="27" cy="27" r="1" fill="$accent" fill-opacity=".11"/></pattern>');
      layers.write('<rect width="100%" height="100%" fill="url(#$dotsId)"/>');
    }
    if (orbTheme) {
      final String upperId = 'upper-orb-$safeId';
      final String lowerId = 'lower-orb-$safeId';
      defs.write('<radialGradient id="$upperId" cx="28%" cy="28%" r="100%"><stop offset="0" stop-color="#ffffff" stop-opacity=".52"/><stop offset=".65" stop-color="$accent" stop-opacity=".14"/><stop offset=".70" stop-color="$accent" stop-opacity="0"/></radialGradient>');
      defs.write('<radialGradient id="$lowerId" cx="10%" cy="10%" r="100%"><stop offset="0" stop-color="$accent" stop-opacity=".24"/><stop offset=".70" stop-color="$accent" stop-opacity="0"/></radialGradient>');
      final double upperX = width * (rtl ? .04 : .96);
      final double upperY = height * .065;
      final double upperRadius = width * .16;
      final double lowerX = width * (rtl ? .975 : .025);
      final double lowerY = height * .985;
      final double lowerRadius = width * .115;
      layers.write('<circle cx="$upperX" cy="$upperY" r="$upperRadius" fill="url(#$upperId)"/>');
      layers.write('<circle cx="$lowerX" cy="$lowerY" r="$lowerRadius" fill="url(#$lowerId)"/>');
    }
    return '<svg class="slide-art" aria-hidden="true" focusable="false" viewBox="0 0 ${width.toStringAsFixed(12)} ${height.toStringAsFixed(12)}" preserveAspectRatio="none"><defs>$defs</defs>$layers</svg>';
  }

  String _backgroundImageMarkup(String encoded) {
    if (encoded.isEmpty || !_isBase64(encoded)) return '';
    try {
      final Uint8List bytes = base64Decode(encoded);
      String mime = 'image/png';
      if (bytes.length >= 12 && bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 &&
          bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50) {
        mime = 'image/webp';
      } else if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        mime = 'image/jpeg';
      } else if (bytes.length >= 6 && bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) {
        mime = 'image/gif';
      } else if (bytes.length >= 2 && bytes[0] == 0x42 && bytes[1] == 0x4D) {
        mime = 'image/bmp';
      }
      return '<img class="slide-background-image" alt="" aria-hidden="true" src="data:$mime;base64,$encoded">';
    } catch (_) {
      return '';
    }
  }

  String _element(SlideElement e, double slideWidth, double slideHeight) {
    const Set<String> animations = <String>{'none', 'fade', 'slide', 'pulse', 'rotate', 'bounce', 'zoom', 'blur', 'drop', 'wipe', 'glow', 'float', 'elastic', 'typewriter', 'swing', 'flip', 'pop', 'stretch', 'reveal', 'drift', 'wave'};
    final String animation = animations.contains(e.animation) ? e.animation : 'none';
    final double opacity = e.opacity.isFinite ? e.opacity.clamp(0.0, 1.0).toDouble() : 1.0;
    final double rotation = e.rotation.isFinite ? e.rotation.clamp(-3600.0, 3600.0).toDouble() : 0.0;
    final double borderWidth = e.borderWidth.isFinite ? e.borderWidth.clamp(0.0, 100.0).toDouble() : 0.0;
    final double radius = e.radius.isFinite ? e.radius.clamp(0.0, math.min(e.width, e.height) / 2).toDouble() : 0.0;
    final double fontSize = e.fontSize.isFinite ? e.fontSize.clamp(1.0, 300.0).toDouble() : 14.0;
    final double objectDuration = normalizeAnimationDuration(e.animationDuration);
    final String htmlId = _escape(e.id);
    final bool nativeLayout = e.id.contains('-native-layout-');
    final String objectShadow = e.boxShadow.isEmpty ? '' : 'box-shadow:${_htmlScaleCssPixels(e.boxShadow, slideWidth)};';
    String percent(double value, double extent) => '${(value / extent * 100).toStringAsFixed(12)}%';
    final String opacityCss = opacity.toStringAsFixed(12);
    final String rotationCss = rotation.abs() < .0000000000005 ? '0' : rotation.toStringAsFixed(12);
    final String common = 'left:${percent(e.x, slideWidth)};top:${percent(e.y, slideHeight)};width:${percent(e.width, slideWidth)};height:${percent(e.height, slideHeight)};opacity:$opacityCss;transform:rotate(${rotationCss}deg);--object-duration:${_formatAnimationSeconds(objectDuration)}s;$objectShadow';
    final String dataAnimation = animation == 'none' ? '' : ' data-animation="$animation" data-duration="${_formatAnimationSeconds(objectDuration)}"';
    final String shapeBackground = e.fillGradient.isNotEmpty && (e.fillGradient.startsWith('linear-gradient') || e.fillGradient.startsWith('radial-gradient')) ? e.fillGradient : _cssColor(e.fill);
    final String corners = _htmlScaleCssPixels('${e.radiusTopLeft >= 0 ? e.radiusTopLeft : radius}px ${e.radiusTopRight >= 0 ? e.radiusTopRight : radius}px ${e.radiusBottomRight >= 0 ? e.radiusBottomRight : radius}px ${e.radiusBottomLeft >= 0 ? e.radiusBottomLeft : radius}px', slideWidth);
    final String box = 'background:$shapeBackground;border:${_htmlLogicalPixels(borderWidth, slideWidth)} solid ${_cssColor(e.borderColor)};border-radius:$corners;';
    if (e.type == 'image') {
      if (e.imageData.isNotEmpty && _isBase64(e.imageData)) {
        final String fit = e.imageFit == 'contain' ? 'contain' : 'cover';
        final String mime = _safeImageMime(e.imageMime);
        return '<div class="obj" id="$htmlId" data-type="image"$dataAnimation style="$common"><img alt="" loading="eager" decoding="async" src="data:$mime;base64,${e.imageData}" style="object-fit:$fit;border-radius:${_htmlLogicalPixels(radius, slideWidth)}"></div>';
      }
      final SlideElement missingImageIcon = e.copyWith(
        type: 'shape', shape: 'imagePlaceholderIcon', text: '', fill: '#00000000',
        borderColor: '#FF626E7F', borderWidth: 2.2, radius: 0,
      );
      return '<div class="obj" id="$htmlId" data-type="image"$dataAnimation style="${common}display:grid;place-items:center;background:rgba(0,0,0,.12);"><svg viewBox="0 0 100 100" width="34%" height="34%" aria-hidden="true">${_shapeSvg(missingImageIcon)}</svg></div>';
    }
    if (e.type == 'shape') {
      if (e.shape == 'gridPattern') {
        if (e.fillGradient.isNotEmpty) {
          return '<div class="obj" id="$htmlId" data-type="shape"$dataAnimation style="${common}background-image:${e.fillGradient};background-size:${e.fillGradientSize};background-position:${e.fillGradientPosition};background-repeat:${e.fillGradientRepeat};pointer-events:none"></div>';
        }
        final double spacing = e.radius.clamp(4, 240).toDouble();
        final Color gridColor = _slideThemeColor(e.borderColor);
        final String stroke = '#${(gridColor.toARGB32() & 0x00FFFFFF).toRadixString(16).padLeft(6, '0')}';
        final double alpha = gridColor.a * opacity;
        final String patternId = 'grid-${htmlId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-')}';
        return '<div class="obj" id="$htmlId" data-type="shape"$dataAnimation style="$common;pointer-events:none"><svg width="100%" height="100%" viewBox="0 0 ${e.width} ${e.height}" preserveAspectRatio="none" aria-hidden="true"><defs><pattern id="$patternId" width="$spacing" height="$spacing" patternUnits="userSpaceOnUse"><path d="M $spacing 0 H 0 V $spacing" fill="none" stroke="$stroke" stroke-opacity="$alpha" stroke-width="1"/></pattern></defs><rect width="100%" height="100%" fill="url(#$patternId)"/></svg></div>';
      }
      // Rectangular template surfaces retain CSS gradients, per-corner radii,
      // borders and measured shadows in the standalone file. Other vector
      // geometries continue to use independent SVG paths.
      if (const <String>{'rectangle', 'roundedRectangle', 'round1Rect', 'round2SameRect', 'round2DiagRect'}.contains(e.shape)) {
        final String shadow = e.boxShadow.isEmpty ? '' : 'box-shadow:${_htmlScaleCssPixels(e.boxShadow, slideWidth)};';
        final String gradientGeometry = e.fillGradient.isEmpty ? '' : 'background-size:${_htmlScaleCssPixels(e.fillGradientSize, slideWidth)};background-position:${_htmlScaleCssPixels(e.fillGradientPosition, slideWidth)};background-repeat:${e.fillGradientRepeat};';
        final String background = e.fillGradient.isEmpty ? 'background:${_cssColor(e.fill)};' : 'background-image:${e.fillGradient};background-color:${_cssColor(e.fill)};';
        return '<div class="obj" id="$htmlId" data-type="shape"$dataAnimation style="$common$background$gradientGeometry;border:${_htmlLogicalPixels(borderWidth, slideWidth)} solid ${_cssColor(e.borderColor)};border-radius:$corners;$shadow"></div>';
      }
      return '<div class="obj" id="$htmlId" data-type="shape"$dataAnimation style="$common"><svg viewBox="0 0 100 100" preserveAspectRatio="none" width="100%" height="100%">${_shapeSvg(e)}</svg></div>';
    }
    if (e.type == 'card') {
      final String direction = _htmlResolveTextDirection(e.direction, e.text);
      final (String title, String body) = _splitCardText(e.text);
      final String styleId = _normalizeCardStyle(e.shape);
      final int styleIndex = _cardStyleIndex(styleId);
      final int family = styleIndex % 10;
      final double accentSize = 1.0 + (styleIndex ~/ 10) * .18;
      final String accent = _cssColor(e.borderColor == '#00000000' ? e.textColor : e.borderColor);
      final String surface = e.fillGradient.isNotEmpty && (e.fillGradient.startsWith('linear-gradient') || e.fillGradient.startsWith('radial-gradient'))
          ? e.fillGradient
          : _cssColor(e.fill);
      final String radiusCss = corners;
      String cssTextAlignment(String value) => switch (value) {
        'center' => 'center',
        'right' => 'right',
        'left' => 'left',
        'justify' => 'justify',
        'end' => 'end',
        _ => 'start',
      };
      final String titleDirection = _htmlResolveTextDirection(e.direction, title.isEmpty ? body : title);
      final String bodyDirection = _htmlResolveTextDirection(e.direction, body.isEmpty ? title : body);
      final String titleAlignment = cssTextAlignment(_exportResolveTextAlignment(e.alignment, titleDirection, title.isEmpty ? body : title));
      final String bodyAlignment = cssTextAlignment(_exportResolveTextAlignment(e.alignment, bodyDirection, body.isEmpty ? title : body));
      final String alignment = titleAlignment;
      String decoration = '';
      if (!e.id.contains('-point-card-')) {
        switch (family) {
        case 0: decoration = '<span aria-hidden="true" style="position:absolute;inset-block-start:0;inset-inline-start:0;width:${(34 + styleIndex ~/ 10 * 8)}%;height:${_htmlLogicalPixels((6 * accentSize).roundToDouble(), slideWidth)};background:$accent;border-radius:0 0 8px 0"></span>'; break;
        case 1: decoration = '<span aria-hidden="true" style="position:absolute;inset-block:0;inset-inline-start:0;width:${_htmlLogicalPixels((7 * accentSize).roundToDouble(), slideWidth)};background:$accent"></span>'; break;
        case 2: decoration = '<span aria-hidden="true" style="position:absolute;inset:0 0 auto;height:${(22 + styleIndex ~/ 10 * 3)}%;background:$accent;opacity:.16;border-bottom:1px solid $accent"></span>'; break;
        case 3: decoration = '<span aria-hidden="true" style="position:absolute;inset:auto 7% 0;height:${_htmlLogicalPixels((5 * accentSize).roundToDouble(), slideWidth)};background:$accent;border-radius:8px 8px 0 0"></span>'; break;
        case 4: decoration = '<span aria-hidden="true" style="position:absolute;inset-block-start:0;inset-inline-end:0;width:${(25 + styleIndex ~/ 10 * 4)}%;height:${(13 + styleIndex ~/ 10 * 2)}%;background:$accent;opacity:.2;border-end-start-radius:16px"></span>'; break;
        case 5: decoration = '<span aria-hidden="true" style="position:absolute;inset:${_htmlLogicalPixels(7, slideWidth)};border:${_htmlLogicalPixels(1, slideWidth)} solid $accent;border-radius:${_htmlLogicalPixels(math.max(6.0, radius - 5), slideWidth)};opacity:.55;pointer-events:none"></span>'; break;
        case 6: decoration = '<span aria-hidden="true" style="position:absolute;inset-block:0;inset-inline-start:0;width:${(18 + styleIndex ~/ 10 * 3)}%;background:$accent;opacity:.13"></span>'; break;
        case 7: decoration = '<span aria-hidden="true" style="position:absolute;inset-block-start:10px;inset-inline-start:10px;width:${_htmlLogicalPixels((22 + styleIndex ~/ 10 * 3).toDouble(), slideWidth)};height:${_htmlLogicalPixels((22 + styleIndex ~/ 10 * 3).toDouble(), slideWidth)};border-radius:50%;background:$accent;opacity:.2"></span>'; break;
        case 8: decoration = '<span aria-hidden="true" style="position:absolute;inset-block-start:34%;inset-inline-start:8%;width:${(32 + styleIndex ~/ 10 * 8)}%;height:${_htmlLogicalPixels(2, slideWidth)};background:$accent"></span>'; break;
        case 9: decoration = '<span aria-hidden="true" style="position:absolute;inset:auto 8% 8%;height:${_htmlLogicalPixels((4 + styleIndex ~/ 10).toDouble(), slideWidth)};width:${(26 + styleIndex ~/ 10 * 8)}%;background:$accent;border-radius:8px"></span>'; break;
        }
      }
      decoration = _htmlScaleCssPixels(decoration, slideWidth);
      final String titleHtml = title.isEmpty ? '' : '<div class="card-title" dir="$titleDirection" style="font-size:${(fontSize * 1.08 / slideWidth * 100).toStringAsFixed(10)}cqw;font-weight:800;line-height:1.3;text-align:$titleAlignment;direction:$titleDirection;unicode-bidi:isolate;white-space:pre-wrap">${_escape(title)}</div>';
      final double cardBodyLineHeight = e.lineHeight.isFinite && e.lineHeight > 0 ? e.lineHeight.clamp(1.0, 2.4).toDouble() : (bodyDirection == 'rtl' ? 1.58 : 1.4);
      final String bodyHtml = body.isEmpty ? '' : '<div class="card-body" dir="$bodyDirection" style="margin-block-start:clamp(${_htmlLogicalPixels(4, slideWidth)},1cqw,${_htmlLogicalPixels(10, slideWidth)});font-size:${(fontSize * .84 / slideWidth * 100).toStringAsFixed(10)}cqw;font-weight:${e.bold ? 650 : 400};font-style:${e.italic ? 'italic' : 'normal'};text-decoration:${e.underline ? 'underline' : 'none'};line-height:$cardBodyLineHeight;text-align:$bodyAlignment;direction:$bodyDirection;unicode-bidi:isolate;white-space:pre-wrap">${_escape(body)}</div>';
      final String cardLayout = family == 7 || family == 9 ? 'center' : (family == 2 ? 'start' : 'center');
      final String cardPadding = family == 1 || family == 6
          ? 'clamp(${_htmlLogicalPixels(12, slideWidth)},3.2cqw,${_htmlLogicalPixels(30, slideWidth)}) clamp(${_htmlLogicalPixels(10, slideWidth)},2.6cqw,${_htmlLogicalPixels(24, slideWidth)})'
          : 'clamp(${_htmlLogicalPixels(12, slideWidth)},2.2cqw,${_htmlLogicalPixels(24, slideWidth)})';
      final String cardShadow = e.boxShadow.isEmpty ? '' : 'box-shadow:${_htmlScaleCssPixels(e.boxShadow, slideWidth)};';
      final String cardStyle = 'position:absolute;inset:0;display:flex;flex-direction:column;justify-content:$cardLayout;gap:0;min-width:0;overflow:hidden;padding:$cardPadding;box-sizing:border-box;background:$surface;border:${_htmlLogicalPixels(borderWidth > 0 ? borderWidth : 1, slideWidth)} solid ${_cssColor(e.borderColor == '#00000000' ? '#00000000' : e.borderColor)};border-radius:$radiusCss;$cardShadow;color:${_cssColor(e.textColor)};font-family:${_cssFontFamily(e.fontFamily)},\'AmitarArabic\',\'AmitarNaskh\',\'AmitarSans\',sans-serif;direction:$direction;unicode-bidi:isolate;text-align:$alignment;';
      return '<div class="obj card-object" id="$htmlId" data-type="card" data-card-style="$styleId" dir="$direction"$dataAnimation style="$common"><div class="card-surface" style="$cardStyle">$decoration<div style="position:relative;z-index:1;min-width:0;max-width:100%">$titleHtml$bodyHtml</div></div></div>';
    }
    if (e.type == 'table') return _tableHtml(e, common, box, dataAnimation, slideWidth, htmlId);
    if (e.type == 'chart') return _chartHtml(e, common, box, dataAnimation, slideWidth, htmlId);
    String cssTextAlignment(String value) => switch (value) {
      'center' => 'center',
      'right' => 'right',
      'left' => 'left',
      'justify' => 'justify',
      'end' => 'end',
      _ => 'start',
    };
    final String responsiveFont = (fontSize / slideWidth * 100).toStringAsFixed(10);
    final String safeFont = _cssFontFamily(e.fontFamily);
    final String paragraphHtml = e.text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n').map((String paragraph) {
      final String direction = _htmlResolveTextDirection(e.direction, paragraph);
      final String paragraphAlignment = cssTextAlignment(_exportResolveTextAlignment(e.alignment, direction, paragraph));
      final double lineHeight = e.lineHeight.isFinite && e.lineHeight > 0
          ? e.lineHeight.clamp(1.0, 2.4).toDouble()
          : (direction == 'rtl' ? 1.58 : 1.35);
      if (paragraph.isEmpty) return '<div aria-hidden="true" style="min-height:1em"></div>';
      return '<div dir="$direction" style="display:block;width:100%;max-width:100%;box-sizing:border-box;direction:$direction;unicode-bidi:isolate;text-align:$paragraphAlignment;line-height:$lineHeight;white-space:pre-wrap;overflow-wrap:anywhere;word-break:normal">${_escape(paragraph)}</div>';
    }).join();
    final int resolvedFontWeight = e.fontWeight > 0
        ? e.fontWeight.clamp(100, 900).toInt()
        : (e.bold ? 700 : 400);
    final String letterSpacing = e.letterSpacing.isFinite && e.letterSpacing != 0
        ? 'letter-spacing:${_htmlLogicalPixels(e.letterSpacing.clamp(-10.0, 40.0), slideWidth)};'
        : '';
    final String cssFontFallback = (fontSize * 1280 / slideWidth).toStringAsFixed(8);
    final String textPadding = nativeLayout ? '0' : _htmlLogicalPixels(7, slideWidth);
    final String styles = '$common$box;color:${_cssColor(e.textColor)};font-family:$safeFont,\'AmitarArabic\',\'AmitarNaskh\',\'AmitarSans\',sans-serif;font-size:${cssFontFallback}px;font-size:${responsiveFont}cqw;font-weight:$resolvedFontWeight;font-style:${e.italic ? 'italic' : 'normal'};$letterSpacing;text-align:start;unicode-bidi:isolate;padding:$textPadding;display:flex;flex-direction:column;justify-content:center;min-width:0;';
    return '<div class="obj" id="$htmlId" data-type="${e.type}"$dataAnimation style="$styles">$paragraphHtml</div>';
  }

  String _tableHtml(SlideElement e, String common, String box, String dataAnimation, double slideWidth, String htmlId) {
    final List<List<String>> rows = _parseExportTableRows(e);
    final int columns = rows.fold<int>(1, (int current, List<String> row) => row.length > current ? row.length : current);
    final String border = _cssColor(e.borderColor == '#00000000' ? '#9CB7DA' : e.borderColor);
    final double fontSize = e.fontSize.isFinite ? e.fontSize.clamp(1.0, 300.0).toDouble() : 14.0;
    final String responsiveFont = (fontSize / slideWidth * 100).toStringAsFixed(10);
    final Color headerTone = _slideThemeColor(e.borderColor == '#00000000' ? '#397DEB' : e.borderColor);
    final String headerTextColor = headerTone.computeLuminance() > .52 ? '#142033' : '#FFFFFF';
    final String rowHtml = rows.asMap().entries.map((MapEntry<int, List<String>> rowEntry) {
      final int rowIndex = rowEntry.key;
      final List<String> row = rowEntry.value;
      final bool isHeader = rowIndex == 0;
      final String rowDirection = _htmlResolveTextDirection(e.direction, row.join(' '));
      final List<String> cells = List<String>.generate(columns, (int index) => index < row.length ? row[index] : '');
      final String cellsHtml = cells.map((String cell) {
        final String cellDirection = _htmlResolveTextDirection(e.direction, cell);
        final String cellFill = isHeader ? _cssColor(e.borderColor) : _cssColor(e.fill);
        final String cellText = isHeader ? headerTextColor : _cssColor(e.textColor);
        final String resolvedCellAlignment = _exportResolveTextAlignment(e.alignment, cellDirection, cell);
        final String cellAlignment = switch (resolvedCellAlignment) {
          'center' => 'center',
          'right' => 'right',
          'left' => 'left',
          'justify' => 'justify',
          'end' => 'end',
          _ => 'start',
        };
        return '<div class="table-cell" data-row="$rowIndex" dir="$cellDirection" style="min-width:0;max-width:100%;display:grid;justify-items:stretch;align-items:center;min-height:0;padding:clamp(${_htmlLogicalPixels(3, slideWidth)},.45cqw,${_htmlLogicalPixels(7, slideWidth)});border:${_htmlLogicalPixels(1, slideWidth)} solid $border;border-radius:${_htmlLogicalPixels(5, slideWidth)};background:$cellFill;color:$cellText;font-size:${(fontSize * 1280 / slideWidth).toStringAsFixed(8)}px;font-size:${responsiveFont}cqw;font-family:${_cssFontFamily(e.fontFamily)},\'AmitarArabic\',\'AmitarNaskh\',sans-serif;font-weight:${isHeader || e.bold ? 700 : 500};font-style:${e.italic ? 'italic' : 'normal'};line-height:${cellDirection == 'rtl' ? 1.58 : 1.35};text-align:$cellAlignment;direction:$cellDirection;unicode-bidi:isolate;white-space:pre-wrap;overflow-wrap:anywhere;word-break:normal;overflow:hidden">${_escape(cell)}</div>';
      }).join();
      return '<div class="table-row" dir="$rowDirection" style="display:grid;direction:$rowDirection;grid-template-columns:repeat($columns,minmax(0,1fr));min-height:0;min-width:0;gap:${_htmlLogicalPixels(2, slideWidth)}">$cellsHtml</div>';
    }).join();
    return '<div class="obj" id="$htmlId" data-type="table" data-static="true" dir="${_htmlResolveTextDirection(e.direction, e.text)}"$dataAnimation style="$common$box;position:absolute;display:block;padding:${(14 / slideWidth * 100).toStringAsFixed(10)}cqw"><div class="table-rows" style="display:grid;grid-template-rows:repeat(${rows.length},minmax(0,1fr));gap:${_htmlLogicalPixels(2, slideWidth)};width:100%;height:100%;min-height:0">$rowHtml</div></div>';
  }

  String _chartCategoryLabelSvg(
    String label, {
    required double x,
    required double y,
    required double slotWidth,
    required double fontSize,
    required String direction,
    required String color,
  }) {
    final String normalized = label.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) return '';
    final int maxCharacters = (slotWidth / math.max(1.0, fontSize * .58)).floor().clamp(7, 28).toInt();
    final List<String> words = normalized.split(' ');
    final List<String> lines = <String>[];
    String current = '';
    for (final String word in words) {
      final String candidate = current.isEmpty ? word : '$current $word';
      if (candidate.runes.length <= maxCharacters || current.isEmpty) {
        current = candidate;
      } else {
        lines.add(current);
        current = word;
      }
    }
    if (current.isNotEmpty) lines.add(current);
    if (lines.length > 2) {
      final String remainder = lines.skip(1).join(' ');
      lines
        ..removeRange(1, lines.length)
        ..add(remainder.runes.length > maxCharacters
            ? '${String.fromCharCodes(remainder.runes.take(math.max(3, maxCharacters - 1)))}…'
            : remainder);
    }
    final double lineHeight = fontSize * 1.12;
    final double firstBaseline = y - (lines.length - 1) * lineHeight * .48;
    final String spans = lines.asMap().entries.map((MapEntry<int, String> entry) =>
      '<tspan x="${x.toStringAsFixed(8)}" dy="${entry.key == 0 ? 0 : lineHeight.toStringAsFixed(8)}">${_escape(entry.value)}</tspan>'
    ).join();
    return '<text x="${x.toStringAsFixed(8)}" y="${firstBaseline.toStringAsFixed(8)}" text-anchor="middle" direction="$direction" unicode-bidi="plaintext" font-size="${fontSize.toStringAsFixed(8)}" font-weight="650" fill="$color">$spans</text>';
  }

  String _chartHtml(SlideElement e, String common, String box, String dataAnimation, double slideWidth, String htmlId) {
    final List<_ChartDataPoint> points = _parseChartDataText(e.text);
    final String direction = _htmlResolveTextDirection(e.direction, points.isEmpty ? e.text : points.first.label);
    final bool rtl = direction == 'rtl';
    final double fontSize = e.fontSize.isFinite ? e.fontSize.clamp(8.0, 100.0).toDouble() : 18.0;
    final String accent = _cssColor(e.borderColor == '#00000000' ? '#397DEB' : e.borderColor);
    final String textColor = _cssColor(e.textColor);
    final String grid = _cssColor(e.borderColor == '#00000000' ? '#9CB7DA' : e.borderColor);
    if (points.isEmpty) {
      final String prompt = rtl ? 'داده‌ای برای نمایش در این نمودار ثبت نشده است.' : 'No data has been supplied for this chart.';
      return '<div class="obj chart-object" id="$htmlId" data-type="chart" data-chart-type="${e.shape}" data-static="true" dir="$direction"$dataAnimation style="$common$box;position:absolute;display:grid;place-items:center;padding:${_htmlLogicalPixels(12, slideWidth)};color:$textColor;font-size:${(fontSize / slideWidth * 100).toStringAsFixed(10)}cqw;direction:$direction;unicode-bidi:isolate"><span class="chart-empty-prompt">${_escape(prompt)}</span></div>';
    }
    final List<_ChartDataPoint> visualPoints = rtl && e.shape != 'bar' ? points.reversed.toList(growable: false) : points;
    final double minimum = math.min(0.0, visualPoints.map((point) => point.value).reduce(math.min)).toDouble();
    final double maximum = math.max(0.0, visualPoints.map((point) => point.value).reduce(math.max)).toDouble();
    final double range = math.max(1.0, maximum - minimum).toDouble();
    const double width = 1000;
    const double height = 560;
    const double left = 92;
    const double right = 42;
    const double top = 38;
    const double bottom = 132;
    const double plotWidth = width - left - right;
    const double plotHeight = height - top - bottom;
    double yFor(double value) => top + (maximum - value) / range * plotHeight;
    double xFor(int index) => left + plotWidth * (index + .5) / visualPoints.length;
    final StringBuffer svg = StringBuffer()
      ..write('<svg class="chart-svg" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $width $height" role="img" aria-label="${_escape(rtl ? 'نمودار ارائه' : 'Presentation chart')}" style="width:100%;height:100%;overflow:hidden;display:block;shape-rendering:geometricPrecision;font-family:${_cssFontFamily(e.fontFamily)},\'AmitarArabic\',\'AmitarNaskh\',sans-serif">');
    for (int tick = 0; tick <= 4; tick++) {
      final double y = top + plotHeight * tick / 4;
      final double value = maximum - range * tick / 4;
      svg.write('<line x1="$left" y1="${y.toStringAsFixed(12)}" x2="${(width - right).toStringAsFixed(12)}" y2="${y.toStringAsFixed(12)}" stroke="$grid" stroke-opacity=".24" stroke-width="2"/>');
      svg.write('<text x="${(left - 14).toStringAsFixed(12)}" y="${(y + 6).toStringAsFixed(12)}" text-anchor="end" font-size="20" fill="$textColor" opacity=".8" direction="ltr" unicode-bidi="bidi-override">${_escape(_localizeDigits(value.toStringAsFixed(value % 1 == 0 ? 0 : 1), rtl))}</text>');
    }
    final double zeroY = yFor(0);
    svg.write('<line x1="$left" y1="${zeroY.toStringAsFixed(12)}" x2="${(width - right).toStringAsFixed(12)}" y2="${zeroY.toStringAsFixed(12)}" stroke="$accent" stroke-width="3" stroke-opacity=".8"/>');
    if (e.shape == 'bar') {
      final double rowHeight = plotHeight / visualPoints.length;
      for (int i = 0; i < visualPoints.length; i++) {
        final _ChartDataPoint point = visualPoints[i];
        final double y = top + i * rowHeight;
        final double zeroX = left + ((0 - minimum) / range) * plotWidth;
        final double valueX = left + ((point.value - minimum) / range) * plotWidth;
        final double rectX = math.min(zeroX, valueX).toDouble();
        final double rectWidth = math.max(2.0, (valueX - zeroX).abs()).toDouble();
        final double barY = y + rowHeight * .19;
        final double barHeight = rowHeight * .62;
        svg.write('<rect data-chart-point="$i" x="${rectX.toStringAsFixed(12)}" y="${barY.toStringAsFixed(12)}" width="${rectWidth.toStringAsFixed(12)}" height="${barHeight.toStringAsFixed(12)}" rx="10" fill="$accent" fill-opacity=".92"/>');
        svg.write('<text x="${(left - 18).toStringAsFixed(12)}" y="${(y + rowHeight * .58).toStringAsFixed(12)}" text-anchor="end" direction="$direction" unicode-bidi="plaintext" font-size="${(fontSize * 1.04).toStringAsFixed(12)}" font-weight="650" fill="$textColor">${_escape(point.label)}</text>');
        svg.write('<text x="${(math.min(width - right, valueX + 10)).toStringAsFixed(12)}" y="${(y + rowHeight * .58).toStringAsFixed(12)}" text-anchor="start" direction="ltr" unicode-bidi="bidi-override" font-size="${(fontSize * .92).toStringAsFixed(12)}" font-weight="750" fill="$textColor">${_escape(_localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), rtl))}</text>');
      }
    } else if (e.shape == 'line') {
      final String path = visualPoints.asMap().entries.map((entry) => '${entry.key == 0 ? 'M' : 'L'} ${xFor(entry.key).toStringAsFixed(12)} ${yFor(entry.value.value).toStringAsFixed(12)}').join(' ');
      svg.write('<path d="$path" fill="none" stroke="$accent" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>');
      for (int i = 0; i < visualPoints.length; i++) {
        final _ChartDataPoint point = visualPoints[i];
        final double x = xFor(i);
        final double y = yFor(point.value);
        svg.write('<circle data-chart-point="$i" cx="${x.toStringAsFixed(12)}" cy="${y.toStringAsFixed(12)}" r="10" fill="$accent" stroke="$textColor" stroke-width="3"/>');
        svg.write('<text x="${x.toStringAsFixed(12)}" y="${(y - 18).toStringAsFixed(12)}" text-anchor="middle" direction="ltr" font-size="${(fontSize * 1.0).toStringAsFixed(12)}" font-weight="750" fill="$textColor">${_escape(_localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), rtl))}</text>');
        svg.write(_chartCategoryLabelSvg(
          point.label,
          x: x,
          y: height - 52,
          slotWidth: plotWidth / visualPoints.length * .88,
          fontSize: math.max(16.0, fontSize * 1.02).toDouble(),
          direction: direction,
          color: textColor,
        ));
      }
    } else {
      final double slot = plotWidth / visualPoints.length;
      final double zero = zeroY;
      for (int i = 0; i < visualPoints.length; i++) {
        final _ChartDataPoint point = visualPoints[i];
        final double x = left + slot * i + slot * .16;
        final double valueY = yFor(point.value);
        final double barY = math.min(zero, valueY).toDouble();
        final double barHeight = math.max(2.0, (zero - valueY).abs()).toDouble();
        final double barWidth = math.max(8.0, slot * .66).toDouble();
        svg.write('<rect data-chart-point="$i" x="${x.toStringAsFixed(12)}" y="${barY.toStringAsFixed(12)}" width="${barWidth.toStringAsFixed(12)}" height="${barHeight.toStringAsFixed(12)}" rx="12" fill="$accent" fill-opacity=".92"/>');
        svg.write('<text x="${(x + barWidth / 2).toStringAsFixed(12)}" y="${(barY - 12).toStringAsFixed(12)}" text-anchor="middle" direction="ltr" font-size="${(fontSize * .88).toStringAsFixed(12)}" font-weight="750" fill="$textColor">${_escape(_localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), rtl))}</text>');
        svg.write(_chartCategoryLabelSvg(
          point.label,
          x: left + slot * i + slot / 2,
          y: height - 52,
          slotWidth: slot * .86,
          fontSize: math.max(16.0, fontSize * 1.02).toDouble(),
          direction: direction,
          color: textColor,
        ));
      }
    }
    svg.write('</svg>');
    return '<div class="obj chart-object" id="$htmlId" data-type="chart" data-chart-type="${e.shape}" data-static="true" dir="$direction"$dataAnimation style="$common$box;position:absolute;display:flex;align-items:stretch;justify-content:stretch;overflow:hidden;padding:clamp(${_htmlLogicalPixels(8, slideWidth)},1.2cqw,${_htmlLogicalPixels(18, slideWidth)});color:$textColor;direction:$direction;unicode-bidi:isolate">${svg.toString()}</div>';
  }

  String _shapeSvg(SlideElement e) {
    const Rect bounds = Rect.fromLTWH(0, 0, 100, 100);
    final double minimumExtent = math.max(1.0, math.min(e.width, e.height)).toDouble();
    final double normalizedRadius = (e.radius.isFinite ? e.radius / minimumExtent * 100 : 0).clamp(0.0, 50.0).toDouble();
    final Path shapePath = _buildShapePath(bounds, e.shape, normalizedRadius);
    final StringBuffer data = StringBuffer();
    for (final ui.PathMetric metric in shapePath.computeMetrics()) {
      final int segments = (metric.length / .65).ceil().clamp(16, 512).toInt();
      for (int index = 0; index <= segments; index++) {
        final ui.Tangent? tangent = metric.getTangentForOffset(math.max(0.0, math.min(metric.length - .0001, metric.length * index / segments)).toDouble());
        if (tangent == null) continue;
        final Offset point = tangent.position;
        data.write(index == 0 ? 'M' : 'L');
        data.write('${point.dx.toStringAsFixed(12)} ${point.dy.toStringAsFixed(12)} ');
      }
      if (metric.isClosed) data.write('Z ');
    }
    if (data.isEmpty) throw FormatException('The shape "${e.shape}" has no exportable path.');
    final bool lineOnly = _amitarOpenShapeIds.contains(e.shape);
    final double strokeWidth = e.borderWidth.isFinite ? (e.borderWidth / minimumExtent * 100).clamp(0.0, 24.0).toDouble() : 0;
    final String fill = lineOnly ? 'none' : _cssColor(e.fill);
    return '<path d="${data.toString().trim()}" fill="$fill" fill-rule="evenodd" stroke="${_cssColor(e.borderColor)}" stroke-width="${strokeWidth.toStringAsFixed(12)}" stroke-linejoin="round" stroke-linecap="round"/>';
  }

  bool _isBase64(String value) => value.isNotEmpty && value.length % 4 == 0 && RegExp(r'^[A-Za-z0-9+/]*={0,2}$').hasMatch(value);

  String _safeImageMime(String value) {
    const Set<String> allowed = <String>{'image/png', 'image/jpeg', 'image/webp', 'image/gif', 'image/bmp'};
    return allowed.contains(value.toLowerCase()) ? value.toLowerCase() : 'image/png';
  }

  String _cssColor(String value) {
    final String normalized = value.trim();
    if (!RegExp(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(normalized)) return 'transparent';
    final String hex = normalized.substring(1);
    if (hex.length == 6) return '#${hex.toUpperCase()}';
    // AmitarSlides stores alpha first (AARRGGBB); CSS #RRGGBBAA is a different order.
    final int alpha = int.parse(hex.substring(0, 2), radix: 16);
    final int red = int.parse(hex.substring(2, 4), radix: 16);
    final int green = int.parse(hex.substring(4, 6), radix: 16);
    final int blue = int.parse(hex.substring(6, 8), radix: 16);
    return 'rgba($red,$green,$blue,${(alpha / 255).toStringAsFixed(4)})';
  }

  String _cssFontFamily(String value) {
    final String safe = _safeFontFamily(value).replaceAll("'", '').trim();
    // HTML style attributes are double-quoted, so CSS family names must not
    // introduce another quote or declaration separator that terminates them.
    return safe.isEmpty ? "'AmitarSans'" : "'$safe'";
  }

  String _escape(String value) => const HtmlEscape(HtmlEscapeMode.element).convert(value);
}

Future<Map<String, String>> _loadAmitarFontBundle() async {
  final Map<String, String> result = <String, String>{};
  for (final String fileName in _amitarFontAssetNames) {
    final ByteData data = await rootBundle.load('assets/fonts/$fileName');
    final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    result[fileName] = base64Encode(bytes);
  }
  return result;
}

Future<String> _loadAmitarFontLicense() => rootBundle.loadString('assets/fonts/OFL-1.1.txt');

class ProjectFileService {
  static Uri providerDownloadRequested(String fileName) => Uri(
    scheme: 'amitar-download',
    host: 'requested',
    path: '/${Uri.encodeComponent(fileName)}',
  );

  static bool isProviderDownload(Uri? value) => value?.scheme == 'amitar-download';

  /// Native desktop save dialogs return null only when the user cancels.
  /// Web/mobile providers may start a download without exposing a filesystem
  /// URI; their null result must never be treated as cancellation.
  static bool get usesNativeSaveDialog => !kIsWeb && <TargetPlatform>{
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  }.contains(defaultTargetPlatform);

  /// Distinguishes an actual native-dialog cancellation from a provider that
  /// completed a browser/OS download without returning a local URI.
  static bool isCancelledSaveResult(Uri? result, {required bool nativeSaveDialog}) =>
      result == null && nativeSaveDialog;

  static const Set<String> _imageExtensions = <String>{
    'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp',
  };

  /// Opens a native/browser image picker and returns a bounded in-memory copy.
  /// `file_picker` v13 exposes nullable length metadata and lazy byte reads;
  /// both are handled so Web, mobile, and desktop use the same code path.
  Future<PickedImageData?> pickImage({required int maxBytes}) async {
    if (maxBytes <= 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'Must be greater than zero.');
    }

    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _imageExtensions.toList(growable: false),
    );
    if (file == null) return null;

    final int? announcedLength = file.lengthSync() ?? await file.length();
    if (announcedLength != null && announcedLength > maxBytes) {
      throw FormatException('Image files must be ${_megabytes(maxBytes)} MB or smaller.');
    }

    final Uint8List bytes = await readBoundedStream(file.readAsByteStream(), maxBytes: maxBytes);
    return validateImageData(
      name: file.name,
      extension: file.extension,
      bytes: bytes,
      maxBytes: maxBytes,
    );
  }

  /// Collects file bytes incrementally and stops before exceeding [maxBytes].
  /// This avoids an unbounded `readAsBytes()` allocation when a platform cannot
  /// announce a reliable file length before opening the stream.
  static Future<Uint8List> readBoundedStream(
    Stream<Uint8List> stream, {
    required int maxBytes,
  }) async {
    if (maxBytes <= 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'Must be greater than zero.');
    }
    final BytesBuilder buffer = BytesBuilder(copy: false);
    int totalBytes = 0;
    await for (final Uint8List chunk in stream) {
      if (chunk.isEmpty) continue;
      if (chunk.lengthInBytes > maxBytes - totalBytes) {
        throw FormatException('Image files must be ${_megabytes(maxBytes)} MB or smaller.');
      }
      totalBytes += chunk.lengthInBytes;
      buffer.add(chunk);
    }
    return buffer.takeBytes();
  }

  /// Pure validation layer shared by the platform picker and regression tests.
  static PickedImageData validateImageData({
    required String name,
    required String? extension,
    required Uint8List bytes,
    required int maxBytes,
  }) {
    if (maxBytes <= 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'Must be greater than zero.');
    }
    final String? providedExtension = extension?.trim().isNotEmpty == true ? extension : _extensionFromName(name);
    final String? normalizedExtension = providedExtension?.toLowerCase();
    if (normalizedExtension == null || !_imageExtensions.contains(normalizedExtension)) {
      throw const FormatException('Unsupported image type. Choose PNG, JPG, WEBP, GIF, or BMP.');
    }
    if (bytes.isEmpty) {
      throw const FormatException('The selected image is empty or could not be read.');
    }
    if (bytes.lengthInBytes > maxBytes) {
      throw FormatException('Image files must be ${_megabytes(maxBytes)} MB or smaller.');
    }
    return PickedImageData(name: name, extension: normalizedExtension, bytes: bytes);
  }

  Future<PresentationDocument?> openProject() async {
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: <String>['amslides', 'json'],
    );
    if (file == null) return null;
    final int? announcedLength = await file.length();
    if (announcedLength != null && announcedLength > 64 * 1024 * 1024) {
      throw const FormatException('Project files must be 64 MB or smaller.');
    }
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length > 64 * 1024 * 1024) {
      throw const FormatException('Project files must be 64 MB or smaller.');
    }
    final Object? decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid project file.');
    }
    return PresentationDocument.fromJson(decoded);
  }

  Future<SavedTemplate?> openTemplatePackage() async {
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: <String>['amtemplate'],
    );
    if (file == null) return null;
    final int? announcedLength = await file.length();
    if (announcedLength != null && announcedLength > 64 * 1024 * 1024) {
      throw const FormatException('Template packages must be 64 MB or smaller.');
    }
    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length > 64 * 1024 * 1024) throw const FormatException('Template packages must be 64 MB or smaller.');
    final Object? decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) throw const FormatException('Invalid AMTemplate package.');
    return SavedTemplate.fromJson(decoded.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value)));
  }

  Future<Uri?> saveTemplatePackage(SavedTemplate template) async {
    final Map<String, String> fontBundle = template.embeddedFonts.isNotEmpty
        ? Map<String, String>.from(template.embeddedFonts)
        : await _loadAmitarFontBundle();
    final SavedTemplate portableTemplate = SavedTemplate(
      id: template.id,
      name: template.name,
      createdAt: template.createdAt,
      document: template.document,
      embeddedFonts: fontBundle,
      fontLicenseText: await _loadAmitarFontLicense(),
    );
    final Uint8List bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(portableTemplate.toJson())));
    if (bytes.lengthInBytes > 64 * 1024 * 1024) {
      throw const FormatException('AMTemplate packages must be 64 MB or smaller.');
    }
    return saveBytes(fileName: _safeFileName(template.name), extension: 'amtemplate', bytes: bytes);
  }

  Future<Uri?> saveProject(PresentationDocument document) async {
    final Uint8List bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(document.toJson())));
    if (bytes.lengthInBytes > 64 * 1024 * 1024) {
      throw const FormatException('Project files must be 64 MB or smaller. Remove or resize embedded images.');
    }
    return saveBytes(
      fileName: _safeFileName(document.title),
      extension: 'amslides',
      bytes: bytes,
    );
  }

  Future<Uri?> saveBytes({required String fileName, required String extension, required Uint8List bytes}) async {
    if (bytes.isEmpty) throw const FormatException('The export service returned an empty file. Nothing was saved.');
    if (bytes.lengthInBytes > 256 * 1024 * 1024) {
      throw const FormatException('Export files must be 256 MB or smaller.');
    }
    final String normalizedExtension = extension.trim().toLowerCase().replaceAll('.', '');
    final String safeName = _safeFileName(fileName);
    final String fullName = '$safeName.$normalizedExtension';
    final String mimeType = switch (normalizedExtension) {
      'html' => 'text/html',
      'pdf' => 'application/pdf',
      'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'amslides' || 'amtemplate' => 'application/json',
      _ => throw FormatException('Unsupported export format: $extension'),
    };
    switch (normalizedExtension) {
      case 'html':
        final String html = utf8.decode(bytes, allowMalformed: false).trimLeft();
        if (!html.toLowerCase().startsWith('<!doctype html') ||
            !html.toLowerCase().contains('</html>') ||
            !html.contains('<section class="slide"')) {
          throw const FormatException('The generated HTML deck is incomplete or malformed.');
        }
        break;
      case 'pdf':
        if (bytes.lengthInBytes < 512 || ascii.decode(bytes.take(5).toList(), allowInvalid: true) != '%PDF-') {
          throw const FormatException('The generated PDF does not have a valid PDF header.');
        }
        final int tailOffset = bytes.lengthInBytes > 2048 ? bytes.lengthInBytes - 2048 : 0;
        final String trailer = latin1.decode(bytes.sublist(tailOffset), allowInvalid: true);
        if (!trailer.contains('%%EOF')) {
          throw const FormatException('The generated PDF is missing its end-of-file marker.');
        }
        break;
      case 'pptx':
        if (bytes.lengthInBytes < 1024 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
          throw const FormatException('The generated PowerPoint package is not a valid ZIP/OOXML file.');
        }
        final Archive package = ZipDecoder().decodeBytes(bytes);
        final Set<String> packageEntries = package.files
            .where((ArchiveFile entry) => entry.isFile)
            .map((ArchiveFile entry) => entry.name.replaceAll('\\', '/'))
            .toSet();
        if (!packageEntries.contains('[Content_Types].xml') ||
            !packageEntries.contains('ppt/presentation.xml') ||
            !packageEntries.contains('_rels/.rels')) {
          throw const FormatException('The generated PowerPoint ZIP is missing required OOXML package parts.');
        }
        break;
      case 'amslides':
      case 'amtemplate':
        final Object? decoded = jsonDecode(utf8.decode(bytes, allowMalformed: false));
        if (decoded is! Map) throw const FormatException('The saved project/template JSON is not an object.');
        break;
    }

    return _saveBytesToUserLocation(
      fileName: fullName,
      mimeType: mimeType,
      extension: normalizedExtension,
      bytes: bytes,
    );
  }

  /// Uses Flutter's endorsed file_selector save panel on desktop. This avoids
  /// routing native Windows/Linux/macOS writes through a secondary picker
  /// plugin after the user has selected a destination. Mobile and web retain
  /// the FilePicker provider, which exposes the platform-appropriate flow.
  /// Converts a save-dialog result into a native filesystem path.
  ///
  /// Some platform integrations return a `file://` URI while others return a
  /// plain path. `XFile.saveTo` expects the latter. Keep this helper pure so
  /// Windows drive paths, UNC paths and POSIX paths can be regression-tested
  /// without opening a native dialog.
  static String normalizeSaveLocationPath(String rawPath, {required bool windows}) {
    final String value = rawPath.trim();
    if (value.isEmpty) {
      throw const FormatException('The selected save location is empty.');
    }
    final Uri? parsed = Uri.tryParse(value);
    if (parsed != null && parsed.scheme.toLowerCase() == 'file') {
      try {
        final String nativePath = parsed.toFilePath(windows: windows);
        if (nativePath.isEmpty) {
          throw const FormatException('The selected file URI does not contain a path.');
        }
        return nativePath;
      } on FormatException {
        rethrow;
      } catch (error) {
        throw FormatException('The selected file URI cannot be converted to a native path: $error');
      }
    }
    return value;
  }

  /// Returns a lower-case extension from a user-selected filename.
  /// Dotfiles and names ending with a dot are deliberately treated as having
  /// no extension so they cannot silently bypass the file-type allow-list.
  static String? _extensionFromName(String name) {
    final String normalized = name.trim();
    final int dot = normalized.lastIndexOf('.');
    if (dot <= 0 || dot == normalized.length - 1) return null;
    return normalized.substring(dot + 1).toLowerCase();
  }

  static int _megabytes(int bytes) => (bytes / (1024 * 1024)).ceil();

  /// Builds a portable file stem for Windows, macOS, Linux, Android, iOS and
  /// browser downloads. It strips control/reserved characters, trailing dots
  /// and spaces, and protects Windows device names without changing Persian
  /// letters or other valid Unicode text.
  String _safeFileName(String value) {
    String cleaned = value
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-')
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[. ]+$'), '')
        .replaceAll(RegExp(r'-{2,}'), '-');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      cleaned = 'AmitarSlides-Project';
    }
    final String deviceStem = cleaned.split('.').first.toUpperCase();
    if (RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$').hasMatch(deviceStem)) {
      cleaned = '_$cleaned';
    }
    if (cleaned.length > 100) cleaned = cleaned.substring(0, 100).trimRight();
    return cleaned.isEmpty ? 'AmitarSlides-Project' : cleaned;
  }

  Future<Uri?> _saveBytesToUserLocation({
    required String fileName,
    required String mimeType,
    required String extension,
    required Uint8List bytes,
  }) async {
    if (ProjectFileService.usesNativeSaveDialog) {
      Object? nativeError;
      StackTrace? nativeStack;
      try {
        final file_selector.FileSaveLocation? location = await file_selector.getSaveLocation(
          acceptedTypeGroups: <file_selector.XTypeGroup>[
            file_selector.XTypeGroup(
              label: '${extension.toUpperCase()} files',
              extensions: <String>[extension],
            ),
          ],
          suggestedName: fileName,
          confirmButtonText: 'Save',
        );
        // A null native result means the user explicitly cancelled. Do not
        // open a second dialog or report a phantom save.
        if (location == null) return null;
        final String nativeLocation = normalizeSaveLocationPath(
          location.path,
          windows: defaultTargetPlatform == TargetPlatform.windows,
        );
        final String expectedSuffix = '.$extension'.toLowerCase();
        final String destination = nativeLocation.toLowerCase().endsWith(expectedSuffix)
            ? nativeLocation
            : '$nativeLocation.$extension';
        await file_selector.XFile.fromData(bytes, mimeType: mimeType, name: fileName).saveTo(destination);
        final int writtenLength = await file_selector.XFile(destination).length();
        if (writtenLength != bytes.lengthInBytes) {
          throw StateError('The destination contains $writtenLength bytes; ${bytes.lengthInBytes} bytes were expected.');
        }
        return Uri.file(destination);
      } catch (primaryError, primaryStack) {
        nativeError = primaryError;
        nativeStack = primaryStack;
      }

      // Native desktop save failed after the destination dialog. FilePicker is
      // a genuinely independent fallback; both failures are preserved in the
      // thrown diagnostic instead of silently reporting success.
      try {
        final Uri? fallbackUri = await FilePicker.saveFile(
          dialogTitle: 'Save $fileName',
          fileName: fileName,
          mimeType: mimeType,
          bytes: bytes,
        );
        if (fallbackUri == null) return null;
        return fallbackUri;
      } catch (fallbackError, fallbackStack) {
        // Reaching this catch means the preceding native save already failed,
        // so nativeStack is guaranteed to have been captured.
        final StackTrace primaryTrace = nativeStack;
        debugPrint('Native save primary stack: $primaryTrace');
        Error.throwWithStackTrace(
          StateError('Native save failed: $nativeError. FilePicker fallback also failed: $fallbackError. Native stack: $primaryTrace. Fallback stack: $fallbackStack'),
          primaryTrace,
        );
      }
    }

    // Web and mobile providers may complete the save/download without
    // returning a filesystem path. A null result after a non-throwing call is
    // therefore an accepted save request, not a user cancellation. Use a
    // private URI marker so callers can distinguish this from native-dialog
    // cancellation without pretending it is a local file path.
    try {
      final Uri? providerUri = await FilePicker.saveFile(
        dialogTitle: 'Save $fileName',
        fileName: fileName,
        mimeType: mimeType,
        bytes: bytes,
      );
      return providerUri ?? ProjectFileService.providerDownloadRequested(fileName);
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        StateError('FilePicker could not save "$fileName" on $defaultTargetPlatform: $error'),
        stackTrace,
      );
    }
  }
}

String _pdfResolveTextDirection(String requested, String text, {bool preferPersian = false}) {
  if (requested == 'rtl' || requested == 'ltr') return requested;
  return amitarInferTextDirection(text, preferPersian: preferPersian);
}

/// Resolve a default left alignment as the logical start of an RTL paragraph.
/// Older projects may omit a deliberate physical-left alignment; Persian content
/// should remain right-anchored across the live canvas and every export backend.
String amitarResolveTextAlignment(String requestedAlignment, String requestedDirection, String text, {bool preferPersian = false}) {
  if (requestedAlignment != 'left') return requestedAlignment;
  final String resolved = _pdfResolveTextDirection(requestedDirection, text, preferPersian: preferPersian);
  return resolved == 'rtl' ? 'right' : 'left';
}

/// Insets a rectangle independently on each axis without ever creating an
/// inverted rectangle. `Rect.deflate` accepts only one uniform inset, so this
/// helper is used for narrow image placeholders, cards and table cells.
Rect _pdfInsetRect(Rect rect, double horizontal, double vertical) {
  if (!rect.left.isFinite || !rect.top.isFinite ||
      !rect.width.isFinite || !rect.height.isFinite ||
      rect.width <= 0 || rect.height <= 0) {
    return Rect.zero;
  }
  final double safeHorizontal = horizontal.isFinite
      ? horizontal.clamp(0.0, rect.width / 2).toDouble()
      : 0.0;
  final double safeVertical = vertical.isFinite
      ? vertical.clamp(0.0, rect.height / 2).toDouble()
      : 0.0;
  return Rect.fromLTRB(
    rect.left + safeHorizontal,
    rect.top + safeVertical,
    rect.right - safeHorizontal,
    rect.bottom - safeVertical,
  );
}

String _slideTemplateFamilyId(SlideModel slide) {
  // Current IDs use family-language-theme; the older order is accepted only
  // to let documents saved by earlier builds fall back safely.
  return slide.templateId
      .replaceFirst(RegExp(r'-(fa|en)-(dark|light)$'), '')
      .replaceFirst(RegExp(r'-(dark|light)-(fa|en)$'), '');
}

Color _slideThemeColor(String value, {Color fallback = const Color(0xFF142431)}) {
  String hex = value.trim().replaceFirst('#', '');
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return fallback;
  final int? argb = int.tryParse(hex, radix: 16);
  return argb == null ? fallback : Color(argb);
}

Color _applyElementOpacity(Color color, double opacity) {
  final double safeOpacity = opacity.isFinite ? opacity.clamp(0.0, 1.0).toDouble() : 1.0;
  return color.withValues(alpha: (color.a * safeOpacity).clamp(0.0, 1.0).toDouble());
}

Color _slideTemplateAccent(SlideModel slide) {
  for (final SlideElement element in slide.elements) {
    if (element.id.endsWith('-accent-rule') || element.id.endsWith('-title-mark') || element.id.endsWith('-title-rule')) {
      return _slideThemeColor(element.fill, fallback: const Color(0xFF80B9D6));
    }
  }
  return const Color(0xFF80B9D6);
}

/// Shared native template backdrop used by the interactive canvas and every
/// raster-based export. Keeping this in one painter prevents HTML/PDF/PPTX
/// snapshots from silently losing the selected template's visual identity.
void _paintSlideTemplateBackdrop(Canvas canvas, SlideModel slide, Size size) {
  final Rect bounds = Offset.zero & size;
  if (bounds.isEmpty || !size.width.isFinite || !size.height.isFinite) return;
  final Color background = _slideThemeColor(slide.background, fallback: const Color(0xFF142431));
  final String family = _slideTemplateFamilyId(slide);
  final Color accent = _slideTemplateAccent(slide);
  final bool engineering = family == 'engineering-process' || family == 'engineering';
  bool slideRtl = false;
  for (final SlideElement element in slide.elements) {
    if (element.id.endsWith('-title') || element.id.endsWith('-native-layout-title')) {
      slideRtl = element.direction == 'rtl';
      break;
    }
  }
  canvas.save();
  // Print/export mode uses a full-bleed page, so keep page edges square.
  // The canvas renderer mirrors the page geometry of the native document.
  canvas.drawColor(background, BlendMode.src);
  if (slide.backgroundImageData.isNotEmpty || slide.elements.any((SlideElement element) => element.id.contains('-native-layout-'))) {
    canvas.restore();
    return;
  }

  final bool blueprint = family == 'architecture-blueprint' || family == 'architecture';
  final bool terminal = family == 'terminal-ink' || family == 'developer-live-lab';
  final bool observatory = family == 'data-observatory';
  final bool paper = family == 'paper-lab';
  final bool graph = family == 'graphify-network';
  final bool orbTheme = engineering || family == 'studio-presenter' ||
      family == 'spatial-keynote' || family == 'infinite-canvas' ||
      family == 'immersive-scroll-story' || family == 'ai-network' ||
      family == 'travel-culture';

  // The template's subtle diagonal wash is kept below its grid and content.
  final Paint wash = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[
        accent.withValues(alpha: .07),
        Colors.transparent,
        Colors.transparent,
      ],
      stops: const <double>[0, .55, 1],
    ).createShader(bounds);
  canvas.drawRect(bounds, wash);

  if (engineering || blueprint || terminal || observatory) {
    final double gap = blueprint ? 26 : (terminal ? 28 : (observatory ? 32 : 24));
    final Color lineColor = const Color(0x1C8AA0B5);
    final Paint gridPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1
      ..isAntiAlias = false;
    for (double x = 0; x <= size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  } else if (paper) {
    final Paint ruled = Paint()
      ..color = accent.withValues(alpha: .075)
      ..strokeWidth = 1
      ..isAntiAlias = false;
    for (double y = 28; y < size.height; y += 34) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), ruled);
    }
  } else if (graph) {
    final Paint dots = Paint()..color = accent.withValues(alpha: .17);
    for (double y = 20; y < size.height; y += 42) {
      for (double x = 20; x < size.width; x += 42) {
        canvas.drawCircle(Offset(x, y), 1.35, dots);
      }
    }
    final Paint secondaryDots = Paint()..color = accent.withValues(alpha: .11);
    for (double y = 27; y < size.height; y += 54) {
      for (double x = 27; x < size.width; x += 54) {
        canvas.drawCircle(Offset(x, y), 1.0, secondaryDots);
      }
    }
  }

  if (orbTheme) {
    final double upperDiameter = size.width * .32;
    final Rect upperOrb = Rect.fromCircle(
      center: Offset(size.width * (slideRtl ? .04 : .96), size.height * .065),
      radius: upperDiameter * .5,
    );
    final Paint upperGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.28, -.28),
        radius: 1,
        colors: <Color>[
          Color.lerp(accent, Colors.white, .52)!,
          accent.withValues(alpha: .14),
          Colors.transparent,
        ],
        stops: const <double>[0, .65, .70],
      ).createShader(upperOrb);
    canvas.drawCircle(upperOrb.center, upperOrb.width * .5, upperGlow);

    final double lowerDiameter = size.width * .23;
    final Rect lowerOrb = Rect.fromCircle(
      center: Offset(size.width * (slideRtl ? .975 : .025), size.height * .985),
      radius: lowerDiameter * .5,
    );
    final Paint lowerGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.1, -.1),
        colors: <Color>[accent.withValues(alpha: .24), Colors.transparent],
        stops: const <double>[0, .70],
      ).createShader(lowerOrb);
    canvas.drawCircle(lowerOrb.center, lowerOrb.width * .5, lowerGlow);
  }
  canvas.restore();
}

String _slideBackdropSignature(SlideModel slide) {
  final String direction = slide.elements.firstWhere(
    (SlideElement element) => element.id.endsWith('-title') || element.id.endsWith('-native-layout-title'),
    orElse: () => const SlideElement(id: 'fallback-title', type: 'text', x: 0, y: 0, width: 1, height: 1),
  ).direction;
  return '${slide.id}|${slide.templateId}|${slide.background}|${_slideTemplateAccent(slide).toARGB32()}|$direction';
}

void _paintSlideBorder(Canvas canvas, SlideModel slide, Size size) {
  final double width = slide.canvasBorderWidth.isFinite
      ? slide.canvasBorderWidth.clamp(0.0, 80.0).toDouble()
      : 0.0;
  if (width <= 0) return;
  final Color? color = _cssColorToken(slide.canvasBorderColor);
  if (color == null || color.a <= 0) return;
  final double requestedRadius = slide.canvasRadius.isFinite ? slide.canvasRadius : 7.0;
  final double radius = requestedRadius.clamp(0.0, math.min(size.width, size.height) / 2).toDouble();
  final Rect strokeRect = (Offset.zero & size).deflate(width / 2);
  if (strokeRect.isEmpty) return;
  canvas.drawRRect(
    RRect.fromRectAndRadius(strokeRect, Radius.circular(math.max(0.0, radius - width / 2))),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..isAntiAlias = true,
  );
}

class _SlideBorderPainter extends CustomPainter {
  _SlideBorderPainter(this.slide)
      : _signature = '${slide.canvasBorderColor}|${slide.canvasBorderWidth}|${slide.canvasRadius}';

  final SlideModel slide;
  final String _signature;

  @override
  void paint(Canvas canvas, Size size) => _paintSlideBorder(canvas, slide, size);

  @override
  bool shouldRepaint(covariant _SlideBorderPainter oldDelegate) =>
      oldDelegate._signature != _signature;
}

class _SlideTemplateBackgroundPainter extends CustomPainter {
  _SlideTemplateBackgroundPainter(this.slide) : _signature = _slideBackdropSignature(slide);
  final SlideModel slide;
  final String _signature;
  @override
  void paint(Canvas canvas, Size size) => _paintSlideTemplateBackdrop(canvas, slide, size);
  @override
  bool shouldRepaint(covariant _SlideTemplateBackgroundPainter oldDelegate) => oldDelegate._signature != _signature;
}

FontWeight _fontWeightForElement(int requested, bool legacyBold) {
  if (requested <= 0) return legacyBold ? FontWeight.w700 : FontWeight.w400;
  final int weight = requested.clamp(100, 900).toInt();
  if (weight <= 100) return FontWeight.w100;
  if (weight <= 200) return FontWeight.w200;
  if (weight <= 300) return FontWeight.w300;
  if (weight <= 400) return FontWeight.w400;
  if (weight <= 500) return FontWeight.w500;
  if (weight <= 600) return FontWeight.w600;
  if (weight <= 700) return FontWeight.w700;
  if (weight <= 800) return FontWeight.w800;
  return FontWeight.w900;
}

class PdfExportService {
  /// Validate that HTML is a complete, self-contained presentation generated
  /// from the same document snapshot that is being exported. The standalone
  /// HTML is a static presentation; editor-only data controls are rejected.
  static void validateHtmlDeck(
    String html, {
    required int expectedSlideCount,
    required String locale,
  }) {
    if (expectedSlideCount <= 0) {
      throw const FormatException('There are no visible slides to export.');
    }
    final String trimmed = html.trimLeft();
    if (!trimmed.toLowerCase().startsWith('<!doctype html') ||
        !trimmed.toLowerCase().contains('</html>')) {
      throw const FormatException('HTML-to-PDF requires a complete standalone HTML presentation.');
    }
    final String normalizedLocale = locale.toLowerCase().startsWith('fa') ? 'fa' : 'en';
    final String expectedDirection = normalizedLocale == 'fa' ? 'rtl' : 'ltr';
    if (!RegExp('<html\\s+lang="$normalizedLocale"\\s+dir="$expectedDirection"', caseSensitive: false).hasMatch(html)) {
      throw FormatException('The HTML root language/direction must be $normalizedLocale/$expectedDirection.');
    }
    final RegExp slideTagPattern = RegExp(r'<section\b(?=[^>]*\bclass="slide(?:\s[^"]*)?")[^>]*>', caseSensitive: false);
    final List<RegExpMatch> slideTags = slideTagPattern.allMatches(html).toList(growable: false);
    final int htmlSlideCount = slideTags.length;
    if (htmlSlideCount != expectedSlideCount) {
      throw FormatException('HTML/PDF slide count mismatch: $htmlSlideCount HTML pages for $expectedSlideCount visible slides.');
    }
    final List<bool> initiallyActive = slideTags.map((RegExpMatch tag) {
      final Match? classes = RegExp(r'\bclass="([^"]*)"', caseSensitive: false).firstMatch(tag.group(0) ?? '');
      return (classes?.group(1) ?? '').split(RegExp(r'\s+')).contains('active');
    }).toList(growable: false);
    if (initiallyActive.where((bool active) => active).length != 1 || !initiallyActive.first) {
      throw const FormatException('The standalone HTML deck must start with exactly its first slide active.');
    }
    for (final String controlId in <String>['prev', 'next', 'print']) {
      if (!html.contains('id="$controlId"')) {
        throw FormatException('The HTML presentation is missing its compact $controlId control.');
      }
    }
    for (final String forbiddenControl in <String>['edit-text', 'notes-toggle', 'slide-list', 'save-html']) {
      if (html.contains('id="$forbiddenControl"')) {
        throw FormatException('Template presentation HTML must not contain the editor control "$forbiddenControl".');
      }
    }
    if (RegExp(r'contenteditable\s*=|data-editable=\"true\"|class=\"amitar-data-tools\"', caseSensitive: false).hasMatch(html)) {
      throw const FormatException('Static HTML/PDF export must not contain editable text, chart or table controls.');
    }
    if (html.contains('class="rendered-slide"') || html.contains('data-type="rendered-slide"')) {
      throw const FormatException('Flattened full-slide raster exports are not valid editable presentation HTML.');
    }
    if (!html.contains('@page{size:') ||
        !html.contains('@media print') ||
        !html.contains('.toolbar{display:none!important}') ||
        !html.contains('.slide,.slide.active{display:block!important;position:relative!important;') ||
        !html.contains('inset:auto!important') ||
        !html.contains('break-after:page!important') ||
        !html.contains('.slide:last-of-type{break-after:auto!important;page-break-after:auto!important}')) {
      throw const FormatException(
        'The HTML presentation is missing its exact one-slide-per-page print layout.',
      );
    }
  }

  /// Selects a standard form for the native printer dialog. The PDF pages
  /// themselves keep their original slide dimensions and are fitted by the
  /// native print plugin when dynamicLayout is false.
  static PdfPageFormat printPaperFormatFor({required double width, required double height}) {
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      throw const FormatException('The presentation page size is invalid for printing.');
    }
    final double ratio = width / height;
    if (!ratio.isFinite || ratio < .25 || ratio > 4) {
      throw const FormatException('Printing requires a slide aspect ratio between 1:4 and 4:1.');
    }
    return ratio >= 1.0 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
  }

  Future<bool> printDocument(PresentationDocument document, {List<Uint8List>? renderedSlides, Uint8List? pdfBytes}) async {
    final Uint8List bytes = pdfBytes ?? await build(document, renderedSlides: renderedSlides);
    _validatePdfBytes(bytes);
    final double width = document.width;
    final double height = document.height;
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      throw const FormatException('The presentation page size is invalid for printing.');
    }
    // Prefer a standard paper form over an uncommon custom slide form.
    // Printing 5.16+ fits finished pages (dynamicLayout=false) to that paper.
    final PdfPageFormat pageFormat = printPaperFormatFor(width: width, height: height);
    // Do not call Printing.info() as a prerequisite. Some desktop printer drivers
    // return an incomplete capability map; layoutPdf is the authoritative operation
    // and reports an actionable MissingPlugin/driver error if printing is unavailable.
    return Printing.layoutPdf(
      onLayout: (PdfPageFormat requestedFormat) async {
        _validatePdfBytes(bytes);
        if (!requestedFormat.width.isFinite || !requestedFormat.height.isFinite ||
            requestedFormat.width <= 0 || requestedFormat.height <= 0) {
          throw const FormatException('The print service requested an invalid page format.');
        }
        return bytes;
      },
      name: _safePrintName(document.title),
      format: pageFormat,
      dynamicLayout: false,
      usePrinterSettings: false,
    );
  }

  void _validatePdfBytes(Uint8List bytes) {
    if (bytes.lengthInBytes < 512 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-' ||
        !_containsAscii(bytes, '%%EOF')) {
      throw const FormatException('The PDF export is incomplete: PDF header or EOF marker is missing.');
    }
  }

  /// Verifies the actual PDF page tree produced by a browser or native fallback.
  /// Page coordinates remain in PDF points; this check prevents a successful
  /// save from hiding missing pages, changed aspect ratios or unintended scaling.
  void _validatePdfDeck(
    Uint8List bytes, {
    required int expectedPages,
    required double expectedRatio,
    bool requireEmbeddedTextFonts = false,
  }) {
    _validatePdfBytes(bytes);
    final String source = latin1.decode(bytes, allowInvalid: true);
    final int pageCount = RegExp(r'/Type\s*/Page\b').allMatches(source).length;
    if (pageCount != expectedPages) {
      throw FormatException('The generated PDF contains $pageCount pages; the presentation has $expectedPages visible slides.');
    }
    final List<RegExpMatch> mediaBoxes = RegExp(
      r'/MediaBox\s*\[\s*0(?:\.0+)?\s+0(?:\.0+)?\s+([0-9]+(?:\.[0-9]+)?)\s+([0-9]+(?:\.[0-9]+)?)\s*\]',
    ).allMatches(source).toList(growable: false);
    if (mediaBoxes.isEmpty) {
      throw const FormatException('The generated PDF does not expose a verifiable page box.');
    }
    final double expectedWidthPoints = _htmlPdfPageWidthInches * 72.0;
    final double expectedHeightPoints = expectedWidthPoints / expectedRatio;
    for (final RegExpMatch mediaBox in mediaBoxes) {
      final double pageWidth = double.tryParse(mediaBox.group(1) ?? '') ?? 0;
      final double pageHeight = double.tryParse(mediaBox.group(2) ?? '') ?? 0;
      final double pageRatio = pageWidth / pageHeight;
      if (!pageRatio.isFinite || pageHeight <= 0 ||
          (pageRatio - expectedRatio).abs() > .000001 ||
          (pageWidth - expectedWidthPoints).abs() > .02 ||
          (pageHeight - expectedHeightPoints).abs() > .02) {
        throw FormatException(
          'The generated PDF page box ${pageWidth.toStringAsFixed(4)}×${pageHeight.toStringAsFixed(4)} pt does not match the exact slide page ${expectedWidthPoints.toStringAsFixed(4)}×${expectedHeightPoints.toStringAsFixed(4)} pt.',
        );
      }
    }
    if (requireEmbeddedTextFonts) {
      final int imageObjects = RegExp(r'/Subtype\s*/Image\b').allMatches(source).length;
      final bool hasEmbeddedOrReferencedFonts = RegExp(
        r'/Type\s*/Font\b|/Subtype\s*/Type0\b|/Font\s*<<',
      ).hasMatch(source);
      if (!hasEmbeddedOrReferencedFonts && imageObjects >= expectedPages) {
        throw const FormatException(
          'The PDF renderer flattened the presentation into page images. A vector-capable HTML print engine is required to preserve selectable text and exact object geometry.',
        );
      }
    }
  }

  bool _containsAscii(Uint8List bytes, String value) {
    final List<int> needle = value.codeUnits;
    if (needle.isEmpty || needle.length > bytes.length) return false;
    for (int i = bytes.length - needle.length; i >= 0; i--) {
      var match = true;
      for (int j = 0; j < needle.length; j++) {
        if (bytes[i + j] != needle[j]) { match = false; break; }
      }
      if (match) return true;
    }
    return false;
  }

  String _safePrintName(String value) {
    final String safe = value.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    return safe.isEmpty ? 'AmitarSlides' : safe;
  }

  /// Renders every visible slide through the Flutter Canvas renderer used by
  /// PDF and print. HTML and PowerPoint export the native editable slide model
  /// directly and intentionally do not consume these raster snapshots.
  Future<List<Uint8List>> renderSlides(PresentationDocument document) async {
    if (document.slides.isEmpty) throw const FormatException('There are no slides to export.');
    final List<SlideModel> exportSlides = document.slides
        .where((SlideModel slide) => !slide.hidden)
        .toList(growable: false);
    if (exportSlides.isEmpty) throw const FormatException('There are no visible slides to export.');
    if (exportSlides.length > 120) {
      throw const FormatException('Visual export is limited to 120 visible slides per file.');
    }
    if (!document.width.isFinite || !document.height.isFinite ||
        document.width <= 0 || document.height <= 0) {
      throw const FormatException('Visual export requires valid slide dimensions.');
    }
    final double ratio = document.width / document.height;
    if (!ratio.isFinite || ratio < .25 || ratio > 4) {
      throw const FormatException('Visual export requires a slide aspect ratio between 1:4 and 4:1.');
    }
    final bool preferPersian = document.locale.toLowerCase().startsWith('fa');
    final List<Uint8List> snapshots = <Uint8List>[];
    int totalRasterBytes = 0;
    for (int index = 0; index < exportSlides.length; index++) {
      // Yield to the browser/event loop between pages. Rendering a 20-slide
      // deck should not monopolize the web UI until the final byte is written.
      await Future<void>.delayed(const Duration(milliseconds: 1));
      final Uint8List png = await _renderSlide(
        exportSlides[index], document.width, document.height,
        preferPersian: preferPersian,
      );
      if (png.isEmpty) throw FormatException('Rendered slide ${index + 1} is empty.');
      if (png.lengthInBytes > 20 * 1024 * 1024) {
        throw FormatException('Rendered slide ${index + 1} exceeds the 20 MB per-slide limit.');
      }
      totalRasterBytes += png.lengthInBytes;
      if (totalRasterBytes > 160 * 1024 * 1024) {
        throw const FormatException('Visual export exceeded the 160 MB combined image limit.');
      }
      snapshots.add(png);
    }
    RenderedSlideCaptureService.validateSnapshots(snapshots, exportSlides.length);
    return snapshots;
  }

  /// Preferred PDF path: use the host's HTML-to-PDF converter when available.
  /// Web's interactive export action opens the standalone HTML in the browser's
  /// native print window. Native hosts without HTML conversion use the same
  /// slide model through the Flutter Canvas renderer as a fixed-layout fallback.
  Future<Uint8List> buildFromHtml(
    PresentationDocument document, {
    required String html,
    bool allowRasterFallback = true,
  }) async {
    if (document.slides.isEmpty || document.slides.every((SlideModel slide) => slide.hidden)) {
      throw const FormatException('There are no visible slides to export.');
    }
    final int expectedSlideCount = document.slides.where((SlideModel slide) => !slide.hidden).length;
    validateHtmlDeck(html, expectedSlideCount: expectedSlideCount, locale: document.locale);

    // Web presentation export uses the synchronous browser print-window path
    // in the UI action. Native hosts use Printing.convertHtml when available;
    // the Flutter Canvas renderer below is the deterministic last resort.
    // Keep platform-specific browser process APIs out of this shared library so
    // Flutter Web never has to resolve an IO-only renderer symbol at compile time.

    // Android/iOS (and any host explicitly advertising this capability): use
    // the native WebView HTML print engine. It consumes the exact same HTML.
    try {
      final PrintingInfo capabilities = await Printing.info();
      if (capabilities.canConvertHtml) {
        final PdfPageFormat slideFormat = PdfPageFormat(
          _htmlPdfPageWidthInches * PdfPageFormat.inch,
          _htmlPdfPageWidthInches * (document.height / document.width) * PdfPageFormat.inch,
          marginAll: 0,
        );
        // Deprecated by printing 6.x but retained by the package where the
        // platform host still exposes native HTML conversion.
        // ignore: deprecated_member_use
        final Uint8List converted = await Printing.convertHtml(
          html: html,
          format: slideFormat,
        );
        _validatePdfDeck(
          converted,
          expectedPages: expectedSlideCount,
          expectedRatio: document.width / document.height,
          requireEmbeddedTextFonts: _documentHasTextForPdf(document),
        );
        return converted;
      }
    } catch (error, stackTrace) {
      debugPrint('AmitarSlides native HTML-to-PDF renderer: $error\n$stackTrace');
    }

    // Deterministic native fallback: paint the editable slide model through the
    // same Flutter canvas geometry used by the editor and place one high-resolution
    // page image per slide. This is a fixed-layout PDF fallback (not selectable
    // text), with the exact document aspect ratio and a 2400 px maximum edge.
    // Web's normal export action remains the browser's vector print pipeline.
    if (allowRasterFallback) {
      final Uint8List canvasPdf = await build(document);
      _validatePdfDeck(canvasPdf, expectedPages: expectedSlideCount, expectedRatio: document.width / document.height);
      return canvasPdf;
    }
    final String platformHint = kIsWeb
        ? 'Use the browser print window and choose Save as PDF.'
        : 'Enable the host HTML-to-PDF capability or allow the Canvas fallback.';
    throw UnsupportedError(
      'The host cannot create this PDF using the selected export mode. $platformHint',
    );
  }

  bool _documentHasTextForPdf(PresentationDocument document) => document.slides
      .where((SlideModel slide) => !slide.hidden)
      .any((SlideModel slide) => slide.elements.any((SlideElement element) =>
          element.visible && element.text.trim().isNotEmpty));

  Future<Uint8List> build(PresentationDocument document, {List<Uint8List>? renderedSlides}) async {
    if (document.slides.isEmpty) throw const FormatException('There are no slides to export.');
    final pw.Document pdf = pw.Document(compress: true);
    final List<SlideModel> exportSlides = document.slides.where((SlideModel slide) => !slide.hidden).toList(growable: false);
    if (exportSlides.isEmpty) throw const FormatException('There are no visible slides to export.');
    if (exportSlides.length > 120) {
      throw const FormatException('PDF export is limited to 120 visible slides per file.');
    }
    if (renderedSlides != null && renderedSlides.length != exportSlides.length) {
      throw const FormatException('Rendered PDF slide count does not match the visible presentation.');
    }
    final bool preferPersian = document.locale.toLowerCase().startsWith('fa');
    int totalRasterBytes = 0;
    for (int slideIndex = 0; slideIndex < exportSlides.length; slideIndex++) {
      await Future<void>.delayed(Duration.zero);
      final SlideModel slide = exportSlides[slideIndex];
      final Uint8List png = renderedSlides == null
          ? await _renderSlide(slide, document.width, document.height, preferPersian: preferPersian)
          : renderedSlides[slideIndex];
      if (png.isEmpty) throw FormatException('Rendered PDF slide ${slideIndex + 1} is empty.');
      totalRasterBytes += png.lengthInBytes;
      if (png.lengthInBytes > 20 * 1024 * 1024 || totalRasterBytes > 160 * 1024 * 1024) {
        throw const FormatException('PDF raster output exceeded the safe memory limit. Reduce image count or export fewer slides.');
      }
      final pw.MemoryImage image = pw.MemoryImage(png);
      final double pageWidthPoints = _htmlPdfPageWidthInches * 72.0;
      final double pageHeightPoints = pageWidthPoints * document.height / document.width;
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat(pageWidthPoints, pageHeightPoints, marginAll: 0),
        margin: pw.EdgeInsets.zero,
        build: (pw.Context context) => pw.Image(image, fit: pw.BoxFit.fill),
      ));
    }
    await Future<void>.delayed(Duration.zero);
    final Uint8List output = await pdf.save();
    _validatePdfBytes(output);
    return output;
  }

  Future<Uint8List> _renderSlide(SlideModel slide, double width, double height, {required bool preferPersian}) async {
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      throw const FormatException('The slide dimensions are invalid.');
    }
    final double ratio = width / height;
    if (!ratio.isFinite || ratio < .25 || ratio > 4) {
      throw const FormatException('PDF export requires a slide aspect ratio between 1:4 and 4:1.');
    }
    final double scale = math.min(2400 / width, 2400 / height).clamp(.1, 3.0).toDouble();
    final int pixelWidth = (width * scale).round().clamp(1, 2400).toInt();
    final int pixelHeight = (height * scale).round().clamp(1, 2400).toInt();
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder, Rect.fromLTWH(0, 0, pixelWidth.toDouble(), pixelHeight.toDouble()));
    canvas.scale(pixelWidth / width, pixelHeight / height);
    // All export geometry is clipped to the logical slide rectangle. Elements may
    // intentionally bleed past the edge in the editor, but never outside the page.
    canvas.clipRect(Rect.fromLTWH(0, 0, width, height));
    _paintSlideTemplateBackdrop(canvas, slide, Size(width, height));
    if (slide.backgroundImageData.isNotEmpty) {
      ui.Codec? backgroundCodec;
      try {
        backgroundCodec = await ui.instantiateImageCodec(base64Decode(slide.backgroundImageData));
        final ui.FrameInfo frame = await backgroundCodec.getNextFrame();
        try {
          canvas.drawImageRect(
            frame.image,
            Rect.fromLTWH(0, 0, frame.image.width.toDouble(), frame.image.height.toDouble()),
            Rect.fromLTWH(0, 0, width, height),
            Paint()..filterQuality = FilterQuality.high,
          );
        } finally {
          frame.image.dispose();
        }
      } catch (error) {
        throw FormatException('The native template background for slide "${slide.id}" could not be decoded: $error');
      } finally {
        backgroundCodec?.dispose();
      }
    }
    final List<SlideElement> elements = slide.elements.where((SlideElement e) => e.visible).toList()..sort(_compareSlideVisualLayers);
    for (final SlideElement element in elements) {
      try {
        await _paintElement(canvas, element, preferPersian: preferPersian);
      } catch (error, stackTrace) {
        Error.throwWithStackTrace(
          StateError('PDF rendering failed on slide "${slide.id}", element "${element.id}" (${element.type}, ${element.width}×${element.height}): $error'),
          stackTrace,
        );
      }
    }
    _paintSlideBorder(canvas, slide, Size(width, height));
    final ui.Picture picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(pixelWidth, pixelHeight);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('PDF rasterization failed.');
      return data.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  Future<void> _paintElement(Canvas canvas, SlideElement e, {required bool preferPersian}) async {
    if (!e.x.isFinite || !e.y.isFinite || !e.width.isFinite || !e.height.isFinite || e.width <= 0 || e.height <= 0) {
      return;
    }
    final Rect rect = Rect.fromLTWH(e.x, e.y, e.width, e.height);
    if (!rect.left.isFinite || !rect.top.isFinite || !rect.width.isFinite || !rect.height.isFinite || rect.isEmpty) {
      return;
    }
    final double opacity = e.opacity.isFinite ? e.opacity.clamp(0.0, 1.0).toDouble() : 1.0;
    final double safeRotation = e.rotation.isFinite ? e.rotation.clamp(-3600.0, 3600.0).toDouble() : 0.0;
    final double safeRadius = e.radius.isFinite ? e.radius.clamp(0.0, math.min(rect.width, rect.height) / 2).toDouble() : 0.0;
    final double safeBorderWidth = e.borderWidth.isFinite ? e.borderWidth.clamp(0.0, 100.0).toDouble() : 0.0;
    canvas.save();
    try {
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(safeRotation * math.pi / 180);
      canvas.translate(-rect.center.dx, -rect.center.dy);
      if (e.type == 'image') {
        if (e.imageData.isEmpty) {
          canvas.drawRect(rect, Paint()..color = const Color(0x1F000000).withValues(alpha: opacity));
          final Rect iconRect = Rect.fromCenter(
            center: rect.center,
            width: math.min(rect.width, rect.height) * .36,
            height: math.min(rect.width, rect.height) * .36,
          );
          final Path iconPath = _buildShapePath(iconRect, 'imagePlaceholderIcon', 0);
          canvas.drawPath(iconPath, Paint()
            ..color = const Color(0xFF626E7F).withValues(alpha: opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, math.min(rect.width, rect.height) * .025)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
          return;
        }
        ui.Codec? codec;
        ui.Image? decodedImage;
        try {
          codec = await ui.instantiateImageCodec(e.imageBytes(), targetWidth: 4096, targetHeight: 4096);
          final ui.FrameInfo frame = await codec.getNextFrame();
          decodedImage = frame.image;
          final Rect fullSource = Rect.fromLTWH(0, 0, decodedImage.width.toDouble(), decodedImage.height.toDouble());
          final Rect sourceRect = e.imageFit == 'contain'
              ? fullSource
              : _coverSource(decodedImage.width.toDouble(), decodedImage.height.toDouble(), rect);
          final Rect destinationRect = e.imageFit == 'contain'
              ? _containDestination(decodedImage.width.toDouble(), decodedImage.height.toDouble(), rect)
              : rect;
          final Paint imagePaint = Paint()
            ..filterQuality = FilterQuality.high
            ..color = Color.fromARGB((opacity * 255).round().clamp(0, 255).toInt(), 255, 255, 255);
          canvas.save();
          try {
            canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(safeRadius)));
            canvas.drawImageRect(decodedImage, sourceRect, destinationRect, imagePaint);
          } finally {
            canvas.restore();
          }
        } catch (_) {
          canvas.drawRect(rect, Paint()..color = const Color(0x1F000000).withValues(alpha: opacity));
          final Rect iconRect = Rect.fromCenter(center: rect.center, width: math.min(rect.width, rect.height) * .36, height: math.min(rect.width, rect.height) * .36);
          canvas.drawPath(_buildShapePath(iconRect, 'imagePlaceholderIcon', 0), Paint()..color = const Color(0xFF626E7F).withValues(alpha: opacity)..style = PaintingStyle.stroke..strokeWidth = math.max(1.2, math.min(rect.width, rect.height) * .025)..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
        } finally {
          decodedImage?.dispose();
          codec?.dispose();
        }
        return;
      }
      if (e.type == 'card') {
        _paintCardSurface(canvas, rect, e, _color(e.fill), _color(e.borderColor), _color(e.textColor), preferPersian: preferPersian);
        if (e.text.isNotEmpty) {
          final (String title, String body) = _splitCardText(e.text);
          final int family = _cardStyleIndex(e.shape) % 10;
          final bool centered = e.alignment == 'center' || e.shape == 'quoteLargeCard' || e.shape == 'metricCard';
          final bool rtl = _pdfResolveTextDirection(e.direction, title.isEmpty ? body : title, preferPersian: preferPersian) == 'rtl';
          final bool twoColumn = const <String>{'twoColumnCard', 'newspaperCard', 'statsGridCard', 'compareCard'}.contains(e.shape);
          final bool sidebar = const <String>{'sidebarCard', 'timelineRailCard'}.contains(e.shape);
          final bool twoRow = e.shape == 'twoRowCard' || e.shape == 'titleCard';
          final double insetX = math.min(24.0, rect.width * ((twoColumn || sidebar) ? .035 : (family == 1 || family == 6 ? .075 : .055)));
          final double insetY = math.min(20.0, rect.height * (e.shape == 'scrollCard' ? .14 : (e.shape == 'letterCard' ? .09 : .075)));
          final Rect content = _pdfInsetRect(rect, insetX, insetY);
          final String textAlign = centered ? 'center' : e.alignment;
          final double titleFontSize = (e.fontSize * (e.shape == 'bannerCard' || e.shape == 'titleCard' ? 1.18 : (family == 9 ? 1.24 : 1.08))).clamp(6, 250).toDouble();
          final double bodyFontSize = (e.fontSize * (family == 9 ? .78 : .84)).clamp(6, 220).toDouble();
          if (twoColumn || sidebar) {
            final double titleFraction = sidebar ? .40 : .42;
            final double splitX = rtl ? content.right - content.width * titleFraction : content.left + content.width * titleFraction;
            final Rect titleRect = rtl ? Rect.fromLTRB(splitX, content.top, content.right, content.bottom) : Rect.fromLTRB(content.left, content.top, splitX, content.bottom);
            final Rect bodyRect = rtl ? Rect.fromLTRB(content.left, content.top, splitX - 5, content.bottom) : Rect.fromLTRB(splitX + 5, content.top, content.right, content.bottom);
            if (title.isNotEmpty) _drawText(canvas, title, titleRect.deflate(5), _applyElementOpacity(_color(e.textColor), opacity), titleFontSize, true, e.italic, textAlign, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, verticalCenter: true);
            if (body.isNotEmpty) _drawText(canvas, body, bodyRect.deflate(4), _applyElementOpacity(_color(e.textColor), opacity), bodyFontSize, e.bold, e.italic, textAlign, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, verticalCenter: true);
          } else if (twoRow) {
            final double headerHeight = content.height * .32;
            final Rect titleRect = Rect.fromLTWH(content.left, content.top, content.width, headerHeight);
            final Rect bodyRect = Rect.fromLTRB(content.left, content.top + headerHeight + 8, content.right, content.bottom);
            if (title.isNotEmpty) _drawText(canvas, title, titleRect, _applyElementOpacity(_color(e.textColor), opacity), titleFontSize, true, e.italic, textAlign, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, verticalCenter: true);
            if (body.isNotEmpty) _drawText(canvas, body, bodyRect, _applyElementOpacity(_color(e.textColor), opacity), bodyFontSize, e.bold, e.italic, textAlign, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, verticalCenter: false);
          } else {
            final double titleHeight = body.isEmpty ? content.height : math.min(content.height * .42, math.max(38.0, e.fontSize * 2.2));
            final Rect titleRect = Rect.fromLTWH(content.left, content.top, content.width, titleHeight);
            if (title.isNotEmpty) _drawText(canvas, title, titleRect, _applyElementOpacity(_color(e.textColor), opacity), titleFontSize, true, e.italic, textAlign, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, verticalCenter: centered);
            if (body.isNotEmpty) {
              final double bodyTop = titleRect.bottom + math.min(10.0, rect.height * .025);
              final Rect bodyRect = Rect.fromLTRB(content.left, math.min(bodyTop, content.bottom), content.right, content.bottom);
              _drawText(canvas, body, bodyRect, _applyElementOpacity(_color(e.textColor), opacity), bodyFontSize, e.bold, e.italic, textAlign, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, verticalCenter: centered);
            }
          }
        }
        return;
      }
      if (e.type == 'shape') {
        if (e.shape == 'gridPattern') {
          final double spacing = e.radius.clamp(4, 240).toDouble();
          final Paint gridPaint = Paint()
            ..color = _applyElementOpacity(_color(e.borderColor), opacity)
            ..strokeWidth = 1
            ..style = PaintingStyle.stroke;
          final Path gridPath = Path();
          for (double x = rect.left; x <= rect.right; x += spacing) {
            gridPath.moveTo(x, rect.top);
            gridPath.lineTo(x, rect.bottom);
          }
          for (double y = rect.top; y <= rect.bottom; y += spacing) {
            gridPath.moveTo(rect.left, y);
            gridPath.lineTo(rect.right, y);
          }
          canvas.drawPath(gridPath, gridPaint);
          return;
        }
        final Paint fill = Paint()..color = _applyElementOpacity(_color(e.fill), opacity)..style = PaintingStyle.fill;
        final Paint stroke = Paint()..color = _applyElementOpacity(_color(e.borderColor), opacity)..style = PaintingStyle.stroke..strokeWidth = e.shape == 'line' && safeBorderWidth < 2 ? 2.0 : safeBorderWidth;
        final Path path = _shapePath(rect, e.shape, safeRadius);
        if ((e.fill != '#00000000' || e.fillGradient.isNotEmpty) && !_amitarOpenShapeIds.contains(e.shape)) {
          _drawTemplateCssShadow(canvas, path, e.boxShadow, opacity);
          fill.shader = _templateCssGradientShader(e.fillGradient, rect);
          if (fill.shader == null && e.id.endsWith('-title-mark')) {
            final Color base = _color(e.fill);
            final Color highlight = Color.lerp(base, Colors.white, .85)!;
            fill.shader = LinearGradient(
              begin: preferPersian ? Alignment.topRight : Alignment.topLeft,
              end: preferPersian ? Alignment.topLeft : Alignment.topRight,
              colors: <Color>[base, highlight],
            ).createShader(rect);
          }
          canvas.drawPath(path, fill);
          fill.shader = null;
        }
        if (safeBorderWidth > 0 || _amitarOpenShapeIds.contains(e.shape)) {
          if (e.id.endsWith('-speaker-notes-panel')) {
            _drawDashedPath(canvas, path, stroke, dashLength: 5, gapLength: 4);
          } else {
            canvas.drawPath(path, stroke);
          }
        }
        return;
      }
      if (e.fill != '#00000000') {
        final Paint background = Paint()..color = _applyElementOpacity(_color(e.fill), opacity);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(safeRadius)), background);
      }
      if (safeBorderWidth > 0) {
        final Paint border = Paint()..color = _applyElementOpacity(_color(e.borderColor), opacity)..style = PaintingStyle.stroke..strokeWidth = safeBorderWidth;
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(safeRadius)), border);
      }
      if (e.type == 'table') {
        _drawTable(canvas, e, rect, preferPersian: preferPersian);
        return;
      }
      if (e.type == 'chart') {
        _drawChart(canvas, e, rect, preferPersian: preferPersian);
        return;
      }
      if (e.text.isNotEmpty) {
        _drawText(canvas, e.text, rect.deflate(7), _applyElementOpacity(_color(e.textColor), opacity), e.fontSize, e.bold, e.italic, e.alignment, e.direction, fontFamily: e.fontFamily, underline: e.underline, preferPersian: preferPersian, lineHeight: e.lineHeight > 0 ? e.lineHeight : null, fontWeight: e.fontWeight, letterSpacing: e.letterSpacing);
      }
    } finally {
      canvas.restore();
    }
  }

  void _drawTable(Canvas canvas, SlideElement element, Rect rect, {required bool preferPersian}) {
    if (rect.width <= 0 || rect.height <= 0) return;
    final List<List<String>> rows = _parseExportTableRows(element);
    if (rows.isEmpty) return;
    final int columns = rows.fold<int>(1, (int current, List<String> row) => row.length > current ? row.length : current).clamp(1, 20).toInt();
    final double insetX = math.min(14.0, rect.width * .04);
    final double insetY = math.min(14.0, rect.height * .04);
    final Rect tableRect = _pdfInsetRect(rect, insetX, insetY);
    if (tableRect.width <= 0 || tableRect.height <= 0) return;
    final double rowHeight = tableRect.height / rows.length;
    final double columnWidth = tableRect.width / columns;
    if (!rowHeight.isFinite || !columnWidth.isFinite || rowHeight <= 0 || columnWidth <= 0) return;
    final double opacity = element.opacity.isFinite ? element.opacity.clamp(0.0, 1.0).toDouble() : 1.0;
    final double safeTableBorderWidth = element.borderWidth.isFinite
        ? element.borderWidth.clamp(.25, 100.0).toDouble()
        : 1.0;
    final Paint border = Paint()
      ..color = _color(element.borderColor == '#00000000' ? '#9CB7DA' : element.borderColor).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = safeTableBorderWidth;
    for (int rowIndex = 0; rowIndex < rows.length; rowIndex++) {
      for (int columnIndex = 0; columnIndex < columns; columnIndex++) {
        final bool rowIsRtl = _pdfResolveTextDirection(element.direction, rows[rowIndex].join(' '), preferPersian: preferPersian) == 'rtl';
        final int visualColumn = rowIsRtl ? columns - 1 - columnIndex : columnIndex;
        final Rect cell = Rect.fromLTWH(tableRect.left + visualColumn * columnWidth, tableRect.top + rowIndex * rowHeight, columnWidth, rowHeight);
        final double radius = math.min(5.0, math.min(cell.width, cell.height) * .15);
        final bool isHeader = rowIndex == 0;
        final Color headerFill = _color(element.borderColor == '#00000000' ? '#397DEB' : element.borderColor);
        final Color headerText = headerFill.computeLuminance() > .52 ? const Color(0xFF142033) : Colors.white;
        if (isHeader) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(cell, Radius.circular(radius)),
            Paint()..color = headerFill.withValues(alpha: opacity),
          );
        }
        canvas.drawRRect(RRect.fromRectAndRadius(cell, Radius.circular(radius)), border);
        final String value = columnIndex < rows[rowIndex].length ? rows[rowIndex][columnIndex] : '';
        final String cellDirection = _pdfResolveTextDirection(element.direction, value, preferPersian: preferPersian);
        final String cellAlignment = _exportResolveTextAlignment(element.alignment, cellDirection, value, preferPersian: preferPersian);
        final double cellInset = math.min(4.0, math.max(0.0, math.min(cell.width, cell.height) * .08));
        _drawText(canvas, value, _pdfInsetRect(cell, cellInset, cellInset), (isHeader ? headerText : _color(element.textColor)).withValues(alpha: opacity), element.fontSize, isHeader || element.bold, element.italic, cellAlignment, cellDirection, fontFamily: element.fontFamily, underline: element.underline, preferPersian: preferPersian);
      }
    }
  }

  void _drawChart(Canvas canvas, SlideElement element, Rect rect, {required bool preferPersian}) {
    final List<_ChartDataPoint> points = _parseChartDataText(element.text);
    if (points.isEmpty || rect.width < 40 || rect.height < 40) {
      _drawText(canvas, preferPersian ? 'دادهٔ نمودار را با قالب «برچسب | مقدار» وارد کنید.' : 'Enter chart data as “Label | Value”.',
        rect.deflate(12), _applyElementOpacity(_color(element.textColor), element.opacity),
        math.max(12, element.fontSize), false, false, 'center', element.direction,
        fontFamily: element.fontFamily, preferPersian: preferPersian);
      return;
    }
    final double opacity = element.opacity.isFinite ? element.opacity.clamp(0.0, 1.0).toDouble() : 1.0;
    final Color accent = _applyElementOpacity(_color(element.borderColor == '#00000000' ? '#397DEB' : element.borderColor), opacity);
    final Color textColor = _applyElementOpacity(_color(element.textColor), opacity);
    final Color gridColor = _applyElementOpacity(_color(element.borderColor == '#00000000' ? '#9CB7DA' : element.borderColor), opacity * .24);
    final double labelBand = math.min(rect.height * .24, math.max(38.0, element.fontSize * 2.4)).toDouble();
    final double valueBand = math.min(rect.height * .12, math.max(22.0, element.fontSize * 1.3)).toDouble();
    final Rect plot = Rect.fromLTRB(
      rect.left + math.min(rect.width * .07, 72.0),
      rect.top + math.min(rect.height * .08, 26.0),
      rect.right - math.min(rect.width * .035, 34.0),
      rect.bottom - labelBand - 8,
    );
    if (plot.width <= 8 || plot.height <= 8) return;
    final bool rtl = _pdfResolveTextDirection(element.direction, points.first.label, preferPersian: preferPersian) == 'rtl';
    final List<_ChartDataPoint> visualPoints = rtl && element.shape != 'bar'
        ? points.reversed.toList(growable: false)
        : points;
    final double minimum = math.min(0.0, visualPoints.map((point) => point.value).reduce(math.min)).toDouble();
    final double maximum = math.max(0.0, visualPoints.map((point) => point.value).reduce(math.max)).toDouble();
    final double range = math.max(1.0, maximum - minimum).toDouble();
    double yFor(double value) => plot.bottom - ((value - minimum) / range) * plot.height;
    final Paint gridPaint = Paint()..color = gridColor..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final double y = plot.top + plot.height * i / 4;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
    }
    final double zeroY = yFor(0);
    canvas.drawLine(Offset(plot.left, zeroY), Offset(plot.right, zeroY), Paint()..color = accent.withValues(alpha: opacity)..strokeWidth = 1.7);
    final int count = visualPoints.length;
    final double slot = plot.width / count;
    final double labelFontSize = (element.fontSize * .58).clamp(10.0, 24.0).toDouble();
    final double valueFontSize = (element.fontSize * .54).clamp(10.0, 22.0).toDouble();
    final List<Color> tones = <Color>[
      accent,
      Color.lerp(accent, const Color(0xFF49B6C5), .24)!,
      Color.lerp(accent, const Color(0xFF8A76DB), .38)!,
      Color.lerp(accent, const Color(0xFFE2A53B), .26)!,
      Color.lerp(accent, const Color(0xFF4F9B72), .30)!,
    ];
    if (element.shape == 'bar') {
      final double rowHeight = plot.height / count;
      for (int i = 0; i < count; i++) {
        final _ChartDataPoint point = visualPoints[i];
        final double y = plot.top + i * rowHeight;
        final double zeroX = plot.left + ((0 - minimum) / range) * plot.width;
        final double valueX = plot.left + ((point.value - minimum) / range) * plot.width;
        final Rect bar = Rect.fromLTRB(math.min(zeroX, valueX), y + rowHeight * .2, math.max(zeroX, valueX), y + rowHeight * .78);
        canvas.drawRRect(RRect.fromRectAndRadius(bar, Radius.circular(math.min(9.0, rowHeight * .14))), Paint()..color = tones[i % tones.length]);
        final bool rtl = _pdfResolveTextDirection(element.direction, point.label, preferPersian: preferPersian) == 'rtl';
        final Rect labelRect = rtl
            ? Rect.fromLTWH(plot.right + 4, y, rect.right - plot.right - 4, rowHeight)
            : Rect.fromLTWH(rect.left, y, plot.left - rect.left - 4, rowHeight);
        _drawText(canvas, point.label, labelRect, textColor, labelFontSize, true, false, 'center', element.direction, fontFamily: element.fontFamily, preferPersian: preferPersian);
        final String value = _localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), preferPersian);
        _drawText(canvas, value, Rect.fromLTWH(math.min(plot.right - 62, valueX + 6), y, 58, rowHeight), textColor, valueFontSize, true, false, 'center', 'ltr', fontFamily: 'AmitarSans', preferPersian: preferPersian);
      }
      return;
    }
    if (element.shape == 'line') {
      final Path line = Path();
      for (int i = 0; i < count; i++) {
        final double x = plot.left + slot * (i + .5);
        final double y = yFor(visualPoints[i].value);
        if (i == 0) {
          line.moveTo(x, y);
        } else {
          line.lineTo(x, y);
        }
      }
      canvas.drawPath(line, Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = math.max(3.0, element.borderWidth * 2)..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
      for (int i = 0; i < count; i++) {
        final double x = plot.left + slot * (i + .5);
        final double y = yFor(visualPoints[i].value);
        canvas.drawCircle(Offset(x, y), math.max(4.5, element.fontSize * .16), Paint()..color = tones[i % tones.length]);
        canvas.drawCircle(Offset(x, y), math.max(4.5, element.fontSize * .16), Paint()..color = textColor..style = PaintingStyle.stroke..strokeWidth = 1.2);
        final String value = _localizeDigits(visualPoints[i].value.toStringAsFixed(visualPoints[i].value % 1 == 0 ? 0 : 1), preferPersian);
        _drawText(canvas, value, Rect.fromLTWH(x - slot * .42, y - valueBand - 2, slot * .84, valueBand), textColor, valueFontSize, true, false, 'center', 'ltr', fontFamily: 'AmitarSans', preferPersian: preferPersian);
        _drawText(canvas, visualPoints[i].label, Rect.fromLTWH(plot.left + slot * i, plot.bottom + 5, slot, labelBand - 5), textColor, labelFontSize, true, false, 'center', element.direction, fontFamily: element.fontFamily, preferPersian: preferPersian);
      }
      return;
    }
    for (int i = 0; i < count; i++) {
      final _ChartDataPoint point = visualPoints[i];
      final double x = plot.left + slot * (i + .5);
      final double valueY = yFor(point.value);
      final double barTop = math.min(valueY, zeroY);
      final double barBottom = math.max(valueY, zeroY);
      final double barWidth = math.min(slot * .62, math.max(8.0, plot.width * .18));
      final Rect bar = Rect.fromLTRB(x - barWidth / 2, barTop, x + barWidth / 2, barBottom);
      canvas.drawRRect(RRect.fromRectAndRadius(bar, Radius.circular(math.min(10.0, barWidth * .16))), Paint()..color = tones[i % tones.length]);
      final String value = _localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), preferPersian);
      _drawText(canvas, value, Rect.fromLTWH(x - slot * .46, math.max(plot.top, barTop - valueBand - 2), slot * .92, valueBand), textColor, valueFontSize, true, false, 'center', 'ltr', fontFamily: 'AmitarSans', preferPersian: preferPersian);
      _drawText(canvas, point.label, Rect.fromLTWH(plot.left + slot * i, plot.bottom + 5, slot, labelBand - 5), textColor, labelFontSize, true, false, 'center', element.direction, fontFamily: element.fontFamily, preferPersian: preferPersian);
    }
  }

  void _drawText(Canvas canvas, String text, Rect rect, Color color, double size, bool bold, bool italic, String alignment, String direction, {String fontFamily = 'AmitarSans', bool underline = false, bool preferPersian = false, bool verticalCenter = true, double? lineHeight, int fontWeight = 0, double letterSpacing = 0}) {
    if (text.isEmpty || !rect.left.isFinite || !rect.top.isFinite || !rect.width.isFinite || !rect.height.isFinite || rect.width <= 0 || rect.height <= 0) return;
    final double safeSize = size.isFinite ? size.clamp(1.0, 300.0).toDouble() : 14.0;
    final List<String> lines = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');

    List<TextPainter?> layoutAt(double fontSize) {
      final List<TextPainter?> result = <TextPainter?>[];
      for (final String line in lines) {
        if (line.isEmpty) {
          result.add(null);
          continue;
        }
        final String paragraphDirection = _pdfResolveTextDirection(direction, line, preferPersian: preferPersian);
        final TextDirection textDirection = paragraphDirection == 'rtl' ? TextDirection.rtl : TextDirection.ltr;
        final String effectiveAlignment = _exportResolveTextAlignment(alignment, paragraphDirection, line, preferPersian: preferPersian);
        final TextAlign resolvedAlignment = switch (effectiveAlignment) {
          'center' => TextAlign.center,
          'justify' => TextAlign.justify,
          'start' => TextAlign.start,
          'end' => TextAlign.end,
          'right' => TextAlign.right,
          _ => TextAlign.left,
        };
        final TextPainter painter = TextPainter(
          text: TextSpan(text: line, style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: _fontWeightForElement(fontWeight, bold),
            letterSpacing: letterSpacing,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            decoration: underline ? TextDecoration.underline : TextDecoration.none,
            height: (lineHeight != null && lineHeight > 0)
                ? lineHeight.clamp(.8, 3.0).toDouble()
                : (paragraphDirection == 'rtl' ? 1.58 : 1.35),
            fontFamily: _safeFontFamily(fontFamily, paragraphDirection == 'rtl' ? 'AmitarArabic' : 'AmitarSans'),
            fontFamilyFallback: _amitarFontFallback,
          )),
          textDirection: textDirection,
          textAlign: resolvedAlignment,
          maxLines: null,
        )..layout(maxWidth: math.max(1.0, rect.width));
        result.add(painter);
      }
      return result;
    }

    double totalHeightFor(List<TextPainter?> values, double fontSize) => values.fold<double>(
      0,
      (double total, TextPainter? painter) => total + (painter?.height ?? fontSize * .72),
    );

    double fittedSize = safeSize;
    List<TextPainter?> paragraphs = layoutAt(fittedSize);
    double totalHeight = totalHeightFor(paragraphs, fittedSize);
    final double minimumFitSize = math.min(safeSize, math.max(4.5, safeSize * .48));
    // Fit full RTL/LTR paragraphs in their original bounds before painting.
    // This prevents long content from colliding with adjacent cards or shapes.
    for (int attempt = 0; attempt < 18 && totalHeight > rect.height + .5 && fittedSize > minimumFitSize; attempt++) {
      final double ratio = (rect.height / math.max(1.0, totalHeight)).clamp(.65, .96).toDouble();
      fittedSize = math.max(minimumFitSize, fittedSize * math.min(.94, math.sqrt(ratio) * .98));
      paragraphs = layoutAt(fittedSize);
      totalHeight = totalHeightFor(paragraphs, fittedSize);
    }

    canvas.save();
    try {
      canvas.clipRect(rect);
      double top = verticalCenter && totalHeight <= rect.height ? rect.top + (rect.height - totalHeight) / 2 : rect.top;
      for (final TextPainter? painter in paragraphs) {
        if (painter == null) {
          top += fittedSize * .72;
          continue;
        }
        painter.paint(canvas, Offset(rect.left, top));
        top += painter.height;
      }
    } finally {
      canvas.restore();
    }
  }

  Rect _coverSource(double imageWidth, double imageHeight, Rect destination) {
    final double imageRatio = imageWidth / imageHeight;
    final double boxRatio = destination.width / destination.height;
    if (imageRatio > boxRatio) {
      final double cropWidth = imageHeight * boxRatio;
      final double left = (imageWidth - cropWidth) / 2;
      return Rect.fromLTWH(left, 0, cropWidth, imageHeight);
    }
    final double cropHeight = imageWidth / boxRatio;
    final double top = (imageHeight - cropHeight) / 2;
    return Rect.fromLTWH(0, top, imageWidth, cropHeight);
  }

  Rect _containDestination(double imageWidth, double imageHeight, Rect destination) {
    final double imageRatio = imageWidth / imageHeight;
    final double boxRatio = destination.width / destination.height;
    if (imageRatio > boxRatio) {
      final double fittedHeight = destination.width / imageRatio;
      final double top = destination.top + (destination.height - fittedHeight) / 2;
      return Rect.fromLTWH(destination.left, top, destination.width, fittedHeight);
    }
    final double fittedWidth = destination.height * imageRatio;
    final double left = destination.left + (destination.width - fittedWidth) / 2;
    return Rect.fromLTWH(left, destination.top, fittedWidth, destination.height);
  }

  Path _shapePath(Rect r, String shape, double radius) => _buildShapePath(r, shape, radius);

  Color _color(String hex) {
    try {
      final String normalized = hex.replaceFirst('#', '');
      if (normalized.length == 6) return Color(int.parse('FF$normalized', radix: 16));
      if (normalized.length == 8) return Color(int.parse(normalized, radix: 16));
    } catch (_) {
      return Colors.transparent;
    }
    return Colors.transparent;
  }
}

// ============================================================================


String _powerPointResolveTextDirection(String requested, String text) {
  if (requested == 'rtl' || requested == 'ltr') return requested;
  return amitarInferTextDirection(text, preferPersian: false);
}

class _PowerPointAnimationTarget {
  const _PowerPointAnimationTarget({required this.shapeId, required this.animation, required this.durationMs});
  final int shapeId;
  final String animation;
  final int durationMs;
}

class PowerPointExportService {
  static const int _maxSlides = 120;
  static const int _maxTotalImageBytes = 160 * 1024 * 1024;
  static const int _maxImageBytes = 20 * 1024 * 1024;
  static const int _maxEditableObjects = 20000;
  static const int _maxTextLengthPerElement = 250000;
  static const int _maxTotalTextCharacters = 8 * 1024 * 1024;
  static const int _emuWidth = 12192000;
  static const String _relationshipNs = 'http://schemas.openxmlformats.org/package/2006/relationships';

  /// Builds a native PresentationML deck. Every visible slide component is
  /// emitted as an editable text box, shape, picture, or PowerPoint table.
  /// Rasterized full-slide snapshots are deliberately not accepted here.
  Future<Uint8List> build(PresentationDocument document) async {
    if (document.slides.isEmpty) throw const FormatException('There are no slides to export.');
    final List<SlideModel> slides = document.slides.where((SlideModel slide) => !slide.hidden).toList();
    if (slides.isEmpty) throw const FormatException('There are no visible slides to export.');
    if (slides.length > _maxSlides) throw const FormatException('PowerPoint export is limited to 120 visible slides.');
    if (!document.width.isFinite || !document.height.isFinite || document.width <= 0 || document.height <= 0) {
      throw const FormatException('PowerPoint export requires valid slide dimensions.');
    }
    final double ratio = document.width / document.height;
    if (!ratio.isFinite || ratio < .25 || ratio > 4) {
      throw const FormatException('PowerPoint export requires a slide aspect ratio between 1:4 and 4:1.');
    }

    final int emuWidth = _emuWidth;
    final int emuHeight = (emuWidth / ratio).round();
    final Archive archive = Archive();
    void addText(String path, String content) {
      final List<int> bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
    }

    addText('[Content_Types].xml', _contentTypes(slides.length));
    addText('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="$_relationshipNs">
<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>''');
    final String timestamp = DateTime.now().toUtc().toIso8601String();
    addText('docProps/core.xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:title>${_xml(document.title)}</dc:title><dc:creator>Seyed Amir Mohammad Emami</dc:creator><cp:lastModifiedBy>AmitarSlides</cp:lastModifiedBy><dcterms:created xsi:type="dcterms:W3CDTF">$timestamp</dcterms:created><dcterms:modified xsi:type="dcterms:W3CDTF">$timestamp</dcterms:modified></cp:coreProperties>''');
    final String presentationFormat = (ratio - (16 / 9)).abs() < .01
        ? 'Widescreen'
        : '${document.width.round()} x ${document.height.round()}';
    addText('docProps/app.xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes"><Application>AmitarSlides</Application><PresentationFormat>${_xml(presentationFormat)}</PresentationFormat><Slides>${slides.length}</Slides><Company>Seyed Amir Mohammad Emami</Company></Properties>''');
    addText('ppt/presentation.xml', _presentation(slides.length, emuWidth, emuHeight));
    addText('ppt/_rels/presentation.xml.rels', _presentationRels(slides.length));
    addText('ppt/slideMasters/slideMaster1.xml', _slideMaster());
    addText('ppt/slideMasters/_rels/slideMaster1.xml.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="$_relationshipNs"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/></Relationships>''');
    addText('ppt/slideLayouts/slideLayout1.xml', _slideLayout());
    addText('ppt/slideLayouts/_rels/slideLayout1.xml.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="$_relationshipNs"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/></Relationships>''');
    addText('ppt/theme/theme1.xml', _theme());

    int totalImageBytes = 0;
    int totalEditableObjects = 0;
    int totalTextCharacters = 0;
    for (int slideIndex = 0; slideIndex < slides.length; slideIndex++) {
      await Future<void>.delayed(Duration.zero);
      final SlideModel slide = slides[slideIndex];
      final List<String> objects = <String>[];
      final List<String> imageRelationships = <String>[];
      final List<_PowerPointAnimationTarget> animationTargets = <_PowerPointAnimationTarget>[];
      int nextShapeId = slide.backgroundImageData.isNotEmpty ? 3 : 2;
      int nextRelationshipId = 2;
      int imageIndex = 0;
      // A genuine user background is a replaceable picture object at the back
      // of the slide, never a flattened screenshot covering editable content.
      if (slide.backgroundImageData.isNotEmpty) {
        final SlideElement backgroundElement = SlideElement(
          id: 'slide-background-image', type: 'image', x: 0, y: 0,
          width: document.width, height: document.height,
          imageData: slide.backgroundImageData, imageMime: 'image/png',
          imageFit: 'cover', zIndex: -100000,
        );
        final _PowerPointImageAsset backgroundAsset = await _decodeImage(backgroundElement);
        totalImageBytes += backgroundAsset.pngBytes.length;
        if (backgroundAsset.pngBytes.length > _maxImageBytes || totalImageBytes > _maxTotalImageBytes) {
          throw const FormatException('The embedded slide background exceeds the safe PowerPoint image budget.');
        }
        imageIndex++;
        final String backgroundName = 'slide${slideIndex + 1}_image$imageIndex.png';
        archive.addFile(ArchiveFile('ppt/media/$backgroundName', backgroundAsset.pngBytes.length, backgroundAsset.pngBytes));
        final String backgroundRelationshipId = 'rId$nextRelationshipId';
        nextRelationshipId++;
        imageRelationships.add('<Relationship Id="$backgroundRelationshipId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/$backgroundName"/>');
        objects.add(_pictureXml(
          backgroundElement, backgroundAsset,
          shapeId: nextShapeId++, relationshipId: backgroundRelationshipId,
          documentWidth: document.width, documentHeight: document.height,
          emuWidth: emuWidth, emuHeight: emuHeight,
        ));
        totalEditableObjects++;
      }
      final List<MapEntry<int, SlideElement>> sortedVisibleEntries = slide.elements.asMap().entries
          .where((MapEntry<int, SlideElement> entry) => entry.value.visible).toList()
        ..sort((MapEntry<int, SlideElement> a, MapEntry<int, SlideElement> b) {
          final int byVisualLayer = _compareSlideVisualLayers(a.value, b.value);
          return byVisualLayer == 0 ? a.key.compareTo(b.key) : byVisualLayer;
        });
      final List<SlideElement> visibleElements = sortedVisibleEntries
          .map((MapEntry<int, SlideElement> entry) => entry.value).toList();

      for (final SlideElement element in visibleElements) {
        final int shapeId = nextShapeId++;
        if (element.animation != 'none') {
          final double seconds = normalizeAnimationDuration(element.animationDuration);
          animationTargets.add(_PowerPointAnimationTarget(shapeId: shapeId, animation: element.animation, durationMs: (seconds * 1000).round()));
        }
        // Missing-image placeholder glyph and chart vector components reserve
        // their own identifiers before later animated objects are registered.
        if (element.type == 'image' && element.imageData.isEmpty) nextShapeId++;
        if (element.type == 'chart') {
          nextShapeId += math.max(0, _chartEditableParts(element).length - 1).toInt();
        }
        if (element.type == 'card') {
          nextShapeId += math.max(0, _cardEditableParts(element).length - 1).toInt();
        }
        totalTextCharacters += element.text.length;
        if (totalTextCharacters > _maxTotalTextCharacters) {
          throw const FormatException('The presentation exceeds the 8-million-character PowerPoint text budget. Reduce long text blocks or export separate sections.');
        }
        final List<double> geometry = <double>[
          element.x, element.y, element.width, element.height, element.rotation,
          element.opacity, element.fontSize, element.borderWidth,
        ];
        if (geometry.any((double value) => !value.isFinite) ||
            element.width <= 0 || element.height <= 0 || element.fontSize < 0 || element.borderWidth < 0 ||
            element.text.length > _maxTextLengthPerElement ||
            element.x.abs() > document.width * 10 || element.y.abs() > document.height * 10 ||
            element.width > document.width * 10 || element.height > document.height * 10) {
          throw FormatException('Element "${element.id}" has invalid geometry or style values and cannot be exported.');
        }
      }

      int renderShapeId = slide.backgroundImageData.isNotEmpty ? 4 : 2;
      for (final SlideElement element in visibleElements) {
        final int shapeId = renderShapeId++;
        if (element.type == 'image' && element.imageData.isNotEmpty) {
          final _PowerPointImageAsset image = await _decodeImage(element);
          totalImageBytes += image.pngBytes.length;
          if (image.pngBytes.length > _maxImageBytes || totalImageBytes > _maxTotalImageBytes) {
            throw const FormatException('Embedded PowerPoint images exceed the safe 160 MB total limit or 20 MB per image. Resize large images and try again.');
          }
          imageIndex++;
          final String imageName = 'slide${slideIndex + 1}_image$imageIndex.png';
          archive.addFile(ArchiveFile('ppt/media/$imageName', image.pngBytes.length, image.pngBytes));
          final String relationshipId = 'rId$nextRelationshipId';
          nextRelationshipId++;
          imageRelationships.add('<Relationship Id="$relationshipId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/$imageName"/>');
          objects.add(_pictureXml(
            element, image,
            shapeId: shapeId, relationshipId: relationshipId,
            documentWidth: document.width, documentHeight: document.height,
            emuWidth: emuWidth, emuHeight: emuHeight,
          ));
          totalEditableObjects++;
        } else if (element.type == 'image') {
          final SlideElement placeholderBackground = element.copyWith(
            type: 'shape', shape: 'rectangle', text: '', fill: '#1F000000',
            borderColor: '#00000000', borderWidth: 0, animation: element.animation,
          );
          objects.add(_shapeXml(
            placeholderBackground, shapeId: shapeId,
            documentWidth: document.width, documentHeight: document.height,
            emuWidth: emuWidth, emuHeight: emuHeight,
          ));
          final double iconSide = math.min(element.width, element.height) * .36;
          final SlideElement placeholderIcon = element.copyWith(
            type: 'shape', shape: 'imagePlaceholderIcon', text: '',
            x: element.x + (element.width - iconSide) / 2,
            y: element.y + (element.height - iconSide) / 2,
            width: iconSide, height: iconSide, fill: '#00000000',
            borderColor: '#FF626E7F', borderWidth: math.max(1.2, iconSide * .025),
            animation: 'none',
          );
          objects.add(_shapeXml(
            placeholderIcon, shapeId: renderShapeId++,
            documentWidth: document.width, documentHeight: document.height,
            emuWidth: emuWidth, emuHeight: emuHeight,
          ));
          totalEditableObjects += 2;
        } else if (element.type == 'chart') {
          final List<SlideElement> chartParts = _chartEditableParts(element);
          if (chartParts.length > _maxEditableObjects || totalEditableObjects + chartParts.length > _maxEditableObjects) {
            throw FormatException('Chart "${element.id}" contains too many vector parts for safe PowerPoint export.');
          }
          for (int partIndex = 0; partIndex < chartParts.length; partIndex++) {
            final int partShapeId = partIndex == 0 ? shapeId : renderShapeId++;
            objects.add(_shapeXml(
              chartParts[partIndex], shapeId: partShapeId,
              documentWidth: document.width, documentHeight: document.height,
              emuWidth: emuWidth, emuHeight: emuHeight,
            ));
          }
          totalEditableObjects += chartParts.length;
        } else if (element.type == 'card') {
          final List<SlideElement> cardParts = _cardEditableParts(element);
          if (cardParts.length > _maxEditableObjects || totalEditableObjects + cardParts.length > _maxEditableObjects) {
            throw FormatException('Card "${element.id}" contains too many editable parts for safe PowerPoint export.');
          }
          for (int partIndex = 0; partIndex < cardParts.length; partIndex++) {
            final int partShapeId = partIndex == 0 ? shapeId : renderShapeId++;
            objects.add(_shapeXml(
              cardParts[partIndex], shapeId: partShapeId,
              documentWidth: document.width, documentHeight: document.height,
              emuWidth: emuWidth, emuHeight: emuHeight,
            ));
            if (element.animation != 'none' && partIndex > 0) {
              final double seconds = normalizeAnimationDuration(element.animationDuration);
              animationTargets.add(_PowerPointAnimationTarget(shapeId: partShapeId, animation: element.animation, durationMs: (seconds * 1000).round()));
            }
          }
          totalEditableObjects += cardParts.length;
        } else if (element.type == 'table') {
          final List<List<String>> rows = _parseExportTableRows(element);
          final int columns = rows.fold<int>(1, (int current, List<String> row) => math.max(current, row.length).toInt()).clamp(1, 20).toInt();
          final int cellCount = rows.length * columns;
          if (cellCount > _maxEditableObjects || totalEditableObjects + cellCount > _maxEditableObjects) {
            throw FormatException('Table "${element.id}" contains too many cells for safe PowerPoint export.');
          }
          objects.add(_tableXml(
            element, shapeId: shapeId,
            documentWidth: document.width, documentHeight: document.height,
            emuWidth: emuWidth, emuHeight: emuHeight,
            rows: rows, columns: columns,
          ));
          totalEditableObjects += cellCount;
        } else {
          objects.add(_shapeXml(
            element, shapeId: shapeId,
            documentWidth: document.width, documentHeight: document.height,
            emuWidth: emuWidth, emuHeight: emuHeight,
          ));
          totalEditableObjects++;
        }
        if (totalEditableObjects > _maxEditableObjects) {
          throw const FormatException('The presentation contains too many editable objects for a safe PowerPoint export (20,000 maximum).');
        }
      }


      if (slide.canvasBorderWidth > 0 && slide.canvasBorderColor != '#00000000') {
        final SlideElement slideBorder = SlideElement(
          id: '${slide.id}-canvas-border',
          type: 'shape',
          shape: 'roundedRectangle',
          x: slide.canvasBorderWidth / 2,
          y: slide.canvasBorderWidth / 2,
          width: math.max(1.0, document.width - slide.canvasBorderWidth).toDouble(),
          height: math.max(1.0, document.height - slide.canvasBorderWidth).toDouble(),
          fill: '#00000000',
          borderColor: slide.canvasBorderColor,
          borderWidth: slide.canvasBorderWidth,
          radius: slide.canvasRadius > 0 ? slide.canvasRadius : 7,
          animation: 'none',
          zIndex: 100000,
        );
        objects.add(_shapeXml(
          slideBorder,
          shapeId: renderShapeId++,
          documentWidth: document.width,
          documentHeight: document.height,
          emuWidth: emuWidth,
          emuHeight: emuHeight,
          forceNoFill: true,
        ));
        totalEditableObjects++;
      }

      final double transitionDuration = slide.transitionDuration.isFinite
          ? slide.transitionDuration.clamp(.15, 10.0).toDouble()
          : .75;
      addText('ppt/slides/slide${slideIndex + 1}.xml', _slideXml(
        slide.background, objects.join(), slide.transition, transitionDuration, animationTargets,
      ));
      final String relXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="$_relationshipNs"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>${imageRelationships.join()}</Relationships>''';
      addText('ppt/slides/_rels/slide${slideIndex + 1}.xml.rels', relXml);
    }

    // Let the web UI paint the final progress state before the ZIP encoder's
    // synchronous compression phase begins.
    await Future<void>.delayed(Duration.zero);
    final List<int> encoded = ZipEncoder().encode(archive);
    if (encoded.isEmpty) throw StateError('PowerPoint package could not be encoded.');
    if (encoded.length > 256 * 1024 * 1024) {
      throw const FormatException('The generated PowerPoint file exceeds the 256 MB export limit. Reduce embedded image sizes or slide count.');
    }
    _validateEncodedPackage(encoded, slides.length);
    return Uint8List.fromList(encoded);
  }

  /// Validates the OOXML ZIP package before returning it to the platform file saver.
  /// This catches malformed XML, missing relationship targets, slide omissions and duplicate shape IDs.
  void _validateEncodedPackage(List<int> encoded, int expectedSlides) {
    final Archive decoded = ZipDecoder().decodeBytes(encoded);
    final Map<String, ArchiveFile> parts = <String, ArchiveFile>{
      for (final ArchiveFile file in decoded.files.where((ArchiveFile file) => file.isFile)) file.name: file,
    };
    const Set<String> required = <String>{
      '[Content_Types].xml', '_rels/.rels', 'docProps/core.xml', 'docProps/app.xml',
      'ppt/presentation.xml', 'ppt/_rels/presentation.xml.rels',
      'ppt/slideMasters/slideMaster1.xml', 'ppt/slideMasters/_rels/slideMaster1.xml.rels',
      'ppt/slideLayouts/slideLayout1.xml', 'ppt/slideLayouts/_rels/slideLayout1.xml.rels',
      'ppt/theme/theme1.xml',
    };
    for (final String path in required) {
      if (!parts.containsKey(path)) throw FormatException('PowerPoint package is missing required part: $path');
    }
    String contentOf(String path) => utf8.decode(parts[path]!.content as List<int>, allowMalformed: false);
    final Map<String, XmlDocument> xmlParts = <String, XmlDocument>{};
    for (final String path in parts.keys.where((String path) => path.endsWith('.xml') || path.endsWith('.rels'))) {
      try {
        xmlParts[path] = XmlDocument.parse(contentOf(path));
      } catch (error) {
        throw FormatException('PowerPoint package contains malformed XML in $path: $error');
      }
    }
    final List<String> slidePaths = parts.keys.where((String path) => RegExp(r'^ppt/slides/slide\d+\.xml$').hasMatch(path)).toList()..sort();
    if (slidePaths.length != expectedSlides) {
      throw FormatException('PowerPoint package contains ${slidePaths.length} slide parts; expected $expectedSlides.');
    }
    for (final String slidePath in slidePaths) {
      final XmlDocument? slideDocument = xmlParts[slidePath];
      if (slideDocument == null || slideDocument.rootElement.name.local != 'sld' ||
          !slideDocument.descendants.whereType<XmlElement>().any((XmlElement element) => element.name.local == 'spTree')) {
        throw FormatException('PowerPoint slide part is missing its PresentationML shape tree: $slidePath');
      }
      const String presentationNamespace = 'http://schemas.openxmlformats.org/presentationml/2006/main';
      const Set<String> validTransitionChildren = <String>{
        'blinds', 'checker', 'circle', 'comb', 'cover', 'cut', 'diamond', 'dissolve',
        'fade', 'newsflash', 'plus', 'pull', 'push', 'random', 'randomBar',
        'split', 'strips', 'wedge', 'wheel', 'wipe', 'zoom',
      };
      const Set<String> validObjectFilters = <String>{
        'fade', 'slide(fromBottom)', 'circle(in)', 'wheel(4)', 'strips(downLeft)',
        'box(in)', 'dissolve', 'wipe(down)', 'wipe(right)', 'plus(in)', 'slide(fromTop)',
        'wedge', 'blinds(horizontal)', 'wheel(2)', 'diamond(in)', 'plus(out)', 'box(out)',
        'wipe(up)', 'slide(fromRight)', 'checkerboard(across)',
      };
      for (final XmlElement transition in slideDocument.descendants.whereType<XmlElement>().where((XmlElement element) => element.name.local == 'transition' && element.name.namespaceUri == presentationNamespace)) {
        final List<XmlElement> children = transition.children.whereType<XmlElement>().where((XmlElement child) => child.name.local != 'extLst').toList();
        if (children.length != 1 || children.single.name.namespaceUri != presentationNamespace || !validTransitionChildren.contains(children.single.name.local)) {
          throw FormatException('PowerPoint slide contains an invalid transition element: $slidePath');
        }
      }
      for (final XmlElement effect in slideDocument.descendants.whereType<XmlElement>().where((XmlElement element) => element.name.local == 'animEffect' && element.name.namespaceUri == presentationNamespace)) {
        if (!validObjectFilters.contains(effect.getAttribute('filter') ?? '')) {
          throw FormatException('PowerPoint slide contains an unsupported object animation filter: $slidePath');
        }
        if (!effect.descendants.whereType<XmlElement>().any((XmlElement element) => element.name.local == 'spTgt' && (element.getAttribute('spid')?.isNotEmpty ?? false))) {
          throw FormatException('PowerPoint object animation has no target shape: $slidePath');
        }
      }
      final Set<String> shapeIds = <String>{};
      for (final XmlElement nonVisual in slideDocument.descendants.whereType<XmlElement>().where((XmlElement element) => element.name.local == 'cNvPr')) {
        final String? id = nonVisual.getAttribute('id');
        if (id == null || !shapeIds.add(id)) {
          throw FormatException('PowerPoint slide contains a missing or duplicate non-visual shape ID: $slidePath');
        }
      }
    }
    final Map<String, Map<String, XmlElement>> relationshipsByPart = <String, Map<String, XmlElement>>{};
    for (final MapEntry<String, XmlDocument> part in xmlParts.entries.where((MapEntry<String, XmlDocument> entry) => entry.key.endsWith('.rels'))) {
      final List<String> base = part.key.split('/')..removeLast();
      if (base.isNotEmpty && base.last == '_rels') base.removeLast();
      final Map<String, XmlElement> relationMap = <String, XmlElement>{};
      for (final XmlElement relationship in part.value.rootElement.children.whereType<XmlElement>().where((XmlElement element) => element.name.local == 'Relationship')) {
        final String? relationshipId = relationship.getAttribute('Id');
        if (relationshipId == null || relationshipId.isEmpty || relationMap.containsKey(relationshipId)) {
          throw FormatException('A relationship in ${part.key} has a missing or duplicate Id.');
        }
        relationMap[relationshipId] = relationship;
        if (relationship.getAttribute('TargetMode') == 'External') continue;
        final String? target = relationship.getAttribute('Target');
        if (target == null || target.isEmpty) throw FormatException('A relationship in ${part.key} has no target.');
        final List<String> resolved = <String>[...base];
        for (final String segment in target.split('/')) {
          if (segment.isEmpty || segment == '.') continue;
          if (segment == '..') {
            if (resolved.isEmpty) throw FormatException('A relationship escapes the package root in ${part.key}.');
            resolved.removeLast();
          } else {
            resolved.add(Uri.decodeComponent(segment));
          }
        }
        final String resolvedPath = resolved.join('/');
        if (!parts.containsKey(resolvedPath)) {
          throw FormatException('A relationship in ${part.key} points to a missing package part: $resolvedPath');
        }
      }
      relationshipsByPart[part.key] = relationMap;
    }
    const String officeRelationshipNamespace = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    for (final String slidePath in slidePaths) {
      final String fileName = slidePath.split('/').last;
      final String slideRelsPath = 'ppt/slides/_rels/$fileName.rels';
      final Map<String, XmlElement> slideRelationships = relationshipsByPart[slideRelsPath] ?? <String, XmlElement>{};
      for (final XmlElement element in xmlParts[slidePath]!.descendants.whereType<XmlElement>()) {
        for (final XmlAttribute attribute in element.attributes.where((XmlAttribute attribute) =>
          attribute.name.namespaceUri == officeRelationshipNamespace &&
          const <String>{'id', 'embed', 'link'}.contains(attribute.name.local))) {
          if (!slideRelationships.containsKey(attribute.value)) {
            throw FormatException('Slide $slidePath references an undefined relationship ID: ${attribute.value}');
          }
        }
      }
    }
    final XmlDocument presentationRelationships = xmlParts['ppt/_rels/presentation.xml.rels']!;
    final int directThemeLinks = presentationRelationships.rootElement.children.whereType<XmlElement>().where(
      (XmlElement element) => (element.getAttribute('Type') ?? '').endsWith('/theme'),
    ).length;
    if (directThemeLinks != 0) {
      throw const FormatException('The presentation part must inherit its theme through the slide master, not a duplicate direct theme relationship.');
    }
  }


  Future<_PowerPointImageAsset> _decodeImage(SlideElement element) async {
    ui.Codec? codec;
    ui.Image? decoded;
    try {
      final Uint8List sourceBytes = element.imageBytes();
      if (sourceBytes.isEmpty) throw const FormatException('The image payload is empty.');
      if (sourceBytes.length > _maxImageBytes) throw const FormatException('The source image exceeds the 20 MB per-image limit.');
      codec = await ui.instantiateImageCodec(sourceBytes, targetWidth: 4096, targetHeight: 4096);
      final ui.FrameInfo frame = await codec.getNextFrame();
      decoded = frame.image;
      final ByteData? data = await decoded.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatException('The image could not be converted to PNG.');
      final Uint8List png = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      return _PowerPointImageAsset(pngBytes: png, width: decoded.width, height: decoded.height);
    } catch (error) {
      throw FormatException('Image element "${element.id}" could not be embedded in PowerPoint: $error');
    } finally {
      decoded?.dispose();
      codec?.dispose();
    }
  }

  String _pictureXml(
    SlideElement element,
    _PowerPointImageAsset image, {
    required int shapeId,
    required String relationshipId,
    required double documentWidth,
    required double documentHeight,
    required int emuWidth,
    required int emuHeight,
  }) {
    double x = element.x;
    double y = element.y;
    double width = element.width;
    double height = element.height;
    final double imageRatio = image.width / image.height;
    final double boxRatio = width / height;
    String crop = '';
    if (element.imageFit == 'contain') {
      if (imageRatio > boxRatio) {
        final double fittedHeight = width / imageRatio;
        y += (height - fittedHeight) / 2;
        height = fittedHeight;
      } else {
        final double fittedWidth = height * imageRatio;
        x += (width - fittedWidth) / 2;
        width = fittedWidth;
      }
    } else if ((imageRatio - boxRatio).abs() > .0001) {
      int left = 0;
      int right = 0;
      int top = 0;
      int bottom = 0;
      if (imageRatio > boxRatio) {
        final int cropEachSide = (((1 - boxRatio / imageRatio) / 2) * 100000).round();
        left = cropEachSide;
        right = cropEachSide;
      } else {
        final int cropEachSide = (((1 - imageRatio / boxRatio) / 2) * 100000).round();
        top = cropEachSide;
        bottom = cropEachSide;
      }
      crop = '<a:srcRect l="$left" t="$top" r="$right" b="$bottom"/>';
    }
    final int xEmu = _x(x, documentWidth, emuWidth);
    final int yEmu = _y(y, documentHeight, emuHeight);
    final int wEmu = math.max(1, _x(width, documentWidth, emuWidth)).toInt();
    final int hEmu = math.max(1, _y(height, documentHeight, emuHeight)).toInt();
    final int rotation = _rotationAngle(element.rotation);
    final int alpha = (element.opacity.clamp(0, 1) * 100000).round();
    final String alphaNode = alpha < 100000 ? '<a:alphaModFix amt="$alpha"/>' : '';
    final String line = element.borderWidth > 0
        ? _lineMarkup(element.borderColor, element.borderWidth, element.opacity, documentWidth, emuWidth)
        : '<a:ln><a:noFill/></a:ln>';
    return '''<p:pic><p:nvPicPr><p:cNvPr id="$shapeId" name="${_xml(element.id)}" descr="${_xml(element.text)}"/><p:cNvPicPr><a:picLocks noChangeAspect="0" noChangeArrowheads="1"/></p:cNvPicPr><p:nvPr/></p:nvPicPr><p:blipFill><a:blip r:embed="$relationshipId">$alphaNode</a:blip>$crop<a:stretch><a:fillRect/></a:stretch></p:blipFill><p:spPr><a:xfrm rot="$rotation"><a:off x="$xEmu" y="$yEmu"/><a:ext cx="$wEmu" cy="$hEmu"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom>$line</p:spPr></p:pic>''';
  }

  int _x(double value, double documentWidth, int emuWidth) {
    if (!value.isFinite || !documentWidth.isFinite || documentWidth <= 0) return 0;
    return (value / documentWidth * emuWidth).round();
  }

  int _y(double value, double documentHeight, int emuHeight) {
    if (!value.isFinite || !documentHeight.isFinite || documentHeight <= 0) return 0;
    return (value / documentHeight * emuHeight).round();
  }

  /// Converts design-canvas logical pixels to physical PowerPoint points.
  /// Coordinates are scaled to the slide's physical width, so font metrics
  /// must use the same ratio or text will appear oversized in PPTX exports.
  double _fontSizePoints(double canvasPixels, double documentWidth, int emuWidth) {
    if (!canvasPixels.isFinite || !documentWidth.isFinite || documentWidth <= 0 || emuWidth <= 0) {
      return 18;
    }
    final double slideInches = emuWidth / 914400.0;
    final double points = canvasPixels * slideInches * 72.0 / documentWidth;
    return points.clamp(0.0, 200.0).toDouble();
  }

  int _rotationAngle(double degrees) {
    if (!degrees.isFinite) return 0;
    final double normalized = ((degrees % 360) + 360) % 360;
    return (normalized * 60000).round();
  }

  bool _isTransparent(String value) {
    final String normalized = value.trim().replaceFirst('#', '');
    if (normalized.length == 8 && RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(normalized)) {
      return int.parse(normalized.substring(0, 2), radix: 16) == 0;
    }
    if (normalized.length == 6 && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(normalized)) return false;
    return true;
  }

  String _solidFill(String value, double opacity) {
    final String normalized = value.trim().replaceFirst('#', '');
    if (!opacity.isFinite || opacity <= 0 || _isTransparent(value)) return '<a:noFill/>';
    final bool hasAlpha = normalized.length == 8;
    final String rgb = (hasAlpha ? normalized.substring(2) : normalized).toUpperCase();
    final int sourceAlpha = hasAlpha ? int.parse(normalized.substring(0, 2), radix: 16) : 255;
    final int alpha = (sourceAlpha / 255 * opacity.clamp(0, 1) * 100000).round().clamp(0, 100000).toInt();
    final String alphaNode = alpha < 100000 ? '<a:alpha val="$alpha"/>' : '';
    return '<a:solidFill><a:srgbClr val="$rgb">$alphaNode</a:srgbClr></a:solidFill>';
  }

  String _patternFill(String color, double opacity) {
    final String normalized = color.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(normalized)) return '<a:noFill/>';
    final bool hasAlpha = normalized.length == 8;
    final String rgb = (hasAlpha ? normalized.substring(2) : normalized).toUpperCase();
    final int sourceAlpha = hasAlpha ? int.parse(normalized.substring(0, 2), radix: 16) : 255;
    final int alpha = (sourceAlpha / 255 * opacity.clamp(0, 1) * 100000).round().clamp(0, 100000).toInt();
    return '<a:pattFill prst="smGrid"><a:fgClr><a:srgbClr val="$rgb"><a:alpha val="$alpha"/></a:srgbClr></a:fgClr><a:bgClr><a:srgbClr val="FFFFFF"><a:alpha val="0"/></a:srgbClr></a:bgClr></a:pattFill>';
  }

  /// Native DrawingML gradient, so editable PPTX shapes keep the source
  /// template's accent treatment instead of flattening it to a screenshot.
  String _gradientFill(String css, double opacity) {
    final String source = css.trim();
    final int open = source.indexOf('(');
    final int close = source.lastIndexOf(')');
    if (open < 0 || close <= open) return '<a:noFill/>';
    final List<String> parts = _splitCssTopLevel(source.substring(open + 1, close));
    if (parts.isEmpty) return '<a:noFill/>';
    double angle = 180;
    int colorStart = 0;
    final Match? angleMatch = RegExp(r'^([-+\d.]+)deg$', caseSensitive: false).firstMatch(parts.first);
    if (angleMatch != null) {
      angle = double.tryParse(angleMatch.group(1) ?? '') ?? 180;
      colorStart = 1;
    } else if (parts.first.startsWith('to ')) {
      final String direction = parts.first.toLowerCase();
      angle = direction.contains('right') ? 90 : (direction.contains('left') ? 270 : (direction.contains('top') ? 0 : 180));
      colorStart = 1;
    }
    final RegExp colorPattern = RegExp(r'(?:color\(srgb\s+[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{6,8}|transparent)', caseSensitive: false);
    final RegExp stopPattern = RegExp(r'([-+]?\d+(?:\.\d+)?)%\s*$');
    final List<Color> colors = <Color>[];
    final List<double?> parsedStops = <double?>[];
    for (final String part in parts.skip(colorStart)) {
      final Match? match = colorPattern.firstMatch(part);
      if (match == null) continue;
      final Color? parsed = _cssColorToken(match.group(0)!);
      if (parsed == null) continue;
      colors.add(parsed);
      final String suffix = part.substring(match.end).trim();
      final Match? stopMatch = stopPattern.firstMatch(suffix);
      parsedStops.add(stopMatch == null
          ? null
          : ((double.tryParse(stopMatch.group(1) ?? '') ?? 0) / 100).clamp(0, 1).toDouble());
    }
    if (colors.length < 2) return '<a:noFill/>';

    // Preserve CSS stop positions instead of spreading every colour evenly.
    // In particular, a radial gradient ending at 34% must remain transparent
    // after 34%; stretching that stop to 100% made PowerPoint backgrounds wash
    // across the entire slide and obscured their text.
    final List<double?> resolvedStops = List<double?>.from(parsedStops);
    if (resolvedStops.any((double? stop) => stop != null)) {
      resolvedStops.first ??= 0;
      resolvedStops.last ??= 1;
      int left = 0;
      while (left < resolvedStops.length - 1) {
        int right = left + 1;
        while (right < resolvedStops.length && resolvedStops[right] == null) {
          right++;
        }
        if (right >= resolvedStops.length) break;
        final double from = resolvedStops[left] ?? 0;
        final double to = resolvedStops[right] ?? 1;
        final int gap = right - left;
        for (int step = 1; step < gap; step++) {
          resolvedStops[left + step] = from + (to - from) * step / gap;
        }
        left = right;
      }
    } else {
      for (int index = 0; index < resolvedStops.length; index++) {
        resolvedStops[index] = index / (resolvedStops.length - 1);
      }
    }

    List<double> positions = resolvedStops
        .map((double? value) => (value ?? 0).clamp(0, 1).toDouble())
        .toList(growable: true);
    bool monotonic = true;
    for (int index = 1; index < positions.length; index++) {
      if (positions[index] < positions[index - 1]) monotonic = false;
    }
    if (!monotonic) {
      positions = List<double>.generate(colors.length, (int index) => index / (colors.length - 1));
    }

    final List<Color> outputColors = List<Color>.from(colors);
    if (positions.first > 0) {
      positions.insert(0, 0);
      outputColors.insert(0, outputColors.first);
    }
    if (positions.last < 1) {
      positions.add(1);
      outputColors.add(outputColors.last);
    }
    final String stops = outputColors.asMap().entries.map((MapEntry<int, Color> entry) {
      final int position = (positions[entry.key] * 100000).round();
      final int argb = entry.value.toARGB32();
      final int alpha = (((argb >> 24) & 0xFF) / 255 * opacity.clamp(0, 1) * 100000).round();
      final String alphaXml = alpha < 100000 ? '<a:alpha val="$alpha"/>' : '';
      return '<a:gs pos="$position"><a:srgbClr val="${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}">$alphaXml</a:srgbClr></a:gs>';
    }).join();
    if (source.startsWith('radial-gradient(')) {
      // CSS radial gradients may declare an off-centre focal point, e.g.
      // `circle at 88% 12%`. DrawingML stores that focal point as the collapsed
      // fillToRect; using 50% on every side incorrectly recentres the gradient.
      double centerX = .5;
      double centerY = .5;
      final Match? centerMatch = RegExp(
        r'\bat\s+([-+]?\d+(?:\.\d+)?)%\s+([-+]?\d+(?:\.\d+)?)%',
        caseSensitive: false,
      ).firstMatch(parts.first);
      if (centerMatch != null) {
        centerX = ((double.tryParse(centerMatch.group(1) ?? '') ?? 50) / 100).clamp(0, 1).toDouble();
        centerY = ((double.tryParse(centerMatch.group(2) ?? '') ?? 50) / 100).clamp(0, 1).toDouble();
      }
      final int left = (centerX * 100000).round();
      final int top = (centerY * 100000).round();
      final int right = ((1 - centerX) * 100000).round();
      final int bottom = ((1 - centerY) * 100000).round();
      return '<a:gradFill rotWithShape="1"><a:gsLst>$stops</a:gsLst><a:path path="circle"><a:fillToRect l="$left" t="$top" r="$right" b="$bottom"/></a:path></a:gradFill>';
    }
    final double normalizedAngle = ((angle - 90) % 360 + 360) % 360;
    final int drawingAngle = (normalizedAngle * 60000).round();
    return '<a:gradFill rotWithShape="1"><a:gsLst>$stops</a:gsLst><a:lin ang="$drawingAngle" scaled="1"/></a:gradFill>';
  }

  String _lineMarkup(
    String color,
    double width,
    double opacity,
    double documentWidth,
    int emuWidth,
  ) {
    final int lineWidth = _x(width.isFinite ? width.clamp(.1, 100.0).toDouble() : 1, documentWidth, emuWidth).clamp(1, 1000000).toInt();
    final String fill = _solidFill(color, opacity);
    if (fill == '<a:noFill/>') return '<a:ln w="$lineWidth"><a:noFill/></a:ln>';
    return '<a:ln w="$lineWidth" cap="rnd" cmpd="sng" algn="ctr">$fill<a:prstDash val="solid"/><a:round/></a:ln>';
  }

  String _textBodyXml(
    SlideElement element,
    double documentWidth,
    int emuWidth, {
    double inset = 10,
  }) {
    final double safeFontSize = element.fontSize.isFinite ? element.fontSize.clamp(6, 250).toDouble() : 34;
    final int fontSize = (math.max(1.0, _fontSizePoints(safeFontSize, documentWidth, emuWidth)) * 100).round();
    final String fontFamily = _xml(_safeFontFamily(element.fontFamily));
    final String bold = (element.fontWeight >= 600 || element.bold) ? ' b="1"' : '';
    final String italic = element.italic ? ' i="1"' : '';
    final String underline = element.underline ? ' u="sng"' : '';
    final String runFill = _solidFill(element.textColor, element.opacity);
    final double resolvedInset = element.id.contains('-native-layout-') ? 0 : inset;
    final int insetEmu = _x(resolvedInset.isFinite ? resolvedInset.clamp(0, 80).toDouble() : 10, documentWidth, emuWidth);
    final String paragraphs = element.text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n').map((String line) {
      final bool paragraphRtl = _powerPointResolveTextDirection(element.direction, line) == 'rtl';
      final String paragraphDirection = paragraphRtl ? 'rtl' : 'ltr';
      final String language = paragraphRtl ? 'fa-IR' : 'en-US';
      final String resolvedAlignment = _exportResolveTextAlignment(element.alignment, paragraphDirection, line);
      final String alignment = switch (resolvedAlignment) {
        'center' => 'ctr',
        'right' => 'r',
        'left' => 'l',
        'justify' => 'just',
        'start' => paragraphRtl ? 'r' : 'l',
        'end' => paragraphRtl ? 'l' : 'r',
        _ => paragraphRtl ? 'r' : 'l',
      };
      final String rtl = paragraphRtl ? ' rtl="1"' : '';
      final int tracking = element.letterSpacing == 0 ? 0 : (_fontSizePoints(element.letterSpacing.abs(), documentWidth, emuWidth) * 100 * (element.letterSpacing.isNegative ? -1 : 1)).round();
      final String trackingXml = tracking == 0 ? '' : ' spc="$tracking"';
      final double lineMultiplier = element.lineHeight.isFinite && element.lineHeight > 0
          ? element.lineHeight.clamp(1.0, 2.4).toDouble()
          : (paragraphRtl ? 1.58 : 1.35);
      final String lineSpacingXml = '<a:lnSpc><a:spcPct val="${(lineMultiplier * 100000).round()}"/></a:lnSpc>';
      final String pPr = '<a:pPr algn="$alignment"$rtl>$lineSpacingXml<a:buNone/></a:pPr>';
      if (line.isEmpty) return '<a:p>$pPr<a:endParaRPr lang="$language" sz="$fontSize"/></a:p>';
      return '<a:p>$pPr<a:r><a:rPr lang="$language" sz="$fontSize"$bold$italic$underline$trackingXml>$runFill<a:latin typeface="$fontFamily"/><a:ea typeface="$fontFamily"/><a:cs typeface="$fontFamily"/></a:rPr><a:t xml:space="preserve">${_xml(line)}</a:t></a:r><a:endParaRPr lang="$language" sz="$fontSize"/></a:p>';
    }).join();
    final String verticalAnchor = element.type == 'text' ? 't' : 'ctr';
    // Direction is assigned per paragraph; a global RTL column would corrupt mixed-language blocks.
    return '<p:txBody><a:bodyPr wrap="square" rtlCol="0" lIns="$insetEmu" rIns="$insetEmu" tIns="$insetEmu" bIns="$insetEmu" anchor="$verticalAnchor"><a:normAutofit/></a:bodyPr><a:lstStyle/>$paragraphs</p:txBody>';
  }

  /// Expands a semantic card into editable native PowerPoint objects.
  /// The surface, style accents, title and body are separate shapes/textboxes;
  /// this avoids the generic single-round-rectangle conversion that previously
  /// discarded the card's layout style and made dense text overflow.
  List<SlideElement> _cardEditableParts(SlideElement element) {
    final String style = _normalizeCardStyle(element.shape);
    final (String title, String body) = _splitCardText(element.text);
    final double x = element.x;
    final double y = element.y;
    final double w = element.width;
    final double h = element.height;
    final bool rtl = _powerPointResolveTextDirection(element.direction, element.text) == 'rtl';
    final Color accent = _slideThemeColor(
      element.borderColor == '#00000000' ? element.textColor : element.borderColor,
    );
    String colorHex(Color color, {double? alpha}) {
      final Color resolved = alpha == null ? color : color.withValues(alpha: alpha);
      return '#${resolved.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
    }

    final List<SlideElement> parts = <SlideElement>[];
    int order = 0;
    SlideElement basePart(String suffix, {
      required String type,
      required String shape,
      required double left,
      required double top,
      required double width,
      required double height,
      String text = '',
      String? fill,
      String? textColor,
      String? borderColor,
      double borderWidth = 0,
      double fontSize = 18,
      int fontWeight = 400,
      bool bold = false,
      String? alignment,
      String? direction,
      double? radius,
      double opacity = 1,
      String? fillGradient,
      String? boxShadow,
    }) {
      final int z = order++;
      return element.copyWith(
        id: '${element.id}-$suffix', type: type, shape: shape,
        x: left, y: top,
        width: math.max(1.0, width).toDouble(),
        height: math.max(1.0, height).toDouble(),
        text: text,
        fill: fill ?? '#00000000',
        textColor: textColor ?? element.textColor,
        borderColor: borderColor ?? '#00000000',
        borderWidth: borderWidth,
        fontSize: fontSize,
        fontWeight: fontWeight,
        bold: bold,
        alignment: alignment ?? element.alignment,
        direction: direction ?? element.direction,
        radius: radius ?? element.radius,
        opacity: opacity,
        fillGradient: fillGradient ?? '', boxShadow: boxShadow ?? '',
        animation: 'none', animationDuration: 0,
        zIndex: z,
      );
    }

    void block(String suffix, double left, double top, double width, double height, String fill, {String shape = 'rectangle', double radius = 0}) {
      if (width <= 0 || height <= 0) return;
      parts.add(basePart(suffix, type: 'shape', shape: shape, left: left, top: top, width: width, height: height,
        fill: fill, borderColor: '#00000000', borderWidth: 0, radius: radius));
    }

    // Primary card body keeps fill, gradient, opacity, border and corner radius.
    parts.add(basePart('surface', type: 'shape', shape: 'roundedRectangle', left: x, top: y, width: w, height: h,
      fill: element.fill, borderColor: element.borderColor, borderWidth: element.borderWidth,
      radius: element.radius, opacity: element.opacity,
      fillGradient: element.fillGradient, boxShadow: element.boxShadow));

    final double padX = math.min(math.max(10.0, w * .055), 42.0).toDouble();
    final double padY = math.min(math.max(8.0, h * .075), 30.0).toDouble();
    double titleX = x + padX;
    double titleY = y + padY;
    double titleW = math.max(1.0, w - padX * 2).toDouble();
    double titleH = math.max(1.0, math.min(h * .27, element.fontSize * 1.65)).toDouble();
    double bodyX = titleX;
    double bodyY = titleY + titleH + math.max(3.0, h * .025);
    double bodyW = titleW;
    double bodyH = math.max(1.0, y + h - padY - bodyY).toDouble();
    double titleSize = (element.fontSize * 1.18).clamp(16.0, 250.0).toDouble();
    double bodySize = (element.fontSize * 1.02).clamp(13.5, 220.0).toDouble();
    final String tint = colorHex(accent, alpha: .14);
    final String accentFill = colorHex(accent, alpha: .92);

    switch (style) {
      case 'titleCard':
      case 'headerBand': {
        final double bandHeight = h * .27;
        block('header-band', x, y, w, bandHeight, tint);
        block('header-edge', x, y + bandHeight - math.max(2.0, h * .012), w, math.max(2.0, h * .012), accentFill);
        titleY = y + padY * .48;
        titleH = bandHeight - padY * .65;
        bodyY = y + bandHeight + padY * .45;
        bodyH = math.max(1.0, y + h - padY - bodyY).toDouble();
        break;
      }
      case 'twoRowCard': {
        final double bandHeight = h * .32;
        block('row-header', x, y, w, bandHeight, tint);
        block('row-divider', x + padX, y + bandHeight, w - padX * 2, math.max(1.5, h * .012), accentFill);
        titleY = y + padY * .52;
        titleH = bandHeight - padY * .45;
        bodyY = y + bandHeight + padY * .55;
        bodyH = math.max(1.0, y + h - padY - bodyY).toDouble();
        break;
      }
      case 'sidebarCard':
      case 'timelineRailCard':
      case 'labelRail': {
        final double railWidth = (w * .095).clamp(8.0, 34.0).toDouble();
        final double railX = rtl ? x + w - railWidth : x;
        block('side-rail', railX, y, railWidth, h, tint);
        block('side-rail-accent', rtl ? railX + railWidth - math.max(2.0, railWidth * .12) : railX, y, math.max(2.0, railWidth * .12), h, accentFill);
        final double contentLeft = rtl ? x + padX : x + railWidth + padX;
        final double contentRight = rtl ? x + w - railWidth - padX : x + w - padX;
        titleX = contentLeft;
        titleW = math.max(1.0, contentRight - contentLeft).toDouble();
        bodyX = titleX;
        bodyW = titleW;
        if (style == 'timelineRailCard') {
          final double dot = math.max(4.0, math.min(8.0, railWidth * .32)).toDouble();
          for (int i = 0; i < 3; i++) {
            block('timeline-dot-$i', railX + (railWidth - dot) / 2, y + h * (.22 + i * .27), dot, dot, accentFill, shape: 'ellipse');
          }
        }
        break;
      }
      case 'twoColumnCard':
      case 'newspaperCard':
      case 'statsGridCard':
      case 'compareCard': {
        final double dividerX = x + w * .48;
        block('column-divider', dividerX, y + padY, math.max(1.5, w * .009), h - padY * 2, tint);
        final double gap = math.max(10.0, w * .045).toDouble();
        final bool titleOnRight = rtl;
        titleX = titleOnRight ? dividerX + gap : x + padX;
        titleW = math.max(1.0, (titleOnRight ? x + w - padX : dividerX - gap) - titleX).toDouble();
        bodyX = titleOnRight ? x + padX : dividerX + gap;
        bodyW = math.max(1.0, x + w - padX - bodyX).toDouble();
        titleY = y + padY * 1.25;
        titleH = h - padY * 2.5;
        bodyY = titleY;
        bodyH = titleH;
        titleSize *= .94;
        bodySize *= .94;
        break;
      }
      case 'quoteLargeCard': {
        final double railWidth = math.max(4.0, w * .018).toDouble();
        block('quote-rail', rtl ? x + w - railWidth : x, y + padY, railWidth, h - padY * 2, accentFill);
        titleSize *= 1.08;
        break;
      }
      case 'ticketCard': {
        final double band = math.max(3.0, h * .045).toDouble();
        block('ticket-top', x + padX, y + padY * .45, w - padX * 2, band, tint);
        block('ticket-bottom', x + padX, y + h - padY * .65, w - padX * 2, band, tint);
        break;
      }
      case 'tabbedCard': {
        final double tabW = math.min(w * .3, 110.0).toDouble();
        block('tab-header', rtl ? x + w - padX - tabW : x + padX, y, tabW, math.max(5.0, h * .10), tint, radius: 5);
        break;
      }
      case 'frameCard': {
        final double frame = math.max(2.0, math.min(w, h) * .025).toDouble();
        block('frame-top', x + padX * .5, y + padY * .5, w - padX, frame, tint);
        block('frame-bottom', x + padX * .5, y + h - padY * .5 - frame, w - padX, frame, tint);
        break;
      }
      case 'foldedCard':
      case 'letterCard':
      case 'noteCard': {
        final double fold = math.min(w, h) * .17;
        block('fold-corner', rtl ? x : x + w - fold, y, fold, fold, tint, shape: 'triangle');
        break;
      }
      case 'checklistCard': {
        final List<String> lines = body.split('\n').where((String line) => line.trim().isNotEmpty).take(4).toList();
        for (int i = 0; i < lines.length; i++) {
          final double rowY = bodyY + i * (bodyH / math.max(1, lines.length));
          final double dot = math.max(4.0, math.min(8.0, h * .06)).toDouble();
          block('check-$i', rtl ? x + w - padX - dot : x + padX, rowY + 2, dot, dot, accentFill, shape: 'ellipse');
        }
        if (rtl) {
          bodyW -= 12;
        } else {
          bodyX += 12;
        }
        break;
      }
      case 'bannerCard': {
        block('banner-edge', x, y + h * .88, w, math.max(2.0, h * .025), accentFill);
        break;
      }
      case 'mediaCard': {
        block('media-top-accent', x + padX, y + padY * .45, w - padX * 2, math.max(3.0, h * .035), tint);
        break;
      }
      default:
        break;
    }

    if (title.isNotEmpty) {
      parts.add(basePart('title', type: 'text', shape: 'rectangle', left: titleX, top: titleY,
        width: titleW, height: titleH, text: title, textColor: element.textColor,
        fontSize: titleSize, fontWeight: element.fontWeight >= 700 ? element.fontWeight : 700, bold: true,
        alignment: element.alignment, direction: element.direction, opacity: element.opacity));
    }
    if (body.isNotEmpty) {
      parts.add(basePart('body', type: 'text', shape: 'rectangle', left: bodyX, top: bodyY,
        width: bodyW, height: bodyH, text: body, textColor: element.textColor,
        fontSize: bodySize, fontWeight: element.fontWeight, bold: element.fontWeight >= 600 || element.bold,
        alignment: element.alignment, direction: element.direction, opacity: element.opacity));
    }
    if (parts.length == 1) {
      parts.add(basePart('content-placeholder', type: 'text', shape: 'rectangle', left: x + padX, top: y + padY,
        width: w - padX * 2, height: h - padY * 2, text: element.text, textColor: element.textColor,
        fontSize: element.fontSize, fontWeight: element.fontWeight, bold: element.bold,
        alignment: element.alignment, direction: element.direction, opacity: element.opacity));
    }
    return parts;
  }

  String _cardTextBodyXml(SlideElement element, double documentWidth, int emuWidth, {double inset = 10}) {
    final (String title, String body) = _splitCardText(element.text);
    final double baseSize = element.fontSize.isFinite ? element.fontSize.clamp(6, 250).toDouble() : 34;
    final String family = _xml(_safeFontFamily(element.fontFamily));
    final String fill = _solidFill(element.textColor, element.opacity);
    final int insetEmu = _x(inset.isFinite ? inset.clamp(0, 80).toDouble() : 10, documentWidth, emuWidth);
    String paragraph(String value, double size, {required bool titleLine}) {
      final int fontSize = (math.max(1.0, _fontSizePoints(size, documentWidth, emuWidth)) * 100).round();
      final bool paragraphRtl = _powerPointResolveTextDirection(element.direction, value) == 'rtl';
      final String paragraphLanguage = paragraphRtl ? 'fa-IR' : 'en-US';
      final String paragraphDirection = paragraphRtl ? 'rtl' : 'ltr';
      final String resolvedAlignment = _exportResolveTextAlignment(element.alignment, paragraphDirection, value);
      final String paragraphAlignment = switch (resolvedAlignment) {
        'center' => 'ctr',
        'right' => 'r',
        'left' => 'l',
        'justify' => 'just',
        'start' => paragraphRtl ? 'r' : 'l',
        'end' => paragraphRtl ? 'l' : 'r',
        _ => paragraphRtl ? 'r' : 'l',
      };
      final String paragraphRtlFlag = paragraphRtl ? ' rtl="1"' : '';
      final String bold = titleLine || element.bold ? ' b="1"' : '';
      final double lineMultiplier = element.lineHeight.isFinite && element.lineHeight > 0
          ? element.lineHeight.clamp(1.0, 2.4).toDouble()
          : (paragraphRtl ? 1.58 : 1.4);
      final String lineSpacingXml = '<a:lnSpc><a:spcPct val="${(lineMultiplier * 100000).round()}"/></a:lnSpc>';
      final String pPr = '<a:pPr algn="$paragraphAlignment"$paragraphRtlFlag>$lineSpacingXml<a:buNone/></a:pPr>';
      if (value.isEmpty) return '<a:p>$pPr<a:endParaRPr lang="$paragraphLanguage" sz="$fontSize"/></a:p>';
      return '<a:p>$pPr<a:r><a:rPr lang="$paragraphLanguage" sz="$fontSize"$bold${element.italic ? ' i="1"' : ''}${element.underline ? ' u="sng"' : ''}>$fill<a:latin typeface="$family"/><a:ea typeface="$family"/><a:cs typeface="$family"/></a:rPr><a:t xml:space="preserve">${_xml(value)}</a:t></a:r><a:endParaRPr lang="$paragraphLanguage" sz="$fontSize"/></a:p>';
    }
    final List<String> paragraphs = <String>[];
    if (title.isNotEmpty) paragraphs.add(paragraph(title, baseSize * 1.08, titleLine: true));
    for (final String line in body.split('\n')) {
      if (line.isNotEmpty || body.isNotEmpty) paragraphs.add(paragraph(line, baseSize * .84, titleLine: false));
    }
    if (paragraphs.isEmpty) paragraphs.add(paragraph('', baseSize, titleLine: true));
    return '<p:txBody><a:bodyPr wrap="square" rtlCol="0" lIns="$insetEmu" rIns="$insetEmu" tIns="$insetEmu" bIns="$insetEmu" anchor="ctr"><a:normAutofit/></a:bodyPr><a:lstStyle/>${paragraphs.join()}</p:txBody>';
  }

  /// Converts a chart data model into native PowerPoint vector/text objects.
  /// Every bar, line segment, marker, value, and category label remains
  /// independently editable in PowerPoint; no chart screenshot is embedded.
  List<SlideElement> _chartEditableParts(SlideElement element) {
    final List<_ChartDataPoint> parsed = _parseChartDataText(element.text);
    final bool rtl = _pdfResolveTextDirection(element.direction, parsed.isEmpty ? element.text : parsed.first.label, preferPersian: false) == 'rtl';
    final List<_ChartDataPoint> points = rtl && element.shape != 'bar'
        ? parsed.reversed.toList(growable: false)
        : parsed;
    final List<SlideElement> parts = <SlideElement>[];

    SlideElement part(
      String suffix, {
      String type = 'shape',
      String shape = 'rectangle',
      double? x,
      double? y,
      double? width,
      double? height,
      String text = '',
      String? fill,
      String? textColor,
      String? borderColor,
      double borderWidth = 0,
      double fontSize = 18,
      bool bold = false,
      String? direction,
      String alignment = 'center',
      double rotation = 0,
      int zIndex = 0,
    }) => element.copyWith(
      id: '${element.id}-$suffix', type: type, shape: shape,
      x: x ?? element.x, y: y ?? element.y,
      width: math.max(1.0, width ?? element.width).toDouble(),
      height: math.max(1.0, height ?? element.height).toDouble(),
      text: text,
      fill: fill ?? '#00000000', textColor: textColor ?? element.textColor,
      borderColor: borderColor ?? element.borderColor,
      borderWidth: borderWidth, fontSize: fontSize,
      fontFamily: element.fontFamily, bold: bold,
      alignment: alignment, direction: direction ?? element.direction,
      rotation: rotation, opacity: element.opacity, zIndex: zIndex,
      animation: 'none', animationDuration: 0,
      radius: math.min(element.radius, 36).toDouble(),
      fillGradient: '', boxShadow: '',
    );

    // Keep an editable panel as the chart's primary object/animation target.
    parts.add(part('panel', fill: element.fill, borderColor: element.borderColor, borderWidth: element.borderWidth, zIndex: 0));
    if (points.isEmpty) {
      parts.add(part('empty-label', type: 'text', text: rtl ? 'دادهٔ نمودار را وارد کنید' : 'Add chart data',
        x: element.x + element.width * .1, y: element.y + element.height * .4,
        width: element.width * .8, height: element.height * .2,
        textColor: element.textColor, fontSize: element.fontSize, bold: true, zIndex: 1));
      return parts;
    }

    final double minimum = math.min(0.0, points.map((point) => point.value).reduce(math.min)).toDouble();
    final double maximum = math.max(0.0, points.map((point) => point.value).reduce(math.max)).toDouble();
    final double range = math.max(1.0, maximum - minimum).toDouble();
    final double plotLeft = element.x + element.width * .11;
    final double plotTop = element.y + element.height * .10;
    final double plotWidth = element.width * .83;
    final double plotHeight = element.height * .68;
    final double bottomLabelTop = element.y + element.height * .82;
    final double zeroRatio = (0 - minimum) / range;
    final double zeroY = plotTop + plotHeight * (1 - zeroRatio);
    int z = 1;

    for (int tick = 0; tick <= 4; tick++) {
      final double y = plotTop + plotHeight * tick / 4;
      parts.add(part('grid-$tick', shape: 'line', x: plotLeft, y: y, width: plotWidth, height: 2,
        fill: '#00000000', borderColor: element.borderColor, borderWidth: 1, zIndex: z++));
    }
    parts.add(part('zero-axis', shape: 'line', x: plotLeft, y: zeroY, width: plotWidth, height: 2,
      fill: '#00000000', borderColor: element.borderColor, borderWidth: 1.8, zIndex: z++));

    final List<String> tones = <String>[
      element.borderColor == '#00000000' ? '#397DEB' : element.borderColor,
      '#39A6A3', '#8A76DB', '#E2A53B', '#4F9B72',
    ];
    final double labelFont = (element.fontSize * .92).clamp(13.0, 36.0).toDouble();
    final double valueFont = (element.fontSize * .96).clamp(13.0, 36.0).toDouble();

    if (element.shape == 'bar') {
      final double rowHeight = plotHeight / points.length;
      for (int i = 0; i < points.length; i++) {
        final _ChartDataPoint point = points[i];
        final double rowY = plotTop + rowHeight * i;
        final double valueRatio = (point.value - minimum) / range;
        final double valueX = plotLeft + plotWidth * valueRatio;
        final double x = math.min(plotLeft + plotWidth * zeroRatio, valueX).toDouble();
        final double w = math.max(2.0, (valueX - (plotLeft + plotWidth * zeroRatio)).abs()).toDouble();
        final double barY = rowY + rowHeight * .20;
        final double barH = rowHeight * .58;
        parts.add(part('bar-$i', x: x, y: barY, width: w, height: barH,
          fill: tones[i % tones.length], borderColor: '#00000000', zIndex: z++));
        final double labelX = rtl ? plotLeft + plotWidth + 4 : element.x + 8;
        final double labelW = rtl ? (element.x + element.width - labelX - 6) : (plotLeft - labelX - 4);
        parts.add(part('category-$i', type: 'text', text: point.label,
          x: labelX, y: rowY, width: math.max(38.0, labelW), height: rowHeight,
          fill: '#00000000', borderColor: '#00000000', textColor: element.textColor,
          fontSize: labelFont, bold: true, alignment: 'center', zIndex: z++));
        parts.add(part('value-$i', type: 'text', text: _localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), rtl),
          x: math.min(element.x + element.width - 74, valueX + 5), y: rowY,
          width: 68, height: rowHeight, textColor: element.textColor,
          fontSize: valueFont, bold: true, alignment: 'center', direction: 'ltr', zIndex: z++));
      }
      return parts;
    }

    if (element.shape == 'line') {
      final List<Offset> coordinates = <Offset>[];
      for (int i = 0; i < points.length; i++) {
        final double x = points.length == 1 ? plotLeft + plotWidth / 2 : plotLeft + plotWidth * i / (points.length - 1);
        final double y = plotTop + plotHeight * (1 - ((points[i].value - minimum) / range));
        coordinates.add(Offset(x, y));
      }
      for (int i = 0; i < coordinates.length - 1; i++) {
        final Offset a = coordinates[i];
        final Offset b = coordinates[i + 1];
        final double dx = b.dx - a.dx;
        final double dy = b.dy - a.dy;
        final double length = math.sqrt((dx * dx) + (dy * dy));
        final double angle = math.atan2(dy, dx) * 180 / math.pi;
        parts.add(part('segment-$i', shape: 'line',
          x: (a.dx + b.dx) / 2 - length / 2,
          y: (a.dy + b.dy) / 2 - 1.5,
          width: math.max(2.0, length), height: 3,
          fill: '#00000000', borderColor: tones[0], borderWidth: math.max(2.5, element.borderWidth * 2),
          rotation: angle, zIndex: z++));
      }
      for (int i = 0; i < points.length; i++) {
        final Offset coordinate = coordinates[i];
        final double dot = math.max(9.0, element.fontSize * .34);
        parts.add(part('point-$i', shape: 'ellipse',
          x: coordinate.dx - dot / 2, y: coordinate.dy - dot / 2,
          width: dot, height: dot, fill: tones[i % tones.length],
          borderColor: element.textColor, borderWidth: 1.5, zIndex: z++));
        parts.add(part('value-$i', type: 'text', text: _localizeDigits(points[i].value.toStringAsFixed(points[i].value % 1 == 0 ? 0 : 1), rtl),
          x: coordinate.dx - 48, y: coordinate.dy - element.fontSize * 1.6,
          width: 96, height: element.fontSize * 1.35, textColor: element.textColor,
          fontSize: valueFont, bold: true, direction: 'ltr', zIndex: z++));
        parts.add(part('category-$i', type: 'text', text: points[i].label,
          x: coordinate.dx - (plotWidth / points.length) * .48, y: bottomLabelTop,
          width: (plotWidth / points.length) * .96, height: element.height * .12,
          textColor: element.textColor, fontSize: labelFont, bold: true, zIndex: z++));
      }
      return parts;
    }

    // Default column chart.
    final double slot = plotWidth / points.length;
    for (int i = 0; i < points.length; i++) {
      final _ChartDataPoint point = points[i];
      final double valueRatio = (point.value - minimum) / range;
      final double valueY = plotTop + plotHeight * (1 - valueRatio);
      final double barY = math.min(zeroY, valueY).toDouble();
      final double barHeight = math.max(2.0, (zeroY - valueY).abs()).toDouble();
      final double barWidth = math.max(10.0, slot * .64).toDouble();
      final double barX = plotLeft + slot * i + (slot - barWidth) / 2;
      parts.add(part('column-$i', x: barX, y: barY, width: barWidth, height: barHeight,
        fill: tones[i % tones.length], borderColor: '#00000000', zIndex: z++));
      parts.add(part('value-$i', type: 'text', text: _localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), rtl),
        x: barX - slot * .2, y: math.max(plotTop - 8, barY - element.fontSize * 1.5),
        width: barWidth + slot * .4, height: element.fontSize * 1.25,
        textColor: element.textColor, fontSize: valueFont, bold: true, direction: 'ltr', zIndex: z++));
      parts.add(part('category-$i', type: 'text', text: point.label,
        x: plotLeft + slot * i + slot * .03, y: bottomLabelTop,
        width: slot * .94, height: element.height * .12,
        textColor: element.textColor, fontSize: labelFont, bold: true, zIndex: z++));
    }
    return parts;
  }

  String _tableXml(
    SlideElement element, {
    required int shapeId,
    required double documentWidth,
    required double documentHeight,
    required int emuWidth,
    required int emuHeight,
    required List<List<String>> rows,
    required int columns,
  }) {
    if (rows.isEmpty || columns < 1 || columns > 20 || rows.length > 100) {
      throw const FormatException('PowerPoint table dimensions are outside the supported range.');
    }
    final int x = _x(element.x, documentWidth, emuWidth);
    final int y = _y(element.y, documentHeight, emuHeight);
    final int width = math.max(1, _x(element.width, documentWidth, emuWidth)).toInt();
    final int height = math.max(1, _y(element.height, documentHeight, emuHeight)).toInt();
    final int baseColumnWidth = width ~/ columns;
    final int baseRowHeight = height ~/ rows.length;
    final int lineWidth = _x(element.borderWidth.isFinite ? element.borderWidth.clamp(0, 100).toDouble() : 0, documentWidth, emuWidth).clamp(1, 1000000).toInt();
    final String borderFill = _solidFill(element.borderColor, element.opacity);
    String edge(String suffix) => element.borderWidth <= 0 || borderFill == '<a:noFill/>'
        ? '<a:ln$suffix w="$lineWidth"><a:noFill/></a:ln$suffix>'
        : '<a:ln$suffix w="$lineWidth">$borderFill<a:prstDash val="solid"/></a:ln$suffix>';
    final String tableStyleId = '{5C22544A-7EE6-4342-B048-85BDC9FD1C3A}';
    final String grid = List<String>.generate(columns, (int column) {
      final int columnWidth = column == columns - 1 ? width - baseColumnWidth * (columns - 1) : baseColumnWidth;
      return '<a:gridCol w="$columnWidth"/>';
    }).join();
    final String tableRows = List<String>.generate(rows.length, (int rowIndex) {
      final List<String> rawSourceRow = rows[rowIndex];
      final bool rowRtl = _powerPointResolveTextDirection(element.direction, rawSourceRow.join(' ')) == 'rtl';
      final List<String> sourceRow = rowRtl ? rawSourceRow.reversed.toList(growable: false) : rawSourceRow;
      final int rowHeight = rowIndex == rows.length - 1 ? height - baseRowHeight * (rows.length - 1) : baseRowHeight;
      final String cells = List<String>.generate(columns, (int columnIndex) {
        final String cell = columnIndex < sourceRow.length ? sourceRow[columnIndex] : '';
        final int fontSize = (math.max(1.0, _fontSizePoints(element.fontSize.isFinite ? element.fontSize.clamp(6, 250).toDouble() : 24, documentWidth, emuWidth)) * 100).round();
        final String family = _xml(_safeFontFamily(element.fontFamily));
        final bool isHeader = rowIndex == 0;
        final Color headerTone = _slideThemeColor(element.borderColor == '#00000000' ? '#397DEB' : element.borderColor);
        final String headerText = headerTone.computeLuminance() > .52 ? '#142033' : '#FFFFFF';
        final String runFill = _solidFill(isHeader ? headerText : element.textColor, element.opacity);
        final int cellFontSize = isHeader ? (fontSize * 1.04).round() : fontSize;
        final String cellParagraphs = cell.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n').map((String line) {
          final bool paragraphRtl = _powerPointResolveTextDirection(element.direction, line.isEmpty ? cell : line) == 'rtl';
          final String paragraphDirection = paragraphRtl ? 'rtl' : 'ltr';
          final String language = paragraphRtl ? 'fa-IR' : 'en-US';
          final String rtl = paragraphRtl ? ' rtl="1"' : '';
          final String resolvedAlignment = _exportResolveTextAlignment(element.alignment, paragraphDirection, line.isEmpty ? cell : line);
          final String cellAlignment = switch (resolvedAlignment) {
            'center' => 'ctr',
            'right' => 'r',
            'left' => 'l',
            'justify' => 'just',
            'start' => paragraphRtl ? 'r' : 'l',
            'end' => paragraphRtl ? 'l' : 'r',
            _ => paragraphRtl ? 'r' : 'l',
          };
          if (line.isEmpty) return '<a:p><a:pPr algn="$cellAlignment"$rtl><a:buNone/></a:pPr><a:endParaRPr lang="$language" sz="$cellFontSize"/></a:p>';
          return '<a:p><a:pPr algn="$cellAlignment"$rtl><a:buNone/></a:pPr><a:r><a:rPr lang="$language" sz="$cellFontSize"${isHeader || element.bold ? ' b="1"' : ''}${element.italic ? ' i="1"' : ''}${element.underline ? ' u="sng"' : ''}>$runFill<a:latin typeface="$family"/><a:ea typeface="$family"/><a:cs typeface="$family"/></a:rPr><a:t xml:space="preserve">${_xml(line)}</a:t></a:r><a:endParaRPr lang="$language" sz="$cellFontSize"/></a:p>';
        }).join();
        final int cellInset = _x(7, documentWidth, emuWidth);
        final String cellFill = isHeader ? _solidFill(element.borderColor == '#00000000' ? '#397DEB' : element.borderColor, element.opacity) : _solidFill(element.fill, element.opacity);
        return '<a:tc><a:txBody><a:bodyPr vert="horz" wrap="square" lIns="$cellInset" rIns="$cellInset" tIns="$cellInset" bIns="$cellInset" anchor="ctr"><a:normAutofit/></a:bodyPr><a:lstStyle/>$cellParagraphs</a:txBody><a:tcPr marL="$cellInset" marR="$cellInset" marT="$cellInset" marB="$cellInset">$cellFill${edge('L')}${edge('R')}${edge('T')}${edge('B')}</a:tcPr></a:tc>';
      }).join();
      return '<a:tr h="$rowHeight">$cells</a:tr>';
    }).join();
    return '<p:graphicFrame><p:nvGraphicFramePr><p:cNvPr id="$shapeId" name="${_xml(element.id)}"/><p:cNvGraphicFramePr/><p:nvPr/></p:nvGraphicFramePr><p:xfrm><a:off x="$x" y="$y"/><a:ext cx="$width" cy="$height"/></p:xfrm><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/table"><a:tbl><a:tblPr firstRow="0" firstCol="0" lastRow="0" lastCol="0" bandRow="0" bandCol="0"><a:tableStyleId>$tableStyleId</a:tableStyleId></a:tblPr><a:tblGrid>$grid</a:tblGrid>$tableRows</a:tbl></a:graphicData></a:graphic></p:graphicFrame>';
  }

  String _powerPointShadowEffect(String css, double opacity, double documentWidth, int emuWidth) {
    if (css.trim().isEmpty || !opacity.isFinite || opacity <= 0) return '';
    final RegExpMatch? match = RegExp(
      r'(?<color>color\(srgb[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{3,8})\s+(?<dx>-?[\d.]+)px\s+(?<dy>-?[\d.]+)px\s+(?<blur>[\d.]+)px',
      caseSensitive: false,
    ).firstMatch(css);
    if (match == null) return '';
    final Color? color = _cssColorToken(match.namedGroup('color') ?? '');
    if (color == null || color.a <= 0) return '';
    final double dx = double.tryParse(match.namedGroup('dx') ?? '0') ?? 0;
    final double dy = double.tryParse(match.namedGroup('dy') ?? '0') ?? 0;
    final double blur = (double.tryParse(match.namedGroup('blur') ?? '0') ?? 0).clamp(0, 100).toDouble();
    final int distance = _x(math.sqrt(dx * dx + dy * dy), documentWidth, emuWidth);
    final double angle = (math.atan2(dy, dx) * 180 / math.pi + 360) % 360;
    final int direction = (angle * 60000).round();
    final int blurEmu = _x(blur, documentWidth, emuWidth).clamp(0, 5000000).toInt();
    final int alpha = (color.a * opacity.clamp(0, 1) * 100000).round().clamp(0, 100000).toInt();
    final String rgb = (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    return '<a:effectLst><a:outerShdw blurRad="$blurEmu" dist="$distance" dir="$direction" algn="ctr" rotWithShape="0"><a:srgbClr val="$rgb"><a:alpha val="$alpha"/></a:srgbClr></a:outerShdw></a:effectLst>';
  }

  String _shapeXml(
    SlideElement element, {
    required int shapeId,
    required double documentWidth,
    required double documentHeight,
    required int emuWidth,
    required int emuHeight,
    double textInset = 10,
    bool forceNoFill = false,
  }) {
    final bool isTextOnly = element.type == 'text' || element.type == 'icon';
    final String geometryMarkup = _modelShapeGeometryXml(element);
    final int x = _x(element.x, documentWidth, emuWidth);
    final int y = _y(element.y, documentHeight, emuHeight);
    final int width = math.max(1, _x(element.width, documentWidth, emuWidth)).toInt();
    final int height = math.max(1, _y(element.height, documentHeight, emuHeight)).toInt();
    final int rotation = _rotationAngle(element.rotation);
    final String fill = forceNoFill || _amitarOpenShapeIds.contains(element.shape) || (isTextOnly && _isTransparent(element.fill))
        ? '<a:noFill/>'
        : (element.shape == 'gridPattern'
            ? _patternFill(element.borderColor, element.opacity)
            : (element.fillGradient.startsWith('linear-gradient') || element.fillGradient.startsWith('radial-gradient')
                ? _gradientFill(element.fillGradient, element.opacity)
                : _solidFill(element.fill, element.opacity)));
    final String effect = _powerPointShadowEffect(element.boxShadow, element.opacity, documentWidth, emuWidth);
    final String line = _amitarOpenShapeIds.contains(element.shape)
        ? _lineMarkup(element.borderColor, element.borderWidth > 0 ? element.borderWidth : 2, element.opacity, documentWidth, emuWidth)
        : (element.borderWidth > 0
            ? _lineMarkup(element.borderColor, element.borderWidth, element.opacity, documentWidth, emuWidth)
            : '<a:ln><a:noFill/></a:ln>');
    final String textBody = element.text.isEmpty
        ? ''
        : (element.type == 'card'
            ? _cardTextBodyXml(element, documentWidth, emuWidth, inset: textInset)
            : _textBodyXml(element, documentWidth, emuWidth, inset: textInset));
    final String nonVisualShapeProperties = isTextOnly ? '<p:cNvSpPr txBox="1"/>' : '<p:cNvSpPr/>';
    return '''<p:sp><p:nvSpPr><p:cNvPr id="$shapeId" name="${_xml(element.id)}"/>$nonVisualShapeProperties<p:nvPr/></p:nvSpPr><p:spPr><a:xfrm rot="$rotation"><a:off x="$x" y="$y"/><a:ext cx="$width" cy="$height"/></a:xfrm>$geometryMarkup$fill$line$effect</p:spPr>$textBody</p:sp>''';
  }

  String _modelShapeGeometryXml(SlideElement element) {
    // Office and LibreOffice do not consistently lay out text inside custom
    // DrawingML freeform paths. Text boxes must use a preset geometry; the
    // card/background surface is already exported as a separate editable
    // shape, so the transparent text frame does not need a custom path.
    if (element.type == 'text' || element.type == 'icon') {
      return '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>';
    }
    if (element.type == 'card') {
      return '<a:prstGeom prst="roundRect"><a:avLst/></a:prstGeom>';
    }
    if (element.text.trim().isNotEmpty) {
      // Preserve a native Office preset for text-bearing shapes when possible.
      // The editable text remains a native txBody and no longer sits on custGeom.
      return '<a:prstGeom prst="${_presetGeometry(element.shape)}"><a:avLst/></a:prstGeom>';
    }
    if (element.shape == 'gridPattern') return '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>';
    const double coordinateExtent = 100000;
    const Rect bounds = Rect.fromLTWH(0, 0, coordinateExtent, coordinateExtent);
    final double minimumExtent = math.max(1.0, math.min(element.width, element.height)).toDouble();
    final double normalizedRadius = (element.radius.isFinite ? element.radius / minimumExtent * coordinateExtent : 0)
        .clamp(0.0, coordinateExtent / 2).toDouble();
    final Path modelPath = element.type == 'card' ? _cardSurfacePath(bounds, element) : _buildShapePath(bounds, element.shape, normalizedRadius);
    final StringBuffer pathList = StringBuffer();
    for (final ui.PathMetric metric in modelPath.computeMetrics()) {
      final int segments = (metric.length / 190).ceil().clamp(16, 512).toInt();
      final StringBuffer commands = StringBuffer();
      for (int index = 0; index <= segments; index++) {
        final ui.Tangent? tangent = metric.getTangentForOffset(math.max(0.0, math.min(metric.length - .0001, metric.length * index / segments)).toDouble());
        if (tangent == null) continue;
        final int x = tangent.position.dx.round();
        final int y = tangent.position.dy.round();
        commands.write(index == 0
            ? '<a:moveTo><a:pt x="$x" y="$y"/></a:moveTo>'
            : '<a:lnTo><a:pt x="$x" y="$y"/></a:lnTo>');
      }
      if (metric.isClosed) commands.write('<a:close/>');
      final String fillRule = metric.isClosed && !_amitarOpenShapeIds.contains(element.shape) ? 'norm' : 'none';
      pathList.write('<a:path w="100000" h="100000" fill="$fillRule" stroke="1">${commands.toString()}</a:path>');
    }
    if (pathList.isEmpty) {
      return '<a:prstGeom prst="${_presetGeometry(element.shape)}"><a:avLst/></a:prstGeom>';
    }
    return '<a:custGeom><a:avLst/><a:gdLst/><a:ahLst/><a:cxnLst/><a:rect l="0" t="0" r="100000" b="100000"/><a:pathLst>${pathList.toString()}</a:pathLst></a:custGeom>';
  }

  String _presetGeometry(String shape) => switch (shape) {
    'roundedRectangle' => 'roundRect',
    'circle' || 'ellipse' => 'ellipse',
    'triangle' => 'triangle',
    'diamond' => 'diamond',
    'arrow' => 'rightArrow',
    'leftArrow' => 'leftArrow',
    'upArrow' => 'upArrow',
    'downArrow' => 'downArrow',
    'leftRightArrow' => 'leftRightArrow',
    'upDownArrow' => 'upDownArrow',
    'quadArrow' => 'quadArrow',
    'bentArrow' => 'bentArrow',
    'uTurnArrow' => 'uturnArrow',
    'line' => 'line',
    'pentagon' => 'pentagon',
    'hexagon' => 'hexagon',
    'heptagon' => 'heptagon',
    'octagon' => 'octagon',
    'decagon' => 'decagon',
    'dodecagon' => 'dodecagon',
    'star4' => 'star4',
    'star' => 'star5',
    'star6' => 'star6',
    'star8' => 'star8',
    'star12' => 'star12',
    'star16' => 'star16',
    'heart' => 'heart',
    'teardrop' => 'teardrop',
    'speechBubble' => 'wedgeRoundRectCallout',
    'callout' => 'wedgeRectCallout',
    'cloud' => 'cloud',
    'cloudCallout' => 'cloud',
    'parallelogram' => 'parallelogram',
    'trapezoid' => 'trapezoid',
    'cross' || 'plus' => 'plus',
    'chevron' => 'chevron',
    'rightAngle' => 'rtTriangle',
    'cube' => 'cube',
    'cylinder' || 'can' => 'can',
    'wave' => 'wave',
    'doubleWave' => 'doubleWave',
    'arc' => 'arc',
    'leftBrace' => 'leftBrace',
    'rightBrace' => 'rightBrace',
    'leftBracket' => 'leftBracket',
    'rightBracket' => 'rightBracket',
    _ => 'rect',
  };

  String _transitionXml(String name, double duration) {
    // Every transition child below is a schema-defined PresentationML transition.
    // AmitarSlides has 20 choices; where its visual effect has no exact Office
    // equivalent, the closest interoperable native transition is used instead
    // of emitting an invented XML element (which can trigger Office repair).
    final String transition = switch (name) {
      'none' => '',
      'fade' => '<p:fade/>',
      'slide' => '<p:push dir="r"/>',
      'push' => '<p:push dir="l"/>',
      'zoom' => '<p:zoom dir="in"/>',
      'dissolve' => '<p:dissolve/>',
      'flip' => '<p:cut/>',
      'wipe' => '<p:wipe dir="r"/>',
      'reveal' => '<p:circle/>',
      'cover' => '<p:cover dir="r"/>',
      'uncover' => '<p:pull dir="r"/>',
      'rotate' => '<p:wheel spokes="4"/>',
      'blur' => '<p:fade thruBlk="1"/>',
      'cube' => '<p:diamond/>',
      'split' => '<p:split orient="horz" dir="out"/>',
      'flash' => '<p:newsflash/>',
      'glide' => '<p:strips dir="rd"/>',
      'drop' => '<p:blinds dir="vert"/>',
      'swirl' => '<p:wedge/>',
      'curtain' => '<p:comb dir="vert"/>',
      'checker' => '<p:checker transition="in" dir="horz"/>',
      _ => '<p:fade/>',
    };
    if (transition.isEmpty) return '';
    final double safeDuration = duration.isFinite ? duration.clamp(.15, 10.0).toDouble() : .9;
    final String speed = safeDuration <= .5 ? 'fast' : (safeDuration >= 1.5 ? 'slow' : 'med');
    final int durationMs = (safeDuration * 1000).round();
    final String modern = '<p:transition spd="$speed" p14:dur="$durationMs" advClick="1">$transition</p:transition>';
    final String fallback = '<p:transition spd="$speed" advClick="1">$transition</p:transition>';
    return '<mc:AlternateContent><mc:Choice Requires="p14">$modern</mc:Choice><mc:Fallback>$fallback</mc:Fallback></mc:AlternateContent>';
  }

  String _animationTimingXml(List<_PowerPointAnimationTarget> targets) {
    if (targets.isEmpty) return '';
    final StringBuffer entries = StringBuffer();
    int timingId = 4;
    for (final _PowerPointAnimationTarget target in targets) {
      // Use the object-effect filter tokens defined by the Office PresentationML
      // animation model. App-only effects receive the closest native Office filter;
      // the full AmitarSlides animation remains in the .amslides source project.
      final String filter = switch (target.animation) {
        'fade' => 'fade',
        'slide' => 'slide(fromBottom)',
        'pulse' => 'circle(in)',
        'rotate' => 'wheel(4)',
        'bounce' => 'strips(downLeft)',
        'zoom' => 'box(in)',
        'blur' => 'dissolve',
        'drop' => 'wipe(down)',
        'wipe' => 'wipe(right)',
        'glow' => 'plus(in)',
        'float' => 'slide(fromTop)',
        'elastic' => 'wedge',
        'typewriter' => 'blinds(horizontal)',
        'swing' => 'wheel(2)',
        'flip' => 'diamond(in)',
        'pop' => 'plus(out)',
        'stretch' => 'box(out)',
        'reveal' => 'wipe(up)',
        'drift' => 'slide(fromRight)',
        'wave' => 'checkerboard(across)',
        _ => 'fade',
      };
      final int containerId = timingId++;
      final int behaviorId = timingId++;
      entries.write('<p:par><p:cTn id="$containerId" fill="hold"><p:stCondLst><p:cond delay="0"/></p:stCondLst><p:childTnLst><p:animEffect transition="in" filter="$filter"><p:cBhvr><p:cTn id="$behaviorId" dur="${target.durationMs}" fill="hold"/><p:tgtEl><p:spTgt spid="${target.shapeId}"/></p:tgtEl></p:cBhvr></p:animEffect></p:childTnLst></p:cTn></p:par>');
    }
    return '<p:timing><p:tnLst><p:par><p:cTn id="1" dur="indefinite" restart="never" nodeType="tmRoot"><p:childTnLst><p:seq concurrent="1" nextAc="seek"><p:cTn id="2" dur="indefinite" nodeType="mainSeq"><p:childTnLst><p:par><p:cTn id="3" dur="indefinite" fill="hold"><p:stCondLst><p:cond delay="0"/></p:stCondLst><p:childTnLst>${entries.toString()}</p:childTnLst></p:cTn></p:par></p:childTnLst></p:cTn></p:seq></p:childTnLst></p:cTn></p:par></p:tnLst></p:timing>';
  }

  String _slideXml(String background, String shapes, String transition, double duration, List<_PowerPointAnimationTarget> animationTargets) {
    final String bg = _solidFill(background, 1);
    final String timing = _animationTimingXml(animationTargets);
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" xmlns:p14="http://schemas.microsoft.com/office/powerpoint/2010/main" mc:Ignorable="p14"><p:cSld><p:bg><p:bgPr>$bg<a:effectLst/></p:bgPr></p:bg><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>$shapes</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>${_transitionXml(transition, duration)}$timing</p:sld>''';
  }

  String _contentTypes(int count) {
    final String slides = List<String>.generate(count, (int i) => '<Override PartName="/ppt/slides/slide${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>').join();
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/><Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/><Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/><Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/><Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/><Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/><Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>$slides</Types>''';
  }

  String _presentation(int count, int emuWidth, int emuHeight) {
    final String ids = List<String>.generate(count, (int i) => '<p:sldId id="${256 + i}" r:id="rId${i + 2}"/>').join();
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst><p:sldIdLst>$ids</p:sldIdLst><p:sldSz cx="$emuWidth" cy="$emuHeight"/><p:notesSz cx="6858000" cy="9144000"/><p:defaultTextStyle><a:defPPr><a:buNone/></a:defPPr><a:lvl1pPr marL="0" indent="0"><a:defRPr lang="en-US"/></a:lvl1pPr></p:defaultTextStyle></p:presentation>''';
  }

  String _presentationRels(int count) {
    final String slides = List<String>.generate(count, (int i) => '<Relationship Id="rId${i + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide${i + 1}.xml"/>').join();
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="$_relationshipNs"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>$slides</Relationships>''';
  }

  String _slideMaster() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"><p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld><p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/><p:sldLayoutIdLst><p:sldLayoutId id="1" r:id="rId1"/></p:sldLayoutIdLst><p:txStyles><p:titleStyle/><p:bodyStyle/><p:otherStyle/></p:txStyles></p:sldMaster>''';

  String _slideLayout() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank" preserve="1"><p:cSld name="Blank"><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>''';

  String _theme() => '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="AmitarSlides"><a:themeElements><a:clrScheme name="Amitar"><a:dk1><a:srgbClr val="172033"/></a:dk1><a:lt1><a:srgbClr val="FFFFFF"/></a:lt1><a:dk2><a:srgbClr val="25344B"/></a:dk2><a:lt2><a:srgbClr val="F4F7FC"/></a:lt2><a:accent1><a:srgbClr val="397DEB"/></a:accent1><a:accent2><a:srgbClr val="1499B7"/></a:accent2><a:accent3><a:srgbClr val="7A62D8"/></a:accent3><a:accent4><a:srgbClr val="E97863"/></a:accent4><a:accent5><a:srgbClr val="4D9870"/></a:accent5><a:accent6><a:srgbClr val="D85D91"/></a:accent6><a:hlink><a:srgbClr val="0563C1"/></a:hlink><a:folHlink><a:srgbClr val="954F72"/></a:folHlink></a:clrScheme><a:fontScheme name="Amitar"><a:majorFont><a:latin typeface="AmitarSans"/><a:ea typeface="AmitarArabic"/><a:cs typeface="AmitarArabic"/></a:majorFont><a:minorFont><a:latin typeface="AmitarSans"/><a:ea typeface="AmitarArabic"/><a:cs typeface="AmitarArabic"/></a:minorFont></a:fontScheme><a:fmtScheme name="Amitar"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="6350"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="12700"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="19050"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill><a:schemeClr val="lt1"/></a:solidFill><a:solidFill><a:schemeClr val="lt1"/></a:solidFill><a:solidFill><a:schemeClr val="lt1"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>''';

  String _xml(String value) {
    final StringBuffer escaped = StringBuffer();
    for (final int rune in value.runes) {
      final bool validXmlCodePoint = rune == 0x9 || rune == 0xA || rune == 0xD ||
          (rune >= 0x20 && rune <= 0xD7FF) ||
          (rune >= 0xE000 && rune <= 0xFFFD) ||
          (rune >= 0x10000 && rune <= 0x10FFFF);
      if (!validXmlCodePoint) continue;
      if (rune == 0x26) {
        escaped.write('&amp;');
      } else if (rune == 0x3C) {
        escaped.write('&lt;');
      } else if (rune == 0x3E) {
        escaped.write('&gt;');
      } else if (rune == 0x22) {
        escaped.write('&quot;');
      } else if (rune == 0x27) {
        escaped.write('&apos;');
      } else {
        escaped.writeCharCode(rune);
      }
    }
    return escaped.toString();
  }
}

class _PowerPointImageAsset {
  const _PowerPointImageAsset({required this.pngBytes, required this.width, required this.height});
  final Uint8List pngBytes;
  final int width;
  final int height;
}

// ============================================================================



bool _motionEnabled(BuildContext context, AppController controller) {
  final bool systemDisablesMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return controller.animationsEnabled && !controller.reduceMotion && !systemDisablesMotion;
}

// ============================================================================
// CORE — application controller
// ============================================================================

class AppController extends ChangeNotifier {
  AppController._(this._preferences)
      : document = PresentationDocument.starter();

  final SharedPreferencesAsync _preferences;

  PresentationDocument document;
  String localeCode = 'fa';
  ThemeMode themeMode = ThemeMode.system;
  String paletteId = 'aurora';
  List<TemplateDefinition> templates = <TemplateDefinition>[];
  Map<String, List<TemplateSlideOutline>> templateOutlines = <String, List<TemplateSlideOutline>>{};
  Future<void>? _outlineLoadFuture;
  List<SavedTemplate> savedTemplates = <SavedTemplate>[];
  int selectedSlideIndex = 0;
  String? selectedElementId;
  int activeTabIndex = 0;
  bool showGrid = false;
  bool ribbonExpanded = true;
  bool snapToGrid = false;
  bool autoSaveEnabled = true;
  bool animationsEnabled = true;
  bool reduceMotion = false;
  bool showShortcutHints = true;
  bool hapticsEnabled = true;
  bool glassEffectsEnabled = true;
  bool highContrast = false;
  bool layersPanelExpanded = true;
  bool exportInProgress = false;
  String interfaceDensity = 'comfortable'; // compact | comfortable | touch
  double canvasZoom = 1.0;
  double defaultTransitionDuration = 3.0;
  String defaultElementTextColor = '#172033';
  String defaultElementFillColor = '#6A9FF2';
  String defaultElementBorderColor = '#326FCE';
  int canvasFocusRequest = 0;
  bool get touchMode => interfaceDensity == 'touch';
  int gridSize = 40;
  String? lastMessage;
  String? lastErrorDetails;
  Timer? _autosaveTimer;
  bool _disposed = false;
  bool _storageWarningShown = false;
  bool _restoredDocumentFromAutosave = false;
  final List<String> _undoStack = <String>[];
  final List<String> _redoStack = <String>[];
  static const int _historyLimit = 60;
  static const int _historyStackBudget = 16 * 1024 * 1024;
  static const int _historyEntryLimit = 8 * 1024 * 1024;
  static const int _autosaveLimitBytes = 4 * 1024 * 1024;
  static const int _savedTemplateStorageLimitBytes = 4 * 1024 * 1024;
  static const int _savedTemplateLimit = 20;
  static const int _maxEmbeddedImagePayload = 48 * 1024 * 1024;
  int _undoStackLength = 0;
  int _redoStackLength = 0;
  int _idCounter = 0;

  static Future<AppController> create() async {
    const SharedPreferencesOptions asyncOptions = SharedPreferencesOptions();
    final SharedPreferencesAsync preferences = SharedPreferencesAsync(options: asyncOptions);
    final AppController controller = AppController._(preferences);

    // Migration is best-effort: an unavailable legacy store must never prevent
    // the editor from opening with safe defaults.
    try {
      final SharedPreferences legacyPreferences = await SharedPreferences.getInstance();
      await migrateLegacySharedPreferencesToSharedPreferencesAsyncIfNecessary(
        legacySharedPreferencesInstance: legacyPreferences,
        sharedPreferencesAsyncOptions: asyncOptions,
        migrationCompletedKey: 'amitar.preferences.migrationComplete',
      );
    } catch (_) {
      controller._showStorageWarning();
    }

    await controller._restore();
    Object? startupError;
    StackTrace? startupStack;
    try {
      await controller._loadTemplateManifest();
    } catch (error, stackTrace) {
      startupError = error;
      startupStack = stackTrace;
      // A damaged variant must never hide the remaining native families.
      try {
        controller.templates = await loadNativeTemplateCatalog();
      } catch (fallbackError, fallbackStack) {
        startupError = '$error\nFallback catalogue: $fallbackError';
        startupStack = fallbackStack;
      }
    }
    try {
      await controller._ensureTemplateOutlinesLoaded();
    } catch (error, stackTrace) {
      startupError ??= error;
      startupStack ??= stackTrace;
      // Outline recovery is per-family; keep the catalogue visible even when
      // one semantic slide record is malformed.
      try {
        controller.templateOutlines = await loadNativeTemplateOutlines();
      } catch (fallbackError, fallbackStack) {
        startupError = '$startupError\nOutline fallback: $fallbackError';
        startupStack = fallbackStack;
      }
    }

    if (!controller._restoredDocumentFromAutosave) {
      controller._installCanonicalStarterDeck();
    } else {
      controller._migrateLegacyWelcomeDeck();
    }
    if (controller.templates.isEmpty || controller.templateOutlines.isEmpty) {
      controller.lastMessage = controller.localeCode == 'fa'
          ? 'کاتالوگ قالب‌ها کامل بارگذاری نشد؛ برای تلاش دوباره از دکمهٔ بارگذاری مجدد در گالری استفاده کنید.'
          : 'The native template catalogue could not be fully loaded. Use Reload in the gallery to retry.';
    } else if (startupError != null) {
      controller.lastMessage = controller.localeCode == 'fa'
          ? 'قالب‌های بومی در دسترس‌اند؛ یک رکورد معیوب با مسیر بازیابی جایگزین شد.'
          : 'Native templates are available; a damaged record was recovered with a safe fallback.';
    }
    if (startupError != null) {
      controller.lastErrorDetails = '$startupError\n${startupStack ?? StackTrace.current}';
    }
    return controller;
  }

  /// First launch starts from the dedicated native-Dart AmitarSlides intro
  /// family. No legacy family or HTML template is used as a fallback.
  void _installCanonicalStarterDeck({bool force = false}) {
    if ((_restoredDocumentFromAutosave && !force) || templates.isEmpty || templateOutlines.isEmpty) return;
    final bool preferDark = themeMode == ThemeMode.dark;
    final String requestedTheme = preferDark ? 'dark' : 'light';
    TemplateDefinition? starter;
    for (final TemplateDefinition template in templates) {
      if (template.familyId == 'amitar_slides_intro' &&
          template.variant == requestedTheme &&
          template.languageCode == localeCode) {
        starter = template;
        break;
      }
    }
    starter ??= templates.cast<TemplateDefinition?>().firstWhere(
      (TemplateDefinition? item) => item != null && item.familyId == 'amitar_slides_intro' &&
          item.variant == requestedTheme,
      orElse: () => null,
    );
    if (starter == null) return;
    final List<TemplateSlideOutline>? outline = templateOutlines[starter.familyId];
    if (outline == null || outline.length != starter.measuredLayouts.length) return;
    final String deckId = 'amitar-start-${DateTime.now().microsecondsSinceEpoch}';
    try {
      document = starter.createDeck(
        deckId,
        isPersian: localeCode == 'fa',
        outline: outline,
      );
    } catch (error, stackTrace) {
      lastErrorDetails = 'Starter family layout recovery: $error\n$stackTrace';
      document = _createSafeNativeDeck(starter, outline, isPersian: localeCode == 'fa', deckId: deckId);
    }
    document.title = localeCode == 'fa'
        ? 'معرفی و شروع کار با AmitarSlides'
        : 'Introducing AmitarSlides';
    document.sourceTemplateId = starter.id;
    document.templateSessionUncommitted = true;
    unawaited(_discardAutosaveRecovery());
    selectedSlideIndex = 0;
    selectedElementId = null;
    lastMessage = localeCode == 'fa'
        ? 'ارائهٔ معرفی AmitarSlides از قالب بومی Dart آماده شد؛ همهٔ اجزای اسلایدها قابل ویرایش‌اند.'
        : 'The AmitarSlides introduction deck is ready from native Dart source; every slide object is editable.';
  }

  /// Last-resort renderer made only from editable native SlideElements.
  /// It is used only if a malformed measured-layout record prevents the
  /// authored family builder from composing a deck.
  PresentationDocument _createSafeNativeDeck(
    TemplateDefinition template,
    List<TemplateSlideOutline> outline, {
    required bool isPersian,
    required String deckId,
  }) {
    final bool rtl = template.resolvePersian(isPersian);
    final String direction = rtl ? 'rtl' : 'ltr';
    final String font = _safeFontFamily(rtl ? template.fontFamilyFa : template.fontFamilyEn,
      rtl ? 'AmitarArabic' : 'AmitarSans');
    final List<SlideModel> slides = <SlideModel>[];
    for (int index = 0; index < native_templates.nativeFamilySlideCount; index++) {
      final TemplateSlideOutline item = index < outline.length
          ? outline[index]
          : _fallbackNativeOutline(template.familyId, template.nameFa, template.nameEn, index, null);
      final String title = item.title(rtl);
      final String purpose = item.purpose(rtl);
      final List<String> points = item.points(rtl);
      final List<String> details = item.details(rtl);
      final List<SlideElement> elements = <SlideElement>[];
      int z = 0;
      double mirroredX(double x, double width) => rtl ? 1600 - x - width : x;
      elements.add(SlideElement(
        id: '$deckId-${index + 1}-accent', type: 'shape', shape: 'roundedRectangle',
        x: mirroredX(112, 72), y: 58, width: 72, height: 7,
        fill: template.accent, textColor: template.textColor, radius: 4, zIndex: z++,
      ));
      elements.add(SlideElement(
        id: '$deckId-${index + 1}-title', type: 'text',
        x: mirroredX(112, 1376), y: 115, width: 1376, height: 100,
        text: title, fontFamily: _safeFontFamily(rtl ? template.titleFontFamilyFa : template.titleFontFamilyEn, font),
        fontSize: 46, fontWeight: 850, bold: true, textColor: template.textColor,
        alignment: rtl ? 'right' : 'left', direction: direction, zIndex: z++,
      ));
      elements.add(SlideElement(
        id: '$deckId-${index + 1}-purpose', type: 'text',
        x: mirroredX(116, 1368), y: 225, width: 1368, height: 90,
        text: purpose, fontFamily: font, fontSize: 21, lineHeight: rtl ? 1.58 : 1.38,
        textColor: template.textColor, alignment: rtl ? 'right' : 'left', direction: direction, zIndex: z++,
      ));
      if (index == 6) {
        final List<int> values = _illustrativeTemplateValues(template.familyId, index + 1);
        final String data = <String>[
          '${rtl ? 'محور' : 'Dimension'} | ${rtl ? 'مقدار نمونه' : 'Sample value'}',
          for (int i = 0; i < 3; i++) '${points[i]} | ${_localizeDigits(values[i].toString(), rtl)}',
        ].join('\n');
        elements.add(SlideElement(
          id: '$deckId-${index + 1}-chart', type: 'chart', shape: 'column',
          x: mirroredX(140, 1320), y: 350, width: 1320, height: 390, text: data,
          fill: template.secondary, textColor: template.textColor,
          borderColor: template.accent, borderWidth: template.borderWidth,
          fontFamily: font, fontSize: 20, direction: direction, alignment: 'center', zIndex: z++,
        ));
      } else if (index == 7) {
        final String data = <String>[
          '${rtl ? 'محور' : 'Dimension'} | ${rtl ? 'معیار' : 'Criterion'} | ${rtl ? 'توضیح' : 'Description'}',
          for (int i = 0; i < 3; i++) '${points[i].replaceAll('|', '／')} | ${_localizeDigits((i + 1).toString(), rtl)} | ${details[i].replaceAll('|', '／')}',
        ].join('\n');
        elements.add(SlideElement(
          id: '$deckId-${index + 1}-table', type: 'table',
          x: mirroredX(140, 1320), y: 350, width: 1320, height: 390, text: data,
          fill: template.secondary, textColor: template.textColor,
          borderColor: template.accent, borderWidth: template.borderWidth,
          fontFamily: font, fontSize: 17, direction: direction, alignment: 'center', zIndex: z++,
        ));
      } else {
        for (int i = 0; i < 3; i++) {
          final double x = 140 + i * 450;
          final double cardX = mirroredX(x, 420);
          elements.add(SlideElement(
            id: '$deckId-${index + 1}-card-$i', type: 'shape', shape: 'roundedRectangle',
            x: cardX, y: 365, width: 420, height: 330,
            fill: template.secondary, borderColor: template.accent, borderWidth: 1.2,
            radius: template.shapeRadius, zIndex: z++,
          ));
          elements.add(SlideElement(
            id: '$deckId-${index + 1}-card-title-$i', type: 'text',
            x: mirroredX(x + 24, 372), y: 395, width: 372, height: 70,
            text: points[i], fontFamily: font, fontSize: 24, fontWeight: 750, bold: true,
            textColor: template.textColor, alignment: rtl ? 'right' : 'left', direction: direction, zIndex: z++,
          ));
          elements.add(SlideElement(
            id: '$deckId-${index + 1}-card-body-$i', type: 'text',
            x: mirroredX(x + 24, 372), y: 485, width: 372, height: 180,
            text: details[i], fontFamily: font, fontSize: 18, lineHeight: rtl ? 1.55 : 1.35,
            textColor: template.textColor, alignment: rtl ? 'right' : 'left', direction: direction, zIndex: z++,
          ));
        }
      }
      elements.add(SlideElement(
        id: '$deckId-${index + 1}-footer', type: 'text',
        x: mirroredX(112, 1376), y: 842, width: 1376, height: 26,
        text: '${template.nameEn}  ·  ${_localizeDigits((index + 1).toString(), rtl)}/20',
        fontFamily: font, fontSize: 12, textColor: template.textColor,
        alignment: rtl ? 'right' : 'left', direction: direction, zIndex: z++,
      ));
      slides.add(SlideModel(
        id: '$deckId-slide-${index + 1}', title: title,
        background: template.background, templateId: template.id,
        elements: elements, speakerNotes: item.speakerNote(rtl),
      ));
    }
    return PresentationDocument(
      id: deckId, title: rtl ? 'معرفی و شروع کار با AmitarSlides' : 'Introducing AmitarSlides',
      slides: slides, paletteId: 'aurora', width: 1600, height: 900, locale: rtl ? 'fa' : 'en',
    );
  }

  /// Converts only the untouched generic one-slide welcome document into the
  /// branded, fully composed AmitarSlides introduction deck. Real user work is
  /// never overwritten during migration.
  void _migrateLegacyWelcomeDeck() {
    if (templates.isEmpty || templateOutlines.isEmpty || document.slides.length != 1) return;

    // A previous build could have persisted the untouched generic one-slide
    // starter. Replace only that exact pristine state with the product intro;
    // never overwrite a user-authored title, multi-slide deck or edited object.
    if (_isUntouchedGenericStarterDocument()) {
      _installCanonicalStarterDeck(force: true);
      return;
    }

    final SlideModel slide = document.slides.first;
    final bool hasLegacyTemplate = slide.templateId.isEmpty ||
        !templates.any((TemplateDefinition template) => template.id == slide.templateId);
    final bool hasOnlyStarterText = slide.elements.length <= 4 && slide.elements.every((SlideElement element) =>
      element.type == 'text' || element.type == 'shape');
    final String normalizedTitle = slide.title.trim().toLowerCase();
    final bool legacyWelcomeTitle = <String>{'welcome', 'introduction', 'شروع سریع', 'خوش آمدید'}
        .contains(normalizedTitle);
    if (legacyWelcomeTitle && hasLegacyTemplate && hasOnlyStarterText) {
      _installCanonicalStarterDeck(force: true);
    }
  }

  void _showStorageWarning() {
    if (_storageWarningShown || _disposed) return;
    _storageWarningShown = true;
    lastMessage = localeCode == 'fa'
        ? 'ذخیره‌سازی تنظیمات در دسترس نیست؛ برنامه با تنظیمات پیش‌فرض ادامه می‌دهد.'
        : 'Local preferences are unavailable; the app will continue with defaults.';
  }

  void _notifySafely() {
    if (!_disposed) notifyListeners();
  }

  Future<String?> _getString(String key) async {
    try { return await _preferences.getString(key); }
    catch (_) { _showStorageWarning(); return null; }
  }

  Future<bool?> _getBool(String key) async {
    try { return await _preferences.getBool(key); }
    catch (_) { _showStorageWarning(); return null; }
  }

  Future<int?> _getInt(String key) async {
    try { return await _preferences.getInt(key); }
    catch (_) { _showStorageWarning(); return null; }
  }

  Future<void> _setString(String key, String value) async {
    try { await _preferences.setString(key, value); }
    catch (_) { _showStorageWarning(); }
  }

  Future<void> _setBool(String key, bool value) async {
    try { await _preferences.setBool(key, value); }
    catch (_) { _showStorageWarning(); }
  }

  Future<void> _setInt(String key, int value) async {
    try { await _preferences.setInt(key, value); }
    catch (_) { _showStorageWarning(); }
  }

  SlideModel get currentSlide => document.slides[selectedSlideIndex.clamp(0, document.slides.length - 1).toInt()];
  SlideElement? get selectedElement {
    final String? id = selectedElementId;
    if (id == null) return null;
    for (final SlideElement element in currentSlide.elements) {
      if (element.id == id) return element;
    }
    return null;
  }

  bool get hasEditableSelection {
    final SlideElement? element = selectedElement;
    return element != null && !element.locked;
  }

  bool canEditSelectedTypes(Set<String> types) {
    final SlideElement? element = selectedElement;
    return element != null && !element.locked && types.contains(element.type);
  }

  int get slideCount => document.slides.length;

  /// A presentation must retain at least one slide, but any slide may be
  /// removed while more than one exists. If the last visible slide is removed,
  /// the nearest remaining slide is made visible automatically.
  bool get canDeleteSelectedSlide => document.slides.length > 1;

  Future<void> _loadTemplateManifest() async {
    templates = await loadNativeTemplateCatalog();
  }

  /// Retries the generated native registry and authored family outlines from
  /// their canonical in-package Dart sources. Used by the gallery's recovery UI.
  Future<void> reloadNativeTemplates() async {
    try {
      _outlineLoadFuture = null;
      templates = await loadNativeTemplateCatalog();
      templateOutlines = await loadNativeTemplateOutlines();
      final Set<String> families = templates.map((TemplateDefinition item) => item.familyId).toSet();
      if (templates.length != 176 || families.length != 44 || templateOutlines.length != 44 ||
          !families.containsAll(templateOutlines.keys) || !templateOutlines.keys.toSet().containsAll(families)) {
        throw FormatException('Native template registry mismatch: ${templates.length} variants, ${families.length} families, ${templateOutlines.length} outlines.');
      }
      lastErrorDetails = null;
      lastMessage = localeCode == 'fa'
          ? '۴۴ خانواده و ۱۷۶ حالت قالب با موفقیت بارگذاری شدند.'
          : '44 template families and 176 variants loaded successfully.';
      if (!_restoredDocumentFromAutosave || _isUntouchedGenericStarterDocument()) {
        _installCanonicalStarterDeck(force: true);
      }
    } catch (error, stackTrace) {
      lastErrorDetails = '$error\n$stackTrace';
      lastMessage = localeCode == 'fa'
          ? 'بارگذاری مجدد قالب‌ها ناموفق بود؛ جزئیات خطا در همین پنجره نمایش داده می‌شود.'
          : 'Template reload failed. Detailed diagnostics are available in the gallery.';
    }
    _notifySafely();
  }

  bool _isUntouchedGenericStarterDocument() {
    if (document.slides.length != 1) return false;
    final SlideModel slide = document.slides.first;
    final String title = slide.title.trim().toLowerCase();
    final String deckTitle = document.title.trim().toLowerCase();
    final bool generic = <String>{'ارائه جدید', 'ارائهٔ جدید', 'new presentation', 'untitled presentation'}
        .contains(title) || <String>{'ارائه جدید', 'ارائهٔ جدید', 'new presentation'}
        .contains(deckTitle);
    return generic && slide.elements.length <= 4 && slide.elements.every((SlideElement item) => item.type == 'text' || item.type == 'shape');
  }

  Future<void> _ensureTemplateOutlinesLoaded() async {
    final int expectedFamilies = templates.map((TemplateDefinition template) => template.familyId).toSet().length;
    if (expectedFamilies > 0 && templateOutlines.length == expectedFamilies) return;
    final Future<void> load = _outlineLoadFuture ??= _loadTemplateOutlines();
    await load;
  }

  Future<void> _loadTemplateOutlines() async {
    templateOutlines = await loadNativeTemplateOutlines();
    final Set<String> catalogueFamilies = templates.map((TemplateDefinition template) => template.familyId).toSet();
    if (catalogueFamilies.isEmpty || catalogueFamilies.length != templateOutlines.length ||
        !catalogueFamilies.containsAll(templateOutlines.keys) || !templateOutlines.keys.toSet().containsAll(catalogueFamilies)) {
      throw const FormatException('The family outline and template catalogues do not match.');
    }
  }

  /// Resolves a requested entry back to the immutable, built-in catalogue.
  /// Callers may pass a deserialized or otherwise modified TemplateDefinition;
  /// only the canonical in-app asset entry is ever used to create slides.
  TemplateDefinition? _resolveNativeTemplate(TemplateDefinition candidate) {
    // Layouts are intentionally heterogeneous: title/chapter slides can use
    // one hero card, process slides can use several uneven cards, and native
    // chart/table slides have no card list at all. Requiring exactly three
    // cards on every page rejected every valid family because data slides
    // deliberately use first-class chart/table elements instead.
    bool isValidLayout(Map<String, Object?> layout) {
      final Object? cards = layout['cards'];
      final Object? slide = layout['slide'];
      final Object? visuals = layout['visuals'];
      final Object? labels = layout['labels'];
      final Object? layoutType = layout['layoutType'];
      final Object? transition = layout['transition'];
      final Object? presentation = layout['dataPresentation'];
      return cards is List && cards.length <= 12 && cards.every((Object? item) => item is Map) &&
          slide is Map && visuals is List && visuals.every((Object? item) => item is Map) &&
          labels is List && labels.every((Object? item) => item is Map) &&
          layoutType is String && layoutType.trim().isNotEmpty &&
          transition is String && transition.trim().isNotEmpty &&
          const <String>{'cards', 'chart', 'table', 'graph'}.contains(presentation);
    }

    for (final TemplateDefinition original in templates) {
      if (original.id == candidate.id && original.familyId == candidate.familyId &&
          original.measuredLayouts.length == native_templates.nativeFamilySlideCount &&
          original.measuredLayouts.every(isValidLayout)) {
        return original;
      }
    }
    return null;
  }

  Future<void> _restore() async {
    final String? savedLocale = await _getString('amitar.locale');
    localeCode = savedLocale == 'en' ? 'en' : 'fa';
    final String? savedTheme = await _getString('amitar.theme');
    themeMode = switch (savedTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final String? requestedPalette = await _getString('amitar.palette');
    paletteId = availablePalettes.contains(requestedPalette) ? requestedPalette! : 'aurora';
    showGrid = await _getBool('amitar.showGrid.v2') ?? false;
    ribbonExpanded = await _getBool('amitar.ribbonExpanded') ?? true;
    snapToGrid = await _getBool('amitar.snapToGrid') ?? false;
    autoSaveEnabled = await _getBool('amitar.autoSave') ?? true;
    animationsEnabled = await _getBool('amitar.animations') ?? true;
    reduceMotion = await _getBool('amitar.reduceMotion') ?? false;
    showShortcutHints = await _getBool('amitar.showShortcutHints') ?? true;
    hapticsEnabled = await _getBool('amitar.haptics') ?? true;
    glassEffectsEnabled = await _getBool('amitar.glassEffects') ?? true;
    highContrast = await _getBool('amitar.highContrast') ?? false;
    layersPanelExpanded = await _getBool('amitar.layersPanelExpanded') ?? true;
    final String? storedDensity = await _getString('amitar.interfaceDensity');
    interfaceDensity = const <String>{'compact', 'comfortable', 'touch'}.contains(storedDensity) ? storedDensity! : 'comfortable';
    String restoreColor(String? value, String fallback) =>
        value != null && RegExp(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(value.trim())
            ? value.trim().toUpperCase()
            : fallback;
    defaultElementTextColor = restoreColor(await _getString('amitar.defaultElementTextColor'), '#172033');
    defaultElementFillColor = restoreColor(await _getString('amitar.defaultElementFillColor'), '#6A9FF2');
    defaultElementBorderColor = restoreColor(await _getString('amitar.defaultElementBorderColor'), '#326FCE');
    canvasZoom = ((await _getInt('amitar.canvasZoom') ?? 100).clamp(50, 300) / 100).toDouble();
    // Version the preference so an old 0.9-second default is not silently
    // migrated as the new requested default. The new range is 0.5–5.0s,
    // exactly half-second increments, with 3.0s as the default.
    final int storedTransitionMs = await _getInt('amitar.defaultTransitionDurationMs.v2') ?? 3000;
    final double boundedTransition = (storedTransitionMs / 1000).clamp(.5, 5.0).toDouble();
    defaultTransitionDuration = (boundedTransition * 2).round() / 2;
    gridSize = (await _getInt('amitar.gridSize') ?? 40).clamp(10, 100).toInt();
    final String? savedDocument = await _getString('amitar.autosave');
    bool restoredDocument = false;
    if (savedDocument != null && savedDocument.isNotEmpty) {
      try {
        if (utf8.encode(savedDocument).length > _autosaveLimitBytes) {
          throw const FormatException('Autosave data exceeds the configured size limit.');
        }
        final Object? decoded = jsonDecode(savedDocument);
        if (decoded is Map<String, Object?>) {
          document = PresentationDocument.fromJson(decoded);
          selectedSlideIndex = 0;
          selectedElementId = null;
          restoredDocument = true;
        }
      } catch (_) {
        lastMessage = localeCode == 'fa'
            ? 'نسخهٔ بازیابی‌شده معتبر نبود؛ سند نمونه بارگذاری شد.'
            : 'The recovery copy was invalid; the starter document was loaded.';
      }
    }
    if (!restoredDocument) {
      document = PresentationDocument.starter(isPersian: localeCode == 'fa');
      document.locale = localeCode;
      selectedSlideIndex = 0;
      selectedElementId = null;
    }
    _restoredDocumentFromAutosave = restoredDocument;
    // Restore user-authored templates separately from the immutable built-in
    // catalogue. Corrupt or oversized entries are isolated and never prevent
    // the editor or native gallery from opening.
    savedTemplates = <SavedTemplate>[];
    final String? encodedTemplates = await _getString('amitar.savedTemplates.gzip');
    if (encodedTemplates != null && encodedTemplates.isNotEmpty) {
      try {
        final String restoredJson = HistoryCompressionService.decodeBase64Gzip(
          encodedTemplates, maxOutputBytes: _savedTemplateStorageLimitBytes,
        );
        final Object? decodedTemplates = jsonDecode(restoredJson);
        if (decodedTemplates is List) {
          final List<SavedTemplate> restoredTemplates = <SavedTemplate>[];
          for (final Object? entry in decodedTemplates) {
            if (entry is! Map || restoredTemplates.length >= _savedTemplateLimit) continue;
            try {
              final Map<String, Object?> map = entry.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
              restoredTemplates.add(SavedTemplate.fromJson(map));
            } catch (_) {
              // Ignore one invalid custom template while keeping valid ones.
            }
          }
          savedTemplates = restoredTemplates;
        }
      } catch (_) {
        lastMessage = localeCode == 'fa'
            ? 'کتابخانهٔ قالب‌های شخصی قابل بازیابی نبود؛ قالب‌های داخلی حفظ شدند.'
            : 'The custom template library could not be restored; built-in templates remain available.';
      }
    }
    _notifySafely();
  }

  void checkpoint() => _checkpoint();

  int _estimateHistorySnapshotLength() {
    int estimate = document.title.length * 2 + 1024;
    for (final SlideModel slide in document.slides) {
      estimate += slide.title.length * 2 + slide.background.length * 2 + 512;
      for (final SlideElement element in slide.elements) {
        estimate += (element.id.length + element.text.length) * 2;
        // Base64 payloads are ASCII in memory but stored as two-byte Dart code units.
        estimate += element.imageData.length * 2 + 512;
      }
    }
    return estimate;
  }

  bool _pushHistory(List<String> stack, String snapshot, {required bool undo}) {
    final int entryLength = snapshot.length * 2;
    if (entryLength > _historyEntryLimit) {
      lastMessage = localeCode == 'fa'
          ? 'این سند برای تاریخچهٔ واگرد بسیار بزرگ است؛ برای حفظ پایداری حافظه، این مرحله در تاریخچه ذخیره نشد.'
          : 'This document is too large for the undo history. The snapshot was skipped to protect memory.';
      return false;
    }
    stack.add(snapshot);
    if (undo) { _undoStackLength += entryLength; } else { _redoStackLength += entryLength; }
    while (stack.length > _historyLimit || (undo ? _undoStackLength : _redoStackLength) > _historyStackBudget) {
      final String removed = stack.removeAt(0);
      if (undo) { _undoStackLength -= removed.length * 2; } else { _redoStackLength -= removed.length * 2; }
    }
    return true;
  }

  String _serializeHistorySnapshot() {
    final Map<String, Object?> snapshot = Map<String, Object?>.from(document.toJson());
    snapshot['_historyTemplateSessionUncommitted'] = document.templateSessionUncommitted;
    // Selection belongs to the editor transaction as well as slide data. This
    // lets undo restore the slide that was active before insert/duplicate/delete.
    snapshot['_historySelectedSlideIndex'] = selectedSlideIndex;
    return jsonEncode(snapshot);
  }

  PresentationDocument _restoreHistorySnapshot(String serialized) {
    final Object? decoded = jsonDecode(serialized);
    if (decoded is! Map) throw const FormatException('Undo history snapshot is invalid.');
    final Map<String, Object?> snapshot = decoded.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
    final bool transientSession = snapshot.remove('_historyTemplateSessionUncommitted') == true;
    final Object? rawSelectedIndex = snapshot.remove('_historySelectedSlideIndex');
    final PresentationDocument restored = PresentationDocument.fromJson(snapshot);
    restored.templateSessionUncommitted = transientSession;
    if (restored.slides.isNotEmpty && rawSelectedIndex is num) {
      selectedSlideIndex = rawSelectedIndex.toInt().clamp(0, restored.slides.length - 1).toInt();
    } else {
      selectedSlideIndex = 0;
    }
    selectedElementId = null;
    return restored;
  }

  void _commitHistorySession() {
    void commit(List<String> stack) {
      for (int index = 0; index < stack.length; index++) {
        try {
          final Object? decoded = jsonDecode(stack[index]);
          if (decoded is! Map) continue;
          final Map<String, Object?> snapshot = decoded.map<String, Object?>((dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value));
          snapshot['_historyTemplateSessionUncommitted'] = false;
          stack[index] = jsonEncode(snapshot);
        } catch (_) {
          // Invalid old snapshots remain isolated; a single damaged history
          // entry must not prevent a successfully saved project from opening.
        }
      }
    }
    commit(_undoStack);
    commit(_redoStack);
    _undoStackLength = _undoStack.fold<int>(0, (int total, String item) => total + item.length * 2);
    _redoStackLength = _redoStack.fold<int>(0, (int total, String item) => total + item.length * 2);
  }

  void _checkpoint() {
    if (_estimateHistorySnapshotLength() > _historyEntryLimit) {
      _undoStack.clear();
      _redoStack.clear();
      _undoStackLength = 0;
      _redoStackLength = 0;
      lastMessage = localeCode == 'fa'
          ? 'سند بزرگ است؛ تاریخچهٔ قبلی برای جلوگیری از مصرف بیش‌ازحد حافظه پاک شد.'
          : 'The document is large. Previous undo history was cleared to keep memory usage bounded.';
      return;
    }
    final String snapshot = _serializeHistorySnapshot();
    final bool recorded = _pushHistory(_undoStack, snapshot, undo: true);
    if (!recorded) {
      _undoStack.clear();
      _redoStack.clear();
      _undoStackLength = 0;
      _redoStackLength = 0;
      return;
    }
    _redoStack.clear();
    _redoStackLength = 0;
  }

  void _changed({bool persist = true}) {
    if (_disposed) return;
    _notifySafely();
    if (persist) _scheduleAutosave();
  }

  /// Publishes a transient UI message without triggering document autosave.
  /// Public callers use this instead of invoking ChangeNotifier internals.
  void reportMessage(String message) {
    if (_disposed) return;
    lastMessage = message;
    _changed(persist: false);
  }

  void _scheduleAutosave() {
    _autosaveTimer?.cancel();
    if (_disposed || !autoSaveEnabled || document.templateSessionUncommitted) return;
    _autosaveTimer = Timer(const Duration(milliseconds: 450), () async {
      if (_disposed) return;
      try {
        if (_estimateHistorySnapshotLength() > _autosaveLimitBytes) {
          lastMessage = localeCode == 'fa'
              ? 'سند برای بازیابی خودکار بزرگ است؛ آن را به‌صورت فایل پروژه ذخیره کنید.'
              : 'This document is too large for automatic recovery; save it as a project file.';
          _notifySafely();
          return;
        }
        final String snapshot = jsonEncode(document.toJson());
        if (utf8.encode(snapshot).length > _autosaveLimitBytes) {
          lastMessage = localeCode == 'fa'
              ? 'سند برای بازیابی خودکار بزرگ است؛ آن را به‌صورت فایل پروژه ذخیره کنید.'
              : 'This document is too large for automatic recovery; save it as a project file.';
          _notifySafely();
          return;
        }
        await _setString('amitar.autosave', snapshot);
      } catch (_) {
        lastMessage = localeCode == 'fa' ? 'ذخیرهٔ خودکار در دسترس نیست.' : 'Autosave is unavailable.';
        _notifySafely();
      }
    });
  }

  Future<void> _discardAutosaveRecovery() async {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    try {
      await _preferences.remove('amitar.autosave');
    } catch (_) {
      _showStorageWarning();
    }
  }

  void setActiveTab(int index) {
    activeTabIndex = index.clamp(0, 14).toInt();
    _changed(persist: false);
  }

  Future<void> toggleLocale() async {
    localeCode = localeCode == 'fa' ? 'en' : 'fa';
    await _setString('amitar.locale', localeCode);
    _changed();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _setString('amitar.theme', switch (mode) { ThemeMode.light => 'light', ThemeMode.dark => 'dark', _ => 'system' });
    _changed(persist: false);
  }

  static const List<String> availablePalettes = <String>[
    'aurora', 'ocean', 'violet', 'sunset', 'forest', 'winter', 'spring', 'autumn', 'rose',
    'summer', 'nowruz', 'yalda', 'newyear', 'corporate', 'monochrome',
    'midnight', 'mint', 'berry', 'amber', 'slate', 'lavender', 'crimson', 'teal',
  ];

  Future<void> cyclePalette() async {
    final int index = availablePalettes.indexOf(paletteId);
    await setPalette(availablePalettes[(index + 1) % availablePalettes.length]);
  }

  Future<void> setPalette(String value) async {
    if (!availablePalettes.contains(value)) return;
    // Application palette is UI chrome only; it must never restyle slide content.
    paletteId = value;
    await _setString('amitar.palette', value);
    _changed(persist: false);
  }

  Future<void> setLayersPanelExpanded(bool value) async {
    layersPanelExpanded = value;
    await _setBool('amitar.layersPanelExpanded', value);
    _changed(persist: false);
  }

  Future<void> setShowGrid(bool value) async {
    if (showGrid == value) return;
    showGrid = value;
    _changed(persist: false);
    await _setBool('amitar.showGrid.v2', value);
  }

  /// UI entry point: flips the in-memory state before persisting, so the grid
  /// responds on the same frame and never waits on preferences I/O.
  void toggleGridFromUi() => unawaited(setShowGrid(!showGrid));

  /// Grid snapping is independent from visibility and can be toggled directly
  /// from the Slide ribbon without changing the displayed grid state.
  void toggleSnapToGridFromUi() => unawaited(setSnapToGrid(!snapToGrid));

  Future<void> setRibbonExpanded(bool value) async {
    if (ribbonExpanded == value) return;
    ribbonExpanded = value;
    _changed(persist: false);
    await _setBool('amitar.ribbonExpanded', value);
  }

  Future<void> setSnapToGrid(bool value) async {
    if (snapToGrid == value) return;
    snapToGrid = value;
    _changed(persist: false);
    await _setBool('amitar.snapToGrid', value);
  }

  Future<void> setGridSize(int value) async {
    final int nextValue = value.clamp(10, 100).toInt();
    if (gridSize == nextValue) return;
    gridSize = nextValue;
    _changed(persist: false);
    await _setInt('amitar.gridSize', nextValue);
  }

  Future<void> setAutoSaveEnabled(bool value) async {
    autoSaveEnabled = value;
    await _setBool('amitar.autoSave', value);
    if (value) {
      _scheduleAutosave();
    } else {
      _autosaveTimer?.cancel();
    }
    _changed(persist: false);
  }

  Future<void> setAnimationsEnabled(bool value) async {
    animationsEnabled = value;
    await _setBool('amitar.animations', value);
    _changed(persist: false);
  }

  Future<void> setReduceMotion(bool value) async {
    reduceMotion = value;
    await _setBool('amitar.reduceMotion', value);
    _changed(persist: false);
  }

  Future<void> setShowShortcutHints(bool value) async {
    showShortcutHints = value;
    await _setBool('amitar.showShortcutHints', value);
    _changed(persist: false);
  }

  Future<void> setHapticsEnabled(bool value) async {
    hapticsEnabled = value;
    await _setBool('amitar.haptics', value);
    _changed(persist: false);
  }

  Future<void> setGlassEffectsEnabled(bool value) async {
    glassEffectsEnabled = value;
    await _setBool('amitar.glassEffects', value);
    _changed(persist: false);
  }

  Future<void> setHighContrast(bool value) async {
    highContrast = value;
    await _setBool('amitar.highContrast', value);
    _changed(persist: false);
  }

  Future<void> setInterfaceDensity(String value) async {
    if (!const <String>{'compact', 'comfortable', 'touch'}.contains(value)) return;
    interfaceDensity = value;
    await _setString('amitar.interfaceDensity', value);
    _changed(persist: false);
  }

  void previewCanvasZoom(double value) {
    if (!value.isFinite) return;
    final double next = (value.clamp(.5, 3.0) * 100).round() / 100;
    if ((canvasZoom - next).abs() < .005) return;
    canvasZoom = next;
    _changed(persist: false);
  }

  Future<void> persistCanvasZoom() async {
    await _setInt('amitar.canvasZoom', (canvasZoom * 100).round());
  }

  Future<void> setCanvasZoom(double value) async {
    previewCanvasZoom(value);
    await persistCanvasZoom();
  }

  Future<void> setDefaultTransitionDuration(double seconds) async {
    if (!seconds.isFinite) return;
    final double bounded = seconds.clamp(.5, 5.0).toDouble();
    defaultTransitionDuration = ((bounded * 2).round() / 2).clamp(.5, 5.0).toDouble();
    await _setInt('amitar.defaultTransitionDurationMs.v2', (defaultTransitionDuration * 1000).round());
    _changed(persist: false);
  }

  void _selectionFeedback() {
    if (hapticsEnabled) unawaited(HapticFeedback.selectionClick().catchError((Object _) {}));
  }

  Future<void> resetPreferences() async {
    localeCode = 'fa';
    themeMode = ThemeMode.system;
    paletteId = 'aurora';
    showGrid = false;
    ribbonExpanded = true;
    snapToGrid = false;
    autoSaveEnabled = true;
    animationsEnabled = true;
    reduceMotion = false;
    showShortcutHints = true;
    hapticsEnabled = true;
    glassEffectsEnabled = true;
    highContrast = false;
    layersPanelExpanded = true;
    interfaceDensity = 'comfortable';
    canvasZoom = 1.0;
    defaultTransitionDuration = 3.0;
    gridSize = 40;
    await _setString('amitar.locale', localeCode);
    await _setString('amitar.theme', 'system');
    await _setString('amitar.palette', paletteId);
    await _setBool('amitar.showGrid.v2', showGrid);
    await _setBool('amitar.ribbonExpanded', ribbonExpanded);
    await _setBool('amitar.snapToGrid', snapToGrid);
    await _setBool('amitar.autoSave', autoSaveEnabled);
    await _setBool('amitar.animations', animationsEnabled);
    await _setBool('amitar.reduceMotion', reduceMotion);
    await _setBool('amitar.showShortcutHints', showShortcutHints);
    await _setBool('amitar.haptics', hapticsEnabled);
    await _setBool('amitar.glassEffects', glassEffectsEnabled);
    await _setBool('amitar.highContrast', highContrast);
    await _setBool('amitar.layersPanelExpanded', layersPanelExpanded);
    await _setString('amitar.interfaceDensity', interfaceDensity);
    await _setInt('amitar.canvasZoom', 100);
    await _setInt('amitar.defaultTransitionDurationMs.v2', 3000);
    await _setInt('amitar.gridSize', gridSize);
    _changed();
  }

  bool get documentIsPersian => document.locale == 'fa';

  void setDocumentTitle(String title) {
    final String safeTitle = _boundedString(title, '', 256).trim();
    document.title = safeTitle.isEmpty ? (documentIsPersian ? 'ارائه جدید' : 'New presentation') : safeTitle;
    _changed();
  }

  void selectSlide(int index) {
    if (index < 0 || index >= document.slides.length || index == selectedSlideIndex) return;
    selectedSlideIndex = index;
    selectedElementId = null;
    _selectionFeedback();
    _changed(persist: false);
  }

  void selectElement(String? id) {
    if (id != null && !currentSlide.elements.any((SlideElement element) => element.id == id)) return;
    if (selectedElementId == id) return;
    selectedElementId = id;
    _selectionFeedback();
    _changed(persist: false);
  }

  void setElementLocked(String id, bool value) {
    SlideElement? target;
    for (final SlideElement element in currentSlide.elements) {
      if (element.id == id) {
        target = element;
        break;
      }
    }
    if (target == null || target.locked == value) return;
    _checkpoint();
    updateElement(id, (SlideElement e) => e.copyWith(locked: value), allowLocked: true);
  }

  void setElementVisible(String id, bool value) {
    SlideElement? target;
    for (final SlideElement element in currentSlide.elements) {
      if (element.id == id) {
        target = element;
        break;
      }
    }
    if (target == null || target.visible == value) return;
    _checkpoint();
    updateElement(id, (SlideElement e) => e.copyWith(visible: value), allowLocked: true);
    if (!value && selectedElementId == id) selectedElementId = null;
    _changed();
  }

  void moveElementLayer(String id, int delta) {
    SlideElement? target;
    for (final SlideElement element in currentSlide.elements) {
      if (element.id == id) {
        target = element;
        break;
      }
    }
    if (target == null || delta == 0) return;
    final int minimum = currentSlide.elements.fold<int>(0, (int value, SlideElement e) => value < e.zIndex ? value : e.zIndex);
    final int maximum = currentSlide.elements.fold<int>(0, (int value, SlideElement e) => value > e.zIndex ? value : e.zIndex);
    final int next = (target.zIndex + delta).clamp(minimum - 1, maximum + 1).toInt();
    if (next == target.zIndex) return;
    _checkpoint();
    updateElement(id, (SlideElement e) => e.copyWith(
      zIndex: next,
      isBackgroundLayer: delta > 0 ? false : e.isBackgroundLayer,
    ), allowLocked: true);
  }

  void selectAdjacentElement(int step) {
    if (step == 0 || currentSlide.elements.isEmpty) return;
    final List<SlideElement> ordered = currentSlide.elements.toList()
      ..sort((SlideElement a, SlideElement b) => b.zIndex.compareTo(a.zIndex));
    final int currentIndex = ordered.indexWhere((SlideElement e) => e.id == selectedElementId);
    final int base = currentIndex < 0 ? (step > 0 ? -1 : 0) : currentIndex;
    final int nextIndex = (base + step) % ordered.length;
    selectElement(ordered[(nextIndex + ordered.length) % ordered.length].id);
  }

  bool _canAddSlide() {
    if (document.slides.length < 500) return true;
    lastMessage = localeCode == 'fa'
        ? 'حداکثر ۵۰۰ اسلاید در هر ارائه مجاز است.'
        : 'A presentation can contain up to 500 slides.';
    _changed(persist: false);
    return false;
  }

  bool _canAddElement() {
    if (currentSlide.elements.length < 500) return true;
    lastMessage = localeCode == 'fa'
        ? 'حداکثر ۵۰۰ عنصر در هر اسلاید مجاز است.'
        : 'A slide can contain up to 500 elements.';
    _changed(persist: false);
    return false;
  }

  /// Inserts an element as the topmost visible layer of the active slide.
  ///
  /// Imported decks may contain duplicate, sparse, negative, or saturated
  /// layer indices. Compact the existing indices in their current visual
  /// order before adding a new item. This gives every renderer the same stable
  /// order and avoids overflow or ties when a legacy document used 10000.
  /// The new item is then selected and centred in the logical slide.
  SlideElement _insertElementOnCurrentSlide(
    SlideElement element, {
    bool centerOnSlide = true,
  }) {
    final SlideModel slide = currentSlide;

    final List<MapEntry<int, SlideElement>> ordered = slide.elements
        .asMap()
        .entries
        .toList(growable: true)
      ..sort((MapEntry<int, SlideElement> a, MapEntry<int, SlideElement> b) {
        final int layerOrder = a.value.zIndex.compareTo(b.value.zIndex);
        return layerOrder != 0 ? layerOrder : a.key.compareTo(b.key);
      });
    for (int layer = 0; layer < ordered.length; layer++) {
      final int originalIndex = ordered[layer].key;
      final SlideElement existing = ordered[layer].value;
      if (existing.zIndex != layer) {
        slide.elements[originalIndex] = existing.copyWith(zIndex: layer);
      }
    }
    final int newZIndex = ordered.length;

    final double slideWidth = document.width.isFinite && document.width > 0 ? document.width : 1600.0;
    final double slideHeight = document.height.isFinite && document.height > 0 ? document.height : 900.0;
    final double width = element.width.isFinite ? element.width.clamp(1.0, slideWidth).toDouble() : math.min(280.0, slideWidth);
    final double height = element.height.isFinite ? element.height.clamp(1.0, slideHeight).toDouble() : math.min(190.0, slideHeight);
    final double maxX = math.max(0.0, slideWidth - width).toDouble();
    final double maxY = math.max(0.0, slideHeight - height).toDouble();
    final double safeX = element.x.isFinite ? element.x : 0.0;
    final double safeY = element.y.isFinite ? element.y : 0.0;
    final double x = centerOnSlide ? (maxX / 2) : safeX.clamp(0.0, maxX).toDouble();
    final double y = centerOnSlide ? (maxY / 2) : safeY.clamp(0.0, maxY).toDouble();
    final SlideElement inserted = element.copyWith(
      x: x,
      y: y,
      width: width,
      height: height,
      zIndex: newZIndex,
      visible: true,
      locked: false,
      opacity: 1.0,
    );
    slide.elements.add(inserted);
    selectedElementId = inserted.id;

    // A newly inserted item must be in the actual visible canvas, not merely
    // in the document model. Clear any old pan/zoom transform and ask the
    // mounted SlideCanvas to reset its InteractiveViewer after this rebuild.
    canvasZoom = 1.0;
    unawaited(_setInt('amitar.canvasZoom', 100));
    canvasFocusRequest++;
    lastMessage = localeCode == 'fa' ? 'عنصر به اسلاید افزوده شد.' : 'Element added to the slide.';
    return inserted;
  }

  void setDefaultElementColor(String target, String color) {
    final String normalized = color.trim().toUpperCase();
    if (!RegExp(r'^#[0-9A-F]{6}([0-9A-F]{2})?$').hasMatch(normalized)) {
      throw FormatException('Invalid element color: $color');
    }
    switch (target) {
      case 'text': defaultElementTextColor = normalized; break;
      case 'fill': defaultElementFillColor = normalized; break;
      case 'border': defaultElementBorderColor = normalized; break;
      default: return;
    }
    final String key = switch (target) {
      'text' => 'amitar.defaultElementTextColor',
      'fill' => 'amitar.defaultElementFillColor',
      'border' => 'amitar.defaultElementBorderColor',
      _ => '',
    };
    if (key.isNotEmpty) unawaited(_setString(key, normalized));
    _changed(persist: false);
  }

  void _refreshTemplatePageNumbers() {
    final int total = document.slides.length;
    for (int slideIndex = 0; slideIndex < total; slideIndex++) {
      final SlideModel slide = document.slides[slideIndex];
      final int pageIndex = slide.elements.indexWhere((SlideElement element) => element.id.endsWith('-page-number'));
      if (pageIndex < 0) continue;
      final SlideElement existing = slide.elements[pageIndex];
      slide.elements[pageIndex] = _templatePageNumber(
        existing.id,
        slideIndex + 1,
        total,
        persian: documentIsPersian,
        zIndex: existing.zIndex,
      );
    }
  }

  void createBlankPresentation() {
    _checkpoint();
    final bool fa = documentIsPersian;
    final String title = fa ? 'ارائهٔ بدون قالب' : 'Blank presentation';
    final SlideModel blankSlide = SlideModel(
      id: _newId('slide'),
      title: fa ? 'اسلاید ۱' : 'Slide 1',
      background: themeMode == ThemeMode.dark ? '#101722' : '#FFFFFF',
      templateId: 'blank',
      transition: 'fade',
      transitionDuration: defaultTransitionDuration,
      elements: <SlideElement>[],
    );
    document = PresentationDocument(
      id: _newId('deck'),
      title: title,
      slides: <SlideModel>[blankSlide],
      paletteId: paletteId,
      width: 1600,
      height: 900,
      locale: fa ? 'fa' : 'en',
      sourceTemplateId: null,
      templateSessionUncommitted: false,
    );
    selectedSlideIndex = 0;
    selectedElementId = null;
    lastMessage = fa
        ? 'ارائهٔ خالی ساخته شد؛ می‌توانید بدون انتخاب قالب، عناصر دلخواه را اضافه کنید.'
        : 'A blank presentation is ready. Add any elements without choosing a template.';
    _changed();
  }

  /// Synchronous insertion command used by the sidebar, canvas toolbar and ribbon.
  /// The slide is composed before the history checkpoint, then inserted and selected
  /// in one transaction. No asynchronous template loading is allowed to block a click.
  void addSlideFromUi() => insertSlideAfterSelection();

  /// Inserts the next authored family layout after the current slide.
  ///
  /// The native template catalog is authored on a 1600×900 canvas. New
  /// template slides are projected into the current document geometry before
  /// insertion, so creating a slide in a 4:3 deck never silently restores a
  /// 16:9 layout or leaves the objects outside the visible page.
  void insertSlideAfterSelection() {
    if (_disposed || !_canAddSlide() || document.slides.isEmpty) return;

    final int sourceIndex = selectedSlideIndex
        .clamp(0, document.slides.length - 1)
        .toInt();
    final SlideModel sourceSlide = document.slides[sourceIndex];
    final int insertionIndex = sourceIndex + 1;
    final int nextNumber = document.slides.length + 1;
    final bool persian = documentIsPersian;
    SlideModel? slideToInsert;
    String? message;

    final TemplateDefinition? activeTemplate = _activeTemplateForCurrentSlide;
    if (sourceSlide.templateId != 'blank' && activeTemplate != null) {
      final List<TemplateSlideOutline>? familyOutline =
          templateOutlines[activeTemplate.familyId];
      if (familyOutline != null && familyOutline.isNotEmpty &&
          familyOutline.length == activeTemplate.measuredLayouts.length) {
        final int familyPosition = document.slides
            .take(sourceIndex + 1)
            .where((SlideModel candidate) =>
                candidate.templateId != 'blank' &&
                _slideTemplateFamilyId(candidate) == activeTemplate.familyId)
            .length;
        final int sourceTemplateIndex = sourceSlide.templateSlideIndex >= 0
            ? sourceSlide.templateSlideIndex
            : math.max(0, familyPosition - 1);
        final int nextOutlineIndex = (sourceTemplateIndex + 1) % familyOutline.length;
        try {
          slideToInsert = activeTemplate.createSlideFromOutlines(
            _newId('slide'),
            nextOutlineIndex,
            isPersian: persian,
            outline: familyOutline[nextOutlineIndex],
          );
          _projectSlideGeometry(
            slideToInsert,
            sourceWidth: 1600,
            sourceHeight: 900,
            targetWidth: document.width,
            targetHeight: document.height,
          );
          slideToInsert.transitionDuration = defaultTransitionDuration;
          // Framing is an editable document-level choice, never a mutation of
          // the bundled source template.
          slideToInsert.canvasRadius = sourceSlide.canvasRadius;
          slideToInsert.canvasShadow = sourceSlide.canvasShadow;
          slideToInsert.canvasBorderColor = sourceSlide.canvasBorderColor;
          slideToInsert.canvasBorderWidth = sourceSlide.canvasBorderWidth;
        } catch (error, stackTrace) {
          debugPrint('AmitarSlides template slide composition fallback: $error\n$stackTrace');
          slideToInsert = null;
          message = persian
              ? 'چیدمان بعدی قالب در دسترس نبود؛ اسلاید خالی اضافه شد.'
              : 'The next template layout was unavailable; a blank slide was inserted.';
        }
      } else {
        message = persian
            ? 'قالب هنوز آماده نبود؛ اسلاید خالی اضافه شد.'
            : 'The template was not ready; a blank slide was inserted.';
        unawaited(_ensureTemplateOutlinesLoaded().catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint('AmitarSlides outline refresh after slide insertion: $error\n$stackTrace');
          },
        ));
      }
    }

    slideToInsert ??= SlideModel(
      id: _newId('slide'),
      title: persian
          ? 'اسلاید ${_localizeDigits(nextNumber.toString(), true)}'
          : 'Slide $nextNumber',
      background: sourceSlide.background,
      templateId: 'blank',
      transition: 'fade',
      transitionDuration: defaultTransitionDuration,
      canvasRadius: sourceSlide.canvasRadius,
      canvasShadow: sourceSlide.canvasShadow,
      canvasBorderColor: sourceSlide.canvasBorderColor,
      canvasBorderWidth: sourceSlide.canvasBorderWidth,
    );

    _checkpoint();
    document.slides.insert(insertionIndex, slideToInsert);
    selectedSlideIndex = insertionIndex;
    selectedElementId = null;
    _refreshTemplatePageNumbers();
    canvasFocusRequest++;
    lastMessage = message ?? (persian
        ? (slideToInsert.templateId == 'blank'
            ? 'اسلاید خالی جدید اضافه شد و انتخاب شد.'
            : 'اسلاید بعدی قالب اضافه شد و انتخاب شد.')
        : (slideToInsert.templateId == 'blank'
            ? 'A new blank slide was inserted and selected.'
            : 'The next template slide was inserted and selected.'));
    _changed();
  }

  /// Backward-compatible asynchronous API. UI actions use the synchronous
  /// command so insertion and selection become visible in the same frame.
  Future<void> addSlide() async => insertSlideAfterSelection();

  /// Duplicates the selected slide, including every editable element, its
  /// native-template position and slide-level appearance. The copy is inserted
  /// immediately after its source and becomes the active slide.
  void duplicateSlide() {
    if (document.slides.isEmpty) return;
    duplicateSlideAt(selectedSlideIndex.clamp(0, document.slides.length - 1).toInt());
  }

  void duplicateSlideAt(int requestedIndex) {
    if (_disposed || !_canAddSlide() || document.slides.isEmpty) return;
    if (requestedIndex < 0 || requestedIndex >= document.slides.length) return;

    final SlideModel source = document.slides[requestedIndex];
    final SlideModel duplicate = source.duplicate(_newId('slide'));
    duplicate.title = documentIsPersian
        ? '${source.title} (نسخه)'
        : '${source.title} (Copy)';

    _checkpoint();
    final int insertionIndex = requestedIndex + 1;
    document.slides.insert(insertionIndex, duplicate);
    selectedSlideIndex = insertionIndex;
    selectedElementId = null;
    _refreshTemplatePageNumbers();
    canvasFocusRequest++;
    lastMessage = documentIsPersian
        ? 'اسلاید تکثیر و نسخهٔ جدید انتخاب شد.'
        : 'The slide was duplicated and the new copy is selected.';
    _changed();
  }

  /// Deletes the selected slide. The document always retains at least one
  /// slide and at least one visible slide; when necessary the replacement
  /// slide is revealed automatically instead of silently rejecting deletion.
  void deleteSlide() {
    if (document.slides.isEmpty) return;
    deleteSlideAt(selectedSlideIndex.clamp(0, document.slides.length - 1).toInt());
  }

  void deleteSlideAt(int requestedIndex) {
    if (_disposed || document.slides.length <= 1) {
      lastMessage = documentIsPersian
          ? 'ارائه باید دست‌کم یک اسلاید داشته باشد.'
          : 'Keep at least one slide in the presentation.';
      _changed(persist: false);
      return;
    }
    if (requestedIndex < 0 || requestedIndex >= document.slides.length) return;

    final int previousSelection = selectedSlideIndex
        .clamp(0, document.slides.length - 1)
        .toInt();
    final String selectedId = document.slides[previousSelection].id;
    final bool deletingSelected = requestedIndex == previousSelection;

    _checkpoint();
    document.slides.removeAt(requestedIndex);

    if (document.slides.every((SlideModel slide) => slide.hidden)) {
      final int revealIndex = requestedIndex
          .clamp(0, document.slides.length - 1)
          .toInt();
      document.slides[revealIndex].hidden = false;
    }

    if (deletingSelected) {
      selectedSlideIndex = requestedIndex
          .clamp(0, document.slides.length - 1)
          .toInt();
      selectedElementId = null;
    } else {
      final int preservedIndex = document.slides
          .indexWhere((SlideModel slide) => slide.id == selectedId);
      selectedSlideIndex = preservedIndex >= 0
          ? preservedIndex
          : previousSelection.clamp(0, document.slides.length - 1).toInt();
    }
    _refreshTemplatePageNumbers();
    canvasFocusRequest++;
    lastMessage = documentIsPersian
        ? 'اسلاید حذف شد.'
        : 'The slide was deleted.';
    _changed();
  }

  void moveSlide(int delta) {
    final int target = selectedSlideIndex + delta;
    if (target < 0 || target >= document.slides.length) return;
    _checkpoint();
    final SlideModel slide = document.slides.removeAt(selectedSlideIndex);
    document.slides.insert(target, slide);
    selectedSlideIndex = target;
    _refreshTemplatePageNumbers();
    _changed();
  }

  void toggleCurrentSlideHidden() {
    if (!currentSlide.hidden && document.slides.where((SlideModel slide) => !slide.hidden).length <= 1) {
      lastMessage = localeCode == 'fa' ? 'ارائه باید دست‌کم یک اسلاید قابل‌نمایش داشته باشد.' : 'A presentation must keep at least one visible slide.';
      _changed(persist: false);
      return;
    }
    _checkpoint();
    currentSlide.hidden = !currentSlide.hidden;
    _changed();
  }

  TemplateDefinition? get _activeTemplateForCurrentSlide {
    if (currentSlide.templateId == 'blank') return null;
    // Prefer the exact native-Dart variant assigned to this slide. Documents
    // saved before the 44-family catalogue fall back to the app-introduction
    // family without restoring the retired template families.
    for (final TemplateDefinition template in templates) {
      if (template.id == currentSlide.templateId) return template;
    }
    final String sourceFamily = _slideTemplateFamilyId(currentSlide);
    final String requestedVariant = currentSlide.templateId.contains('-dark') ? 'dark' : 'light';
    final String requestedLanguage = document.locale == 'en' ? 'en' : 'fa';
    for (final TemplateDefinition template in templates) {
      if (template.familyId == sourceFamily &&
          template.variant == requestedVariant &&
          (template.languageCode == requestedLanguage || template.languageCode == 'both')) {
        return template;
      }
    }
    for (final TemplateDefinition template in templates) {
      if (template.familyId == 'amitar_slides_intro' &&
          template.variant == requestedVariant &&
          template.languageCode == requestedLanguage) {
        return template;
      }
    }
    return null;
  }

  bool _requireNativeTemplateForInsertion() {
    // Elements are first-class document objects, not a feature gated by a
    // template. Blank decks and imported projects use the application palette.
    return true;
  }

  /// Keeps newly inserted objects anchored to the logical start edge of the
  /// active document language. This changes only the initial placement of a
  /// new object; existing slide geometry is never mirrored during export.
  double _defaultInsertionX(double elementWidth, {double margin = 70}) {
    final double maxX = math.max(0.0, document.width - elementWidth).toDouble();
    final double requested = documentIsPersian
        ? document.width - margin - elementWidth
        : margin;
    return requested.clamp(0.0, maxX).toDouble();
  }

  String get _defaultElementDirection => documentIsPersian ? 'rtl' : 'ltr';

  void addTextElement() {
    if (!_canAddElement() || !_requireNativeTemplateForInsertion()) return;
    final TemplateDefinition? template = _activeTemplateForCurrentSlide;
    _checkpoint();
    final String family = documentIsPersian
        ? (template?.fontFamilyFa ?? 'AmitarArabic')
        : (template?.fontFamilyEn ?? 'AmitarSans');
    final SlideElement element = SlideElement(
      id: _newId('text'), type: 'text', x: _defaultInsertionX(780), y: 70, width: 780, height: 120,
      text: documentIsPersian ? 'متن جدید' : 'New text',
      fontFamily: _safeFontFamily(family, documentIsPersian ? 'AmitarArabic' : 'AmitarSans'),
      fontSize: 42, bold: true, fill: '#00000000', textColor: template?.textColor ?? defaultElementTextColor,
      alignment: 'start', direction: _defaultElementDirection, zIndex: 0,
    );
    _insertElementOnCurrentSlide(element);
    _changed();
  }

  void addShapeElement([String shape = 'rectangle']) {
    if (!_canAddElement() || !_requireNativeTemplateForInsertion()) return;
    final TemplateDefinition? template = _activeTemplateForCurrentSlide;
    final String safeShape = _amitarShapeIds.contains(shape) ? shape : 'rectangle';
    final ({String fill, String border, double borderWidth}) appearance = _templateShapeAppearance(
      shapeStyle: template?.shapeStyle ?? 'soft',
      secondary: template?.secondary ?? '#EAF0F8',
      accent: template?.accent ?? defaultElementBorderColor,
      configuredBorderWidth: template?.borderWidth ?? 1.25,
    );
    _checkpoint();
    final SlideElement element = SlideElement(
      id: _newId('shape'), type: 'shape', x: _defaultInsertionX(280), y: 120, width: 280, height: 190,
      shape: safeShape,
      fill: appearance.fill,
      borderColor: appearance.border,
      borderWidth: appearance.borderWidth,
      radius: template?.shapeRadius ?? 18,
      zIndex: 0,
    );
    _insertElementOnCurrentSlide(element);
    _changed();
  }

  void addCardElement([String? style]) {
    if (!_canAddElement() || !_requireNativeTemplateForInsertion()) return;
    final TemplateDefinition? template = _activeTemplateForCurrentSlide;
    final String safeShape = style == null
        ? (template?.cardStyle ?? 'classic')
        : (_amitarCardStyleOptions.any((option) => option.$1 == style)
            ? _normalizeCardStyle(style)
            : (template?.cardStyle ?? 'classic'));
    final String family = documentIsPersian
        ? (template?.fontFamilyFa ?? 'AmitarArabic')
        : (template?.fontFamilyEn ?? 'AmitarSans');
    _checkpoint();
    final SlideElement element = SlideElement(
      id: _newId('card'), type: 'card', shape: safeShape, x: _defaultInsertionX(570), y: 120, width: 570, height: 300,
      text: documentIsPersian ? 'عنوان کارت\nتوضیح کوتاه خود را وارد کنید.' : 'Card title\nAdd a short description.',
      fontFamily: _safeFontFamily(family, documentIsPersian ? 'AmitarArabic' : 'AmitarSans'),
      fontSize: 30, fill: template?.secondary ?? '#EAF0F8', textColor: template?.textColor ?? defaultElementTextColor,
      radius: template?.cardRadius ?? 18,
      borderColor: (template?.dark ?? (themeMode == ThemeMode.dark)) ? '#3A4B66' : '#DCE5F2',
      borderWidth: template?.borderWidth ?? 1.0,
      alignment: 'start', direction: _defaultElementDirection, zIndex: 0,
    );
    _insertElementOnCurrentSlide(element);
    _changed();
  }

  void addSymbolElement() {
    if (!_canAddElement() || !_requireNativeTemplateForInsertion()) return;
    final TemplateDefinition? template = _activeTemplateForCurrentSlide;
    final String family = documentIsPersian
        ? (template?.fontFamilyFa ?? 'AmitarArabic')
        : (template?.fontFamilyEn ?? 'AmitarSans');
    final String glyph = switch (template?.iconStyle ?? 'fluent-regular') {
      'fluent-filled' => '◆',
      'line' => '◇',
      'duotone' => '✧',
      _ => '✦',
    };
    _checkpoint();
    final SlideElement element = SlideElement(
      id: _newId('symbol'), type: 'text', x: _defaultInsertionX(260), y: 70, width: 260, height: 260,
      text: glyph, fontFamily: _safeFontFamily(family, 'AmitarSans'),
      fontSize: 160, bold: true, textColor: template?.accent ?? defaultElementBorderColor, fill: '#00000000',
      alignment: 'center', direction: _defaultElementDirection, zIndex: 0,
    );
    _insertElementOnCurrentSlide(element);
    _changed();
  }

  void addTableElement() {
    if (!_canAddElement() || !_requireNativeTemplateForInsertion()) return;
    final TemplateDefinition? template = _activeTemplateForCurrentSlide;
    final String family = documentIsPersian
        ? (template?.fontFamilyFa ?? 'AmitarArabic')
        : (template?.fontFamilyEn ?? 'AmitarSans');
    _checkpoint();
    final SlideElement element = SlideElement(
      id: _newId('table'), type: 'table', x: _defaultInsertionX(1040), y: 120, width: 1040, height: 360,
      text: documentIsPersian ? 'ستون اول  |  ستون دوم  |  ستون سوم\nداده ۱  |  داده ۲  |  داده ۳\nداده ۴  |  داده ۵  |  داده ۶' : 'Column 1  |  Column 2  |  Column 3\nData 1  |  Data 2  |  Data 3\nData 4  |  Data 5  |  Data 6',
      fontFamily: _safeFontFamily(family, documentIsPersian ? 'AmitarArabic' : 'AmitarSans'),
      fontSize: 25, fill: template?.secondary ?? '#EAF0F8', textColor: template?.textColor ?? defaultElementTextColor,
      radius: template?.shapeRadius ?? 16, borderColor: template?.accent ?? defaultElementBorderColor,
      borderWidth: template?.borderWidth ?? 1.0, alignment: 'center', direction: _defaultElementDirection, zIndex: 0,
    );
    _insertElementOnCurrentSlide(element);
    _changed();
  }

  /// Adds or removes data rows/columns on the selected native table.
  /// Table content is stored as pipe-delimited text so it remains editable in
  /// the inspector, native PPTX table, and standalone HTML export.
  void addTableRow() => _mutateSelectedDelimitedElement('table', (List<List<String>> rows) {
    final int columns = rows.isEmpty ? 2 : rows.map((List<String> row) => row.length).reduce((int a, int b) => a > b ? a : b);
    rows.add(List<String>.filled(columns.clamp(1, 20).toInt(), ''));
  });

  void removeTableRow() => _mutateSelectedDelimitedElement('table', (List<List<String>> rows) {
    if (rows.length > 2) rows.removeLast();
  });

  void addTableColumn() => _mutateSelectedDelimitedElement('table', (List<List<String>> rows) {
    if (rows.isEmpty) rows.add(<String>['', '']);
    if (rows.fold<int>(0, (int current, List<String> row) => row.length > current ? row.length : current) >= 20) return;
    for (final List<String> row in rows) { row.add(''); }
  });

  void removeTableColumn() => _mutateSelectedDelimitedElement('table', (List<List<String>> rows) {
    if (rows.isEmpty || rows.first.length <= 1) return;
    for (final List<String> row in rows) { if (row.isNotEmpty) row.removeLast(); }
  });

  /// Chart data keeps a header row and at least one data point.
  void addChartDataPoint() => _mutateSelectedDelimitedElement('chart', (List<List<String>> rows) {
    if (rows.length >= 25) return;
    final int count = math.max(0, rows.length - 1);
    final String label = documentIsPersian ? 'دستهٔ ${count + 1}' : 'Category ${count + 1}';
    rows.add(<String>[label, documentIsPersian ? _localizeDigits('1', true) : '1']);
  });

  void removeChartDataPoint() => _mutateSelectedDelimitedElement('chart', (List<List<String>> rows) {
    if (rows.length > 2) rows.removeLast();
  });

  void replaceSelectedDelimitedData(String rawText) {
    final SlideElement? selected = selectedElement;
    if (selected == null || selected.locked ||
        (selected.type != 'table' && selected.type != 'chart')) {
      return;
    }
    String normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (!normalized.contains('|') && normalized.contains('\t')) {
      normalized = normalized.replaceAll('\t', ' | ');
    }
    final List<String> lines = normalized.split('\n');
    if (lines.length > 26 || normalized.length > 16000) {
      lastMessage = localeCode == 'fa'
          ? 'داده بیش از حد مجاز است؛ حداکثر ۲۵ ردیف داده و ۱۶۰۰۰ نویسه مجاز است.'
          : 'The data is too large. Maximum: 25 data rows and 16,000 characters.';
      _changed(persist: false);
      return;
    }
    final int maxColumns = selected.type == 'table' ? 20 : 2;
    final List<List<String>> rows = <List<String>>[];
    for (final String line in lines) {
      if (line.trim().isEmpty) continue;
      final List<String> cells = line.split('|').map((String cell) => cell.trim()).take(maxColumns).toList(growable: true);
      if (cells.isNotEmpty) rows.add(cells);
    }
    if (rows.isEmpty) {
      lastMessage = localeCode == 'fa' ? 'حداقل یک ردیف داده لازم است.' : 'At least one data row is required.';
      _changed(persist: false);
      return;
    }
    final int columnCount = rows.fold<int>(1, (int current, List<String> row) => math.max(current, row.length)).clamp(1, maxColumns).toInt();
    for (final List<String> row in rows) {
      while (row.length < columnCount) { row.add(''); }
      if (row.length > columnCount) row.removeRange(columnCount, row.length);
    }
    final String output = rows.map((List<String> row) => row.join(' | ')).join('\n');
    updateElement(selected.id, (SlideElement element) => element.copyWith(text: output), recordHistory: true);
    lastMessage = localeCode == 'fa' ? 'داده‌های عنصر به‌روزرسانی شد.' : 'Element data updated.';
    _changed();
  }

  void _mutateSelectedDelimitedElement(
    String expectedType,
    void Function(List<List<String>> rows) mutation,
  ) {
    final SlideElement? selected = selectedElement;
    if (selected == null || selected.locked || selected.type != expectedType) return;
    final List<List<String>> rows = selected.text
        .replaceAll('\r', '')
        .split('\n')
        .where((String row) => row.trim().isNotEmpty)
        .map((String row) => row.split('|').map((String cell) => cell.trim()).toList())
        .toList(growable: true);
    if (rows.isEmpty) {
      rows.add(expectedType == 'table'
          ? <String>['Column 1', 'Column 2']
          : <String>[documentIsPersian ? 'دسته' : 'Category', documentIsPersian ? 'مقدار' : 'Value']);
    }
    mutation(rows);
    final int maxColumns = expectedType == 'table' ? 20 : 2;
    final int columnCount = rows.fold<int>(1, (int current, List<String> row) => row.length > current ? row.length : current).clamp(1, maxColumns).toInt();
    for (final List<String> row in rows) {
      while (row.length < columnCount) { row.add(''); }
      if (row.length > columnCount) row.removeRange(columnCount, row.length);
    }
    final String updated = rows.map((List<String> row) => row.join(' | ')).join('\n');
    updateElement(selected.id, (SlideElement element) => element.copyWith(text: updated), recordHistory: true);
  }

  void addChartElement([String chartType = 'column']) {
    if (!_canAddElement() || !_requireNativeTemplateForInsertion()) return;
    const Set<String> supported = <String>{'column', 'bar', 'line'};
    final String safeType = supported.contains(chartType) ? chartType : 'column';
    final TemplateDefinition? template = _activeTemplateForCurrentSlide;
    final String family = documentIsPersian
        ? (template?.fontFamilyFa ?? 'AmitarArabic')
        : (template?.fontFamilyEn ?? 'AmitarSans');
    final List<String> labels = documentIsPersian
        ? <String>['گروه نخست', 'گروه دوم', 'گروه سوم', 'گروه چهارم']
        : <String>['Group A', 'Group B', 'Group C', 'Group D'];
    const List<int> values = <int>[72, 56, 88, 64];
    final String data = <String>[
      '${documentIsPersian ? 'دسته' : 'Category'} | ${documentIsPersian ? 'مقدار' : 'Value'}',
      for (int i = 0; i < labels.length; i++) '${labels[i]} | ${_localizeDigits(values[i].toString(), documentIsPersian)}',
    ].join('\n');
    _checkpoint();
    final SlideElement element = SlideElement(
      id: _newId('chart'), type: 'chart', shape: safeType,
      x: _defaultInsertionX(1060), y: 170, width: 1060, height: 480,
      text: data,
      fontFamily: _safeFontFamily(family, documentIsPersian ? 'AmitarArabic' : 'AmitarSans'),
      fontSize: 24, fill: template?.secondary ?? '#EAF0F8', textColor: template?.textColor ?? defaultElementTextColor,
      borderColor: template?.accent ?? defaultElementBorderColor, borderWidth: template?.borderWidth ?? 1.0,
      radius: template?.shapeRadius ?? 16, alignment: 'center',
      direction: _defaultElementDirection, zIndex: 0,
    );
    _insertElementOnCurrentSlide(element);
    lastMessage = localeCode == 'fa'
        ? 'نمودار قابل ویرایش افزوده شد؛ داده‌ها را در پنل محتوا با قالب «برچسب | مقدار» تغییر دهید.'
        : 'An editable chart was added. Edit its data in the Content panel using “Label | Value” rows.';
    _changed();
  }

  Future<void> insertImage() async {
    try {
      final String originatingSlideId = currentSlide.id;
      final String? originatingElementId = selectedElementId;
      final SlideElement? initiallySelected = selectedElement;
      if (initiallySelected?.type == 'image' && initiallySelected!.locked) {
        lastMessage = localeCode == 'fa' ? 'ابتدا قفل تصویر را باز کنید.' : 'Unlock the image before replacing it.';
        _changed(persist: false);
        return;
      }
      if (initiallySelected?.type != 'image' && !_canAddElement()) return;
      // Keep the platform file-picker plugin behind the deferred I/O library.
      // This avoids loading its platform adapters while the editor is starting.
      
      final PickedImageData? file = await ProjectFileService().pickImage(
        maxBytes: 25 * 1024 * 1024,
      );
      if (file == null) return;
      if (currentSlide.id != originatingSlideId || selectedElementId != originatingElementId) {
        lastMessage = localeCode == 'fa'
            ? 'اسلاید یا عنصر انتخاب‌شده تغییر کرد؛ برای جلوگیری از درج در محل اشتباه، عملیات لغو شد.'
            : 'The active slide or selection changed. The image import was cancelled to avoid inserting it in the wrong place.';
        _changed(persist: false);
        return;
      }
      final Uint8List bytes = file.bytes;
      if (bytes.isEmpty) throw StateError('Image bytes are unavailable.');
      // Decode before committing the edit, so corrupt or unsupported image files
      // do not leave a broken element in the presentation.
      final ui.Codec validationCodec = await ui.instantiateImageCodec(bytes, targetWidth: 4096, targetHeight: 4096);
      try {
        final ui.FrameInfo validationFrame = await validationCodec.getNextFrame();
        validationFrame.image.dispose();
      } finally {
        validationCodec.dispose();
      }
      if (currentSlide.id != originatingSlideId || selectedElementId != originatingElementId) {
        lastMessage = localeCode == 'fa'
            ? 'اسلاید یا عنصر انتخاب‌شده هنگام بارگذاری تغییر کرد؛ عملیات لغو شد.'
            : 'The active slide or selection changed while the image was loading. The import was cancelled.';
        _changed(persist: false);
        return;
      }
      final String encoded = base64Encode(bytes);
      final String mime = _mimeForExtension(file.extension);
      final SlideElement? selected = selectedElement;
      final int previousPayloadLength = selected?.imageData.length ?? 0;
      final int currentPayloadLength = document.slides.fold<int>(0, (int total, SlideModel slide) => total + slide.elements.fold<int>(0, (int slideTotal, SlideElement element) => slideTotal + element.imageData.length));
      if (currentPayloadLength - previousPayloadLength + encoded.length > _maxEmbeddedImagePayload) {
        throw StateError(localeCode == 'fa'
            ? 'مجموع تصاویر ارائه نباید از ۴۸ مگابایت دادهٔ جاسازی‌شده بیشتر شود.'
            : 'The total embedded image payload in a presentation cannot exceed 48 MB.');
      }
      if (selected?.locked == true) {
        lastMessage = localeCode == 'fa' ? 'عنصر انتخاب‌شده قفل است.' : 'The selected element is locked.';
        _changed(persist: false);
        return;
      }
      final TemplateDefinition? activeTemplate = _activeTemplateForCurrentSlide;
      _checkpoint();
      if (selected != null && selected.type == 'image') {
        updateElement(selected.id, (SlideElement current) => current.copyWith(imageData: encoded, imageMime: mime), recordHistory: false);
        selectedElementId = selected.id;
      } else {
        final SlideElement element = SlideElement(
          id: _newId('image'), type: 'image', x: _defaultInsertionX(600, margin: 310), y: 170, width: 600, height: 390,
          imageData: encoded, imageMime: mime, fill: '#00000000', radius: activeTemplate?.shapeRadius ?? 16,
          imageFit: 'cover', zIndex: 0,
        );
        _insertElementOnCurrentSlide(element);
      }
      lastMessage = localeCode == 'fa' ? (selected?.type == 'image' ? 'تصویر جایگزین شد.' : 'تصویر افزوده شد.') : (selected?.type == 'image' ? 'Image replaced.' : 'Image inserted.');
      _changed();
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'افزودن تصویر ناموفق بود' : 'Image import failed'}: $error';
      _changed(persist: false);
    }
  }

  void updateElement(String id, SlideElement Function(SlideElement element) transform, {bool recordHistory = false, bool allowLocked = false}) {
    final int index = currentSlide.elements.indexWhere((SlideElement e) => e.id == id);
    if (index < 0 || (!allowLocked && currentSlide.elements[index].locked)) return;
    if (recordHistory) _checkpoint();
    currentSlide.elements[index] = transform(currentSlide.elements[index]);
    _changed();
  }

  void updateSelected(SlideElement Function(SlideElement element) transform, {bool recordHistory = true}) {
    final SlideElement? element = selectedElement;
    if (element == null) return;
    updateElement(element.id, transform, recordHistory: recordHistory);
  }

  void moveElement(String id, double dx, double dy) {
    if (!dx.isFinite || !dy.isFinite) return;
    SlideElement? target;
    for (final SlideElement element in currentSlide.elements) {
      if (element.id == id) { target = element; break; }
    }
    if (target == null || target.locked) return;
    updateElement(id, (SlideElement e) {
      double nextX = (e.x + dx).clamp(0, (document.width - e.width).clamp(0, document.width)).toDouble();
      double nextY = (e.y + dy).clamp(0, (document.height - e.height).clamp(0, document.height)).toDouble();
      if (snapToGrid) {
        nextX = (nextX / gridSize).round() * gridSize.toDouble();
        nextY = (nextY / gridSize).round() * gridSize.toDouble();
        nextX = nextX.clamp(0, (document.width - e.width).clamp(0, document.width)).toDouble();
        nextY = nextY.clamp(0, (document.height - e.height).clamp(0, document.height)).toDouble();
      }
      return e.copyWith(x: nextX, y: nextY);
    });
  }

  void resizeElement(String id, double dw, double dh) {
    if (!dw.isFinite || !dh.isFinite) return;
    SlideElement? target;
    for (final SlideElement element in currentSlide.elements) {
      if (element.id == id) { target = element; break; }
    }
    if (target == null || target.locked) return;
    updateElement(id, (SlideElement e) => e.copyWith(
      width: (e.width + dw).clamp(36, (document.width - e.x).clamp(36, document.width)).toDouble(),
      height: (e.height + dh).clamp(28, (document.height - e.y).clamp(28, document.height)).toDouble(),
    ));
  }

  void resizeSelectedElementBy(double deltaWidth, double deltaHeight) {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked ||
        !deltaWidth.isFinite || !deltaHeight.isFinite) {
      return;
    }
    _checkpoint();
    resizeElement(element.id, deltaWidth, deltaHeight);
  }

  void removeSelected() {
    if (selectedElementId == null || (selectedElement?.locked ?? false)) return;
    _checkpoint();
    currentSlide.elements.removeWhere((SlideElement e) => e.id == selectedElementId);
    selectedElementId = null;
    _changed();
  }

  void bringSelectedForward([int step = 1]) {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked) return;
    _checkpoint();
    updateElement(element.id, (SlideElement e) => e.copyWith(zIndex: e.zIndex + step, isBackgroundLayer: false));
  }

  void sendSelectedBackward() {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked) return;
    _checkpoint();
    updateElement(element.id, (SlideElement e) => e.copyWith(zIndex: e.zIndex - 1));
  }

  void bringSelectedToFront() {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked) return;
    final int highest = currentSlide.elements.fold<int>(0, (int value, SlideElement item) => value > item.zIndex ? value : item.zIndex);
    _checkpoint();
    updateElement(element.id, (SlideElement e) => e.copyWith(zIndex: highest + 1, isBackgroundLayer: false));
  }

  void sendSelectedToBack() {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked) return;
    final int lowest = currentSlide.elements.fold<int>(0, (int value, SlideElement item) => value < item.zIndex ? value : item.zIndex);
    _checkpoint();
    updateElement(element.id, (SlideElement e) => e.copyWith(zIndex: lowest - 1));
  }

  void duplicateSelected() {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked || !_canAddElement()) return;
    _checkpoint();
    final SlideElement copy = element.copyWith(
      id: _newId('element-copy'),
      x: (element.x + 24).clamp(0, math.max(0, document.width - element.width)).toDouble(),
      y: (element.y + 24).clamp(0, math.max(0, document.height - element.height)).toDouble(),
      locked: false,
      visible: true,
    );
    _insertElementOnCurrentSlide(copy, centerOnSlide: false);
    _changed();
  }

  void toggleSelectedLock() {
    final SlideElement? element = selectedElement;
    if (element == null) return;
    _checkpoint();
    updateElement(element.id, (SlideElement e) => e.copyWith(locked: !e.locked), allowLocked: true);
    lastMessage = localeCode == 'fa'
        ? (element.locked ? 'قفل عنصر باز شد.' : 'عنصر قفل شد.')
        : (element.locked ? 'Element unlocked.' : 'Element locked.');
    _changed(persist: false);
  }

  void alignSelected(String alignment) {
    final SlideElement? element = selectedElement;
    if (element == null || element.locked) return;
    if (!const <String>{'left', 'center', 'right', 'top', 'middle', 'bottom'}.contains(alignment)) return;
    _checkpoint();
    double? x;
    double? y;
    if (alignment == 'left') x = 30;
    if (alignment == 'center') x = (document.width - element.width) / 2;
    if (alignment == 'right') x = math.max(0.0, document.width - element.width - 30).toDouble();
    if (alignment == 'top') y = 30;
    if (alignment == 'middle') y = (document.height - element.height) / 2;
    if (alignment == 'bottom') y = math.max(0.0, document.height - element.height - 30).toDouble();
    updateElement(element.id, (SlideElement e) => e.copyWith(x: x, y: y));
  }

  void setCurrentBackground(String color) {
    final SlideModel slide = currentSlide;
    final String safeColor = _safeColorValue(color, slide.background);
    bool isFullBleedTemplateBackplate(SlideElement element) {
      final bool isTemplateBackgroundLayer =
          element.id.contains('-native-layout-slide-background-layer-');
      final bool isOpaqueSolidWash =
          element.id.endsWith('-native-layout-slide-wash') &&
          element.opacity >= .98 &&
          element.fill != '#00000000' &&
          element.fillGradient.isEmpty;
      if (!element.isBackgroundLayer ||
          (!isTemplateBackgroundLayer && !isOpaqueSolidWash) ||
          !element.x.isFinite || !element.y.isFinite ||
          !element.width.isFinite || !element.height.isFinite) {
        return false;
      }
      const double tolerance = 1.0;
      return element.x <= tolerance && element.y <= tolerance &&
          element.x + element.width >= document.width - tolerance &&
          element.y + element.height >= document.height - tolerance;
    }
    final bool hasCoveringTemplateLayer = slide.elements.any(isFullBleedTemplateBackplate);
    final bool hasImageBackdrop = slide.backgroundImageData.isNotEmpty;
    if (safeColor == slide.background && !hasCoveringTemplateLayer && !hasImageBackdrop) return;
    _checkpoint();
    slide.background = safeColor;
    // An explicit slide-colour choice is a solid backplate override. Replace
    // full-canvas template background layers and opaque full-canvas washes that
    // would otherwise completely hide the slide colour. Grid patterns, orbs,
    // rules and partial-size decoration remain independent editable objects.
    for (int index = 0; index < slide.elements.length; index++) {
      final SlideElement element = slide.elements[index];
      if (isFullBleedTemplateBackplate(element)) {
        slide.elements[index] = element.copyWith(fill: safeColor, fillGradient: '');
      }
    }
    // A solid fill intentionally replaces an inserted full-slide background
    // image; undo restores the original image and all native vector layers.
    if (hasImageBackdrop) slide.backgroundImageData = '';
    _changed();
  }

  void setCurrentSlideBorderColor(String color) {
    final String safeColor = _safeColorValue(color, currentSlide.canvasBorderColor);
    if (safeColor == currentSlide.canvasBorderColor) return;
    _checkpoint();
    currentSlide.canvasBorderColor = safeColor;
    if (currentSlide.canvasBorderWidth <= 0 && safeColor != '#00000000') {
      currentSlide.canvasBorderWidth = 2;
    }
    _changed();
  }

  void setCurrentSlideBorderWidth(double width, {bool recordHistory = true}) {
    if (!width.isFinite) return;
    final double safeWidth = width.clamp(0.0, 80.0).toDouble();
    if ((safeWidth - currentSlide.canvasBorderWidth).abs() < .001) return;
    if (recordHistory) {
      _checkpoint();
    }
    currentSlide.canvasBorderWidth = safeWidth;
    if (safeWidth <= 0) {
      currentSlide.canvasBorderColor = '#00000000';
    } else if (currentSlide.canvasBorderColor == '#00000000') {
      currentSlide.canvasBorderColor = '#52647A';
    }
    _changed();
  }

  void setCurrentSlideRadius(double radius, {bool recordHistory = true}) {
    if (!radius.isFinite) return;
    final double safeRadius = radius.clamp(0.0, 200.0).toDouble();
    if ((safeRadius - currentSlide.canvasRadius).abs() < .001) return;
    if (recordHistory) _checkpoint();
    currentSlide.canvasRadius = safeRadius;
    _changed();
  }

  List<String> auditPresentation({String? scope}) {
    final List<String> findings = <String>[];
    final bool fa = localeCode == 'fa';
    final bool all = scope == null || scope == 'all';
    final bool inspectImages = all || scope == 'images';
    final bool inspectContent = all || scope == 'content';
    final bool inspectLayout = all || scope == 'layout';
    final List<SlideModel> slides = document.slides;
    if (all && slides.isEmpty) findings.add(fa ? 'سند هیچ اسلایدی ندارد.' : 'The presentation contains no slides.');
    int visibleSlideCount = 0;
    for (int slideIndex = 0; slideIndex < slides.length; slideIndex++) {
      final SlideModel slide = slides[slideIndex];
      if (slide.hidden) continue;
      visibleSlideCount++;
      final String slideLabel = fa ? 'اسلاید ${slideIndex + 1}' : 'Slide ${slideIndex + 1}';
      final List<SlideElement> visible = slide.elements.where((SlideElement e) => e.visible).toList();
      if (all && visible.isEmpty) findings.add(fa ? '$slideLabel هیچ عنصر قابل مشاهده‌ای ندارد.' : '$slideLabel has no visible elements.');
      for (final SlideElement element in visible) {
        final String normalizedText = element.text.trim().replaceAll(RegExp(r'\s+'), ' ');
        final String label = normalizedText.isEmpty ? element.type : normalizedText.substring(0, math.min(36, normalizedText.length).toInt());
        final bool image = element.type == 'image';
        final bool textLike = element.type == 'text' || element.type == 'card';
        if (inspectLayout && ![element.x, element.y, element.width, element.height].every((double n) => n.isFinite)) {
          findings.add(fa ? '$slideLabel: موقعیت یا اندازهٔ «$label» معتبر نیست.' : '$slideLabel: “$label” has non-finite geometry.');
        } else if (inspectLayout && (element.width <= 0 || element.height <= 0)) {
          findings.add(fa ? '$slideLabel: اندازهٔ «$label» صفر یا منفی است.' : '$slideLabel: “$label” has a zero or negative size.');
        } else if (inspectLayout && (element.x < 0 || element.y < 0 || element.x + element.width > document.width + 1 || element.y + element.height > document.height + 1)) {
          findings.add(fa ? '$slideLabel: «$label» از محدودهٔ بوم بیرون زده است.' : '$slideLabel: “$label” extends beyond the slide canvas.');
        }
        if (inspectContent && textLike && element.text.trim().isEmpty) {
          findings.add(fa ? '$slideLabel: یک کادر متن یا کارت خالی است.' : '$slideLabel contains an empty text box or card.');
        }
        if (inspectImages && image && element.imageData.isEmpty) {
          findings.add(fa ? '$slideLabel: دادهٔ تصویر «$label» خالی است.' : '$slideLabel: image “$label” has no embedded image data.');
        }
        if (inspectContent && textLike && element.fontSize < 12) {
          findings.add(fa ? '$slideLabel: اندازهٔ قلم «$label» کمتر از ۱۲ است.' : '$slideLabel: “$label” uses a font size below 12.');
        }
        if (findings.length >= 40) break;
      }
      if (findings.length >= 40) break;
    }
    if (all && visibleSlideCount == 0) findings.add(fa ? 'همهٔ اسلایدها پنهان هستند؛ در نمایش و خروجی چیزی دیده نمی‌شود.' : 'All slides are hidden; presentation and exports would have no visible slides.');
    if (inspectLayout && (document.width <= 0 || document.height <= 0 || !document.width.isFinite || !document.height.isFinite)) {
      findings.add(fa ? 'ابعاد سند معتبر نیست.' : 'The presentation dimensions are invalid.');
    }
    if (findings.length >= 40) findings.add(fa ? 'موارد بیشتر نمایش داده نشدند؛ گزارش محدود به ۴۰ مورد است.' : 'Additional findings were omitted; the report is limited to 40 items.');
    return findings;
  }

  void setCurrentTransition(String transition) {
    const Set<String> allowed = <String>{'none', 'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal', 'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide', 'drop', 'swirl', 'curtain', 'checker'};
    if (!allowed.contains(transition)) return;
    _checkpoint();
    currentSlide.transition = transition;
    _changed();
  }

  void setCurrentTransitionDuration(double seconds) {
    if (!seconds.isFinite) return;
    _checkpoint();
    currentSlide.transitionDuration = seconds.clamp(.1, 5).toDouble();
    _changed();
  }

  void setSelectedAnimation(String animation) {
    const Set<String> allowed = <String>{'none', 'fade', 'slide', 'pulse', 'rotate', 'bounce', 'zoom', 'blur', 'drop', 'wipe', 'glow', 'float', 'elastic', 'typewriter', 'swing', 'flip', 'pop', 'stretch', 'reveal', 'drift', 'wave'};
    if (!allowed.contains(animation)) return;
    updateSelected((SlideElement e) => e.copyWith(animation: animation), recordHistory: true);
  }

  void setSelectedAnimationDuration(double seconds) {
    updateSelected((SlideElement e) => e.copyWith(animationDuration: seconds), recordHistory: true);
  }

  Future<void> applyTemplate(TemplateDefinition template) async {
    await _ensureTemplateOutlinesLoaded();
    final TemplateDefinition? original = _resolveNativeTemplate(template);
    if (original == null) {
      lastMessage = localeCode == 'fa'
          ? 'فقط قالب‌های اصلی همراه برنامه قابل اعمال هستند.'
          : 'Only native templates bundled with the app can be applied.';
      _notifySafely();
      return;
    }
    final List<TemplateSlideOutline>? familyOutline = templateOutlines[original.familyId];
    if (familyOutline == null || familyOutline.isEmpty || familyOutline.length != original.measuredLayouts.length) {
      lastMessage = localeCode == 'fa'
          ? 'منبع اصلی این قالب کامل نیست و اعمال آن انجام نشد.'
          : 'The built-in family definition for this template is incomplete; it was not applied.';
      _notifySafely();
      return;
    }
    _checkpoint();
    final int outlineIndex = selectedSlideIndex.clamp(0, familyOutline.length - 1).toInt();
    final SlideModel sourceSlide = currentSlide;
    final SlideModel replacement = original.createSlideFromOutlines(
      sourceSlide.id,
      outlineIndex,
      isPersian: documentIsPersian,
      outline: familyOutline[outlineIndex],
    );
    _projectSlideGeometry(
      replacement,
      sourceWidth: 1600,
      sourceHeight: 900,
      targetWidth: document.width,
      targetHeight: document.height,
    );
    replacement.title = sourceSlide.title;
    // Slide-frame styling belongs to the edited document, not to the applied
    // layout. Replacing a slide's template must not silently erase its border.
    replacement.canvasRadius = sourceSlide.canvasRadius;
    replacement.canvasShadow = sourceSlide.canvasShadow;
    replacement.canvasBorderColor = sourceSlide.canvasBorderColor;
    replacement.canvasBorderWidth = sourceSlide.canvasBorderWidth;
    document.slides[selectedSlideIndex] = replacement;
    selectedElementId = null;
    final Object? requestedPalette = original.designTokens['paletteId'];
    document.paletteId = requestedPalette is String && availablePalettes.contains(requestedPalette)
        ? requestedPalette
        : 'aurora';
    _changed();
  }

  Future<void> applyTemplateDeck(TemplateDefinition template, {required bool isPersian}) async {
    await _ensureTemplateOutlinesLoaded();
    final TemplateDefinition? original = _resolveNativeTemplate(template);
    if (original == null) {
      lastMessage = localeCode == 'fa'
          ? 'فقط قالب‌های اصلی همراه برنامه قابل اعمال هستند؛ ارائهٔ فعلی تغییری نکرد.'
          : 'Only native templates bundled with the app can be applied; the current presentation was not changed.';
      _notifySafely();
      return;
    }
    final bool deckIsPersian = original.resolvePersian(isPersian);
    final String deckId = _newId('deck');
    final double targetWidth = document.width.isFinite && document.width > 0
        ? document.width
        : 1600.0;
    final double targetHeight = document.height.isFinite && document.height > 0
        ? document.height
        : 900.0;
    final List<TemplateSlideOutline> outline = _outlinesForTemplate(original);
    late final PresentationDocument newDocument;
    try {
      newDocument = original.createDeck(
        deckId,
        isPersian: deckIsPersian,
        outline: outline,
      );
    } catch (error, stackTrace) {
      lastErrorDetails = 'Template ${original.id} used the editable fallback composer: $error\n$stackTrace';
      newDocument = _createSafeNativeDeck(
        original, outline, isPersian: deckIsPersian, deckId: deckId,
      );
    }
    for (final SlideModel slide in newDocument.slides) {
      _projectSlideGeometry(
        slide,
        sourceWidth: 1600,
        sourceHeight: 900,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
    }
    newDocument.width = targetWidth;
    newDocument.height = targetHeight;
    _checkpoint();
    document = newDocument;
    document.sourceTemplateId = original.id;
    document.templateSessionUncommitted = true;
    await _discardAutosaveRecovery();
    selectedSlideIndex = 0;
    selectedElementId = null;
    final Object? requestedPalette = original.designTokens['paletteId'];
    document.paletteId = requestedPalette is String && availablePalettes.contains(requestedPalette)
        ? requestedPalette
        : 'aurora';
    lastMessage = deckIsPersian
        ? 'ارائهٔ ${_localizeDigits(outline.length.toString(), true)} اسلایدی فارسی از قالب «${original.nameFa}» ساخته شد.'
        : 'A ${outline.length}-slide presentation was created from “${original.nameEn}”.';
    _changed();
  }

  List<TemplateSlideOutline> _outlinesForTemplate(TemplateDefinition template) {
    final List<TemplateSlideOutline>? authored = templateOutlines[template.familyId];
    if (authored != null && authored.length == native_templates.nativeFamilySlideCount) {
      return authored;
    }
    // The preview and apply paths remain usable even if an outline is missing
    // from a damaged generated registry. Keep each fallback family-specific.
    return List<TemplateSlideOutline>.generate(
      native_templates.nativeFamilySlideCount,
      (int index) => _fallbackNativeOutline(
        template.familyId, template.nameFa, template.nameEn, index, null,
      ),
      growable: false,
    );
  }

  SlideModel createTemplatePreview(TemplateDefinition template, {required bool isPersian}) {
    final TemplateDefinition? original = _resolveNativeTemplate(template);
    if (original == null) {
      throw StateError('Only native templates bundled with the app can be previewed.');
    }
    final List<TemplateSlideOutline> outline = _outlinesForTemplate(original);
    try {
      return original.createSlideFromOutlines(
        'gallery-${original.id}', 0,
        isPersian: isPersian,
        outline: outline.first,
      );
    } catch (_) {
      final PresentationDocument fallback = _createSafeNativeDeck(
        original, outline, isPersian: isPersian, deckId: 'gallery-${original.id}',
      );
      return fallback.slides.first;
    }
  }

  Future<bool> _persistSavedTemplates(List<SavedTemplate> values) async {
    final String raw = jsonEncode(values.map((SavedTemplate item) => item.toJson()).toList());
    
    final String encoded = HistoryCompressionService.encodeStringGzipBase64(raw, level: 6);
    if (encoded.length > _savedTemplateStorageLimitBytes) return false;
    try {
      await _preferences.setString('amitar.savedTemplates.gzip', encoded);
      await _preferences.remove('amitar.savedTemplates');
      return true;
    } catch (_) {
      _showStorageWarning();
      return false;
    }
  }

  Future<void> saveCurrentAsTemplate(String requestedName) async {
    final String name = _boundedString(requestedName, '', 100).trim();
    if (name.isEmpty) {
      lastMessage = localeCode == 'fa' ? 'نام قالب را وارد کنید.' : 'Enter a template name.';
      _changed(persist: false);
      return;
    }
    if (savedTemplates.length >= _savedTemplateLimit) {
      lastMessage = localeCode == 'fa'
          ? 'کتابخانهٔ محلی حداکثر $_savedTemplateLimit قالب نگه می‌دارد؛ ابتدا یک قالب را حذف کنید.'
          : 'The local library stores up to $_savedTemplateLimit templates. Delete one before adding another.';
      _changed(persist: false);
      return;
    }
    final SavedTemplate template = SavedTemplate(
      id: _newId('saved-template'),
      name: name,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      document: jsonDecode(jsonEncode(document.toJson())) as Map<String, Object?>,
    );
    final List<SavedTemplate> updated = <SavedTemplate>[...savedTemplates, template];
    final bool persisted = await _persistSavedTemplates(updated);
    if (persisted) {
      savedTemplates = updated;
      lastMessage = localeCode == 'fa' ? '«$name» به کتابخانهٔ قالب‌های شخصی اضافه شد؛ قالب اصلی و نشست ویرایش فعلی مستقل باقی ماندند.' : '“$name” was added as a separate personal template; the built-in source and current editing session remain independent.';
    } else {
      try {
        
        final Uri? path = await ProjectFileService().saveTemplatePackage(template);
        if (path != null) {
          lastMessage = localeCode == 'fa'
              ? 'فایل کامل قالب با پسوند AMTemplate ذخیره شد؛ فضای کتابخانهٔ داخلی کافی نبود.'
              : 'The complete AMTemplate package was exported because local library storage is full.';
        } else {
          lastMessage = localeCode == 'fa'
              ? 'فضای کتابخانهٔ محلی کافی نبود و ذخیرهٔ فایل نیز لغو شد؛ هیچ قالبی از دست نرفت.'
              : 'The local template library was full and file export was cancelled; no existing template was changed.';
        }
      } catch (error) {
        lastMessage = '${localeCode == 'fa' ? 'ذخیرهٔ قالب ناموفق بود' : 'Template save failed'}: $error';
      }
    }
    // Saving a template stores an independent copy. The edited presentation
    // remains temporary until the user explicitly saves an .amslides project.
    _changed(persist: false);
  }

  Future<void> importTemplatePackage() async {
    try {
      
      final SavedTemplate? imported = await ProjectFileService().openTemplatePackage();
      if (imported == null) return;
      if (savedTemplates.length >= _savedTemplateLimit) {
        throw const FormatException('The local template library is full. Remove a template and try again.');
      }
      final List<SavedTemplate> updated = <SavedTemplate>[...savedTemplates, imported];
      final bool persisted = await _persistSavedTemplates(updated);
      savedTemplates = updated;
      lastMessage = persisted
          ? (localeCode == 'fa' ? 'قالب وارد کتابخانه و ذخیرهٔ محلی شد.' : 'Template imported and saved to the local library.')
          : (localeCode == 'fa' ? 'قالب برای این نشست وارد شد، اما فضای ذخیره‌سازی محلی کافی نیست؛ فایل AMTemplate را نگه دارید.' : 'Template imported for this session, but local storage is full; keep the AMTemplate file.');
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'واردکردن قالب ناموفق بود' : 'Template import failed'}: $error';
    }
    _changed(persist: false);
  }

  Future<void> exportSavedTemplate(SavedTemplate template) async {
    try {
      
      final Uri? path = await ProjectFileService().saveTemplatePackage(template);
      lastMessage = path != null
          ? (localeCode == 'fa' ? 'فایل قالب صادر شد.' : 'Template package exported.')
          : (localeCode == 'fa' ? 'صدور فایل قالب لغو شد.' : 'Template export was cancelled.');
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'صدور قالب ناموفق بود' : 'Template export failed'}: $error';
    }
    _changed(persist: false);
  }

  Future<void> applySavedTemplate(SavedTemplate template) async {
    try {
      final PresentationDocument restored = PresentationDocument.fromJson(template.document);
      _checkpoint();
      document = restored;
      document.sourceTemplateId = template.id;
      document.templateSessionUncommitted = true;
      await _discardAutosaveRecovery();
      selectedSlideIndex = 0;
      selectedElementId = null;
      document.locale = restored.locale;
      lastMessage = localeCode == 'fa' ? 'قالب «${template.name}» اعمال شد.' : 'Template “${template.name}” applied.';
      _changed();
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'اعمال قالب ناموفق بود' : 'Could not apply template'}: $error';
      _changed(persist: false);
    }
  }

  Future<void> deleteSavedTemplate(String id) async {
    final List<SavedTemplate> updated = savedTemplates.where((SavedTemplate item) => item.id != id).toList();
    if (updated.length == savedTemplates.length) return;
    try {
      final bool persisted = await _persistSavedTemplates(updated);
      savedTemplates = updated;
      lastMessage = localeCode == 'fa'
          ? (persisted ? 'قالب از کتابخانه حذف شد.' : 'قالب از نشست جاری حذف شد؛ ذخیره‌سازی محلی در دسترس نبود.')
          : (persisted ? 'Template removed from the library.' : 'Template removed from this session; local storage is unavailable.');
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'حذف قالب ناموفق بود' : 'Template removal failed'}: $error';
    }
    _changed(persist: false);
  }

  Future<void> applyNextTemplate() async {
    final List<TemplateDefinition> compatible = templates.where((TemplateDefinition item) =>
      item.languageCode == document.locale || item.languageCode == 'both').toList(growable: false);
    if (compatible.isEmpty) return;
    final int current = compatible.indexWhere((TemplateDefinition item) => item.id == currentSlide.templateId);
    final int nextIndex = current < 0 ? 0 : (current + 1) % compatible.length;
    await applyTemplateDeck(compatible[nextIndex], isPersian: documentIsPersian);
  }

  /// Projects editable element geometry from one slide size into another.
  ///
  /// X and Y are scaled independently. In this application the 16:9 and 4:3
  /// presets share a 900px height, so width changes by 0.75 or 4/3 while the
  /// vertical geometry and font sizes remain unchanged. This mapping is the
  /// exact inverse in the normal case; toggling 16:9 ⇄ 4:3 cannot progressively
  /// shrink objects or create blank margins inside the actual slide.
  void _projectSlideGeometry(
    SlideModel slide, {
    required double sourceWidth,
    required double sourceHeight,
    required double targetWidth,
    required double targetHeight,
  }) {
    if (!sourceWidth.isFinite || !sourceHeight.isFinite ||
        !targetWidth.isFinite || !targetHeight.isFinite ||
        sourceWidth <= 0 || sourceHeight <= 0 ||
        targetWidth <= 0 || targetHeight <= 0) {
      return;
    }
    final double scaleX = targetWidth / sourceWidth;
    final double scaleY = targetHeight / sourceHeight;
    if ((scaleX - 1).abs() < 1e-12 && (scaleY - 1).abs() < 1e-12) {
      return;
    }

    for (int index = 0; index < slide.elements.length; index++) {
      final SlideElement element = slide.elements[index];
      final double sourceElementWidth = element.width.isFinite
          ? element.width.abs().clamp(1.0, sourceWidth).toDouble()
          : math.min(280.0, sourceWidth).toDouble();
      final double sourceElementHeight = element.height.isFinite
          ? element.height.abs().clamp(1.0, sourceHeight).toDouble()
          : math.min(190.0, sourceHeight).toDouble();
      final double sourceX = element.x.isFinite ? element.x : 0.0;
      final double sourceY = element.y.isFinite ? element.y : 0.0;

      double width = (sourceElementWidth * scaleX)
          .clamp(1.0, targetWidth)
          .toDouble();
      double height = (sourceElementHeight * scaleY)
          .clamp(1.0, targetHeight)
          .toDouble();
      final double radians =
          (element.rotation.isFinite ? element.rotation : 0.0) * math.pi / 180;
      final double cosine = math.cos(radians).abs();
      final double sine = math.sin(radians).abs();

      // Only shrink when an imported oversized/rotated object physically
      // cannot fit on the destination canvas. Ordinary objects keep their
      // independently scaled width and height and are therefore reversible.
      double rotatedWidth = width * cosine + height * sine;
      double rotatedHeight = width * sine + height * cosine;
      final double fitScale = math.min(
        1.0,
        math.min(
          targetWidth / math.max(1.0, rotatedWidth),
          targetHeight / math.max(1.0, rotatedHeight),
        ),
      ).toDouble();
      if (fitScale < 1.0) {
        width = math.max(1.0, width * fitScale).toDouble();
        height = math.max(1.0, height * fitScale).toDouble();
        rotatedWidth = width * cosine + height * sine;
        rotatedHeight = width * sine + height * cosine;
      }

      final double halfRotatedWidth = rotatedWidth / 2;
      final double halfRotatedHeight = rotatedHeight / 2;
      final double proposedCenterX =
          (sourceX + sourceElementWidth / 2) * scaleX;
      final double proposedCenterY =
          (sourceY + sourceElementHeight / 2) * scaleY;
      final double centerX = proposedCenterX
          .clamp(halfRotatedWidth, math.max(halfRotatedWidth, targetWidth - halfRotatedWidth))
          .toDouble();
      final double centerY = proposedCenterY
          .clamp(halfRotatedHeight, math.max(halfRotatedHeight, targetHeight - halfRotatedHeight))
          .toDouble();

      slide.elements[index] = element.copyWith(
        x: centerX - width / 2,
        y: centerY - height / 2,
        width: width,
        height: height,
      );
    }
  }

  void setAspectRatio(bool widescreen) {
    final double oldWidth = document.width;
    final double oldHeight = document.height;
    final double newWidth = widescreen ? 1600 : 1200;
    const double newHeight = 900;
    if ((oldWidth - newWidth).abs() < .001 &&
        (oldHeight - newHeight).abs() < .001) {
      return;
    }

    _checkpoint();
    final double safeOldWidth =
        oldWidth.isFinite && oldWidth > 0 ? oldWidth : 1600.0;
    final double safeOldHeight =
        oldHeight.isFinite && oldHeight > 0 ? oldHeight : 900.0;

    // Transform every slide in the deck, including native-template backplates.
    // The catalog's immutable source layouts remain untouched; only this
    // presentation's editable copies are projected into the new canvas.
    for (final SlideModel slide in document.slides) {
      _projectSlideGeometry(
        slide,
        sourceWidth: safeOldWidth,
        sourceHeight: safeOldHeight,
        targetWidth: newWidth,
        targetHeight: newHeight,
      );
    }

    document.width = newWidth;
    document.height = newHeight;
    canvasZoom = 1.0;
    canvasFocusRequest++;
    unawaited(persistCanvasZoom());
    lastMessage = documentIsPersian
        ? 'نسبت ابعاد کل ارائه به ${widescreen ? '۱۶:۹' : '۴:۳'} تغییر کرد؛ چیدمان و اجزای همهٔ اسلایدها متناسب شدند.'
        : 'The presentation changed to ${widescreen ? '16:9' : '4:3'}; all slide layouts and objects were resized.';
    _changed();
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    _pushHistory(_redoStack, _serializeHistorySnapshot(), undo: false);
    final String previous = _undoStack.removeLast();
    _undoStackLength = math.max(0, _undoStackLength - previous.length * 2).toInt();
    document = _restoreHistorySnapshot(previous);
    selectedSlideIndex = selectedSlideIndex.clamp(0, document.slides.length - 1).toInt();
    selectedElementId = null;
    if (document.templateSessionUncommitted) {
      unawaited(_discardAutosaveRecovery());
      _changed(persist: false);
    } else {
      _changed();
    }
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    _pushHistory(_undoStack, _serializeHistorySnapshot(), undo: true);
    final String next = _redoStack.removeLast();
    _redoStackLength = math.max(0, _redoStackLength - next.length * 2).toInt();
    document = _restoreHistorySnapshot(next);
    selectedSlideIndex = selectedSlideIndex.clamp(0, document.slides.length - 1).toInt();
    selectedElementId = null;
    if (document.templateSessionUncommitted) {
      unawaited(_discardAutosaveRecovery());
      _changed(persist: false);
    } else {
      _changed();
    }
  }

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  Future<void> saveProject() async {
    try {
      final Uri? path = await ProjectFileService().saveProject(document);
      if (path != null) {
        document.templateSessionUncommitted = false;
        _commitHistorySession();
        lastMessage = ProjectFileService.isProviderDownload(path)
            ? (localeCode == 'fa' ? 'درخواست دانلود پروژه ارسال شد؛ فایل قابل ویرایش است.' : 'Project download requested; the file remains editable.')
            : (localeCode == 'fa' ? 'پروژه ذخیره شد و برای ادامهٔ ویرایش آماده است.' : 'Project saved and ready to resume editing.');
        _changed(persist: true);
      } else {
        lastMessage = localeCode == 'fa' ? 'ذخیره لغو شد؛ نشست قالب هنوز موقت است.' : 'Save cancelled; the template editing session remains temporary.';
        _changed(persist: false);
      }
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'ذخیره ناموفق بود' : 'Save failed'}: $error';
      _changed(persist: false);
    }
  }

  Future<void> openProject() async {
    try {
      
      final PresentationDocument? opened = await ProjectFileService().openProject();
      if (opened == null) return;
      _checkpoint();
      document = opened;
      document.templateSessionUncommitted = false;
      selectedSlideIndex = 0;
      selectedElementId = null;
      lastMessage = localeCode == 'fa' ? 'پروژه باز شد.' : 'Project opened.';
      _changed();
    } catch (error) {
      lastMessage = '${localeCode == 'fa' ? 'بازکردن پروژه ناموفق بود' : 'Open failed'}: $error';
      _changed(persist: false);
    }
  }

  bool _beginExport() {
    if (_disposed || exportInProgress) return false;
    exportInProgress = true;
    lastErrorDetails = null;
    lastMessage = localeCode == 'fa' ? 'در حال آماده‌سازی خروجی…' : 'Preparing export…';
    _changed(persist: false);
    return true;
  }

  void _finishExport() {
    if (!exportInProgress) return;
    exportInProgress = false;
    _changed(persist: false);
  }

  Future<PresentationDocument> _snapshotDocumentForExport() async {
    // Serialize synchronously before the first await. Edits made while the
    // export dialog is opening cannot change the file being produced.
    final String serialized = jsonEncode(document.toJson());
    final Object? decoded = jsonDecode(serialized);
    if (decoded is! Map) {
      throw const FormatException('The current presentation could not be snapshotted for export.');
    }
    final Map<String, Object?> snapshotMap = decoded.map<String, Object?>(
      (dynamic key, dynamic value) => MapEntry<String, Object?>(key.toString(), value),
    );
    final PresentationDocument snapshot = PresentationDocument.fromJson(snapshotMap);

    // Flush pending local recovery before rendering. Large documents retain
    // the existing 4 MB autosave limit and remain exportable as usual.
    _autosaveTimer?.cancel();
    if (autoSaveEnabled && !document.templateSessionUncommitted && utf8.encode(serialized).length <= _autosaveLimitBytes) {
      await _setString('amitar.autosave', serialized);
    }
    return snapshot;
  }

  void _recordExportError(String operation, Object error, StackTrace stackTrace, {PresentationDocument? snapshot}) {
    final PresentationDocument source = snapshot ?? document;
    final String diagnostic = '$operation\nProject: ${source.id}\nSlides: ${source.slides.length}\nCanvas: ${source.width}×${source.height}\n$error\n\n$stackTrace';
    lastErrorDetails = diagnostic;
    debugPrint('AmitarSlides export diagnostic\n$diagnostic');
  }


  void _completeExport({
    required BuildContext context,
    required Uri? path,
    required String formatFa,
    required String formatEn,
  }) {
    if (!context.mounted) return;
    // A completed save (including a successful model-rendered fallback) is a
    // success state. Do not leave a stale capture diagnostic or busy-looking
    // export status in the editor after the output has been written.
    lastErrorDetails = null;
    final bool providerDownload = ProjectFileService.isProviderDownload(path) ||
        !ProjectFileService.usesNativeSaveDialog;
    // Browser and mobile downloads are provider-driven: they can be fully
    // handed to the OS/browser while returning no local path. Only an explicit
    // null from a native desktop save dialog is a genuine cancellation.
    final bool cancelled = ProjectFileService.isCancelledSaveResult(
      path,
      nativeSaveDialog: ProjectFileService.usesNativeSaveDialog,
    );
    final String saved = providerDownload
        ? (localeCode == 'fa' ? 'دانلود آغاز شد' : 'download started')
        : (localeCode == 'fa' ? 'ذخیره شد' : 'saved');
    lastMessage = cancelled
        ? (localeCode == 'fa' ? 'ذخیرهٔ خروجی لغو شد.' : 'Export save was cancelled.')
        : '${localeCode == 'fa' ? formatFa : formatEn} $saved.';
    _changed(persist: false);
  }

  Future<Map<String, Uint8List>> _loadHtmlFontAssets(PresentationDocument document) async {
    const Map<String, String> fontFiles = <String, String>{
      'AmitarSans-400': 'assets/fonts/NotoSans-Regular.ttf',
      'AmitarSans-700': 'assets/fonts/NotoSans-Bold.ttf',
      'AmitarArabic-400': 'assets/fonts/NotoSansArabic-Regular.ttf',
      'AmitarArabic-700': 'assets/fonts/NotoSansArabic-Bold.ttf',
      'AmitarNaskh-400': 'assets/fonts/NotoNaskhArabic-Regular.ttf',
      'AmitarNaskh-700': 'assets/fonts/NotoNaskhArabic-Bold.ttf',
      'AmitarSerif-400': 'assets/fonts/NotoSerif-Regular.ttf',
      'AmitarSerif-700': 'assets/fonts/NotoSerif-Bold.ttf',
      'AmitarMono-400': 'assets/fonts/NotoSansMono-Regular.ttf',
      'AmitarMono-700': 'assets/fonts/NotoSansMono-Bold.ttf',
      'CloudPersian-400': 'assets/fonts/CloudPersian-400.ttf',
      'CloudPersian-500': 'assets/fonts/CloudPersian-500.ttf',
      'CloudPersian-600': 'assets/fonts/CloudPersian-600.ttf',
      'CloudPersian-700': 'assets/fonts/CloudPersian-700.ttf',
      'CloudLatin-400': 'assets/fonts/CloudLatin-400.ttf',
      'CloudLatin-500': 'assets/fonts/CloudLatin-500.ttf',
      'CloudLatin-600': 'assets/fonts/CloudLatin-600.ttf',
      'CloudLatin-700': 'assets/fonts/CloudLatin-700.ttf',
      'CloudTinos-400': 'assets/fonts/CloudTinos-400.ttf',
      'CloudTinos-700': 'assets/fonts/CloudTinos-700.ttf',
      'CloudTinosItalic-400': 'assets/fonts/CloudTinosItalic-400.ttf',
      'CloudTinosItalic-700': 'assets/fonts/CloudTinosItalic-700.ttf',
      'CloudSymbolsOne-400': 'assets/fonts/CloudSymbolsOne-400.ttf',
      'CloudSymbolsTwo-400': 'assets/fonts/CloudSymbolsTwo-400.ttf',
    };
    // Amitar's deterministic fallback stack is always included. Other font
    // families are embedded only when an element in the visible deck uses them;
    // this keeps standalone HTML light and avoids multi-second font/layout stalls.
    final Set<String> requiredFamilies = <String>{'AmitarSans', 'AmitarArabic', 'AmitarNaskh'};
    final Set<String> usedFamilies = <String>{};
    for (final SlideModel slide in document.slides.where((SlideModel item) => !item.hidden)) {
      for (final SlideElement element in slide.elements.where((SlideElement item) => item.visible)) {
        final String family = _safeFontFamily(element.fontFamily);
        usedFamilies.add(family);
        if (element.italic && family == 'CloudTinos') usedFamilies.add('CloudTinosItalic');
      }
    }
    requiredFamilies.addAll(usedFamilies);
    final Set<String> requiredKeys = <String>{};
    for (final String family in requiredFamilies) {
      switch (family) {
        case 'AmitarSans':
        case 'AmitarArabic':
        case 'AmitarNaskh':
        case 'AmitarSerif':
        case 'AmitarMono':
        case 'CloudTinos':
        case 'CloudTinosItalic':
          requiredKeys.addAll(<String>{'$family-400', '$family-700'});
          break;
        case 'CloudPersian':
        case 'CloudLatin':
          requiredKeys.addAll(<String>{'$family-400', '$family-500', '$family-600', '$family-700'});
          break;
        case 'CloudSymbolsOne':
        case 'CloudSymbolsTwo':
          requiredKeys.add('$family-400');
          break;
      }
    }
    final Map<String, Uint8List> result = <String, Uint8List>{};
    for (final String key in requiredKeys) {
      final String? assetPath = fontFiles[key];
      if (assetPath == null) continue;
      final ByteData data = await rootBundle.load(assetPath);
      result[key] = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }
    return Map<String, Uint8List>.unmodifiable(result);
  }

  Future<void> exportHtml(BuildContext context) async {
    if (!_beginExport()) return;
    PresentationDocument? exportDocument;
    try {
      exportDocument = await _snapshotDocumentForExport();
      final Map<String, Uint8List> embeddedFonts = await _loadHtmlFontAssets(exportDocument);
      final String html = HtmlExportService().build(exportDocument, fontAssets: embeddedFonts);
      final Uri? path = await ProjectFileService().saveBytes(
        fileName: _safeName(exportDocument.title),
        extension: 'html',
        bytes: Uint8List.fromList(utf8.encode(html)),
      );
      if (!context.mounted) return;
      _completeExport(context: context, path: path, formatFa: 'خروجی HTML', formatEn: 'HTML export');
    } catch (error, stackTrace) {
      _recordExportError('HTML export', error, stackTrace, snapshot: exportDocument);
      if (!context.mounted) return;
      lastMessage = '${localeCode == 'fa' ? 'خروجی HTML ناموفق بود' : 'HTML export failed'}: $error';
      _changed(persist: false);
    } finally {
      _finishExport();
    }
  }

  Future<void> exportPdf(BuildContext context) async {
    if (!_beginExport()) return;
    // A browser must create a print browsing context synchronously inside the
    // user's click gesture. Opening it after an await is blocked by popup rules.
    final html_pdf_renderer.HtmlPrintTarget? webPrintTarget =
        kIsWeb ? html_pdf_renderer.openHtmlPrintWindow() : null;
    PresentationDocument? exportDocument;
    try {
      exportDocument = await _snapshotDocumentForExport();
      final Map<String, Uint8List> embeddedFonts = await _loadHtmlFontAssets(exportDocument);
      final String html = HtmlExportService().build(exportDocument, fontAssets: embeddedFonts);
      if (kIsWeb) {
        if (webPrintTarget == null) {
          throw StateError(localeCode == 'fa'
              ? 'مرورگر پنجرهٔ چاپ را مسدود کرد؛ اجازهٔ بازشدن پنجرهٔ جدید را برای این سایت فعال کنید.'
              : 'The browser blocked the print window. Allow pop-ups for this site and try again.');
        }
        final bool opened = await html_pdf_renderer.printHtmlPresentation(
          html: html, target: webPrintTarget,
        );
        if (!opened) {
          throw StateError(localeCode == 'fa'
              ? 'مرورگر نتوانست پنجرهٔ چاپ را آماده کند.'
              : 'The browser could not prepare the print window.');
        }
        if (!context.mounted) return;
        lastErrorDetails = null;
        lastMessage = localeCode == 'fa'
            ? 'پنجرهٔ چاپ باز شد؛ در مقصد چاپ، «ذخیره به‌صورت PDF» را انتخاب کنید.'
            : 'The print dialog is open. Choose “Save as PDF” as the destination.';
        _changed(persist: false);
        return;
      }
      final Uint8List bytes = await PdfExportService().buildFromHtml(exportDocument, html: html);
      final Uri? path = await ProjectFileService().saveBytes(
        fileName: _safeName(exportDocument.title),
        extension: 'pdf',
        bytes: bytes,
      );
      if (!context.mounted) return;
      _completeExport(context: context, path: path, formatFa: 'خروجی PDF', formatEn: 'PDF export');
    } catch (error, stackTrace) {
      _recordExportError('PDF export', error, stackTrace, snapshot: exportDocument);
      if (!context.mounted) return;
      lastMessage = '${localeCode == 'fa' ? 'خروجی PDF ناموفق بود' : 'PDF export failed'}: $error';
      _changed(persist: false);
    } finally {
      _finishExport();
    }
  }

  Future<void> exportPowerPoint(BuildContext context) async {
    if (!_beginExport()) return;
    PresentationDocument? exportDocument;
    try {
      exportDocument = await _snapshotDocumentForExport();
      // PowerPoint receives individual native text, shape, card and table
      // objects. A full-slide PNG would sit above them and make the deck look
      // flattened until the user deleted that image.
      final Uint8List bytes = await PowerPointExportService().build(exportDocument);
      final Uri? path = await ProjectFileService().saveBytes(
        fileName: _safeName(exportDocument.title),
        extension: 'pptx',
        bytes: bytes,
      );
      if (!context.mounted) return;
      _completeExport(context: context, path: path, formatFa: 'خروجی پاورپوینت', formatEn: 'PowerPoint export');
    } catch (error, stackTrace) {
      _recordExportError('PowerPoint export', error, stackTrace, snapshot: exportDocument);
      if (!context.mounted) return;
      lastMessage = '${localeCode == 'fa' ? 'خروجی پاورپوینت ناموفق بود' : 'PowerPoint export failed'}: $error';
      _changed(persist: false);
    } finally {
      _finishExport();
    }
  }

  Future<void> printPresentation(BuildContext context) async {
    if (!_beginExport()) return;
    final html_pdf_renderer.HtmlPrintTarget? webPrintTarget =
        kIsWeb ? html_pdf_renderer.openHtmlPrintWindow() : null;
    PresentationDocument? exportDocument;
    Uint8List? validatedPdf;
    String stage = 'capturing the current presentation';
    try {
      exportDocument = await _snapshotDocumentForExport();
      final PdfExportService service = PdfExportService();
      final Map<String, Uint8List> embeddedFonts = await _loadHtmlFontAssets(exportDocument);
      final String html = HtmlExportService().build(exportDocument, fontAssets: embeddedFonts);
      if (kIsWeb) {
        if (webPrintTarget == null) {
          throw StateError(localeCode == 'fa'
              ? 'مرورگر پنجرهٔ چاپ را مسدود کرد؛ اجازهٔ بازشدن پنجرهٔ جدید را فعال کنید.'
              : 'The browser blocked the print window. Allow pop-ups and try again.');
        }
        final bool opened = await html_pdf_renderer.printHtmlPresentation(
          html: html, target: webPrintTarget,
        );
        if (!opened) {
          throw StateError(localeCode == 'fa'
              ? 'مرورگر نتوانست پنجرهٔ چاپ را آماده کند.'
              : 'The browser could not prepare the print window.');
        }
        if (!context.mounted) return;
        lastErrorDetails = null;
        lastMessage = localeCode == 'fa'
            ? 'پنجرهٔ چاپ ارائه باز شد؛ مقصد چاپ را انتخاب کنید.'
            : 'The presentation print window is open; choose a print destination.';
        _changed(persist: false);
        return;
      }
      stage = 'converting the same standalone HTML design into one PDF page per slide';
      validatedPdf = await service.buildFromHtml(exportDocument, html: html);
      stage = 'opening the native print dialog';
      final bool printed = await service.printDocument(exportDocument, pdfBytes: validatedPdf);
      if (!context.mounted) return;
      lastErrorDetails = null;
      lastMessage = printed
          ? (localeCode == 'fa' ? 'درخواست چاپ ارسال شد.' : 'Print request submitted.')
          : (localeCode == 'fa' ? 'چاپ لغو شد.' : 'Printing was cancelled.');
      _changed(persist: false);
    } catch (error, stackTrace) {
      if (validatedPdf != null && context.mounted) {
        try {
          final Uri? saved = await ProjectFileService().saveBytes(
            fileName: _safeName(exportDocument?.title ?? document.title),
            extension: 'pdf',
            bytes: validatedPdf,
          );
          if (!context.mounted) return;
          if (saved != null) {
            lastErrorDetails = 'Native print dialog failed; a validated PDF fallback was saved.\n$error\n\n$stackTrace\n\nSaved file: $saved';
            lastMessage = localeCode == 'fa'
                ? 'پنجرهٔ چاپ در دسترس نبود؛ نسخهٔ PDF ذخیره شد.'
                : 'The print dialog was unavailable; a PDF copy was saved.';
            _changed(persist: false);
            return;
          }
        } catch (saveError, saveStack) {
          _recordExportError(
            'Print and PDF fallback',
            StateError('Printing failed: $error\nPDF fallback failed: $saveError'),
            saveStack,
            snapshot: exportDocument,
          );
          if (!context.mounted) return;
          lastMessage = '${localeCode == 'fa' ? 'چاپ و ذخیرهٔ جایگزین ناموفق بود' : 'Printing and PDF fallback failed'}: $saveError';
          _changed(persist: false);
          return;
        }
      }
      _recordExportError('Print ($stage)', error, stackTrace, snapshot: exportDocument);
      if (!context.mounted) return;
      lastMessage = '${localeCode == 'fa' ? 'چاپ ناموفق بود' : 'Printing failed'}: $error';
      _changed(persist: false);
    } finally {
      _finishExport();
    }
  }

  String _safeName(String input) {
    final String value = input.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
    return value.isEmpty ? 'AmitarSlides' : value;
  }

  String _newId(String prefix) {
    _idCounter++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_idCounter';
  }
  String _mimeForExtension(String? extension) {
    switch (extension?.toLowerCase()) {
      case 'jpg': case 'jpeg': return 'image/jpeg';
      case 'webp': return 'image/webp';
      case 'gif': return 'image/gif';
      case 'bmp': return 'image/bmp';
      default: return 'image/png';
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _autosaveTimer?.cancel();
    _undoStack.clear();
    _redoStack.clear();
    _undoStackLength = 0;
    _redoStackLength = 0;
    super.dispose();
  }
}

// ============================================================================
// LOCALIZATION — Persian and English strings
// ============================================================================

class AppStrings {
  const AppStrings(this.locale);
  final Locale locale;
  bool get isFa => locale.languageCode == 'fa';
  String text(String fa, String en) => isFa ? fa : en;
}

extension AppStringsBuildContext on BuildContext {
  AppStrings get strings => AppStrings(Localizations.localeOf(this));
}

// ============================================================================
// MODELS — validated values for untrusted project files
// ============================================================================

String _boundedString(Object? value, String fallback, int maximumLength) {
  if (value is! String) return fallback;
  return value.length > maximumLength ? value.substring(0, maximumLength) : value;
}

String _safeIdentifier(Object? value, String fallback) {
  final String raw = value is String ? value.trim() : '';
  if (raw.isEmpty) return fallback;
  final String cleaned = raw.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  return cleaned.length > 128 ? cleaned.substring(0, 128) : cleaned;
}

String _localizeDigits(String value, bool persian) {
  if (!persian) return value;
  const String latin = '0123456789';
  const String digits = '۰۱۲۳۴۵۶۷۸۹';
  return value.split('').map((String character) {
    final int index = latin.indexOf(character);
    return index < 0 ? character : digits[index];
  }).join();
}

String _resolveTextDirection(String requested, String text, {bool preferPersian = false}) {
  if (requested == 'rtl' || requested == 'ltr') return requested;
  // Use the first strong Unicode character, not the mere presence of Arabic
  // letters anywhere in a mixed paragraph. This matches the HTML and PDF paths.
  return amitarInferTextDirection(text, preferPersian: preferPersian);
}

String _safeColorValue(Object? value, String fallback) {
  if (value is! String) return fallback;
  final String candidate = value.trim();
  return RegExp(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(candidate)
      ? candidate.toUpperCase()
      : fallback;
}

double _finiteNumber(Object? value, double fallback, {required double min, required double max}) {
  if (value is! num) return fallback;
  final double parsed = value.toDouble();
  if (!parsed.isFinite) return fallback;
  return parsed.clamp(min, max).toDouble();
}

// ============================================================================
// MODELS — presentation document
// ============================================================================

// MODELS — structured template outlines and user-saved templates
// ============================================================================

Map<String, Object?>? _readTemplateSlideLayout(Object? value) {
  if (value is! Map) return null;
  Object? sanitize(Object? item, {int depth = 0}) {
    if (depth > 10) return null;
    if (item == null || item is bool) return item;
    if (item is String) return item.length <= 8192 ? item : item.substring(0, 8192);
    if (item is num) return item.isFinite ? item : 0;
    if (item is List) return item.take(512).map((Object? child) => sanitize(child, depth: depth + 1)).toList(growable: false);
    if (item is Map) {
      final Map<String, Object?> result = <String, Object?>{};
      for (final MapEntry<Object?, Object?> entry in item.entries.take(128)) {
        final String key = entry.key.toString();
        if (key.length <= 64) result[key] = sanitize(entry.value, depth: depth + 1);
      }
      return result;
    }
    return null;
  }
  final Object? sanitized = sanitize(value);
  return sanitized is Map<String, Object?> ? sanitized : null;
}

class TemplateSlideOutline {
  const TemplateSlideOutline({
    required this.index,
    required this.role,
    required this.titleFa,
    required this.titleEn,
    required this.purposeFa,
    required this.purposeEn,
    required this.focusFa,
    required this.focusEn,
    required this.pointsFa,
    required this.pointsEn,
    required this.detailsFa,
    required this.detailsEn,
    this.speakerNoteFa = '',
    this.speakerNoteEn = '',
    this.layoutFa,
    this.layoutEn,
  });

  final int index;
  final String role;
  final String titleFa;
  final String titleEn;
  final String purposeFa;
  final String purposeEn;
  final String focusFa;
  final String focusEn;
  final List<String> pointsFa;
  final List<String> pointsEn;
  final List<String> detailsFa;
  final List<String> detailsEn;
  final String speakerNoteFa;
  final String speakerNoteEn;
  final Map<String, Object?>? layoutFa;
  final Map<String, Object?>? layoutEn;

  Map<String, Object?>? layout(bool isPersian) => isPersian ? layoutFa : layoutEn;

  factory TemplateSlideOutline.fromJson(Map<String, Object?> json) {
    String requiredText(String key, {int limit = 4000}) {
      final Object? value = json[key];
      if (value is! String || value.trim().isEmpty || value.length > limit) {
        throw FormatException('Native slide outline field "$key" is missing or invalid.');
      }
      return value;
    }

    List<String> requiredPoints(String key) {
      final Object? value = json[key];
      if (value is! List || value.length != 3 ||
          value.any((Object? item) => item is! String || item.trim().isEmpty || item.length > 4000)) {
        throw FormatException('Native slide outline field "$key" must contain exactly three non-empty strings.');
      }
      return List<String>.unmodifiable(value.cast<String>());
    }

    const Set<String> roles = <String>{
      'cover', 'summary', 'agenda', 'context', 'problem', 'objectives', 'scope', 'methodology',
      'framework', 'baseline', 'findings', 'evidence', 'case', 'comparison', 'solution', 'roadmap',
      'risk', 'impact', 'recommendations', 'closing',
    };
    final String requestedRole = requiredText('role', limit: 30);
    if (!roles.contains(requestedRole)) {
      throw FormatException('Native slide outline role "$requestedRole" is not supported.');
    }
    if (json['directionFa'] != 'rtl' || json['directionEn'] != 'ltr' ||
        json['canvasWidth'] != 1600 || json['canvasHeight'] != 900) {
      throw const FormatException('Native slide outline must declare RTL Persian, LTR English and a 1600×900 canvas.');
    }
    final int index = _finiteNumber(json['index'], -1, min: 1, max: 120).round();
    if (index < 1 || index > 120) {
      throw const FormatException('Native slide outline index must be between 1 and 120.');
    }
    return TemplateSlideOutline(
      index: index,
      role: requestedRole,
      titleFa: requiredText('titleFa', limit: 180),
      titleEn: requiredText('titleEn', limit: 180),
      purposeFa: requiredText('purposeFa'),
      purposeEn: requiredText('purposeEn'),
      focusFa: requiredText('focusFa', limit: 600),
      focusEn: requiredText('focusEn', limit: 600),
      pointsFa: requiredPoints('pointsFa'),
      pointsEn: requiredPoints('pointsEn'),
      detailsFa: requiredPoints('detailsFa'),
      detailsEn: requiredPoints('detailsEn'),
      speakerNoteFa: requiredText('speakerNoteFa'),
      speakerNoteEn: requiredText('speakerNoteEn'),
      layoutFa: _readTemplateSlideLayout(json['layoutFa']),
      layoutEn: _readTemplateSlideLayout(json['layoutEn']),
    );
  }

  String title(bool isPersian) => isPersian ? titleFa : titleEn;
  String purpose(bool isPersian) => isPersian ? purposeFa : purposeEn;
  List<String> points(bool isPersian) => isPersian ? pointsFa : pointsEn;
  List<String> details(bool isPersian) => isPersian ? detailsFa : detailsEn;
  String speakerNote(bool isPersian) => isPersian ? speakerNoteFa : speakerNoteEn;


}


/// Cached family bundles are composed directly from the canonical Dart
/// family functions. The unused top-level bundle initializer is deliberately
/// not touched: a lazy-initializer failure must never blank the entire gallery.
List<Map<String, Object?>>? _nativeTemplateBundleCache;

List<Map<String, Object?>> _nativeTemplateBundlesSafely() {
  final List<Map<String, Object?>>? cached = _nativeTemplateBundleCache;
  if (cached != null && cached.length == native_templates.nativeFamilyCount) return cached;
  final List<Map<String, Object?>> sourceSpecs = native_templates.nativeTemplateFamilySpecs;
  final List<Map<String, Object?>> rebuilt = native_templates.buildNativeTemplateBundles(
    familySpecs: sourceSpecs,
  );
  if (rebuilt.length != native_templates.nativeFamilyCount) {
    throw FormatException('Native family builder returned ${rebuilt.length} of ${native_templates.nativeFamilyCount} family bundles.');
  }
  final Set<String> ids = rebuilt.map((Map<String, Object?> family) => _safeIdentifier(family['familyId'], '')).toSet();
  if (ids.length != native_templates.nativeFamilyCount || ids.contains('')) {
    throw const FormatException('Native family builder produced missing or duplicate family identifiers.');
  }
  _nativeTemplateBundleCache = List<Map<String, Object?>>.unmodifiable(rebuilt);
  return _nativeTemplateBundleCache!;
}

/// Builds semantic outline metadata from the same native Dart structures that
/// define the editable template objects. No JSON or HTML template is loaded.
Future<Map<String, List<TemplateSlideOutline>>> loadNativeTemplateOutlines({AssetBundle? bundle}) async {
  final Map<String, List<TemplateSlideOutline>> result = <String, List<TemplateSlideOutline>>{};
  final List<Map<String, Object?>> families = _nativeTemplateBundlesSafely();
  for (int familyIndex = 0; familyIndex < families.length; familyIndex++) {
    final Map<String, Object?> family = families[familyIndex];
    final String familyId = _safeIdentifier(family['familyId'], 'native-family-${familyIndex + 1}');
    if (result.containsKey(familyId)) continue;
    final String nameFa = _boundedString(family['nameFa'], familyId, 160);
    final String nameEn = _boundedString(family['nameEn'], familyId, 160);
    final Object? slidesRaw = family['slides'];
    final List<TemplateSlideOutline> outlines = <TemplateSlideOutline>[];
    for (int slideIndex = 0; slideIndex < native_templates.nativeFamilySlideCount; slideIndex++) {
      Object? raw;
      if (slidesRaw is List && slideIndex < slidesRaw.length) raw = slidesRaw[slideIndex];
      try {
        final Map<String, Object?> map = _readTemplateObjectMap(raw);
        outlines.add(TemplateSlideOutline.fromJson(map));
      } catch (_) {
        outlines.add(_fallbackNativeOutline(familyId, nameFa, nameEn, slideIndex, raw));
      }
    }
    result[familyId] = List<TemplateSlideOutline>.unmodifiable(outlines);
  }
  if (result.isEmpty) {
    throw const FormatException('No native-Dart family outline sources were generated.');
  }
  return Map<String, List<TemplateSlideOutline>>.unmodifiable(result);
}

TemplateSlideOutline _fallbackNativeOutline(
  String familyId,
  String nameFa,
  String nameEn,
  int slideIndex,
  Object? raw,
) {
  final Map<String, Object?> map = _readTemplateObjectMap(raw);
  String textValue(String key, String fallback, {int limit = 4000}) {
    final Object? value = map[key];
    final String candidate = value is String ? value.trim() : '';
    if (candidate.isEmpty) return fallback.length > limit ? fallback.substring(0, limit) : fallback;
    return candidate.length > limit ? candidate.substring(0, limit) : candidate;
  }
  List<String> values(String key, List<String> fallback) {
    final Object? rawValues = map[key];
    final List<String> parsed = rawValues is List
        ? rawValues.whereType<String>().map((String item) => item.trim()).where((String item) => item.isNotEmpty).take(3).toList()
        : <String>[];
    while (parsed.length < 3) {
      parsed.add(fallback[parsed.length]);
    }
    return List<String>.unmodifiable(parsed.take(3));
  }
  const List<String> roles = <String>[
    'cover', 'summary', 'context', 'scope', 'framework', 'methodology', 'baseline',
    'comparison', 'findings', 'case', 'objectives', 'solution', 'evidence', 'risk',
    'impact', 'framework', 'roadmap', 'recommendations', 'evidence', 'closing',
  ];
  final int safeIndex = slideIndex + 1;
  final List<String> faPoints = <String>['تعریف و دامنهٔ موضوع', 'معیارهای ارزیابی', 'کاربرد و تصمیم اجرایی'];
  final List<String> enPoints = <String>['Subject definition and scope', 'Evaluation criteria', 'Application and operational decision'];
  final List<String> faDetails = <String>[
    'مفهوم، فرض‌ها و مرزهای کاربرد را مشخص و مستند کنید.',
    'معیار را با شواهد قابل سنجش و شرایط آزمون پیوند دهید.',
    'نتیجه را به اقدام عملی و محدودیت‌های واقعی تبدیل کنید.',
  ];
  final List<String> enDetails = <String>[
    'Define and document the concept, assumptions, and application boundaries.',
    'Connect each criterion to measurable evidence and test conditions.',
    'Translate the result into practical action and real constraints.',
  ];
  final String faTitle = textValue('titleFa', safeIndex == 1 ? nameFa : '$nameFa · بخش $safeIndex', limit: 180);
  final String enTitle = textValue('titleEn', safeIndex == 1 ? nameEn : '$nameEn · Section $safeIndex', limit: 180);
  final List<String> pointFa = values('pointsFa', faPoints);
  final List<String> pointEn = values('pointsEn', enPoints);
  return TemplateSlideOutline(
    index: safeIndex,
    role: roles[slideIndex.clamp(0, roles.length - 1)],
    titleFa: faTitle,
    titleEn: enTitle,
    purposeFa: textValue('purposeFa', 'این اسلاید یکی از جنبه‌های اصلی خانوادهٔ $nameFa را توضیح می‌دهد.'),
    purposeEn: textValue('purposeEn', 'This slide explains a core aspect of the $nameEn family.'),
    focusFa: textValue('focusFa', 'تمرکز تخصصی این بخش در خانوادهٔ $nameFa'),
    focusEn: textValue('focusEn', 'Specialist focus within the $nameEn family'),
    pointsFa: pointFa,
    pointsEn: pointEn,
    detailsFa: values('detailsFa', faDetails),
    detailsEn: values('detailsEn', enDetails),
    speakerNoteFa: textValue('speakerNoteFa', 'رابطهٔ میان مفاهیم، شواهد و تصمیم اجرایی را توضیح دهید.'),
    speakerNoteEn: textValue('speakerNoteEn', 'Explain how the concepts, evidence, and operational decision connect.'),
    layoutFa: _readTemplateSlideLayout(map['layoutFa']),
    layoutEn: _readTemplateSlideLayout(map['layoutEn']),
  );
}


// ============================================================================
// MODELS — templates and built-in catalogue
// ============================================================================

({String fill, String border, double borderWidth}) _templateShapeAppearance({
  required String shapeStyle,
  required String secondary,
  required String accent,
  required double configuredBorderWidth,
  String? fill,
  String? border,
  double requestedBorderWidth = 0,
}) {
  String withAlpha(String value, int alpha) {
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(value)) return value;
    return '#${alpha.toRadixString(16).padLeft(2, '0')}${value.substring(1)}';
  }

  final double requested = requestedBorderWidth > 0
      ? requestedBorderWidth
      : configuredBorderWidth;
  switch (shapeStyle) {
    case 'outline':
      return (fill: '#00000000', border: border ?? accent, borderWidth: math.max(1.2, requested).toDouble());
    case 'soft':
      final String color = fill ?? secondary;
      return (fill: withAlpha(color, 0xB8), border: border ?? withAlpha(accent, 0xA8), borderWidth: math.max(.8, requested).toDouble());
    case 'geometric':
      return (fill: fill ?? accent, border: border ?? secondary, borderWidth: math.max(1.2, requested).toDouble());
    case 'minimal':
      return (fill: '#00000000', border: border ?? accent, borderWidth: math.max(.8, requested).toDouble());
    default:
      return (fill: fill ?? secondary, border: border ?? '#00000000', borderWidth: requestedBorderWidth > 0 ? requestedBorderWidth : 0.0);
  }
}

const Map<String, List<String>> _defaultTemplateFontAssets = <String, List<String>>{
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

Map<String, List<String>> _readTemplateFontAssets(Object? value) {
  if (value is! Map || value.length != _defaultTemplateFontAssets.length) {
    throw const FormatException('A native template must declare all bundled application font families.');
  }
  final Set<String> allowed = _amitarFontAssetNames.toSet();
  final Map<String, List<String>> result = <String, List<String>>{};
  for (final MapEntry<String, List<String>> expected in _defaultTemplateFontAssets.entries) {
    final Object? rawFiles = value[expected.key];
    if (rawFiles is! List || rawFiles.length != expected.value.length || rawFiles.any((Object? item) => item is! String)) {
      throw FormatException('Built-in template font family ${expected.key} has an incomplete file list.');
    }
    final List<String> files = rawFiles.cast<String>();
    if (files.length != expected.value.length ||
        files.any((String file) => !allowed.contains(file) || file.contains('/') || file.contains('\\')) ||
        files.asMap().entries.any((MapEntry<int, String> entry) => entry.value != expected.value[entry.key])) {
      throw FormatException('Built-in template font mapping for ${expected.key} does not match the bundled font license and manifest.');
    }
    result[expected.key] = List<String>.unmodifiable(files);
  }
  return Map<String, List<String>>.unmodifiable(result);
}

class TemplateDefinition {
  const TemplateDefinition({
    required this.id,
    required this.familyId,
    required this.nameFa,
    required this.nameEn,
    required this.descriptionFa,
    required this.descriptionEn,
    required this.categoryFa,
    required this.categoryEn,
    required this.background,
    required this.accent,
    required this.secondary,
    required this.textColor,
    required this.variant,
    required this.dark,
    required this.layout,
    this.kind = 'cover',
    this.languageCode = 'both',
    this.fontFamilyFa = 'AmitarArabic',
    this.fontFamilyEn = 'AmitarSans',
    this.titleFontFamilyFa = 'AmitarNaskh',
    this.titleFontFamilyEn = 'AmitarSans',
    this.codeFontFamily = 'AmitarMono',
    this.directionFa = 'rtl',
    this.directionEn = 'ltr',
    this.cardStyle = 'classic',
    this.cardRadius = 22,
    this.shapeRadius = 18,
    this.borderWidth = 1,
    this.shapeStyle = 'solid',
    this.iconStyle = 'fluent-regular',
    this.fontAssets = _defaultTemplateFontAssets,
    this.designTokens = const <String, Object?>{},
    this.familyVisualStyle = const <String, Object?>{},
    this.measuredLayouts = const <Map<String, Object?>>[],
  });

  final String id;
  final String familyId;
  final String nameFa;
  final String nameEn;
  final String descriptionFa;
  final String descriptionEn;
  final String categoryFa;
  final String categoryEn;
  final String background;
  final String accent;
  final String secondary;
  final String textColor;
  final String variant;
  final bool dark;
  final String layout;
  final String kind;
  final String languageCode; // fa | en | both
  final String fontFamilyFa;
  final String fontFamilyEn;
  final String titleFontFamilyFa;
  final String titleFontFamilyEn;
  final String codeFontFamily;
  final String directionFa;
  final String directionEn;
  final String cardStyle;
  final double cardRadius;
  final double shapeRadius;
  final double borderWidth;
  final String shapeStyle;
  final String iconStyle;
  final Map<String, List<String>> fontAssets;
  final Map<String, Object?> designTokens;
  final Map<String, Object?> familyVisualStyle;
  final List<Map<String, Object?>> measuredLayouts;

  factory TemplateDefinition.fromJson(Map<String, Object?> json) => TemplateDefinition(
        id: _safeIdentifier(json['id'], 'custom-light'),
        familyId: _safeIdentifier(json['familyId'], _safeIdentifier(json['id'], 'custom')),
        nameFa: _boundedString(json['nameFa'], 'قالب سفارشی', 160),
        nameEn: _boundedString(json['nameEn'], 'Custom template', 160),
        descriptionFa: _boundedString(json['descriptionFa'], '', 500),
        descriptionEn: _boundedString(json['descriptionEn'], '', 500),
        categoryFa: _boundedString(json['categoryFa'], 'عمومی', 100),
        categoryEn: _boundedString(json['categoryEn'], 'General', 100),
        background: _validColor(json['background'], '#FFFFFF'),
        accent: _validColor(json['accent'], '#397DEB'),
        secondary: _validColor(json['secondary'], '#E8F0FF'),
        textColor: _validColor(json['textColor'], '#172033'),
        variant: json['variant'] == 'dark' ? 'dark' : 'light',
        dark: json['dark'] == true,
        layout: _boundedString(json['layout'], 'editorial', 60),
        kind: _boundedString(json['kind'], 'cover', 32),
        languageCode: json['languageCode'] == 'en' ? 'en' : (json['languageCode'] == 'fa' ? 'fa' : 'both'),
        fontFamilyFa: _safeFontFamily(json['fontFamilyFa'], 'AmitarArabic'),
        fontFamilyEn: _safeFontFamily(json['fontFamilyEn'], 'AmitarSans'),
        titleFontFamilyFa: _safeFontFamily(json['titleFontFamilyFa'], 'AmitarNaskh'),
        titleFontFamilyEn: _safeFontFamily(json['titleFontFamilyEn'], 'AmitarSans'),
        codeFontFamily: _safeFontFamily(json['codeFontFamily'], 'AmitarMono'),
        directionFa: json['directionFa'] == 'ltr' ? 'ltr' : 'rtl',
        directionEn: json['directionEn'] == 'rtl' ? 'rtl' : 'ltr',
        cardStyle: _normalizeCardStyle(_boundedString(json['cardStyle'], 'classic', 40)),
        cardRadius: _finiteNumber(json['cardRadius'], 22, min: 0, max: 120),
        shapeRadius: _finiteNumber(json['shapeRadius'], 18, min: 0, max: 120),
        borderWidth: _finiteNumber(json['borderWidth'], 1, min: 0, max: 16),
        shapeStyle: json['shapeStyle'] is String && const <String>{'solid', 'outline', 'soft', 'geometric', 'minimal'}.contains(json['shapeStyle'])
            ? json['shapeStyle'] as String : 'solid',
        iconStyle: json['iconStyle'] is String && const <String>{'fluent-regular', 'fluent-filled', 'line', 'duotone'}.contains(json['iconStyle'])
            ? json['iconStyle'] as String : 'fluent-regular',
        fontAssets: _readTemplateFontAssets(json['fontAssets']),
        designTokens: _readTemplateSlideLayout(json['designTokens']) ?? const <String, Object?>{},
        familyVisualStyle: _readTemplateSlideLayout(json['familyVisualStyle']) ?? const <String, Object?>{},
        measuredLayouts: _readTemplateMapList(json['measuredLayouts']),
      );

  static String _validColor(Object? value, String fallback) {
    if (value is! String || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(value)) return fallback;
    return value.toUpperCase();
  }

  String get displayVariantFa => dark ? 'تیره' : 'روشن';
  String get displayVariantEn => dark ? 'Dark' : 'Light';
  String get displayLanguageFa => languageCode == 'en' ? 'انگلیسی' : 'فارسی';
  String get displayLanguageEn => languageCode == 'en' ? 'English' : 'Persian';
  bool resolvePersian(bool requested) => languageCode == 'both' ? requested : languageCode == 'fa';

  SlideModel createSlideFromOutlines(
    String slideId,
    int index, {
    required bool isPersian,
    required TemplateSlideOutline outline,
  }) => _composeMeasuredTemplateSlide(
    this,
    slideId,
    index,
    isPersian: isPersian,
    outline: outline,
  );

  PresentationDocument createDeck(
    String deckId, {
    required bool isPersian,
    required List<TemplateSlideOutline> outline,
  }) {
    final bool usePersian = resolvePersian(isPersian);
    if (outline.isEmpty || outline.length > 120 || outline.length != measuredLayouts.length) {
      throw FormatException('The family outline and native layout count do not match for $id.');
    }
    final List<SlideModel> slides = List<SlideModel>.generate(outline.length, (int index) {
      final SlideModel slide = createSlideFromOutlines(
        '$deckId-slide-${index + 1}', index,
        isPersian: usePersian,
        outline: outline[index],
      );
      final Map<String, Object?> slideLayout = measuredLayouts[index];
      const Set<String> supportedTransitions = <String>{
        'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal',
        'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide',
        'drop', 'swirl', 'curtain', 'checker',
      };
      final Object? requestedTransition = slideLayout['transition'];
      slide.transition = requestedTransition is String && supportedTransitions.contains(requestedTransition)
          ? requestedTransition : 'fade';
      slide.transitionDuration = _finiteNumber(slideLayout['transitionDuration'], .72, min: .15, max: 5);
      return slide;
    }, growable: false);
    return PresentationDocument(
      id: deckId,
      title: usePersian
          ? nameFa.replaceAll(RegExp(r'\s*[·•]\s*(روشن|تیره)$'), '')
          : nameEn.replaceAll(RegExp(r'\s*[·•]\s*(Light|Dark)$'), ''),
      slides: slides,
      paletteId: 'aurora',
      width: 1600,
      height: 900,
      locale: usePersian ? 'fa' : 'en',
    );
  }


}


/// Generates varied sample values for a family-specific chart. Values are
/// deliberately illustrative (never claimed as real measurements) and are
/// seeded by the subject and slide so families do not share identical charts.
List<int> _illustrativeTemplateValues(String familyId, int slideNumber) {
  final int familySeed = familyId.codeUnits.fold<int>(17, (int value, int unit) =>
      (value * 31 + unit) % 997);
  return List<int>.generate(3, (int index) =>
      28 + ((familySeed + slideNumber * 17 + index * 23) % 69), growable: false);
}

/// Builds a presentation-ready slide from the canonical family theme and its
/// semantic outline. Every visible item is a first-class SlideElement; no
/// screenshot, flattened background, or browser control is part of the slide.
SlideModel _composeMeasuredTemplateSlide(
  TemplateDefinition template,
  String slideId,
  int index, {
  required bool isPersian,
  required TemplateSlideOutline outline,
}) {
  if (template.measuredLayouts.isEmpty || template.measuredLayouts.length > 120) {
    throw FormatException('The native family layout set is incomplete for ${template.id}.');
  }
  final int slideIndex = index.clamp(0, template.measuredLayouts.length - 1).toInt();
  if (outline.index != slideIndex + 1) {
    throw FormatException('Outline index ${outline.index} does not match slide ${slideIndex + 1} for ${template.id}.');
  }
  if (template.measuredLayouts.length != 20) {
    throw FormatException('The native subject-template layout set is incomplete for ${template.id}.');
  }

  // Family layouts are authored from one LTR coordinate system. Persian slides
  // mirror object geometry once at the end of composition while each paragraph
  // retains its explicit RTL/LTR direction for bidirectional text shaping.
  final bool rtl = template.resolvePersian(isPersian);
  final String direction = rtl ? 'rtl' : 'ltr';
  final Map<String, Object?> layout = template.measuredLayouts[slideIndex];
  final Map<String, Object?> slideStyle = _readTemplateObjectMap(layout['slide']);
  final String background = _safeColorValue(
    layout['theme'] is Map
        ? _readTemplateObjectMap(layout['theme'])['background']
        : slideStyle['background'],
    template.background,
  );
  final String bodyFont = _safeFontFamily(
    rtl ? template.fontFamilyFa : template.fontFamilyEn,
    rtl ? 'AmitarArabic' : 'AmitarSans',
  );
  final List<String> pointTitles = outline.points(rtl);
  final List<String> pointDetails = outline.details(rtl);
  final String title = outline.title(rtl);
  final String purpose = outline.purpose(rtl);
  // Data visualizations use the same family-specific composition profile as
  // the title, cards, labels, and vector accents. This keeps chart/table
  // proportions coherent instead of leaving them at one fixed size in every
  // subject family.
  final int compositionIndex = _finiteNumber(
    layout['familyCompositionProfile'], 0, min: 0, max: 43,
  ).round();
  final double profileColumn = (compositionIndex % 11).toDouble();
  final double profileRow = (compositionIndex ~/ 11).toDouble();
  final ({double sx, double sy, double dx, double dy}) dataProfile = (
    // Keep visualizations in the same visual scale as adjacent cards. The old
    // 0.90–0.99 range made charts and tables look detached and undersized.
    sx: .965 + profileColumn * .0025,
    sy: .960 + profileRow * .008,
    dx: ((compositionIndex * 7) % 9 - 4).toDouble(),
    dy: ((compositionIndex * 5) % 7 - 3).toDouble(),
  );
  ({double x, double y, double width, double height}) dataGeometry({
    required double x,
    required double y,
    required double width,
    required double height,
    double minX = 64,
    double minY = 250,
  }) {
    final double nextWidth = (width * dataProfile.sx).clamp(24.0, 1450.0).toDouble();
    final double nextHeight = (height * dataProfile.sy).clamp(24.0, 680.0).toDouble();
    return (
      x: ((x + width / 2) - nextWidth / 2 + dataProfile.dx)
          .clamp(minX, 1536.0 - nextWidth).toDouble(),
      y: ((y + height / 2) - nextHeight / 2 + dataProfile.dy)
          .clamp(minY, 770.0 - nextHeight).toDouble(),
      width: nextWidth,
      height: nextHeight,
    );
  }
  final List<SlideElement> elements = <SlideElement>[];
  int zIndex = 0;
  const List<String> elementAnimations = <String>[
    'fade', 'slide', 'zoom', 'pop', 'wipe', 'glow', 'drift', 'reveal',
    'float', 'elastic', 'drop', 'blur', 'swing', 'stretch', 'wave',
  ];
  String animationAt(int ordinal) => elementAnimations[ordinal % elementAnimations.length];
  double animationDurationAt(int ordinal) => .55 + ((ordinal % 5) * .11);

  double number(Map<String, Object?> style, String key, {double fallback = 0, double min = -4000, double max = 5000}) =>
      _finiteNumber(style[key], fallback, min: min, max: max);

  String stringValue(Map<String, Object?> style, String key, String fallback) {
    final Object? value = style[key];
    return value is String && value.length <= 2048 ? value : fallback;
  }

  bool hasVisibleFill(Map<String, Object?> style) {
    final String fill = _safeColorValue(style['fill'], '#00000000');
    final String image = stringValue(style, 'backgroundImage', '');
    return fill != '#00000000' || image.startsWith('linear-gradient') || image.startsWith('radial-gradient');
  }

  void addStyleShape(
    String suffix,
    Map<String, Object?> style, {
    String shape = 'rectangle',
    double? x,
    double? y,
    double? width,
    double? height,
    bool keepWhenTransparent = false,
    bool isBackgroundLayer = false,
  }) {
    final double rawX = x ?? number(style, 'x');
    final double px = rawX;
    final double py = y ?? number(style, 'y');
    final double w = width ?? number(style, 'w');
    final double h = height ?? number(style, 'h');
    if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) return;
    if (!keepWhenTransparent && !hasVisibleFill(style) && number(style, 'borderWidth') <= 0) return;
    final String gradient = stringValue(style, 'backgroundImage', '');
    final String fill = _safeColorValue(style['fill'], '#00000000');
    final String border = _safeColorValue(
      style['borderColor'] ?? style['borderBottomColor'] ?? style['borderTopColor'],
      '#00000000',
    );
    final double generalBorder = number(style, 'borderWidth', max: 80);
    final double topBorder = number(style, 'borderTopWidth', max: 80);
    final double bottomBorder = number(style, 'borderBottomWidth', max: 80);
    final double resolvedBorder = math.max(generalBorder, math.max(topBorder, bottomBorder));
    final int objectOrder = zIndex++;
    elements.add(SlideElement(
      id: '$slideId-native-layout-$suffix',
      type: 'shape',
      x: px,
      y: py,
      width: w,
      height: h,
      shape: shape == 'circle' ? 'ellipse' : shape,
      fill: fill,
      fillGradient: gradient.startsWith('linear-gradient') || gradient.startsWith('radial-gradient') ? gradient : '',
      fillGradientSize: stringValue(style, 'gradientSize', 'auto'),
      fillGradientPosition: stringValue(style, 'gradientPosition', '0% 0%'),
      fillGradientRepeat: stringValue(style, 'gradientRepeat', 'repeat'),
      borderColor: border,
      borderWidth: resolvedBorder,
      radius: number(style, 'borderRadius', fallback: 0, max: 300),
      radiusTopLeft: number(style, 'radiusTopLeft', fallback: -1, min: -1, max: 300),
      radiusTopRight: number(style, 'radiusTopRight', fallback: -1, min: -1, max: 300),
      radiusBottomRight: number(style, 'radiusBottomRight', fallback: -1, min: -1, max: 300),
      radiusBottomLeft: number(style, 'radiusBottomLeft', fallback: -1, min: -1, max: 300),
      opacity: number(style, 'opacity', fallback: 1, min: 0, max: 1),
      boxShadow: stringValue(style, 'boxShadow', ''),
      animation: animationAt(objectOrder),
      animationDuration: animationDurationAt(objectOrder),
      zIndex: objectOrder,
      isBackgroundLayer: isBackgroundLayer,
    ));
  }

  void addStyleText(String suffix, Map<String, Object?> style, String value) {
    final double rawX = number(style, 'x');
    final double y = number(style, 'y');
    final double width = number(style, 'w');
    final double x = rawX;
    final double height = number(style, 'h');
    if (value.trim().isEmpty || width <= 0 || height <= 0) return;
    final String requestedDirection = stringValue(style, 'direction', direction);
    final String resolvedDirection = requestedDirection == 'rtl' || requestedDirection == 'ltr'
        ? requestedDirection : direction;
    final String requestedAlignment = stringValue(style, 'align', 'start');
    final String alignment = const <String>{'left', 'center', 'right', 'justify', 'start', 'end'}.contains(requestedAlignment)
        ? requestedAlignment : 'start';
    final int weight = number(style, 'weight', fallback: 400, min: 100, max: 900).round();
    final int objectOrder = zIndex++;
    elements.add(SlideElement(
      id: '$slideId-native-layout-$suffix',
      type: 'text',
      x: x,
      y: y,
      width: width,
      height: height,
      text: value,
      fill: _safeColorValue(style['fill'], '#00000000'),
      textColor: _safeColorValue(style['color'], template.textColor),
      fontSize: number(style, 'fontSize', fallback: 20, min: 1, max: 300),
      fontWeight: weight,
      bold: weight >= 650,
      lineHeight: number(style, 'lineHeight', fallback: resolvedDirection == 'rtl' ? 1.58 : 1.35, min: .8, max: 3),
      letterSpacing: number(style, 'letterSpacing', min: -20, max: 40),
      fontFamily: _safeFontFamily(stringValue(style, 'fontFamily', bodyFont), bodyFont),
      alignment: alignment,
      direction: resolvedDirection,
      opacity: number(style, 'opacity', fallback: 1, min: 0, max: 1),
      animation: animationAt(objectOrder),
      animationDuration: animationDurationAt(objectOrder),
      zIndex: objectOrder,
    ));
  }

  void addMeasuredPseudoShape(
    String suffix,
    Map<String, Object?> parent,
    Map<String, Object?> pseudo,
  ) {
    if (pseudo.isEmpty) {
      return;
    }
    final double parentX = number(parent, 'x');
    final double parentY = number(parent, 'y');
    final double parentW = number(parent, 'w');
    final double parentH = number(parent, 'h');
    final double pseudoW = number(pseudo, 'width', fallback: parentW);
    final double pseudoH = number(pseudo, 'height', fallback: parentH);
    final double left = number(pseudo, 'left');
    final double top = number(pseudo, 'top', fallback: parentH - number(pseudo, 'bottom') - pseudoH);
    final String backgroundImage = stringValue(pseudo, 'backgroundImage', '');
    final String backgroundColor = _safeColorValue(pseudo['backgroundColor'], '#00000000');
    final Map<String, Object?> mapped = <String, Object?>{
      'x': parentX + left,
      'y': parentY + top,
      'w': pseudoW,
      'h': pseudoH,
      'fill': backgroundColor,
      'backgroundImage': backgroundImage,
      'opacity': number(pseudo, 'opacity', fallback: 1, min: 0, max: 1),
      'borderColor': pseudo['borderColor'] ?? '#00000000',
      'borderWidth': pseudo['borderWidth'] ?? 0,
      'borderRadius': pseudo['borderRadius'] ?? 0,
    };
    addStyleShape(suffix, mapped, shape: 'rectangle', keepWhenTransparent: true);
  }

  // Keep each generated background layer as an editable vector object.
  // Per-layer size, position, and repeat values are retained for export.
  final String slideBackgroundImage = stringValue(slideStyle, 'backgroundImage', '');
  if (slideBackgroundImage.isNotEmpty && slideBackgroundImage != 'none') {
    final String backgroundSize = stringValue(slideStyle, 'backgroundSize', 'auto');
    final String backgroundPosition = stringValue(slideStyle, 'backgroundPosition', '0% 0%');
    final String backgroundRepeat = stringValue(slideStyle, 'backgroundRepeat', 'repeat');
    final List<String> backgroundLayers = _splitCssTopLevel(slideBackgroundImage);
    final List<String> sizeLayers = _splitCssTopLevel(backgroundSize);
    final List<String> positionLayers = _splitCssTopLevel(backgroundPosition);
    final List<String> repeatLayers = _splitCssTopLevel(backgroundRepeat);
    String layerValue(List<String> values, int index, String fallback) =>
        values.isEmpty ? fallback : values[index % values.length].trim();
    final Match? gridSize = RegExp(r'([0-9]+(?:\.[0-9]+)?)px\s+([0-9]+(?:\.[0-9]+)?)px').firstMatch(backgroundSize);
    final bool isMeasuredGrid = gridSize != null && backgroundLayers.length >= 2 &&
        backgroundLayers.take(2).every((String layer) => layer.trimLeft().startsWith('linear-gradient'));
    if (isMeasuredGrid) {
      final Match? colorMatch = RegExp(r'(?:color\(srgb\s+[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{6,8})', caseSensitive: false)
          .firstMatch(backgroundLayers.first);
      final Color? gridColor = colorMatch == null ? null : _cssColorToken(colorMatch.group(0)!);
      final String colorHex = gridColor == null
          ? template.accent
          : '#${gridColor.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
      addStyleShape('slide-background-grid', <String, Object?>{
        'x': 0, 'y': 0,
        'w': number(slideStyle, 'w', fallback: 1600),
        'h': number(slideStyle, 'h', fallback: 900),
        'fill': '#00000000', 'backgroundImage': slideBackgroundImage,
        'gradientSize': backgroundSize,
        'gradientPosition': backgroundPosition,
        'gradientRepeat': backgroundRepeat,
        'borderColor': colorHex, 'borderWidth': 0,
        'borderRadius': (double.tryParse(gridSize.group(1) ?? '') ?? 24).clamp(4, 240).toDouble(),
        'opacity': 1,
      }, shape: 'gridPattern', keepWhenTransparent: true, isBackgroundLayer: true);
    } else {
      for (int layer = backgroundLayers.length - 1; layer >= 0; layer--) {
        final String cssLayer = backgroundLayers[layer].trim();
        if (!cssLayer.startsWith('linear-gradient') && !cssLayer.startsWith('radial-gradient')) continue;
        addStyleShape('slide-background-layer-$layer', <String, Object?>{
          'x': 0, 'y': 0,
          'w': number(slideStyle, 'w', fallback: 1600),
          'h': number(slideStyle, 'h', fallback: 900),
          'fill': '#00000000', 'backgroundImage': cssLayer,
          'gradientSize': layerValue(sizeLayers, layer, 'auto'),
          'gradientPosition': layerValue(positionLayers, layer, '0% 0%'),
          'gradientRepeat': layerValue(repeatLayers, layer, 'repeat'),
          'opacity': 1,
        }, keepWhenTransparent: true, isBackgroundLayer: true);
      }
    }
  }

  // Keep the subtle slide wash as a real editable vector shape.
  final Map<String, Object?> before = _readTemplateObjectMap(slideStyle['before']);
  if (before.isNotEmpty) {
    addStyleShape('slide-wash', before, x: 0, y: 0,
      width: number(slideStyle, 'w', fallback: 1600),
      height: number(slideStyle, 'h', fallback: 900), keepWhenTransparent: true, isBackgroundLayer: true);
  }

  // Two family-specific ambient orbs add depth to the slide canvas.
  final Object? rawOrbs = layout['orbs'];
  if (rawOrbs is List) {
    for (int i = 0; i < rawOrbs.length; i++) {
      final Map<String, Object?> orb = _readTemplateObjectMap(rawOrbs[i]);
      if (orb.isNotEmpty) addStyleShape('orb-$i', orb, shape: stringValue(orb, 'shape', 'ellipse'), isBackgroundLayer: true);
    }
  }

  // The header rule is a narrow independent shape shared by all renderers.
  final Map<String, Object?> header = _readTemplateObjectMap(layout['header']);
  final double headerRule = number(header, 'borderBottomWidth', max: 20);
  if (headerRule > 0) {
    final String ruleColor = _safeColorValue(header['borderBottomColor'], template.accent);
    addStyleShape('header-rule', <String, Object?>{
      'x': header['x'], 'y': number(header, 'y') + number(header, 'h') - headerRule,
      'w': header['w'], 'h': headerRule, 'fill': ruleColor, 'color': ruleColor,
      'opacity': 1, 'borderWidth': 0,
    }, keepWhenTransparent: true, isBackgroundLayer: true);
  }

  // Topic-specific composition geometry is emitted as ordinary editable
  // shape elements, not flattened into a preview image.
  final Object? rawVisuals = layout['visuals'];
  if (rawVisuals is List) {
    for (int visualIndex = 0; visualIndex < rawVisuals.length; visualIndex++) {
      final Map<String, Object?> visual = _readTemplateObjectMap(rawVisuals[visualIndex]);
      final Map<String, Object?> style = _readTemplateObjectMap(visual['style']);
      if (style.isEmpty) continue;
      final String visualShape = stringValue(visual, 'shape', 'rectangle');
      final String suffix = stringValue(visual, 'suffix', 'visual-$visualIndex');
      addStyleShape(suffix, style, shape: visualShape, keepWhenTransparent: true);
    }
  }

  final Map<String, Object?> eyebrowStyle = _readTemplateObjectMap(layout['eyebrow']);
  final String category = rtl ? template.categoryFa : template.categoryEn;
  addStyleText('eyebrow', eyebrowStyle,
    '$category  ·  ${rtl ? 'بخش' : 'SECTION'} ${_localizeDigits((slideIndex + 1).toString().padLeft(2, '0'), rtl)} ${rtl ? 'از' : 'OF'} ${_localizeDigits('20', rtl)}');

  final Map<String, Object?> pageNumberStyle = _readTemplateObjectMap(layout['pageNumber']);
  addStyleText('page-number', pageNumberStyle,
    '${_localizeDigits((slideIndex + 1).toString().padLeft(2, '0'), rtl)}/${_localizeDigits('20', rtl)}');

  final Map<String, Object?> titleMark = _readTemplateObjectMap(layout['titleMark']);
  if (titleMark.isNotEmpty) {
    if (_safeColorValue(titleMark['fill'], '#00000000') == '#00000000' && stringValue(titleMark, 'backgroundImage', '').isNotEmpty) {
      titleMark['fill'] = template.accent;
    }
    addStyleShape('title-mark', titleMark, shape: 'roundedRectangle');
  }

  addStyleText('title', _readTemplateObjectMap(layout['title']), title);
  addStyleText('purpose', _readTemplateObjectMap(layout['purpose']), purpose);

  final Object? rawCards = layout['cards'];
  if (rawCards is! List || rawCards.length > 12 || pointTitles.length != 3 || pointDetails.length != 3) {
    throw FormatException('The native slide composition is incomplete for ${template.id}, slide ${slideIndex + 1}.');
  }
  final String dataPresentation = stringValue(layout, 'dataPresentation', 'cards');
  if (dataPresentation == 'chart' || dataPresentation == 'graph') {
    // Values are explicitly labelled illustrative. The underlying data stays
    // editable in the chart inspector and in supported output formats.
    final List<int> illustrativeValues = _illustrativeTemplateValues(template.familyId, outline.index);
    final String chartData = <String>[
      '${rtl ? 'شاخص' : 'Metric'} | ${rtl ? 'مقدار نمونه' : 'Sample value'}',
      for (int i = 0; i < 3; i++) '${pointTitles[i]} | ${_localizeDigits(illustrativeValues[i].toString(), rtl)}',
    ].join('\n');
    final int objectOrder = zIndex++;
    final String chartType = stringValue(layout, 'chartType', dataPresentation == 'graph' ? 'line' : 'column');
    final ({double x, double y, double width, double height}) frame = dataPresentation == 'graph'
        ? dataGeometry(x: 375, y: 380, width: 1113, height: 360, minX: 300)
        : dataGeometry(x: 140, y: 380, width: 1320, height: 360);
    elements.add(SlideElement(
      id: '$slideId-native-layout-data-$dataPresentation',
      type: 'chart',
      shape: const <String>{'column', 'bar', 'line'}.contains(chartType) ? chartType : (dataPresentation == 'graph' ? 'line' : 'column'),
      x: frame.x,
      y: frame.y,
      width: frame.width,
      height: frame.height,
      text: chartData,
      fill: template.secondary,
      textColor: template.textColor,
      borderColor: template.accent,
      borderWidth: template.borderWidth,
      radius: template.shapeRadius,
      fontFamily: bodyFont,
      fontSize: 19,
      alignment: 'center',
      direction: direction,
      animation: animationAt(objectOrder),
      animationDuration: animationDurationAt(objectOrder),
      zIndex: objectOrder,
    ));
  } else if (dataPresentation == 'table') {
    final List<String> tableRows = <String>[
      '${rtl ? 'موضوع' : 'Topic'} | ${rtl ? 'معیار و کاربرد' : 'Criteria and application'}',
      for (int i = 0; i < 3; i++) '${pointTitles[i].replaceAll('|', '／')} | ${pointDetails[i].replaceAll('|', '／')}',
    ];
    final int objectOrder = zIndex++;
    final ({double x, double y, double width, double height}) frame =
        dataGeometry(x: 140, y: 380, width: 1320, height: 360);
    elements.add(SlideElement(
      id: '$slideId-native-layout-data-table',
      type: 'table',
      x: frame.x, y: frame.y, width: frame.width, height: frame.height,
      text: tableRows.join('\n'),
      fill: template.secondary,
      textColor: template.textColor,
      borderColor: template.accent,
      borderWidth: template.borderWidth,
      radius: template.shapeRadius,
      fontFamily: bodyFont,
      fontSize: 18,
      bold: false,
      alignment: 'center',
      direction: direction,
      animation: animationAt(objectOrder),
      animationDuration: animationDurationAt(objectOrder),
      zIndex: objectOrder,
    ));
  }

  // Cards are optional and have independent geometries. A slide may contain
  // no cards (chart/table/cover), one hero card, or several unequal panels.
  final List<Object?> uniqueContentCards = rawCards.length > pointTitles.length && rawCards.length == pointTitles.length * 2
      ? <Object?>[for (int i = 0; i < rawCards.length; i += 2) rawCards[i]]
      : rawCards.take(pointTitles.length).toList(growable: false);
  for (int i = 0; i < uniqueContentCards.length; i++) {
    final Map<String, Object?> card = _readTemplateObjectMap(uniqueContentCards[i]);
    final Map<String, Object?> surface = _readTemplateObjectMap(card['card']);
    final Map<String, Object?> indexStyle = _readTemplateObjectMap(card['index']);
    final Map<String, Object?> titleStyle = _readTemplateObjectMap(card['title']);
    final Map<String, Object?> bodyStyle = _readTemplateObjectMap(card['body']);
    final int contentIndex = i % pointTitles.length;
    addStyleShape('card-$i-surface', surface, shape: 'roundedRectangle');
    addMeasuredPseudoShape('card-$i-accent', surface, _readTemplateObjectMap(surface['before']));
    addStyleText('card-$i-index', indexStyle, _localizeDigits((i + 1).toString().padLeft(2, '0'), rtl));
    addStyleText('card-$i-title', titleStyle, pointTitles[contentIndex]);
    addStyleText('card-$i-body', bodyStyle, pointDetails[contentIndex]);
  }

  // Optional overlay labels are used for chapter markers, KPI anchors and
  // closure signatures. Their text switches by document language.
  final Object? rawLabels = layout['labels'];
  if (rawLabels is List) {
    for (int labelIndex = 0; labelIndex < rawLabels.length; labelIndex++) {
      final Map<String, Object?> label = _readTemplateObjectMap(rawLabels[labelIndex]);
      final Map<String, Object?> style = _readTemplateObjectMap(label['style']);
      final String value = stringValue(label, rtl ? 'textFa' : 'textEn', '');
      addStyleText('layout-label-$labelIndex', style, value);
    }
  }

  final Map<String, Object?> note = _readTemplateObjectMap(layout['editableNote']);
  final Map<String, Object?> notePanel = _readTemplateObjectMap(note['panel']);
  final Map<String, Object?> noteContent = _readTemplateObjectMap(note['content']);
  if (notePanel.isNotEmpty) addStyleShape('editable-note-panel', notePanel, shape: 'roundedRectangle');
  String noteText = stringValue(note, 'textContent', '');
  if (dataPresentation == 'chart' || dataPresentation == 'graph') {
    noteText = rtl
        ? 'نمایش داده‌ها نمونه است؛ برای تحلیل واقعی، مقادیر را با داده‌های معتبر جایگزین کنید.'
        : 'Illustrative data only; replace the sample values with validated data for real analysis.';
  } else if (dataPresentation == 'table') {
    noteText = rtl
        ? 'جدول داده‌محور و کاملاً قابل ویرایش است؛ محتوا را متناسب با موضوع ارائه تغییر دهید.'
        : 'This is an editable data table; adapt its contents to the presentation topic.';
  }
  if (noteContent.isNotEmpty) addStyleText('editable-note', noteContent, noteText);

  final Map<String, Object?> speakerPanel = _readTemplateObjectMap(layout['speakerPanel']);
  if (speakerPanel.isNotEmpty) addStyleShape('speaker-panel', speakerPanel, shape: 'roundedRectangle');
  final Map<String, Object?> speakerSummary = _readTemplateObjectMap(layout['speakerSummary']);
  if (speakerSummary.isNotEmpty) {
    addStyleText('speaker-summary', speakerSummary, rtl ? 'یادداشت ارائه‌دهنده' : 'SPEAKER NOTES');
  }

  final Map<String, Object?> footer = _readTemplateObjectMap(layout['footer']);
  final double footerRuleWidth = number(footer, 'borderTopWidth', max: 20);
  if (footer.isNotEmpty && footerRuleWidth > 0) {
    final String footerRuleColor = _safeColorValue(footer['borderTopColor'], template.accent);
    addStyleShape('footer-rule', <String, Object?>{
      'x': footer['x'], 'y': footer['y'], 'w': footer['w'], 'h': footerRuleWidth,
      'fill': footerRuleColor, 'color': footerRuleColor, 'opacity': 1, 'borderWidth': 0,
    }, keepWhenTransparent: true);
  }
  final Object? footerChildren = layout['footerChildren'];
  if (footerChildren is List) {
    for (int i = 0; i < footerChildren.length; i++) {
      final Map<String, Object?> child = _readTemplateObjectMap(footerChildren[i]);
      final String childText = stringValue(child, 'textContent', i == 0 ? 'AmitarSlides' : (rtl ? 'قالب ارائهٔ قابل ویرایش' : 'Editable presentation template'));
      addStyleText('footer-label-$i', child, childText);
    }
  }

  if (rtl) {
    // The family geometry is authored once in LTR coordinates. Mirror each
    // independent object as a group for Persian so card order, visual reading
    // flow, decorations, tables and charts follow the RTL start edge.
    const double canvasWidth = 1600;
    for (int elementIndex = 0; elementIndex < elements.length; elementIndex++) {
      final SlideElement element = elements[elementIndex];
      elements[elementIndex] = element.copyWith(
        x: canvasWidth - element.x - element.width,
        rotation: -element.rotation,
        direction: element.direction,
      );
    }
  }

  final Object? requestedTransition = layout['transition'];
  const Set<String> allowedTransitions = <String>{
    'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe', 'reveal',
    'cover', 'uncover', 'rotate', 'blur', 'cube', 'split', 'flash', 'glide',
    'drop', 'swirl', 'curtain', 'checker',
  };
  return SlideModel(
    id: slideId,
    title: title,
    background: background,
    backgroundImageData: '',
    canvasRadius: number(slideStyle, 'borderRadius', max: 200),
    canvasShadow: stringValue(slideStyle, 'boxShadow', ''),
    templateSlideIndex: slideIndex,
    templateId: template.id,
    elements: elements,
    speakerNotes: outline.speakerNote(rtl),
    transition: requestedTransition is String && allowedTransitions.contains(requestedTransition) ? requestedTransition : 'fade',
    transitionDuration: number(layout, 'transitionDuration', fallback: .72, min: .15, max: 5),
  );
}

Map<String, Object?> _readTemplateObjectMap(Object? value) {
  if (value is! Map) return <String, Object?>{};
  return value.map<String, Object?>((dynamic key, dynamic item) => MapEntry<String, Object?>(key.toString(), item));
}

List<Map<String, Object?>> _readTemplateMapList(Object? value) {
  if (value is! List) return const <Map<String, Object?>>[];
  // The canonical catalogue passes the same immutable, prevalidated layout
  // list to every locale variant. Reuse it instead of sanitizing thousands of
  // identical measured objects again for each of the 176 entries.
  if (value is List<Map<String, Object?>>) {
    return List<Map<String, Object?>>.unmodifiable(value);
  }
  final List<Map<String, Object?>> result = <Map<String, Object?>>[];
  for (final Object? item in value) {
    final Map<String, Object?> parsed = _readTemplateSlideLayout(item) ?? <String, Object?>{};
    if (parsed.isEmpty) throw const FormatException('A native template page is invalid.');
    result.add(Map<String, Object?>.unmodifiable(parsed));
  }
  return List<Map<String, Object?>>.unmodifiable(result);
}

/// Loads the final 44 native-Dart families. Every family provides four modes:
/// Persian/English × light/dark. The built-in family layout engine owns the complete visual system; no external
/// template files, HTML, JSON, image-background, or remote input is loaded.
List<Map<String, Object?>> _fallbackNativeFamilyLayouts({
  required String background,
  required String accent,
  required String groupId,
  required String theme,
  int familyOrderIndex = 0,
}) => native_templates.buildNativeRecoveryLayouts(
  familyGroupId: groupId,
  theme: theme,
  accent: accent,
  background: background,
  familyOrderIndex: familyOrderIndex,
);

Future<List<TemplateDefinition>> loadNativeTemplateCatalog({AssetBundle? bundle}) async {
  // The generated registry is the single source of truth. This loader is
  // intentionally tolerant: one malformed variant is normalized instead of
  // aborting all 176 entries and leaving the gallery empty.
  // Rebuild from canonical family functions if top-level bundle initialization
  // failed; the resilient builder normalizes individual malformed family data.
  final List<Map<String, Object?>> families = _nativeTemplateBundlesSafely();
  const List<String> languages = <String>['fa', 'en'];
  const List<String> themes = <String>['light', 'dark'];
  final List<TemplateDefinition> result = <TemplateDefinition>[];
  final Set<String> seen = <String>{};

  for (int familyIndex = 0; familyIndex < families.length; familyIndex++) {
    final Map<String, Object?> family = families[familyIndex];
    final String familyId = _safeIdentifier(family['familyId'], 'native-family-${familyIndex + 1}');
    if (!seen.add(familyId)) continue;
    final String groupId = _safeIdentifier(family['familyGroupId'], familyId);
    final String nameFa = _boundedString(family['nameFa'], familyId, 160);
    final String nameEn = _boundedString(family['nameEn'], familyId, 160);
    final String descriptionFa = _boundedString(family['overviewFa'], '', 500);
    final String descriptionEn = _boundedString(family['overviewEn'], '', 500);
    final String categoryFa = _boundedString(family['categoryFa'], 'عمومی', 100);
    final String categoryEn = _boundedString(family['categoryEn'], 'General', 100);
    final String familyAccent = _safeColorValue(family['accent'], '#397DEB');
    final Object? variantsRaw = family['variants'];
    final List<Map<String, Object?>> variants = variantsRaw is List
        ? variantsRaw.whereType<Map>().map((Map raw) => _readTemplateObjectMap(raw)).toList(growable: false)
        : const <Map<String, Object?>>[];

    for (final String language in languages) {
      for (final String theme in themes) {
        Map<String, Object?>? sourceVariant;
        for (final Map<String, Object?> candidate in variants) {
          if (candidate['languageCode'] == language && candidate['variant'] == theme) {
            sourceVariant = candidate;
            break;
          }
        }
        final String variantId = '$familyId-$language-$theme';
        final bool dark = theme == 'dark';
        final String background = _safeColorValue(
          sourceVariant?['background'],
          dark ? '#0B1728' : '#F4F7FB',
        );
        final String accent = _safeColorValue(sourceVariant?['accent'], familyAccent);
        final String secondary = _safeColorValue(sourceVariant?['secondary'], dark ? '#1A3045' : '#EAF2F8');
        final String textColor = _safeColorValue(sourceVariant?['textColor'], dark ? '#F3F7FC' : '#172B43');

        List<Map<String, Object?>> layouts;
        try {
          layouts = _readTemplateMapList(sourceVariant?['measuredLayouts']);
        } catch (_) {
          layouts = const <Map<String, Object?>>[];
        }
        if (layouts.length != native_templates.nativeFamilySlideCount || layouts.any((Map<String, Object?> layout) {
          final Object? cards = layout['cards'];
          final Object? slide = layout['slide'];
          final Object? layoutType = layout['layoutType'];
          final Object? transition = layout['transition'];
          final Object? dataPresentation = layout['dataPresentation'];
          return cards is! List || cards.length > 12 || slide is! Map ||
              layoutType is! String || layoutType.trim().isEmpty ||
              transition is! String || transition.trim().isEmpty ||
              !const <String>{'cards', 'chart', 'table', 'graph'}.contains(dataPresentation) ||
              cards.any((Object? card) => card is! Map);
        })) {
          layouts = _fallbackNativeFamilyLayouts(
            background: background, accent: accent, groupId: groupId, theme: theme,
            familyOrderIndex: familyIndex,
          );
        }

        final Map<String, Object?> rawTokens = _readTemplateObjectMap(sourceVariant?['designTokens']);
        final Map<String, Object?> designTokens = <String, Object?>{
          ...rawTokens,
          'nativeDart': true,
          'familyGroupId': groupId,
          'layoutEngine': 'native-family-layout-v1',
          'slideCount': native_templates.nativeFamilySlideCount,
          'paletteId': rawTokens['paletteId'] is String ? rawTokens['paletteId'] : 'aurora',
        };
        final TemplateDefinition template = TemplateDefinition(
          id: variantId,
          familyId: familyId,
          nameFa: nameFa,
          nameEn: nameEn,
          descriptionFa: descriptionFa,
          descriptionEn: descriptionEn,
          categoryFa: categoryFa,
          categoryEn: categoryEn,
          background: background,
          accent: accent,
          secondary: secondary,
          textColor: textColor,
          variant: theme,
          dark: dark,
          layout: 'native-dart-family',
          kind: 'cover',
          languageCode: language,
          fontFamilyFa: _safeFontFamily(sourceVariant?['fontFamilyFa'], 'AmitarArabic'),
          fontFamilyEn: _safeFontFamily(sourceVariant?['fontFamilyEn'], 'AmitarSans'),
          titleFontFamilyFa: _safeFontFamily(sourceVariant?['titleFontFamilyFa'], 'AmitarNaskh'),
          titleFontFamilyEn: _safeFontFamily(sourceVariant?['titleFontFamilyEn'], 'AmitarSans'),
          codeFontFamily: _safeFontFamily(sourceVariant?['codeFontFamily'], 'AmitarMono'),
          directionFa: 'rtl',
          directionEn: 'ltr',
          cardStyle: _normalizeCardStyle(_boundedString(sourceVariant?['cardStyle'], 'featureCard', 40)),
          cardRadius: _finiteNumber(sourceVariant?['cardRadius'], 24, min: 0, max: 120),
          shapeRadius: _finiteNumber(sourceVariant?['shapeRadius'], 20, min: 0, max: 120),
          borderWidth: _finiteNumber(sourceVariant?['borderWidth'], 1, min: 0, max: 16),
          shapeStyle: 'soft',
          iconStyle: 'fluent-regular',
          fontAssets: _defaultTemplateFontAssets,
          designTokens: designTokens,
          familyVisualStyle: _readTemplateObjectMap(sourceVariant?['familyVisualStyle']).isEmpty
              ? <String, Object?>{'familyGroupId': groupId, 'theme': theme, 'language': language}
              : _readTemplateObjectMap(sourceVariant?['familyVisualStyle']),
          measuredLayouts: layouts,
        );
        result.add(template);
      }
    }
  }
  final Set<String> loadedFamilies = result.map((TemplateDefinition item) => item.familyId).toSet();
  // Rebuild any omitted slot from the corresponding family rather than
  // returning an empty list. This is intentionally a last-resort guard; the
  // native builder normally emits exactly four variants for each of 44 IDs.
  if (result.length != native_templates.nativeTemplateVariantCount ||
      loadedFamilies.length != native_templates.nativeFamilyCount) {
    final Map<String, Map<String, Object?>> familyById = <String, Map<String, Object?>>{
      for (final Map<String, Object?> family in families)
        _safeIdentifier(family['familyId'], ''): family,
    };
    final Set<String> loadedVariantIds = result.map((TemplateDefinition item) => item.id).toSet();
    for (final MapEntry<String, Map<String, Object?>> familyEntry in familyById.entries) {
      for (final String language in languages) {
        for (final String theme in themes) {
          final String id = '${familyEntry.key}-$language-$theme';
          if (loadedVariantIds.contains(id)) continue;
          final Map<String, Object?> family = familyEntry.value;
          final String groupId = _safeIdentifier(family['familyGroupId'], familyEntry.key);
          final bool dark = theme == 'dark';
          final String background = dark ? '#0B1728' : '#F4F7FB';
          final String accent = _safeColorValue(family['accent'], '#397DEB');
          final String secondary = dark ? '#1A3045' : '#EAF2F8';
          final String textColor = dark ? '#F3F7FC' : '#172B43';
          final int recoveryFamilyIndex = families.indexWhere((Map<String, Object?> item) =>
            _safeIdentifier(item['familyId'], '') == familyEntry.key);
          final int safeRecoveryIndex = recoveryFamilyIndex < 0 ? 0 : recoveryFamilyIndex;
          final int visualProfile = safeRecoveryIndex % 7;
          final TemplateDefinition recovered = TemplateDefinition(
            id: id,
            familyId: familyEntry.key,
            nameFa: _boundedString(family['nameFa'], 'قالب بازیابی', 160),
            nameEn: _boundedString(family['nameEn'], 'Recovery template', 160),
            descriptionFa: _boundedString(family['overviewFa'], '', 500),
            descriptionEn: _boundedString(family['overviewEn'], '', 500),
            categoryFa: _boundedString(family['categoryFa'], 'عمومی', 100),
            categoryEn: _boundedString(family['categoryEn'], 'General', 100),
            background: background, accent: accent, secondary: secondary, textColor: textColor,
            variant: theme, dark: dark, layout: 'native-dart-family', kind: 'cover', languageCode: language,
            fontFamilyFa: 'AmitarArabic', fontFamilyEn: 'AmitarSans',
            titleFontFamilyFa: 'AmitarNaskh', titleFontFamilyEn: 'AmitarSans', codeFontFamily: 'AmitarMono',
            directionFa: 'rtl', directionEn: 'ltr', cardStyle: 'featureCard', cardRadius: 24,
            shapeRadius: 20, borderWidth: 1, shapeStyle: 'soft', iconStyle: 'fluent-regular',
            designTokens: <String, Object?>{'nativeDart': true, 'familyGroupId': groupId, 'visualProfile': visualProfile, 'paletteId': 'aurora'},
            familyVisualStyle: <String, Object?>{'familyGroupId': groupId, 'visualProfile': visualProfile, 'theme': theme, 'language': language},
            measuredLayouts: _fallbackNativeFamilyLayouts(
              background: background, accent: accent, groupId: groupId, theme: theme,
              familyOrderIndex: safeRecoveryIndex,
            ),
          );
          result.add(recovered);
          loadedVariantIds.add(id);
        }
      }
    }
  }
  if (result.length != native_templates.nativeTemplateVariantCount ||
      result.map((TemplateDefinition item) => item.familyId).toSet().length != native_templates.nativeFamilyCount) {
    throw FormatException('Native recovery catalogue is incomplete: ${result.length} variants. ${native_templates.nativeFamilyCount} families are required.');
  }
  return List<TemplateDefinition>.unmodifiable(result);
}



// ============================================================================
// SCREENS — slideshow presentation
// ============================================================================

class PresentationScreen extends StatefulWidget {
  const PresentationScreen({required this.controller, required this.initialIndex, super.key});
  final AppController controller;
  final int initialIndex;
  @override
  State<PresentationScreen> createState() => _PresentationScreenState();
}

class _PresentationScreenState extends State<PresentationScreen> {
  late final PageController _pageController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final List<SlideModel> visible = widget.controller.document.slides.where((SlideModel s) => !s.hidden).toList();
    if (visible.isEmpty || widget.initialIndex == 0) {
      _index = 0;
    } else {
      final int selectedVisibleIndex = visible.indexWhere((SlideModel s) => s.id == widget.controller.currentSlide.id);
      _index = selectedVisibleIndex >= 0 ? selectedVisibleIndex : widget.initialIndex.clamp(0, visible.length - 1).toInt();
    }
    _pageController = PageController(initialPage: _index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_enterImmersiveMode());
    });
  }

  Future<void> _enterImmersiveMode() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } catch (_) {
      // Desktop and browser hosts may not expose native system UI controls.
    }
  }

  Future<void> _restoreSystemUi() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {
      // It is safe to close presentation mode when the host has no system UI.
    }
  }

  void _closePresentation() {
    if (mounted) Navigator.of(context).maybePop();
  }

  int get _visibleSlideCount => math.max(1, widget.controller.document.slides.where((SlideModel slide) => !slide.hidden).length).toInt();

  void _nextSlide() {
    if (_index < _visibleSlideCount - 1 && _pageController.hasClients) {
      _pageController.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeInOutCubic);
    }
  }

  void _previousSlide() {
    if (_index > 0 && _pageController.hasClients) {
      _pageController.previousPage(duration: const Duration(milliseconds: 320), curve: Curves.easeInOutCubic);
    }
  }

  KeyEventResult _handlePresentationKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _closePresentation();
      return KeyEventResult.handled;
    }
    final bool rtl = widget.controller.localeCode == 'fa';
    final bool forwardArrow = rtl ? key == LogicalKeyboardKey.arrowLeft : key == LogicalKeyboardKey.arrowRight;
    final bool backwardArrow = rtl ? key == LogicalKeyboardKey.arrowRight : key == LogicalKeyboardKey.arrowLeft;
    if (forwardArrow || key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter) {
      _nextSlide();
      return KeyEventResult.handled;
    }
    if (backwardArrow || key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.pageUp || key == LogicalKeyboardKey.backspace) {
      _previousSlide();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildTransitionedSlide(BuildContext context, SlideModel slide, int index, double width, double height) {
    final Widget canvas = SlideThumbnail(
      slide: slide,
      slideWidth: width,
      slideHeight: height,
      animateElements: _motionEnabled(context, widget.controller),
    );
    final String effect = slide.transition;
    if (!_motionEnabled(context, widget.controller) || effect == 'none' || index != _index) return canvas;
    final double durationValue = slide.transitionDuration.isFinite ? slide.transitionDuration.clamp(.1, 5).toDouble() : .9;
    final bool rtl = widget.controller.localeCode == 'fa';
    final double sign = rtl ? -1 : 1;
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>('${slide.id}-$_index-$effect'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: (durationValue * 1000).round()),
      curve: switch (effect) {
        'elastic' => Curves.elasticOut,
        'drop' || 'bounce' => Curves.bounceOut,
        'flash' => Curves.easeInOutSine,
        _ => Curves.easeOutCubic,
      },
      builder: (BuildContext context, double value, Widget? child) {
        final double t = value.clamp(0, 1).toDouble();
        final Widget content = child ?? const SizedBox.shrink();
        final double fade = t.clamp(0, 1).toDouble();
        switch (effect) {
          case 'fade':
          case 'dissolve':
            return Opacity(opacity: fade, child: content);
          case 'slide':
          case 'glide':
            return Opacity(opacity: fade, child: Transform.translate(offset: Offset(sign * (1 - t) * width * (effect == 'glide' ? .12 : .065), (1 - t) * (effect == 'glide' ? height * .035 : 0)), child: content));
          case 'push':
            return Opacity(opacity: fade, child: Transform.translate(offset: Offset(0, (1 - t) * height * .08), child: content));
          case 'zoom':
            return Opacity(opacity: fade, child: Transform.scale(scale: .72 + .28 * t, child: content));
          case 'flip':
            return Opacity(opacity: fade, child: Transform(transform: Matrix4.identity()..setEntry(3, 2, .001)..rotateY((1 - t) * sign * math.pi / 2.15), alignment: Alignment.center, child: content));
          case 'cube':
            return ClipRect(child: Transform(transform: Matrix4.identity()..setEntry(3, 2, .001)..rotateY((1 - t) * sign * math.pi / 2.8)..translateByDouble((1 - t) * sign * width * .14, 0, 0, 1), alignment: Alignment.center, child: content));
          case 'rotate':
            return Opacity(opacity: fade, child: Transform.rotate(angle: (1 - t) * sign * math.pi / 8, child: Transform.scale(scale: .84 + .16 * t, child: content)));
          case 'blur':
            return ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: (1 - t) * 16, sigmaY: (1 - t) * 16), child: Opacity(opacity: fade, child: content));
          case 'wipe':
            return ClipRect(child: Align(alignment: rtl ? Alignment.centerRight : Alignment.centerLeft, widthFactor: t == 0 ? .001 : t, child: content));
          case 'reveal':
            return ClipPath(clipper: _CircularRevealClipper(progress: t), child: content);
          case 'cover':
            return ClipRect(child: Transform.translate(offset: Offset(sign * (1 - t) * width, 0), child: content));
          case 'uncover':
            return ClipRect(child: Stack(children: <Widget>[Positioned.fill(child: content), Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Theme.of(context).colorScheme.surface.withValues(alpha: 1 - t))))]));
          case 'split':
            return ClipRect(child: Align(alignment: Alignment.center, widthFactor: t == 0 ? .001 : t, child: content));
          case 'flash':
            return Stack(children: <Widget>[Positioned.fill(child: content), Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Colors.white.withValues(alpha: (math.sin(t * math.pi) * .8).clamp(0, .8)))))]);
          case 'drop':
            return Opacity(opacity: fade, child: Transform.translate(offset: Offset(0, -(1 - Curves.bounceOut.transform(t)) * height * .12), child: content));
          case 'swirl':
            return Opacity(opacity: fade, child: Transform.rotate(angle: (1 - t) * sign * math.pi * 1.35, child: Transform.scale(scale: .55 + .45 * t, child: content)));
          case 'curtain':
            return ClipRect(child: Align(alignment: Alignment.center, widthFactor: t == 0 ? .001 : t, child: content));
          case 'checker':
            return Opacity(opacity: fade, child: Transform.scale(scale: .92 + .08 * t, child: content));
          default:
            return Opacity(opacity: fade, child: content);
        }
      },
      child: canvas,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    unawaited(_restoreSystemUi());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<SlideModel> visibleSlides = widget.controller.document.slides.where((SlideModel s) => !s.hidden).toList();
    final List<SlideModel> visible = visibleSlides.isEmpty ? <SlideModel>[widget.controller.currentSlide] : visibleSlides;
    final bool isFa = widget.controller.localeCode == 'fa';
    return Dialog.fullscreen(
      backgroundColor: const Color(0xFF080D17),
      child: Focus(
        autofocus: true,
        onKeyEvent: _handlePresentationKey,
        child: Stack(children: <Widget>[
          PageView.builder(
            controller: _pageController,
            itemCount: visible.length,
            onPageChanged: (int value) => setState(() => _index = value),
            itemBuilder: (BuildContext context, int index) => Center(
              child: AspectRatio(
                aspectRatio: widget.controller.document.width / widget.controller.document.height,
                child: _buildTransitionedSlide(context, visible[index], index, widget.controller.document.width, widget.controller.document.height),
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Directionality(
                textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      onPressed: _index > 0 ? _previousSlide : null,
                      icon: Icon(isFa ? Icons.chevron_right : Icons.chevron_left, size: 19),
                      tooltip: isFa ? 'اسلاید قبلی' : 'Previous slide',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                      style: IconButton.styleFrom(backgroundColor: const Color(0xCC23334D), foregroundColor: Colors.white),
                    ),
                    const SizedBox(width: 5),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        '${_index + 1} / ${visible.length}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontFeatures: <ui.FontFeature>[ui.FontFeature.tabularFigures()]),
                      ),
                    ),
                    const SizedBox(width: 5),
                    IconButton(
                      onPressed: _index < visible.length - 1 ? _nextSlide : null,
                      icon: Icon(isFa ? Icons.chevron_left : Icons.chevron_right, size: 19),
                      tooltip: isFa ? 'اسلاید بعدی' : 'Next slide',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                      style: IconButton.styleFrom(backgroundColor: const Color(0xCC23334D), foregroundColor: Colors.white),
                    ),
                    const SizedBox(width: 5),
                    IconButton(
                      onPressed: widget.controller.exportInProgress
                          ? null
                          : () => unawaited(widget.controller.printPresentation(context)),
                      icon: const Icon(Icons.print_outlined, size: 16),
                      tooltip: isFa ? 'چاپ / PDF' : 'Print / PDF',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                      style: IconButton.styleFrom(backgroundColor: const Color(0xCC23334D), foregroundColor: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _CircularRevealClipper extends CustomClipper<Path> {
  const _CircularRevealClipper({required this.progress});
  final double progress;
  @override
  Path getClip(Size size) {
    final double radius = math.sqrt(size.width * size.width + size.height * size.height) * progress.clamp(0.0, 1.0).toDouble();
    return Path()..addOval(Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: radius));
  }
  @override
  bool shouldReclip(covariant _CircularRevealClipper oldClipper) => oldClipper.progress != progress;
}

// ============================================================================
// SCREENS — editor shell
// ============================================================================

class CanvasFocusPage extends StatefulWidget {
  const CanvasFocusPage({required this.controller, super.key});
  final AppController controller;

  @override
  State<CanvasFocusPage> createState() => _CanvasFocusPageState();
}

class _CanvasFocusPageState extends State<CanvasFocusPage> {
  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky).catchError((Object _) {}));
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (BuildContext context, Widget? child) {
      final bool fa = controller.localeCode == 'fa';
      final ColorScheme scheme = Theme.of(context).colorScheme;
      return Scaffold(
        backgroundColor: const Color(0xFF0B1020),
        body: Stack(fit: StackFit.expand, children: <Widget>[
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 64, 12, 46),
              child: SlideCanvas(
                key: const ValueKey<String>('fullscreen-slide-canvas'),
                controller: controller,
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 10,
            right: 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AcrylicBackdrop(
                blur: 22,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: .42),
                    border: Border.all(color: Colors.white.withValues(alpha: .18)),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(children: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('canvas-focus-exit'),
                      tooltip: fa ? 'خروج از تمام‌صفحه' : 'Exit fullscreen',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.fullscreen_exit_rounded),
                    ),
                    const SizedBox(width: 5),
                    Expanded(child: Text(
                      '${fa ? 'اسلاید' : 'Slide'} ${_localizeDigits((controller.selectedSlideIndex + 1).toString(), fa)}  •  ${controller.currentSlide.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                    )),
                    IconButton(tooltip: fa ? 'کوچک‌نمایی' : 'Zoom out', onPressed: () => controller.setCanvasZoom(controller.canvasZoom - .1), icon: const Icon(Icons.remove_rounded)),
                    Text('${(controller.canvasZoom * 100).round()}%', style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w900)),
                    IconButton(tooltip: fa ? 'بزرگ‌نمایی' : 'Zoom in', onPressed: () => controller.setCanvasZoom(controller.canvasZoom + .1), icon: const Icon(Icons.add_rounded)),
                    IconButton(tooltip: fa ? 'تناسب با صفحه' : 'Fit to view', onPressed: () => controller.setCanvasZoom(1), icon: const Icon(Icons.fit_screen_rounded)),
                    IconButton(tooltip: fa ? 'شبکه' : 'Grid', onPressed: controller.toggleGridFromUi, icon: Icon(controller.showGrid ? Icons.grid_on_rounded : Icons.grid_off_rounded)),
                  ]),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 7,
            left: 10,
            right: 10,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: AcrylicBackdrop(
                  blur: 22,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: scheme.surface.withValues(alpha: .34), border: Border.all(color: Colors.white.withValues(alpha: .14)), borderRadius: BorderRadius.circular(30)),
                    child: Text(
                      fa ? 'ویرایش فعال است · برای انتخاب و جابه‌جایی عناصر از اشاره‌گر استفاده کنید' : 'Editing is enabled · Select and move slide objects directly',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white.withValues(alpha: .9)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );
    },
  );
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({required this.controller, super.key});
  final AppController controller;
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final TextEditingController _titleController = TextEditingController();
  bool _slideDockExpanded = true;
  bool _inspectorDockExpanded = true;
  static const List<String> _tabsFa = <String>['خانه','درج','طراحی','متن','تصویر','شکل','ابزارها','کارت','انیمیشن','گذر','چیدمان','اسلاید','نمایش','نما','بازبینی'];
  static const List<String> _tabsEn = <String>['Home','Insert','Design','Text','Image','Shape','Tools','Card','Animations','Transitions','Arrange','Slide','Slide show','View','Review'];
  static const List<IconData> _tabIcons = <IconData>[
    FluentIcons.home_24_regular, FluentIcons.add_24_regular,
    FluentIcons.design_ideas_24_regular, FluentIcons.text_t_24_regular, FluentIcons.image_24_regular,
    FluentIcons.shapes_24_regular, Icons.build_circle_outlined, FluentIcons.card_ui_24_regular, FluentIcons.gif_24_regular,
    FluentIcons.slide_transition_24_regular, FluentIcons.align_top_24_regular, FluentIcons.slide_add_24_regular,
    FluentIcons.slide_grid_24_regular, Icons.zoom_out_map_rounded, Icons.fact_check_rounded,
  ];

  @override
  void initState() { super.initState(); _titleController.text = widget.controller.document.title; }
  @override
  void dispose() { _titleController.dispose(); super.dispose(); }

  void _openSettings(BuildContext context, AppController controller) {
    Navigator.of(context).push<void>(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (BuildContext routeContext, Animation<double> animation, Animation<double> secondaryAnimation) => SettingsPage(controller: controller),
      transitionsBuilder: (BuildContext routeContext, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic), child: child),
    ));
  }

  void _openAbout(BuildContext context, AppController controller) {
    Navigator.of(context).push<void>(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (BuildContext routeContext, Animation<double> animation, Animation<double> secondaryAnimation) => AboutPage(controller: controller),
      transitionsBuilder: (BuildContext routeContext, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic), child: child),
    ));
  }

  void _openCanvasFocus(BuildContext context, AppController controller) {
    Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => CanvasFocusPage(controller: controller)));
  }

  Widget _activeTools(BuildContext context, AppController c) {
    switch (c.activeTabIndex) {
      case 0: return buildHomeTools(context, c);
      case 1: return buildInsertTools(context, c);
      case 2: return buildDesignTools(context, c);
      case 3: return buildTextTools(context, c);
      case 4: return buildImageTools(context, c);
      case 5: return buildShapeTools(context, c);
      case 6: return buildDataTools(context, c);
      case 7: return buildCardTools(context, c);
      case 8: return buildAnimationTools(context, c);
      case 9: return buildTransitionsTools(context, c);
      case 10: return buildArrangeTools(context, c);
      case 11: return buildSlideTools(context, c);
      case 12: return buildSlideshowTools(context, c);
      case 13: return buildViewTools(context, c);
      case 14: return buildReviewTools(context, c);
      default: return buildHomeTools(context, c);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppController c = widget.controller;
    return Focus(
      autofocus: true,
      onKeyEvent: (FocusNode node, KeyEvent event) => _handleEditorKey(c, event),
      child: AnimatedBuilder(
      animation: c,
      builder: (BuildContext context, Widget? child) {
        final bool fa = c.localeCode == 'fa';
        if (_titleController.text != c.document.title) _titleController.text = c.document.title;
        return Scaffold(
          body: SafeArea(child: Column(children: <Widget>[
            _topBar(context, c, fa),
            _tabBar(context, c, fa),
            AnimatedSize(
              duration: _motionEnabled(context, c) ? const Duration(milliseconds: 220) : Duration.zero,
              curve: Curves.easeInOutCubic,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              child: c.ribbonExpanded
                  ? SizedBox(
                      key: const ValueKey<String>('editor-ribbon-panel'),
                      child: AnimatedSwitcher(
                        duration: _motionEnabled(context, c) ? const Duration(milliseconds: 220) : Duration.zero,
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: KeyedSubtree(key: ValueKey<int>(c.activeTabIndex), child: _activeTools(context, c)),
                      ),
                    )
                  : const SizedBox(key: ValueKey<String>('editor-ribbon-collapsed'), width: double.infinity, height: 0),
            ),
            Expanded(child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              final bool phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
              if (phoneLayout) {
                final double mobileWidth = MediaQuery.sizeOf(context).width;
                // The mobile inspector and slide rail receive a little more
                // width. Only the viewport changes; slide geometry does not.
                final ({double slides, double properties}) dockWidths = amitarMobileDockWidths(mobileWidth);
                final double mobileSlideDockWidth = dockWidths.slides;
                return Row(children: <Widget>[
                  AnimatedContainer(
                    key: const ValueKey<String>('mobile-slides-side-dock'),
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutCubic,
                    width: _slideDockExpanded ? mobileSlideDockWidth : 36,
                    child: _slideDockExpanded
                        ? _sidePanel(
                            context, c, fa,
                            compact: true,
                            phone: true,
                            onCollapse: () => setState(() => _slideDockExpanded = false),
                          )
                        : _collapsedDock(
                            context, fa,
                            icon: FluentIcons.slide_grid_24_regular,
                            tooltip: fa ? 'بازکردن پنل اسلایدها' : 'Expand slides panel',
                            onPressed: () => setState(() => _slideDockExpanded = true),
                            compact: true,
                          ),
                  ),
                  Expanded(child: _canvasArea(context, c, fa, compact: true, phone: true)),
                  _propertiesDock(context, c, fa, compact: true, phone: true),
                ]);
              }
              if (width >= 1080 && constraints.maxHeight >= 520) {
                return Row(children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutCubic,
                    width: _slideDockExpanded ? 192 : 42,
                    child: _slideDockExpanded
                        ? _sidePanel(context, c, fa, onCollapse: () => setState(() => _slideDockExpanded = false))
                        : _collapsedDock(context, fa, icon: FluentIcons.slide_grid_24_regular,
                            tooltip: fa ? 'بازکردن پنل اسلایدها' : 'Expand slides panel',
                            onPressed: () => setState(() => _slideDockExpanded = true)),
                  ),
                  Expanded(child: _canvasArea(context, c, fa)),
                  _propertiesDock(context, c, fa, compact: false),
                ]);
              }
              if (width >= 760) {
                return Row(children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 190),
                    curve: Curves.easeOutCubic,
                    width: _slideDockExpanded ? 150 : 42,
                    child: _slideDockExpanded
                        ? _sidePanel(context, c, fa, onCollapse: () => setState(() => _slideDockExpanded = false))
                        : _collapsedDock(context, fa, icon: FluentIcons.slide_grid_24_regular,
                            tooltip: fa ? 'بازکردن پنل اسلایدها' : 'Expand slides panel',
                            onPressed: () => setState(() => _slideDockExpanded = true)),
                  ),
                  Expanded(child: _canvasArea(context, c, fa, compact: true)),
                  _propertiesDock(context, c, fa, compact: true),
                ]);
              }
              return Row(children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 190),
                  curve: Curves.easeOutCubic,
                  width: _slideDockExpanded ? 132 : 38,
                  child: _slideDockExpanded
                      ? _sidePanel(context, c, fa, onCollapse: () => setState(() => _slideDockExpanded = false))
                      : _collapsedDock(context, fa, icon: FluentIcons.slide_grid_24_regular,
                          tooltip: fa ? 'بازکردن پنل اسلایدها' : 'Expand slides panel',
                          onPressed: () => setState(() => _slideDockExpanded = true)),
                ),
                Expanded(child: _canvasArea(context, c, fa, compact: true)),
                _propertiesDock(context, c, fa, compact: true),
              ]);
            })),
            _statusBar(context, c, fa),
          ])),
        );
      },
      ),
    );
  }

  KeyEventResult _handleEditorKey(AppController c, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final BuildContext? focusContext = FocusManager.instance.primaryFocus?.context;
    bool hasAncestor<T extends Widget>() =>
        focusContext?.findAncestorWidgetOfExactType<T>() != null;

    // Text editors and native controls keep complete ownership of their keys.
    // In particular, Backspace/Delete, arrows, Home/End and Ctrl/Meta+Z must
    // remain ordinary editing/navigation keys while a field is focused.
    final bool editingText = focusContext != null && (
      focusContext.widget is EditableText ||
      focusContext.widget is TextField ||
      hasAncestor<EditableText>() ||
      hasAncestor<TextField>() ||
      hasAncestor<TextFormField>()
    );
    final bool interactiveControl = focusContext != null && (
      hasAncestor<Dialog>() ||
      hasAncestor<PopupMenuButton<dynamic>>() ||
      hasAncestor<DropdownButton<dynamic>>() ||
      hasAncestor<DropdownMenu<dynamic>>() ||
      hasAncestor<Slider>() ||
      hasAncestor<Checkbox>() ||
      hasAncestor<Switch>() ||
      hasAncestor<Radio<dynamic>>() ||
      hasAncestor<MenuAnchor>() ||
      hasAncestor<Autocomplete<dynamic>>()
    );
    final LogicalKeyboardKey key = event.logicalKey;
    if (editingText || interactiveControl || key == LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }

    final bool control = HardwareKeyboard.instance.isControlPressed;
    final bool meta = HardwareKeyboard.instance.isMetaPressed;
    final bool shift = HardwareKeyboard.instance.isShiftPressed;
    final bool alt = HardwareKeyboard.instance.isAltPressed;
    final bool modifier = control || meta;

    if (modifier && key == LogicalKeyboardKey.keyS) {
      unawaited(c.saveProject());
      return KeyEventResult.handled;
    }
    if (modifier && key == LogicalKeyboardKey.keyZ && shift) {
      if (c.canRedo) c.redo();
      return KeyEventResult.handled;
    }
    if (modifier && key == LogicalKeyboardKey.keyZ) {
      if (c.canUndo) c.undo();
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyY) {
      if (c.canRedo) c.redo();
      return KeyEventResult.handled;
    }
    if (modifier && key == LogicalKeyboardKey.keyD) {
      if (c.selectedElement != null) {
        c.duplicateSelected();
      } else {
        c.duplicateSlide();
      }
      return KeyEventResult.handled;
    }
    if (modifier && (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.numpadAdd)) {
      unawaited(c.setCanvasZoom(c.canvasZoom + (shift ? .2 : .1)));
      return KeyEventResult.handled;
    }
    if (modifier && (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract)) {
      unawaited(c.setCanvasZoom(c.canvasZoom - .1));
      return KeyEventResult.handled;
    }
    if (modifier && key == LogicalKeyboardKey.digit0) {
      unawaited(c.setCanvasZoom(1));
      return KeyEventResult.handled;
    }
    if (modifier && shift && key == LogicalKeyboardKey.arrowRight) {
      c.bringSelectedForward();
      return KeyEventResult.handled;
    }
    if (modifier && shift && key == LogicalKeyboardKey.arrowLeft) {
      c.sendSelectedBackward();
      return KeyEventResult.handled;
    }
    if (modifier && shift && key == LogicalKeyboardKey.arrowUp) {
      c.bringSelectedToFront();
      return KeyEventResult.handled;
    }
    if (modifier && shift && key == LogicalKeyboardKey.arrowDown) {
      c.sendSelectedToBack();
      return KeyEventResult.handled;
    }
    if (alt && key == LogicalKeyboardKey.arrowUp) {
      c.selectAdjacentElement(1);
      return KeyEventResult.handled;
    }
    if (alt && key == LogicalKeyboardKey.arrowDown) {
      c.selectAdjacentElement(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      if (c.selectedElement != null) c.removeSelected();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      c.selectElement(null);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f5) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PresentationScreen(
          controller: c,
          initialIndex: c.selectedSlideIndex,
        ),
      ));
      return KeyEventResult.handled;
    }

    // Slide navigation keys work only when a text field or control does not
    // own focus. Horizontal direction follows the document's reading order.
    if (key == LogicalKeyboardKey.home) {
      c.selectSlide(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      c.selectSlide(c.document.slides.length - 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageDown) {
      c.selectSlide(c.selectedSlideIndex + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp) {
      c.selectSlide(c.selectedSlideIndex - 1);
      return KeyEventResult.handled;
    }

    final SlideElement? element = c.selectedElement;
    double dx = 0;
    double dy = 0;
    if (key == LogicalKeyboardKey.arrowLeft) dx = -1;
    if (key == LogicalKeyboardKey.arrowRight) dx = 1;
    if (key == LogicalKeyboardKey.arrowUp) dy = -1;
    if (key == LogicalKeyboardKey.arrowDown) dy = 1;
    if (dx != 0 || dy != 0) {
      if (element == null) {
        final bool nextByHorizontal = c.localeCode == 'fa' ? dx < 0 : dx > 0;
        final int step = dx != 0
            ? (nextByHorizontal ? 1 : -1)
            : (dy < 0 ? -1 : 1);
        c.selectSlide(c.selectedSlideIndex + step);
      } else if (!element.locked) {
        final double step = shift ? 10 : 1;
        c.checkpoint();
        c.moveElement(element.id, dx * step, dy * step);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _topBar(BuildContext context, AppController c, bool fa) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AcrylicBackdrop(child: Container(
      height: MediaQuery.sizeOf(context).height < 440 ? 48 : 56,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: scheme.surface.withValues(alpha: .82), border: Border(bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: .4))),),
      child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 720) {
          return Row(children: <Widget>[
            const BrandMark(size: 32, showText: false),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _titleController, onChanged: c.setDocumentTitle, decoration: InputDecoration(isDense: true, hintText: fa ? 'نام ارائه' : 'Presentation title', border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8)))),
            IconButton(tooltip: fa ? 'واگرد' : 'Undo', onPressed: c.canUndo ? c.undo : null, icon: const Icon(FluentIcons.arrow_undo_24_regular, size: 19)),
            IconButton(tooltip: fa ? 'ازنو' : 'Redo', onPressed: c.canRedo ? c.redo : null, icon: const Icon(FluentIcons.arrow_redo_24_regular, size: 19)),
            PopupMenuButton<String>(
              tooltip: fa ? 'بیشتر' : 'More',
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (String value) {
                if (value == 'settings') _openSettings(context, c);
                if (value == 'about') _openAbout(context, c);
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(value: 'settings', child: Text(fa ? 'تنظیمات' : 'Settings')),
                PopupMenuItem<String>(value: 'about', child: Text(fa ? 'درباره ما' : 'About')),
              ],
            ),
            IconButton(tooltip: fa ? 'ذخیره' : 'Save', onPressed: c.saveProject, icon: const Icon(FluentIcons.save_24_regular, size: 19)),
          ]);
        }
        return Row(children: <Widget>[
          const BrandMark(size: 36),
          const SizedBox(width: 18),
          IconButton(tooltip: fa ? 'واگرد' : 'Undo', onPressed: c.canUndo ? c.undo : null, icon: const Icon(FluentIcons.arrow_undo_24_regular)),
          IconButton(tooltip: fa ? 'ازنو' : 'Redo', onPressed: c.canRedo ? c.redo : null, icon: const Icon(FluentIcons.arrow_redo_24_regular)),
          const SizedBox(width: 6),
          SizedBox(width: 230, child: TextField(controller: _titleController, onChanged: c.setDocumentTitle, decoration: InputDecoration(isDense: true, hintText: fa ? 'نام ارائه' : 'Presentation title', prefixIcon: const Icon(Icons.edit_outlined, size: 17)))),
          const Spacer(),
          IconButton(tooltip: fa ? 'تغییر زبان' : 'Switch language', onPressed: c.toggleLocale, icon: Text(fa ? 'EN' : 'FA', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
          IconButton(tooltip: fa ? 'تغییر پالت' : 'Change palette', onPressed: c.cyclePalette, icon: const Icon(Icons.palette_outlined)),
          IconButton(tooltip: fa ? 'تنظیمات' : 'Settings', onPressed: () => _openSettings(context, c), icon: const Icon(FluentIcons.settings_24_regular)),
          IconButton(tooltip: fa ? 'درباره ما' : 'About', onPressed: () => _openAbout(context, c), icon: const Icon(FluentIcons.info_24_regular)),
          const SizedBox(width: 4),
          FilledButton.icon(onPressed: c.saveProject, icon: const Icon(FluentIcons.save_24_regular, size: 18), label: Text(fa ? 'ذخیره' : 'Save')),
        ]);
      }),
    ));
  }

  Widget _tabBar(BuildContext context, AppController c, bool fa) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<String> labels = fa ? _tabsFa : _tabsEn;
    final Size viewport = MediaQuery.sizeOf(context);
    final bool phone = viewport.shortestSide < 600;
    final bool short = viewport.height < 440;
    return AcrylicBackdrop(
      child: Container(
        key: phone ? const ValueKey<String>('mobile-tab-strip') : null,
        height: short ? (phone ? 34 : 38) : (phone ? 39 : 44),
        padding: EdgeInsets.symmetric(horizontal: phone ? 4 : 7, vertical: phone ? 2 : 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: <Color>[scheme.surface.withValues(alpha: .72), scheme.surfaceContainerLow.withValues(alpha: .78)]),
          border: Border(bottom: BorderSide(color: scheme.outlineVariant.withValues(alpha: .48))),
        ),
        child: Row(children: <Widget>[
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: labels.length,
              separatorBuilder: (_, _) => const SizedBox(width: 4),
              itemBuilder: (BuildContext context, int index) {
                final bool selected = c.activeTabIndex == index;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => c.setActiveTab(index),
                  child: AnimatedContainer(
                    duration: _motionEnabled(context, c) ? const Duration(milliseconds: 170) : Duration.zero,
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(horizontal: phone ? 9 : 12),
                    decoration: BoxDecoration(
                      gradient: selected ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: <Color>[scheme.primaryContainer.withValues(alpha: .96), scheme.primary.withValues(alpha: .10)]) : null,
                      color: selected ? null : scheme.surface.withValues(alpha: .25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: selected ? scheme.primary.withValues(alpha: .55) : scheme.outlineVariant.withValues(alpha: .23)),
                      boxShadow: selected ? <BoxShadow>[BoxShadow(color: scheme.primary.withValues(alpha: .10), blurRadius: 8, offset: const Offset(0, 2))] : const <BoxShadow>[],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                      Icon(_tabIcons[index], size: phone ? 14 : 16, color: selected ? scheme.primary : scheme.onSurfaceVariant),
                      SizedBox(width: phone ? 4 : 6),
                      Text(labels[index], style: TextStyle(fontSize: phone ? 10.5 : 11.5, fontWeight: selected ? FontWeight.w900 : FontWeight.w600, color: selected ? scheme.primary : scheme.onSurfaceVariant)),
                    ]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 3),
          IconButton(
            key: const ValueKey<String>('ribbon-collapse-toggle'),
            visualDensity: VisualDensity.compact,
            constraints: BoxConstraints.tightFor(width: phone ? 28 : 32, height: phone ? 28 : 32),
            padding: EdgeInsets.zero,
            tooltip: c.ribbonExpanded
                ? (fa ? 'جمع‌کردن ریبون ابزارها' : 'Collapse ribbon')
                : (fa ? 'بازکردن ریبون ابزارها' : 'Expand ribbon'),
            onPressed: () => unawaited(c.setRibbonExpanded(!c.ribbonExpanded)),
            icon: AnimatedRotation(
              turns: c.ribbonExpanded ? 0 : .5,
              duration: _motionEnabled(context, c) ? const Duration(milliseconds: 180) : Duration.zero,
              child: Icon(c.ribbonExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: phone ? 19 : 21),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _sidePanel(BuildContext context, AppController c, bool fa, {
    required VoidCallback onCollapse,
    bool compact = false,
    bool phone = false,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AcrylicBackdrop(child: Container(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: .70),
        border: BorderDirectional(end: BorderSide(color: scheme.outlineVariant.withValues(alpha: .52))),
      ),
      child: Column(children: <Widget>[
        if (compact)
          SizedBox(
            height: 34,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
              IconButton(
                key: const ValueKey<String>('mobile-slide-dock-toggle'),
                tooltip: fa ? 'جمع‌کردن پنل اسلایدها' : 'Collapse slides panel',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: BoxConstraints.tightFor(width: phone ? 22 : 28, height: phone ? 26 : 28),
                onPressed: onCollapse,
                icon: Icon(Icons.keyboard_double_arrow_left_rounded, size: phone ? 14 : 16),
              ),
              IconButton(
                key: const ValueKey<String>('slides-dock-add-slide'),
                tooltip: fa ? 'اسلاید جدید' : 'New slide',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: BoxConstraints.tightFor(width: phone ? 22 : 28, height: phone ? 26 : 28),
                onPressed: c.addSlideFromUi,
                icon: Icon(Icons.add_rounded, size: phone ? 15 : 17),
              ),
              SizedBox(
                width: phone ? 22 : 28,
                height: phone ? 26 : 28,
                child: PopupMenuButton<String>(
                  key: const ValueKey<String>('slides-dock-slide-actions'),
                  tooltip: fa ? 'عملیات اسلاید انتخاب‌شده' : 'Selected slide actions',
                  padding: EdgeInsets.zero,
                  child: Center(child: Icon(Icons.more_vert_rounded, size: phone ? 15 : 17)),
                  onSelected: (String action) {
                    if (action == 'duplicate') c.duplicateSlide();
                    if (action == 'delete') c.deleteSlide();
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'duplicate',
                      child: Row(children: <Widget>[
                        const Icon(FluentIcons.copy_24_regular, size: 18),
                        const SizedBox(width: 9),
                        Text(fa ? 'تکثیر اسلاید' : 'Duplicate slide'),
                      ]),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      enabled: c.canDeleteSelectedSlide,
                      child: Row(children: <Widget>[
                        const Icon(FluentIcons.delete_24_regular, size: 18),
                        const SizedBox(width: 9),
                        Text(fa ? 'حذف اسلاید' : 'Delete slide'),
                      ]),
                    ),
                  ],
                ),
              ),
            ]),
          )
        else
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 6, 6),
            child: Row(children: <Widget>[
              Expanded(child: Text(fa ? 'اسلایدها' : 'Slides', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
              IconButton(key: const ValueKey<String>('slides-dock-collapse'), tooltip: fa ? 'جمع‌کردن پنل' : 'Collapse panel', visualDensity: VisualDensity.compact,
                onPressed: onCollapse, icon: const Icon(Icons.keyboard_double_arrow_left_rounded, size: 18)),
              IconButton(key: const ValueKey<String>('slides-dock-add-slide'), tooltip: fa ? 'اسلاید جدید' : 'New slide', visualDensity: VisualDensity.compact,
                onPressed: c.addSlideFromUi, icon: const Icon(Icons.add_rounded)),
              PopupMenuButton<String>(
                key: const ValueKey<String>('slides-dock-slide-actions'),
                tooltip: fa ? 'عملیات اسلاید انتخاب‌شده' : 'Selected slide actions',
                onSelected: (String action) {
                  if (action == 'duplicate') c.duplicateSlide();
                  if (action == 'delete') c.deleteSlide();
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'duplicate', child: Text(fa ? 'تکثیر اسلاید' : 'Duplicate slide')),
                  PopupMenuItem<String>(value: 'delete', enabled: c.canDeleteSelectedSlide, child: Text(fa ? 'حذف اسلاید' : 'Delete slide')),
                ],
              ),
            ]),
          ),
        Expanded(child: SlideThumbnails(
          key: compact ? const ValueKey<String>('slide-thumbnails-mobile') : null,
          controller: c,
          horizontal: false,
          compact: compact,
        )),
        Padding(
          padding: EdgeInsets.all(compact ? 2 : 8),
          child: compact
              ? FittedBox(child: Text(_localizeDigits(c.slideCount.toString(), fa), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)))
              : Text('${c.slideCount} ${fa ? 'اسلاید' : 'slides'}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
        ),
      ]),
    ));
  }

  Widget _collapsedDock(BuildContext context, bool fa, {required IconData icon, required String tooltip, required VoidCallback onPressed, bool compact = false}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AcrylicBackdrop(child: Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: .72),
        border: BorderDirectional(
          start: BorderSide(color: scheme.outlineVariant.withValues(alpha: .48)),
          end: BorderSide(color: scheme.outlineVariant.withValues(alpha: .48)),
        ),
      ),
      child: Column(children: <Widget>[
        SizedBox(height: compact ? 4 : 7),
        IconButton(key: ValueKey<String>('dock-expand-$tooltip'), tooltip: tooltip, onPressed: onPressed,
          constraints: BoxConstraints.tightFor(width: compact ? 22 : 38, height: compact ? 28 : 38), padding: EdgeInsets.zero, visualDensity: VisualDensity.compact, icon: Icon(icon, size: compact ? 15 : 19)),
        SizedBox(height: compact ? 4 : 6),
        Container(width: compact ? 14 : 18, height: 2, decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(2))),
      ]),
    ));
  }

  Widget _propertiesDock(BuildContext context, AppController c, bool fa, {required bool compact, bool phone = false}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double logicalWidth = MediaQuery.sizeOf(context).width;
    final double expandedWidth = phone
        ? amitarMobileDockWidths(logicalWidth).properties
        : compact
            ? (logicalWidth * .35).clamp(150.0, 194.0).toDouble()
            : 288.0;
    final double collapsedWidth = phone ? 36.0 : compact ? 38.0 : 44.0;
    return AnimatedContainer(
      key: ValueKey<String>(phone ? 'mobile-properties-dock' : compact ? 'compact-properties-dock' : 'desktop-properties-dock'),
      duration: const Duration(milliseconds: 190),
      curve: Curves.easeOutCubic,
      width: _inspectorDockExpanded ? expandedWidth : collapsedWidth,
      child: _inspectorDockExpanded
          ? AcrylicBackdrop(
              child: Container(
                key: ValueKey<String>(phone ? 'inspector-dock-mobile' : compact ? 'inspector-dock-compact' : 'inspector-dock-desktop'),
                decoration: BoxDecoration(
                  color: scheme.surface.withValues(alpha: .70),
                  border: BorderDirectional(
                    start: BorderSide(color: scheme.outlineVariant.withValues(alpha: .52)),
                  ),
                ),
                child: Column(children: <Widget>[
                  SizedBox(
                    height: phone ? 29 : compact ? 36 : 42,
                    child: Row(children: <Widget>[
                      SizedBox(width: phone ? 4 : compact ? 7 : 12),
                      Icon(FluentIcons.panel_right_24_regular, size: phone ? 13 : compact ? 15 : 17, color: scheme.primary),
                      SizedBox(width: phone ? 3 : 5),
                      Expanded(
                        child: Text(
                          fa ? 'لایه‌ها و ویژگی‌ها' : 'Layers & properties',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        key: ValueKey<String>(compact ? 'inspector-dock-collapse-mobile' : 'inspector-dock-collapse'),
                        tooltip: fa ? 'جمع‌کردن پنل' : 'Collapse panel',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: BoxConstraints.tightFor(width: phone ? 22 : compact ? 28 : 34, height: phone ? 22 : compact ? 28 : 34),
                        onPressed: () => setState(() => _inspectorDockExpanded = false),
                        icon: Icon(Icons.keyboard_double_arrow_right_rounded, size: phone ? 14 : compact ? 16 : 18),
                      ),
                      SizedBox(width: phone ? 1 : compact ? 3 : 5),
                    ]),
                  ),
                  Theme(
                    data: phone
                        ? Theme.of(context).copyWith(
                            visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textTheme: Theme.of(context).textTheme.apply(fontSizeFactor: .80),
                            iconTheme: Theme.of(context).iconTheme.copyWith(size: 14),
                            listTileTheme: Theme.of(context).listTileTheme.copyWith(
                              dense: true,
                              visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                              minVerticalPadding: 2,
                            ),
                          )
                        : Theme.of(context),
                    child: SlideLayersPanel(controller: c),
                  ),
                  Expanded(child: SlideInspector(controller: c)),
                ]),
              ),
            )
          : _collapsedDock(
              context,
              fa,
              icon: FluentIcons.panel_right_24_regular,
              tooltip: fa ? 'بازکردن پنل ویژگی‌ها' : 'Expand properties panel',
              onPressed: () => setState(() => _inspectorDockExpanded = true),
              compact: phone,
            ),
    );
  }

  Widget _canvasToolButton(BuildContext context, {
    required String key,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    bool active = false,
    bool phone = false,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: ValueKey<String>(key),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: phone ? 26 : 30, height: phone ? 26 : 30),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: active ? scheme.primary.withValues(alpha: .12) : Colors.transparent,
        foregroundColor: active ? scheme.primary : scheme.onSurfaceVariant,
      ),
      icon: Icon(icon, size: phone ? 15 : 17),
    );
  }

  Widget _canvasArea(BuildContext context, AppController c, bool fa, {bool compact = false, bool phone = false}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String slideLabel = '${fa ? 'اسلاید' : 'Slide'} ${_localizeDigits((c.selectedSlideIndex + 1).toString(), fa)}  •  ${c.currentSlide.title}';
    final Widget phoneToolbar = SingleChildScrollView(
      key: const ValueKey<String>('canvas-toolbar-inline'),
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        _canvasToolButton(context, key: 'canvas-zoom-out', tooltip: fa ? 'کوچک‌نمایی' : 'Zoom out', icon: FluentIcons.zoom_out_24_regular, onPressed: () => c.setCanvasZoom(c.canvasZoom - .1), phone: true),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Text('${(c.canvasZoom * 100).round()}%', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800))),
        _canvasToolButton(context, key: 'canvas-zoom-in', tooltip: fa ? 'بزرگ‌نمایی' : 'Zoom in', icon: FluentIcons.zoom_in_24_regular, onPressed: () => c.setCanvasZoom(c.canvasZoom + .1), phone: true),
        _canvasToolButton(context, key: 'canvas-fit', tooltip: fa ? 'اندازهٔ مناسب' : 'Fit to view', icon: FluentIcons.full_screen_maximize_24_regular, onPressed: () => c.setCanvasZoom(1), phone: true),
        _canvasToolButton(context, key: 'canvas-fullscreen', tooltip: fa ? 'تمام‌صفحهٔ بوم' : 'Canvas fullscreen', icon: Icons.fullscreen_rounded, onPressed: () => _openCanvasFocus(context, c), phone: true),
        _canvasToolButton(context, key: 'canvas-grid-toggle', tooltip: fa ? 'شبکه' : 'Grid', icon: c.showGrid ? Icons.grid_on_rounded : Icons.grid_off_rounded, onPressed: c.toggleGridFromUi, active: c.showGrid, phone: true),
        _canvasToolButton(context, key: 'canvas-add-slide', tooltip: fa ? 'افزودن اسلاید' : 'Add slide', icon: Icons.add_circle_outline_rounded, onPressed: c.addSlideFromUi, phone: true),
      ]),
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: <Color>[
            scheme.surfaceContainerHighest.withValues(alpha: .62),
            scheme.surface.withValues(alpha: .96),
            scheme.primary.withValues(alpha: .035),
          ],
        ),
      ),
      child: Column(children: <Widget>[
        Padding(
          padding: phone
              ? const EdgeInsets.fromLTRB(2, 2, 2, 1)
              : compact ? const EdgeInsets.fromLTRB(3, 3, 3, 1) : const EdgeInsets.fromLTRB(12, 6, 12, 2),
          child: phone
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      height: 18,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(slideLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ),
                    ),
                    SizedBox(height: 27, child: phoneToolbar),
                  ],
                )
              : Row(children: <Widget>[
                  Expanded(flex: compact ? 2 : 1, child: Text(slideLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant))),
                  if (compact)
                    Flexible(
                      flex: 3,
                      child: SingleChildScrollView(
                        key: const ValueKey<String>('canvas-toolbar-inline'),
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                          _canvasToolButton(context, key: 'canvas-zoom-out', tooltip: fa ? 'کوچک‌نمایی' : 'Zoom out', icon: FluentIcons.zoom_out_24_regular, onPressed: () => c.setCanvasZoom(c.canvasZoom - .1)),
                          Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Text('${(c.canvasZoom * 100).round()}%', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800))),
                          _canvasToolButton(context, key: 'canvas-zoom-in', tooltip: fa ? 'بزرگ‌نمایی' : 'Zoom in', icon: FluentIcons.zoom_in_24_regular, onPressed: () => c.setCanvasZoom(c.canvasZoom + .1)),
                          _canvasToolButton(context, key: 'canvas-fit', tooltip: fa ? 'اندازهٔ مناسب' : 'Fit to view', icon: FluentIcons.full_screen_maximize_24_regular, onPressed: () => c.setCanvasZoom(1)),
                          _canvasToolButton(context, key: 'canvas-fullscreen', tooltip: fa ? 'تمام‌صفحهٔ بوم' : 'Canvas fullscreen', icon: Icons.fullscreen_rounded, onPressed: () => _openCanvasFocus(context, c)),
                          _canvasToolButton(context, key: 'canvas-grid-toggle', tooltip: fa ? 'شبکه' : 'Grid', icon: c.showGrid ? Icons.grid_on_rounded : Icons.grid_off_rounded, onPressed: c.toggleGridFromUi, active: c.showGrid),
                          _canvasToolButton(context, key: 'canvas-add-slide', tooltip: fa ? 'افزودن اسلاید' : 'Add slide', icon: Icons.add_circle_outline_rounded, onPressed: c.addSlideFromUi),
                        ]),
                      ),
                    )
                  else ...<Widget>[
                    if (c.showShortcutHints) Text(fa ? 'ذخیره Ctrl+S · واگرد Ctrl+Z' : 'Save Ctrl+S · Undo Ctrl+Z', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                    IconButton(visualDensity: VisualDensity.compact, tooltip: fa ? 'کاهش بزرگ‌نمایی' : 'Zoom out', onPressed: () => c.setCanvasZoom(c.canvasZoom - .1), icon: const Icon(FluentIcons.zoom_out_24_regular, size: 18)),
                    Text('${(c.canvasZoom * 100).round()}%', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                    IconButton(visualDensity: VisualDensity.compact, tooltip: fa ? 'افزایش بزرگ‌نمایی' : 'Zoom in', onPressed: () => c.setCanvasZoom(c.canvasZoom + .1), icon: const Icon(FluentIcons.zoom_in_24_regular, size: 18)),
                    IconButton(visualDensity: VisualDensity.compact, tooltip: fa ? 'تمام‌صفحهٔ بوم' : 'Canvas fullscreen', onPressed: () => _openCanvasFocus(context, c), icon: const Icon(Icons.fullscreen_rounded, size: 20)),
                    IconButton(visualDensity: VisualDensity.compact, tooltip: fa ? 'اندازهٔ مناسب' : 'Fit to view', onPressed: () => c.setCanvasZoom(1), icon: const Icon(FluentIcons.full_screen_maximize_24_regular, size: 18)),
                    IconButton(key: const ValueKey<String>('canvas-grid-toggle'), visualDensity: VisualDensity.compact, tooltip: fa ? 'شبکه' : 'Grid', onPressed: c.toggleGridFromUi, icon: Icon(c.showGrid ? Icons.grid_on_rounded : Icons.grid_off_rounded, size: 19)),
                    IconButton(key: const ValueKey<String>('canvas-add-slide'), visualDensity: VisualDensity.compact, tooltip: fa ? 'افزودن اسلاید' : 'Add slide', onPressed: c.addSlideFromUi, icon: const Icon(Icons.add_circle_outline_rounded, size: 20)),
                  ],
                ]),
        ),
        Expanded(child: Padding(padding: EdgeInsets.all(compact ? 0 : 1.5), child: SlideCanvas(controller: c))),
        if (!compact) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(fa ? 'برای انتخاب کلیک کنید • برای جابه‌جایی بکشید • برای تغییر اندازه دستگیره را بکشید' : 'Click to select • Drag to move • Drag the handle to resize', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant))),
      ]),
    );
  }

  Widget _statusBar(BuildContext context, AppController c, bool fa) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AcrylicBackdrop(
      child: Container(
        height: c.touchMode ? 46 : 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: <Color>[scheme.surfaceContainerHigh.withValues(alpha: .92), scheme.surface.withValues(alpha: .96)]),
          border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: .58))),
        ),
        child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
          final bool compact = constraints.maxWidth < 760;
          final Widget attribution = FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
              Text(fa ? 'ساخته شده با' : 'Made with', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(width: 4), PulseHeart(enabled: _motionEnabled(context, c)), const SizedBox(width: 4),
              Text(fa ? 'توسط سید امیر محمد امامی' : 'by Seyed Amir Mohammad Emami', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ]),
          );
          final Widget present = FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PresentationScreen(controller: c, initialIndex: c.selectedSlideIndex))),
            icon: const Icon(Icons.play_arrow_rounded, size: 17),
            label: Text(fa ? 'ارائه و نمایش' : 'Present'),
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12)),
          );
          final Widget export = PopupMenuButton<String>(
            enabled: !c.exportInProgress,
            tooltip: c.exportInProgress
                ? (fa ? 'در حال آماده‌سازی خروجی' : 'Export in progress')
                : (fa ? 'خروجی و چاپ' : 'Export and print'),
            onSelected: (String value) {
              // PopupMenuButton invokes onSelected before its route is fully
              // dismissed. Defer the controller notification until the next
              // frame so rebuilding the editor cannot leave the export menu
              // mounted above a completed download.
              WidgetsBinding.instance.addPostFrameCallback((Duration _) {
                if (!context.mounted) return;
                switch (value) {
                  case 'html': unawaited(c.exportHtml(context)); break;
                  case 'pdf': unawaited(c.exportPdf(context)); break;
                  case 'pptx': unawaited(c.exportPowerPoint(context)); break;
                  case 'print': unawaited(c.printPresentation(context)); break;
                }
              });
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'pptx', child: Row(children: <Widget>[const Icon(Icons.slideshow_rounded, size: 19), const SizedBox(width: 10), Text(fa ? 'پاورپوینت قابل‌ویرایش (PPTX)' : 'Editable PowerPoint (PPTX)')])) ,
              const PopupMenuItem<String>(value: 'pdf', child: Row(children: <Widget>[Icon(Icons.picture_as_pdf_outlined, size: 19), SizedBox(width: 10), Text('PDF')])) ,
              const PopupMenuItem<String>(value: 'html', child: Row(children: <Widget>[Icon(Icons.code_rounded, size: 19), SizedBox(width: 10), Text('HTML')])) ,
              const PopupMenuDivider(),
              PopupMenuItem<String>(value: 'print', child: Row(children: <Widget>[const Icon(Icons.print_outlined, size: 19), const SizedBox(width: 10), Text(fa ? 'چاپ ارائه' : 'Print presentation')])) ,
            ],
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: <Color>[scheme.primaryContainer.withValues(alpha: .84), scheme.secondaryContainer.withValues(alpha: .70)]),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: scheme.outlineVariant.withValues(alpha: .5)),
              ),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7), child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                if (c.exportInProgress)
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: scheme.onSecondaryContainer))
                else
                  Icon(Icons.file_download_outlined, size: 17, color: scheme.onSecondaryContainer),
                const SizedBox(width: 5),
                Text(c.exportInProgress
                    ? (fa ? 'در حال خروجی…' : 'Exporting…')
                    : (fa ? 'خروجی' : 'Export'),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w900)),
                if (!c.exportInProgress) ...<Widget>[
                  const SizedBox(width: 3),
                  Icon(Icons.expand_less_rounded, size: 15, color: scheme.onSecondaryContainer),
                ],
              ])),
            ),
          );
          final Widget actions = Row(mainAxisSize: MainAxisSize.min, children: <Widget>[present, const SizedBox(width: 6), export]);
          if (compact) {
            return Row(children: <Widget>[
              actions,
              const Spacer(),
              Flexible(child: attribution),
            ]);
          }
          final Widget status = Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
            Text(c.exportInProgress ? (fa ? 'در حال خروجی' : 'Exporting') : (fa ? 'آماده' : 'Ready'), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.exportInProgress ? scheme.primary : scheme.onSurfaceVariant)),
            const SizedBox(width: 10),
            Text('${c.document.width.toInt()} × ${c.document.height.toInt()}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
          ]);
          return Row(children: <Widget>[
            actions,
            const Spacer(),
            if (c.lastMessage != null) SizedBox(width: 220, child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
              Expanded(child: Text(c.lastMessage!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary))),
              if (c.lastErrorDetails != null)
                IconButton(
                  key: const ValueKey<String>('export-error-details'),
                  visualDensity: VisualDensity.compact,
                  tooltip: fa ? 'نمایش جزئیات خطا' : 'Show error details',
                  icon: Icon(Icons.error_outline_rounded, size: 16, color: scheme.error),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (BuildContext dialogContext) => AlertDialog(
                      title: Text(fa ? 'جزئیات خطای خروجی' : 'Export error details'),
                      content: SizedBox(width: 720, child: SingleChildScrollView(child: SelectableText(c.lastErrorDetails ?? ''))),
                      actions: <Widget>[
                        TextButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: c.lastErrorDetails ?? ''));
                            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                          },
                          icon: const Icon(Icons.copy_rounded),
                          label: Text(fa ? 'کپی جزئیات' : 'Copy details'),
                        ),
                        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(fa ? 'بستن' : 'Close')),
                      ],
                    ),
                  ),
                ),
            ])),
            const Spacer(),
            status,
            const Spacer(),
            attribution,
          ]);
        }),
      ),
    );
  }

}

// ============================================================================
// WIDGETS — independent, collapsible two-column slide layer dock
// ============================================================================

class SlideLayersPanel extends StatelessWidget {
  const SlideLayersPanel({required this.controller, super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (BuildContext context, Widget? child) {
      final bool fa = controller.localeCode == 'fa';
      final ColorScheme scheme = Theme.of(context).colorScheme;
      final List<SlideElement> layers = controller.currentSlide.elements.toList()
        ..sort((SlideElement a, SlideElement b) => b.zIndex.compareTo(a.zIndex));
      final int visibleCount = layers.where((SlideElement item) => item.visible).length;
      final bool expanded = controller.layersPanelExpanded;
      final bool shortViewport = MediaQuery.sizeOf(context).height < 460;
      final double panelHeight = expanded ? (shortViewport ? 106 : 202) : 46;
      return AcrylicBackdrop(
        child: AnimatedContainer(
        key: const ValueKey<String>('slide-layers-dock'),
        duration: _motionEnabled(context, controller) ? const Duration(milliseconds: 220) : Duration.zero,
        curve: Curves.easeInOutCubic,
        height: panelHeight,
        margin: const EdgeInsets.fromLTRB(7, 6, 7, 4),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: <Color>[
            scheme.surfaceContainerHigh.withValues(alpha: .88),
            scheme.surface.withValues(alpha: .72),
            scheme.primary.withValues(alpha: .035),
          ]),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: scheme.outlineVariant.withValues(alpha: .55)),
          boxShadow: <BoxShadow>[BoxShadow(color: scheme.shadow.withValues(alpha: .045), blurRadius: 12, offset: const Offset(0, 3))],
        ),
        child: Column(children: <Widget>[
          SizedBox(
            height: 30,
            child: Row(children: <Widget>[
              Icon(FluentIcons.layer_24_regular, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(fa ? 'لایه‌ها و اجزا' : 'Layers & objects', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w900))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: scheme.primary.withValues(alpha: .10), borderRadius: BorderRadius.circular(20)),
                child: Text('${_localizeDigits(layers.length.toString(), fa)} · ${_localizeDigits(visibleCount.toString(), fa)}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w900, fontSize: 9.5)),
              ),
              IconButton(
                key: const ValueKey<String>('layers-add-text'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                tooltip: fa ? 'افزودن متن' : 'Add text',
                onPressed: controller.addTextElement,
                icon: const Icon(FluentIcons.text_t_24_regular, size: 16),
              ),
              IconButton(
                key: const ValueKey<String>('layers-panel-toggle'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                tooltip: expanded ? (fa ? 'بستن بخش لایه‌ها' : 'Collapse layers') : (fa ? 'بازکردن بخش لایه‌ها' : 'Expand layers'),
                onPressed: () => controller.setLayersPanelExpanded(!expanded),
                icon: Icon(expanded ? FluentIcons.chevron_up_24_regular : FluentIcons.chevron_down_24_regular, size: 17),
              ),
            ]),
          ),
          if (expanded) ...<Widget>[
            const SizedBox(height: 5),
            Expanded(
              child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
                final bool narrowDock = constraints.maxWidth < 220;
                final int columns = narrowDock ? 1 : 2;
                return layers.isEmpty
                  ? Center(child: Text(fa ? 'این اسلاید هنوز عنصری ندارد.' : 'This slide has no objects yet.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)))
                  : GridView.builder(
                    key: const ValueKey<String>('slide-layers-grid'),
                    padding: EdgeInsets.zero,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 5,
                      mainAxisExtent: narrowDock ? 54 : 66,
                    ),
                    itemCount: layers.length,
                    itemBuilder: (BuildContext context, int index) {
                      final SlideElement item = layers[index];
                      final bool selected = controller.selectedElementId == item.id;
                      final String label = item.text.trim().isEmpty
                          ? _layerTypeLabel(item.type, fa)
                          : item.text.trim().split('\n').first;
                      return Material(
                        key: ValueKey<String>('layer-${item.id}'),
                        color: selected ? scheme.primaryContainer.withValues(alpha: .66) : scheme.surface.withValues(alpha: .72),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                          side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant.withValues(alpha: .58), width: selected ? 1.5 : .8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => controller.selectElement(item.id),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(6, 5, 5, 4),
                            child: Column(children: <Widget>[
                              Expanded(child: Row(children: <Widget>[
                                Container(
                                  width: 25,
                                  height: 25,
                                  decoration: BoxDecoration(color: scheme.primary.withValues(alpha: .10), borderRadius: BorderRadius.circular(7)),
                                  child: Icon(_layerTypeIcon(item.type), size: 15, color: selected ? scheme.primary : scheme.onSurfaceVariant),
                                ),
                                const SizedBox(width: 5),
                                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: selected ? FontWeight.w900 : FontWeight.w700, fontSize: 9.5, color: item.visible ? null : scheme.onSurfaceVariant))),
                                PopupMenuButton<String>(
                                  tooltip: fa ? 'عملیات عنصر' : 'Object actions',
                                  padding: EdgeInsets.zero,
                                  iconSize: 15,
                                  constraints: const BoxConstraints(minWidth: 28, minHeight: 24),
                                  onSelected: (String action) {
                                    controller.selectElement(item.id);
                                    switch (action) {
                                      case 'front': controller.moveElementLayer(item.id, 100000); break;
                                      case 'forward': controller.moveElementLayer(item.id, 1); break;
                                      case 'backward': controller.moveElementLayer(item.id, -1); break;
                                      case 'back': controller.moveElementLayer(item.id, -100000); break;
                                      case 'duplicate': controller.duplicateSelected(); break;
                                      case 'delete': controller.removeSelected(); break;
                                    }
                                  },
                                  itemBuilder: (BuildContext menuContext) => <PopupMenuEntry<String>>[
                                    PopupMenuItem<String>(value: 'front', child: Text(fa ? 'انتقال به جلو' : 'Bring to front')),
                                    PopupMenuItem<String>(value: 'forward', child: Text(fa ? 'یک لایه جلوتر' : 'Move forward')),
                                    PopupMenuItem<String>(value: 'backward', child: Text(fa ? 'یک لایه عقب‌تر' : 'Move backward')),
                                    PopupMenuItem<String>(value: 'back', child: Text(fa ? 'انتقال به عقب' : 'Send to back')),
                                    const PopupMenuDivider(),
                                    PopupMenuItem<String>(value: 'duplicate', child: Text(fa ? 'تکثیر' : 'Duplicate')),
                                    PopupMenuItem<String>(value: 'delete', child: Text(fa ? 'حذف' : 'Delete')),
                                  ],
                                ),
                              ])),
                              Row(children: <Widget>[
                                Expanded(child: Text('${item.x.round()}, ${item.y.round()} · ${item.width.round()}×${item.height.round()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 8.3, color: scheme.onSurfaceVariant))),
                                _LayerMiniAction(
                                  tooltip: item.visible ? (fa ? 'پنهان‌کردن' : 'Hide') : (fa ? 'نمایش' : 'Show'),
                                  icon: item.visible ? FluentIcons.eye_24_regular : FluentIcons.eye_off_24_regular,
                                  active: item.visible,
                                  onPressed: () => controller.setElementVisible(item.id, !item.visible),
                                ),
                                _LayerMiniAction(
                                  tooltip: item.locked ? (fa ? 'بازکردن قفل' : 'Unlock') : (fa ? 'قفل‌کردن' : 'Lock'),
                                  icon: item.locked ? FluentIcons.lock_closed_24_regular : FluentIcons.lock_open_24_regular,
                                  active: item.locked,
                                  onPressed: () => controller.setElementLocked(item.id, !item.locked),
                                ),
                              ]),
                            ]),
                          ),
                        ),
                      );
                    },
                  );
              }),
            ),
          ],
        ]),
        ),
      );
    },
  );

  static String _layerTypeLabel(String type, bool fa) => switch (type) {
    'text' => fa ? 'متن' : 'Text',
    'image' => fa ? 'تصویر' : 'Image',
    'shape' => fa ? 'شکل' : 'Shape',
    'card' => fa ? 'کارت' : 'Card',
    'table' => fa ? 'جدول' : 'Table',
    'chart' => fa ? 'نمودار' : 'Chart',
    'icon' => fa ? 'آیکون' : 'Icon',
    _ => fa ? 'عنصر' : 'Object',
  };

  static IconData _layerTypeIcon(String type) => switch (type) {
    'text' => FluentIcons.text_t_24_regular,
    'image' => FluentIcons.image_24_regular,
    'shape' => FluentIcons.shapes_24_regular,
    'card' => FluentIcons.card_ui_24_regular,
    'table' => FluentIcons.table_24_regular,
    'chart' => FluentIcons.chart_multiple_24_regular,
    'icon' => FluentIcons.star_24_regular,
    _ => FluentIcons.select_object_24_regular,
  };
}

class _LayerMiniAction extends StatelessWidget {
  const _LayerMiniAction({required this.tooltip, required this.icon, required this.onPressed, this.active = false});
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool active;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkResponse(
      radius: 15,
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Icon(icon, size: 15, color: active ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

// ============================================================================
// SCREENS — settings and about
// ============================================================================

String _transitionLabelFa(String value) => switch (value) {
  'none' => 'بدون گذر', 'fade' => 'محو', 'slide' => 'لغزش', 'zoom' => 'بزرگ‌نمایی',
  'dissolve' => 'حل‌شدن', 'push' => 'هل‌دادن', 'flip' => 'چرخش صفحه', 'wipe' => 'پاک‌سازی',
  'reveal' => 'آشکارسازی', 'cover' => 'پوشش', 'uncover' => 'برداشتن پوشش', 'rotate' => 'چرخش',
  'blur' => 'تاری', 'cube' => 'مکعبی', 'split' => 'شکافت', 'flash' => 'درخشش',
  'glide' => 'حرکت نرم', 'drop' => 'سقوط', 'swirl' => 'گردابی', 'curtain' => 'پرده‌ای',
  'checker' => 'شطرنجی', _ => value,
};

String _transitionLabelEn(String value) => switch (value) {
  'none' => 'None', 'fade' => 'Fade', 'slide' => 'Slide', 'zoom' => 'Zoom',
  'dissolve' => 'Dissolve', 'push' => 'Push', 'flip' => 'Flip', 'wipe' => 'Wipe',
  'reveal' => 'Reveal', 'cover' => 'Cover', 'uncover' => 'Uncover', 'rotate' => 'Rotate',
  'blur' => 'Blur', 'cube' => 'Cube', 'split' => 'Split', 'flash' => 'Flash',
  'glide' => 'Glide', 'drop' => 'Drop', 'swirl' => 'Swirl', 'curtain' => 'Curtain',
  'checker' => 'Checker', _ => value,
};

class SettingsDialog extends StatelessWidget {
  const SettingsDialog({required this.controller, super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double height = math.min(760.0, MediaQuery.sizeOf(context).height * .91).toDouble();
    return AcrylicBackdrop(
      blur: 28,
      child: Material(
      color: scheme.surface.withValues(alpha: .34),
      elevation: 2,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        key: const ValueKey<String>('settings-dialog-surface'),
        width: math.max(320.0, math.min(850.0, MediaQuery.sizeOf(context).width - 28)).toDouble(),
        height: height,
        child: AnimatedBuilder(
          animation: controller,
          builder: (BuildContext context, Widget? child) {
            final bool fa = controller.localeCode == 'fa';
            return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 14, 14),
                child: Row(children: <Widget>[
                  Container(
                    width: 42, height: 42,
                    decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(14)),
                    child: Icon(FluentIcons.settings_24_regular, color: scheme.onPrimaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Text(fa ? 'تنظیمات AmitarSlides' : 'AmitarSlides settings', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    Text(fa ? 'شخصی‌سازی محیط، ویرایشگر و رفتار برنامه' : 'Personalize the appearance, editor and app behavior', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ])),
                  IconButton(tooltip: fa ? 'بستن' : 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(FluentIcons.dismiss_24_regular)),
                ]),
              ),
              const Divider(height: 1),
              Expanded(child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                  _SettingsSection(
                    title: fa ? 'عمومی' : 'General',
                    subtitle: fa ? 'زبان و رفتار پایهٔ برنامه' : 'Language and basic application behavior',
                    icon: FluentIcons.globe_24_regular,
                    children: <Widget>[
                      _SettingsRow(
                        icon: FluentIcons.local_language_24_regular,
                        title: fa ? 'زبان رابط کاربری' : 'Interface language',
                        subtitle: fa ? 'زبان منوها، ابزارها و پیام‌ها' : 'Menus, tools and messages',
                        trailing: SegmentedButton<String>(
                          segments: const <ButtonSegment<String>>[
                            ButtonSegment<String>(value: 'fa', label: Text('فارسی')),
                            ButtonSegment<String>(value: 'en', label: Text('English')),
                          ],
                          selected: <String>{controller.localeCode},
                          onSelectionChanged: (Set<String> value) {
                            if (value.first != controller.localeCode) controller.toggleLocale();
                          },
                          showSelectedIcon: false,
                        ),
                      ),
                      const Divider(height: 1),
                      _SettingsRow(
                        icon: FluentIcons.color_24_regular,
                        title: fa ? 'حالت نمایش' : 'Appearance mode',
                        subtitle: fa ? 'هماهنگ با سیستم یا انتخاب دستی' : 'Follow the system or choose a fixed mode',
                        trailing: SegmentedButton<ThemeMode>(
                          segments: <ButtonSegment<ThemeMode>>[
                            ButtonSegment<ThemeMode>(value: ThemeMode.system, icon: const Icon(FluentIcons.desktop_24_regular), label: Text(fa ? 'سیستم' : 'System')),
                            ButtonSegment<ThemeMode>(value: ThemeMode.light, icon: const Icon(FluentIcons.weather_sunny_24_regular), label: Text(fa ? 'روشن' : 'Light')),
                            ButtonSegment<ThemeMode>(value: ThemeMode.dark, icon: const Icon(FluentIcons.weather_moon_24_regular), label: Text(fa ? 'تیره' : 'Dark')),
                          ],
                          selected: <ThemeMode>{controller.themeMode},
                          onSelectionChanged: (Set<ThemeMode> value) => controller.setThemeMode(value.first),
                          showSelectedIcon: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'رنگ و ظاهر' : 'Color & appearance',
                    subtitle: fa ? 'پالت‌های رنگی مناسب فصل‌ها و موقعیت‌های مختلف' : 'Seasonal and occasion-inspired color palettes',
                    icon: FluentIcons.color_24_regular,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                        child: Wrap(spacing: 10, runSpacing: 10, children: AppTheme.accents.entries.map((MapEntry<String, Color> entry) {
                          final bool selected = controller.paletteId == entry.key;
                          final String label = _paletteName(entry.key, fa);
                          return Tooltip(message: label, child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => controller.setPalette(entry.key),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 118,
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest.withValues(alpha: selected ? .8 : .42),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
                              ),
                              child: Row(children: <Widget>[
                                Container(width: 24, height: 24, decoration: BoxDecoration(color: entry.value, shape: BoxShape.circle, boxShadow: <BoxShadow>[BoxShadow(color: entry.value.withValues(alpha: .25), blurRadius: 8)])),
                                const SizedBox(width: 7),
                                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: selected ? FontWeight.w800 : FontWeight.w500))),
                                if (selected) Icon(FluentIcons.checkmark_24_regular, size: 15, color: scheme.primary),
                              ]),
                            ),
                          ));
                        }).toList()),
                      ),
                      Padding(padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 14, 14), child: Text(fa ? 'این پالت فقط ظاهر خود برنامه را تغییر می‌دهد و به رنگ‌ها و قالب اسلایدها دست نمی‌زند.' : 'This palette changes only the application interface; slide colors and templates remain independent.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant))),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'ویرایشگر اسلاید' : 'Slide editor',
                    subtitle: fa ? 'شبکه، تراز خودکار و رفتار بوم' : 'Grid, snapping and canvas behavior',
                    icon: FluentIcons.slide_grid_24_regular,
                    children: <Widget>[
                      SwitchListTile.adaptive(
                        secondary: const Icon(FluentIcons.grid_24_regular),
                        title: Text(fa ? 'نمایش شبکه' : 'Show grid'),
                        subtitle: Text(fa ? 'نمایش خطوط راهنما روی بوم' : 'Display alignment guides on the canvas'),
                        value: controller.showGrid,
                        onChanged: controller.setShowGrid,
                      ),
                      SwitchListTile.adaptive(
                        secondary: const Icon(FluentIcons.grid_24_regular),
                        title: Text(fa ? 'چسبیدن به شبکه' : 'Snap to grid'),
                        subtitle: Text(fa ? 'هم‌تراز کردن عناصر هنگام جابه‌جایی' : 'Align elements to the grid while dragging'),
                        value: controller.snapToGrid,
                        onChanged: controller.setSnapToGrid,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Row(children: <Widget>[
                          Expanded(child: Text(fa ? 'فاصلهٔ شبکه' : 'Grid spacing', style: Theme.of(context).textTheme.bodyMedium)),
                          Text('${controller.gridSize} px', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800, color: scheme.primary)),
                        ]),
                      ),
                      Slider(value: controller.gridSize.toDouble(), min: 10, max: 100, divisions: 18, label: '${controller.gridSize}px', onChanged: (double value) => controller.setGridSize(value.round())),
                      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: Row(children: <Widget>[
                        Expanded(child: Text(fa ? 'نسبت ابعاد پیش‌فرض' : 'Default slide ratio', style: Theme.of(context).textTheme.bodyMedium)),
                        SegmentedButton<bool>(
                          segments: <ButtonSegment<bool>>[
                            const ButtonSegment<bool>(value: true, label: Text('16:9')),
                            const ButtonSegment<bool>(value: false, label: Text('4:3')),
                          ],
                          selected: <bool>{controller.document.width >= 1500},
                          showSelectedIcon: false,
                          onSelectionChanged: (Set<bool> value) => controller.setAspectRatio(value.first),
                        ),
                      ])),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'تعامل و ورودی' : 'Input & interaction',
                    subtitle: fa ? 'تنظیم تجربه برای ماوس، کیبورد و نمایشگر لمسی' : 'Tune the experience for mouse, keyboard and touch displays',
                    icon: FluentIcons.accessibility_24_regular,
                    children: <Widget>[
                      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                        Text(fa ? 'تراکم و اندازهٔ کنترل‌ها' : 'Control density', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 9),
                        SegmentedButton<String>(
                          segments: <ButtonSegment<String>>[
                            ButtonSegment<String>(value: 'compact', icon: const Icon(FluentIcons.arrow_minimize_24_regular), label: Text(fa ? 'فشرده' : 'Compact')),
                            ButtonSegment<String>(value: 'comfortable', icon: const Icon(FluentIcons.table_24_regular), label: Text(fa ? 'معمولی' : 'Comfortable')),
                            ButtonSegment<String>(value: 'touch', icon: const Icon(FluentIcons.accessibility_24_regular), label: Text(fa ? 'لمسی' : 'Touch')),
                          ],
                          selected: <String>{controller.interfaceDensity},
                          showSelectedIcon: false,
                          onSelectionChanged: (Set<String> values) => controller.setInterfaceDensity(values.first),
                        ),
                        const SizedBox(height: 6),
                        Text(fa ? 'حالت لمسی، اندازهٔ دکمه‌ها و دستگیره‌های تغییر اندازه را برای کار با انگشت افزایش می‌دهد.' : 'Touch mode enlarges controls and resize handles for finger input.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ])),
                      SwitchListTile.adaptive(secondary: const Icon(FluentIcons.keyboard_24_regular), title: Text(fa ? 'نمایش راهنمای میانبرها' : 'Show shortcut hints'), subtitle: Text(fa ? 'نمایش کلیدهای پرکاربرد در نوار وضعیت و بوم' : 'Show common keyboard shortcuts in the workspace'), value: controller.showShortcutHints, onChanged: controller.setShowShortcutHints),
                      SwitchListTile.adaptive(secondary: const Icon(FluentIcons.alert_24_regular), title: Text(fa ? 'بازخورد لمسی' : 'Haptic feedback'), subtitle: Text(fa ? 'بازخورد کوتاه هنگام انتخاب اسلاید و عناصر' : 'Subtle feedback when selecting slides and elements'), value: controller.hapticsEnabled, onChanged: controller.setHapticsEnabled),
                      ListTile(leading: Icon(FluentIcons.keyboard_24_regular, color: scheme.primary), title: Text(fa ? 'میانبرهای صفحه‌کلید' : 'Keyboard shortcuts'), subtitle: Text(fa ? 'Ctrl/⌘+S ذخیره · Ctrl/⌘+Z واگرد · Ctrl/⌘+D تکثیر · Delete حذف · جهت‌نما جابه‌جایی · F5 نمایش' : 'Ctrl/⌘+S Save · Ctrl/⌘+Z Undo · Ctrl/⌘+D Duplicate · Delete Remove · Arrows Move · F5 Present'), isThreeLine: true),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'نمای بوم و جلوه‌ها' : 'Canvas view & effects',
                    subtitle: fa ? 'کنترل بزرگ‌نمایی، شفافیت و کنتراست رابط' : 'Control canvas zoom, acrylic surfaces and contrast',
                    icon: FluentIcons.full_screen_maximize_24_regular,
                    children: <Widget>[
                      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Row(children: <Widget>[
                        Expanded(child: Text(fa ? 'بزرگ‌نمایی بوم' : 'Canvas zoom', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
                        Text('${(controller.canvasZoom * 100).round()}%', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                        IconButton(tooltip: fa ? 'بازنشانی اندازه' : 'Reset zoom', onPressed: () => controller.setCanvasZoom(1), icon: const Icon(FluentIcons.arrow_reset_24_regular)),
                      ])),
                      Slider(value: controller.canvasZoom.clamp(.5, 3).toDouble(), min: .5, max: 3, divisions: 25, label: '${(controller.canvasZoom * 100).round()}%', onChanged: controller.previewCanvasZoom, onChangeEnd: (_) { unawaited(controller.persistCanvasZoom()); }),
                      SwitchListTile.adaptive(secondary: const Icon(FluentIcons.layer_24_regular), title: Text(fa ? 'افکت شیشه‌ای و محوشدگی' : 'Acrylic and blur effects'), subtitle: Text(fa ? 'سطوح نیمه‌شفاف و پس‌زمینهٔ محو' : 'Translucent surfaces and background blur'), value: controller.glassEffectsEnabled, onChanged: controller.setGlassEffectsEnabled),
                      SwitchListTile.adaptive(secondary: const Icon(FluentIcons.color_24_regular), title: Text(fa ? 'کنتراست بیشتر' : 'Higher contrast'), subtitle: Text(fa ? 'مرزهای واضح‌تر و خوانایی بیشتر کنترل‌ها' : 'Stronger outlines and improved control readability'), value: controller.highContrast, onChanged: controller.setHighContrast),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'حرکت و دسترس‌پذیری' : 'Motion & accessibility',
                    subtitle: fa ? 'کنترل حرکت‌های رابط و کاهش انیمیشن' : 'Control interface motion and reduce animation',
                    icon: FluentIcons.accessibility_24_regular,
                    children: <Widget>[
                      SwitchListTile.adaptive(
                        secondary: const Icon(FluentIcons.play_circle_24_regular),
                        title: Text(fa ? 'فعال‌بودن انیمیشن‌ها' : 'Enable animations'),
                        subtitle: Text(fa ? 'حرکت‌های ظریف رابط و پیش‌نمایش‌ها' : 'Subtle interface and preview motion'),
                        value: controller.animationsEnabled,
                        onChanged: controller.setAnimationsEnabled,
                      ),
                      SwitchListTile.adaptive(
                        secondary: const Icon(FluentIcons.accessibility_checkmark_24_regular),
                        title: Text(fa ? 'کاهش حرکت' : 'Reduce motion'),
                        subtitle: Text(fa ? 'کاهش حرکت‌های غیرضروری برای دسترس‌پذیری بهتر' : 'Reduce non-essential motion for improved accessibility'),
                        value: controller.reduceMotion,
                        onChanged: controller.setReduceMotion,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                          Row(children: <Widget>[
                            Expanded(child: Text(fa ? 'زمان پیش‌فرض گذر اسلایدهای جدید' : 'Default transition duration for new slides', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
                            Text('${controller.defaultTransitionDuration.toStringAsFixed(1)}s', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final double value in List<double>.generate(10, (int index) => (index + 1) * 0.5, growable: false))
                                ChoiceChip(
                                  label: Text(fa ? '${_localizeDigits(value.toStringAsFixed(1), true)} ثانیه' : '${value.toStringAsFixed(1)} seconds'),
                                  selected: (controller.defaultTransitionDuration - value).abs() < .001,
                                  onSelected: (_) => controller.setDefaultTransitionDuration(value),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(fa ? 'این مقدار فقط روی اسلایدهای تازه اثر می‌گذارد؛ زمان هر اسلاید موجود جداگانه قابل‌تنظیم است.' : 'This setting applies to newly created slides; existing slides keep their individual duration.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                        ]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'ذخیره‌سازی و بازیابی' : 'Storage & recovery',
                    subtitle: fa ? 'تنظیم ذخیرهٔ خودکار نسخهٔ بازیابی محلی' : 'Configure local recovery autosave',
                    icon: FluentIcons.save_24_regular,
                    children: <Widget>[
                      SwitchListTile.adaptive(
                        secondary: const Icon(FluentIcons.cloud_sync_24_regular),
                        title: Text(fa ? 'ذخیرهٔ خودکار' : 'Automatic recovery'),
                        subtitle: Text(fa ? 'نگهداری نسخهٔ بازیابی روی دستگاه؛ فایل اصلی را جداگانه ذخیره کنید.' : 'Keep a local recovery copy; save the project file separately.'),
                        value: controller.autoSaveEnabled,
                        onChanged: controller.setAutoSaveEnabled,
                      ),
                      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: Text(fa ? 'تصاویر درون فایل پروژه جاسازی می‌شوند. نسخهٔ بازیابی محلی جایگزین ذخیره‌سازی فایل اصلی نیست.' : 'Images are embedded in project files. Local recovery is not a replacement for saving your project file.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant))),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _SettingsSection(
                    title: fa ? 'دربارهٔ برنامه' : 'About the app',
                    subtitle: fa ? 'اطلاعات نسخه، سازنده و مجوز' : 'Version, creator and license information',
                    icon: FluentIcons.info_24_regular,
                    children: <Widget>[
                      ListTile(
                        leading: const BrandMark(size: 42, showText: false),
                        title: const Text('AmitarSlides', style: TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(fa ? 'ساخته‌شده توسط سید امیر محمد امامی' : 'Created by Seyed Amir Mohammad Emami'),
                        trailing: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AboutPage(controller: controller))), child: Text(fa ? 'درباره ما' : 'About')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Align(alignment: AlignmentDirectional.centerStart, child: OutlinedButton.icon(
                    onPressed: () async {
                      final bool? reset = await showDialog<bool>(
                        context: context,
                        builder: (BuildContext dialogContext) => AnimatedBuilder(
                          animation: controller,
                          builder: (BuildContext context, Widget? child) {
                            final bool resetFa = controller.localeCode == 'fa';
                            return AlertDialog(
                              title: Text(resetFa ? 'بازنشانی تنظیمات؟' : 'Reset settings?'),
                              content: Text(resetFa ? 'همهٔ تنظیمات ظاهری و ویرایشگر به مقدار اولیه برمی‌گردند. سند ارائه حذف نمی‌شود.' : 'Appearance and editor preferences will return to defaults. Your presentation will not be deleted.'),
                              actions: <Widget>[
                                TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(resetFa ? 'انصراف' : 'Cancel')),
                                FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(resetFa ? 'بازنشانی' : 'Reset')),
                              ],
                            );
                          },
                        ),
                      );
                      if (reset == true) await controller.resetPreferences();
                    },
                    icon: const Icon(FluentIcons.arrow_reset_24_regular),
                    label: Text(fa ? 'بازنشانی تنظیمات' : 'Reset preferences'),
                  )),
                ]),
              )),
            ],
          );
          },
        ),
      ),
      ),
    );
  }

  String _paletteName(String id, bool fa) => switch (id) {
    'aurora' => fa ? 'شفق' : 'Aurora',
    'ocean' => fa ? 'اقیانوس' : 'Ocean',
    'violet' => fa ? 'بنفش' : 'Violet',
    'sunset' => fa ? 'غروب' : 'Sunset',
    'forest' => fa ? 'جنگل' : 'Forest',
    'winter' => fa ? 'زمستان' : 'Winter',
    'spring' => fa ? 'بهار' : 'Spring',
    'autumn' => fa ? 'پاییز' : 'Autumn',
    'rose' => fa ? 'رز' : 'Rose',
    'summer' => fa ? 'تابستان' : 'Summer',
    'nowruz' => fa ? 'نوروز' : 'Nowruz',
    'yalda' => fa ? 'شب یلدا' : 'Yalda Night',
    'newyear' => fa ? 'سال نو' : 'New Year',
    'corporate' => fa ? 'سازمانی' : 'Corporate',
    'monochrome' => fa ? 'تک‌رنگ' : 'Monochrome',
    'midnight' => fa ? 'نیمه‌شب' : 'Midnight',
    'mint' => fa ? 'نعنایی' : 'Mint',
    'berry' => fa ? 'توتی' : 'Berry',
    'amber' => fa ? 'کهربایی' : 'Amber',
    'slate' => fa ? 'خاکستری سنگی' : 'Slate',
    'lavender' => fa ? 'اسطوخودوسی' : 'Lavender',
    'crimson' => fa ? 'زرشکی' : 'Crimson',
    'teal' => fa ? 'سبزآبی' : 'Teal',
    _ => id,
  };
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.subtitle, required this.icon, required this.children});
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: .36),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .62)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Padding(padding: const EdgeInsets.fromLTRB(15, 14, 15, 10), child: Row(children: <Widget>[
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ])),
        ])),
        ...children,
      ]),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.icon, required this.title, required this.subtitle, required this.trailing});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 8),
    child: LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
      final Widget info = Row(children: <Widget>[
        Icon(icon, size: 19, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ])),
      ]);
      if (constraints.maxWidth < 590) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[info, const SizedBox(height: 10), Align(alignment: AlignmentDirectional.centerEnd, child: trailing)]);
      return Row(children: <Widget>[Expanded(child: info), const SizedBox(width: 12), trailing]);
    }),
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({required this.controller, super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (BuildContext context, Widget? child) => _buildAboutContent(context),
  );

  Future<void> _openRepository(BuildContext context, bool fa) async {
    final Uri repository = Uri.parse('https://github.com/AmitarSAME122/AmitarSlides');
    try {
      final bool opened = await launchUrl(repository, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(fa ? 'مرورگر نتوانست مخزن را باز کند.' : 'The repository could not be opened.')));
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${fa ? 'بازکردن مخزن ناموفق بود' : 'Could not open repository'}: $error')));
    }
  }

  Widget _buildAboutContent(BuildContext context) {
    final bool fa = controller.localeCode == 'fa';
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AcrylicBackdrop(
      blur: 30,
      child: Material(
      color: scheme.surface.withValues(alpha: .30),
      elevation: 2,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * .90),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(FluentIcons.dismiss_24_regular))),
          SizedBox(
            width: 168,
            height: 124,
            child: Tooltip(
              message: fa ? 'نمایش بزرگ لوگو' : 'View larger logo',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                key: const ValueKey<String>('about-logo-zoom'),
                borderRadius: BorderRadius.circular(24),
                onTap: () => showDialog<void>(
                  context: context,
                  barrierColor: Colors.black.withValues(alpha: .66),
                  builder: (BuildContext dialogContext) => Dialog(
                    backgroundColor: scheme.surface.withValues(alpha: .90),
                    elevation: 18,
                    insetPadding: const EdgeInsets.all(22),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .65))),
                    child: SizedBox(
                      width: math.min(620.0, MediaQuery.sizeOf(dialogContext).width * .90),
                      height: math.min(620.0, MediaQuery.sizeOf(dialogContext).height * .86),
                      child: Stack(children: <Widget>[
                        Positioned.fill(child: Padding(padding: const EdgeInsets.all(38), child: InteractiveViewer(
                          minScale: .6, maxScale: 4,
                          child: Image.asset('assets/brand/AmitarSlides-logo.png', fit: BoxFit.contain,
                            errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) => Icon(FluentIcons.slide_grid_24_regular, size: 180, color: scheme.primary)),
                        ))),
                        PositionedDirectional(top: 8, end: 8, child: IconButton(tooltip: fa ? 'بستن' : 'Close', onPressed: () => Navigator.of(dialogContext).pop(), icon: const Icon(FluentIcons.dismiss_24_regular))),
                      ]),
                    ),
                  ),
                ),
                child: Image.asset('assets/brand/AmitarSlides-logo.png', fit: BoxFit.contain,
                  errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) => Icon(FluentIcons.slide_grid_24_regular, size: 72, color: scheme.primary)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('AmitarSlides', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -.7)),
          const SizedBox(height: 6),
          Text(fa ? 'طراحی ایده‌ها، اسلاید به اسلاید' : 'Turn ideas into slides, one story at a time', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 20),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: <Widget>[
            _AboutPill(text: fa ? 'نسخهٔ ۱٫۰٫۰' : 'Version 1.0.0'),
            _AboutPill(text: fa ? 'دوزبانه' : 'Bilingual'),
            _AboutPill(text: fa ? '۳ هدف پیکربندی‌شده' : '3 configured targets'),
            const _AboutPill(text: 'MIT'),
            _AboutPill(text: fa ? '${controller.templates.map((TemplateDefinition t) => t.familyId).toSet().length} خانواده · ${controller.templates.length} قالب' : '${controller.templates.map((TemplateDefinition t) => t.familyId).toSet().length} families · ${controller.templates.length} templates'),
          ]),
          const SizedBox(height: 22),
          _AboutInfoRow(icon: FluentIcons.person_24_regular, label: fa ? 'سازنده' : 'Creator', value: 'سید امیر محمد امامی'),
          _AboutInfoRow(icon: FluentIcons.apps_24_regular, label: fa ? 'نام محصول' : 'Product', value: 'AmitarSlides'),
          _AboutInfoRow(icon: FluentIcons.desktop_24_regular, label: fa ? 'پلتفرم‌ها' : 'Platforms', value: 'Android · Windows · Web'),
          _AboutInfoRow(icon: Icons.code_rounded, label: fa ? 'فناوری' : 'Technology', value: 'Flutter · Dart · Fluent UI System Icons'),
          _AboutInfoRow(icon: FluentIcons.document_text_24_regular, label: fa ? 'مجوز' : 'License', value: 'MIT'),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: <Color>[scheme.primary.withValues(alpha: .16), scheme.tertiary.withValues(alpha: .10), scheme.surface.withValues(alpha: .40)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.primary.withValues(alpha: .26)),
              boxShadow: <BoxShadow>[BoxShadow(color: scheme.primary.withValues(alpha: .09), blurRadius: 22, offset: const Offset(0, 8))],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                key: const ValueKey<String>('about-github-repository'),
                borderRadius: BorderRadius.circular(20),
                mouseCursor: SystemMouseCursors.click,
                onTap: () => _openRepository(context, fa),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Row(children: <Widget>[
                    Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(color: scheme.surface.withValues(alpha: .58), borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant.withValues(alpha: .44))),
                      child: Icon(Icons.code_rounded, size: 25, color: scheme.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      Row(children: <Widget>[
                        Flexible(child: Text(fa ? 'مخزن کد در GitHub' : 'Project repository on GitHub', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900))),
                        const SizedBox(width: 7),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: scheme.primary.withValues(alpha: .13), borderRadius: BorderRadius.circular(20)), child: const Text('GITHUB', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .5))),
                      ]),
                      const SizedBox(height: 4),
                      const Text('github.com/AmitarSAME122/AmitarSlides', maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5)),
                      const SizedBox(height: 4),
                      Text(fa ? 'بازکردن مخزن رسمی پروژه در GitHub' : 'Open the official project repository on GitHub', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                    ])),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: fa ? 'بازکردن مخزن در مرورگر' : 'Open repository in browser',
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: .12),
                          shape: BoxShape.circle,
                          border: Border.all(color: scheme.primary.withValues(alpha: .22)),
                        ),
                        child: Icon(Icons.open_in_new_rounded, size: 17, color: scheme.primary),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SettingsSection(
            title: fa ? 'قابلیت‌های اصلی' : 'Core capabilities',
            subtitle: fa ? 'ابزارهای ساخت و مدیریت ارائه' : 'Tools for authoring and managing presentations',
            icon: FluentIcons.slide_grid_24_regular,
            children: <Widget>[
              _AboutFeatureRow(icon: Icons.edit_note_rounded, title: fa ? 'ویرایشگر چندعنصری' : 'Multi-object editor', subtitle: fa ? 'متن، شکل، تصویر، کارت، جدول، لایه و تراز' : 'Text, shapes, images, cards, tables, layers and alignment'),
              _AboutFeatureRow(icon: Icons.motion_photos_auto_rounded, title: fa ? 'حرکت و گذر' : 'Motion & transitions', subtitle: fa ? 'انیمیشن اجزا و گذرهای اسلاید با زمان‌بندی قابل تنظیم' : 'Object animations and configurable slide transitions'),
              _AboutFeatureRow(icon: Icons.file_present_rounded, title: fa ? 'خروجی و قالب' : 'Export & templates', subtitle: fa ? 'پروژهٔ بومی، HTML مستقل، PDF/چاپ و پاورپوینت قابل ویرایش' : 'Native project, standalone HTML, PDF/print and editable PowerPoint'),
            ],
          ),
          const SizedBox(height: 14),
          _SettingsSection(
            title: fa ? 'طراحی چندسکویی' : 'Cross-platform design',
            subtitle: fa ? 'رابط تطبیق‌پذیر با ورودی‌های مختلف' : 'Responsive interface for different input methods',
            icon: Icons.devices_rounded,
            children: <Widget>[
              _AboutFeatureRow(icon: FluentIcons.desktop_24_regular, title: fa ? 'دسکتاپ و وب' : 'Desktop & web', subtitle: 'Windows · Web'),
              _AboutFeatureRow(icon: Icons.phone_android_rounded, title: fa ? 'موبایل و تبلت' : 'Mobile & tablet', subtitle: 'Android'),
              _AboutFeatureRow(icon: Icons.verified_user_rounded, title: fa ? 'اعتبارسنجی و بازیابی' : 'Validation & recovery', subtitle: fa ? 'اعتبارسنجی ورودی، محدودیت منابع و گزارش خطاهای قابل فهم' : 'Input validation, resource limits and actionable error messages'),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest.withValues(alpha: .55), borderRadius: BorderRadius.circular(18)),
            child: Column(children: <Widget>[
              Text(fa ? 'ساخته شده با' : 'Made with', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 7),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[PulseHeart(enabled: _motionEnabled(context, controller)), const SizedBox(width: 8), Text(fa ? 'توسط' : 'by'), const SizedBox(width: 6), const Text('سید امیر محمد امامی', style: TextStyle(fontWeight: FontWeight.w800))]),
              const SizedBox(height: 6),
              Text(fa ? 'تمام حقوق مادی و معنوی مطابق مجوز پروژه محفوظ است.' : 'Project rights are governed by the included license.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ]),
          ),
          const SizedBox(height: 14),
          Text(fa ? '© ۲۰۲۶ AmitarSlides' : '© 2026 AmitarSlides', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
        ])),
      ),
      ),
      ),
    );
  }
}


class _GlassyInfoPage extends StatelessWidget {
  const _GlassyInfoPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Stack(fit: StackFit.expand, children: <Widget>[
      // This route is intentionally non-opaque. Keep the backdrop lightly tinted
      // so the editor remains visible through the frosted glass surface.
      Positioned.fill(child: AcrylicBackdrop(blur: 26, child: ColoredBox(color: scheme.scrim.withValues(alpha: .045)))),
      Positioned(top: -105, left: -95, child: IgnorePointer(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 64, sigmaY: 64),
        child: Container(width: 310, height: 310, decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.primary.withValues(alpha: .18)))))),
      Positioned(bottom: -130, right: -70, child: IgnorePointer(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 70, sigmaY: 70),
        child: Container(width: 360, height: 360, decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.tertiary.withValues(alpha: .14)))))),
      Positioned(top: 80, right: 100, child: IgnorePointer(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 48, sigmaY: 48),
        child: Container(width: 150, height: 150, decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.secondary.withValues(alpha: .09)))))),
      SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(18), child: child))),
    ]);
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.controller, super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: _GlassyInfoPage(child: SettingsDialog(controller: controller)),
  );
}

class _AboutFeatureRow extends StatelessWidget {
  const _AboutFeatureRow({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 7, 16, 9),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ])),
    ]),
  );
}

class AboutPage extends StatelessWidget {
  const AboutPage({required this.controller, super.key});
  final AppController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: _GlassyInfoPage(child: AboutScreen(controller: controller)),
  );
}

class _AboutPill extends StatelessWidget {
  const _AboutPill({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .65), borderRadius: BorderRadius.circular(30)),
    child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onPrimaryContainer)),
  );
}

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: <Widget>[
      Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 10),
      SizedBox(width: 88, child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))),
      Expanded(child: Text(value, textAlign: TextAlign.end, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
    ]),
  );
}

// ============================================================================
// SERVICES — HTML export
// ============================================================================

// ============================================================================
// SERVICES — PDF export
// ============================================================================

// SERVICES — project files
// ============================================================================

// ============================================================================
// THEME — Fluent appearance and palette
// ============================================================================

class AppTheme {
  static const Map<String, Color> accents = <String, Color>{
    'aurora': Color(0xFF397DEB),
    'ocean': Color(0xFF1499B7),
    'violet': Color(0xFF8062E7),
    'sunset': Color(0xFFE97863),
    'forest': Color(0xFF4D9870),
    'winter': Color(0xFF6D9FC8),
    'spring': Color(0xFF52A98B),
    'autumn': Color(0xFFC17A4A),
    'rose': Color(0xFFD85D91),
    'summer': Color(0xFFE5A52E),
    'nowruz': Color(0xFF239A78),
    'yalda': Color(0xFFC53A63),
    'newyear': Color(0xFF5A78D6),
    'corporate': Color(0xFF566477),
    'monochrome': Color(0xFF7C8795),
    'midnight': Color(0xFF566CE5),
    'mint': Color(0xFF30A88A),
    'berry': Color(0xFFB64D83),
    'amber': Color(0xFFCA871F),
    'slate': Color(0xFF64748B),
    'lavender': Color(0xFF9B7AD8),
    'crimson': Color(0xFFC64B58),
    'teal': Color(0xFF168F91),
  };

  static ThemeData build(String paletteId, Brightness brightness, {bool isPersian = false, String interfaceDensity = 'comfortable', bool glassEnabled = true, bool highContrast = false}) {
    final Color accent = accents[paletteId] ?? accents['aurora']!;
    final bool dark = brightness == Brightness.dark;
    final Color baseSurface = dark ? const Color(0xFF151C2B) : const Color(0xFFF7F9FD);
    final ColorScheme generated = ColorScheme.fromSeed(seedColor: accent, brightness: brightness, surface: baseSurface);
    final ColorScheme scheme = generated.copyWith(
      primary: accent,
      secondary: Color.lerp(accent, dark ? const Color(0xFFB5C9FF) : const Color(0xFF253F70), .34)!,
      surface: Color.alphaBlend(accent.withValues(alpha: dark ? .075 : .035), baseSurface),
      outline: highContrast ? generated.onSurface.withValues(alpha: .78) : generated.outline,
      outlineVariant: highContrast ? generated.onSurface.withValues(alpha: .42) : generated.outlineVariant,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF0D1320) : const Color(0xFFF1F4F9),
      fontFamily: _fontFamilyForLocale(isPersian),
      fontFamilyFallback: _amitarFontFallback,
      visualDensity: interfaceDensity == 'compact' ? VisualDensity.compact : (interfaceDensity == 'touch' ? VisualDensity.standard : VisualDensity.adaptivePlatformDensity),
      cardTheme: CardThemeData(
        elevation: 0,
        color: brightness == Brightness.dark ? const Color(0x8F202B3E) : const Color(0x9FFFFFFF),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .45))),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface.withValues(alpha: .58),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: .38),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 1.4)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: .5), thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      extensions: <ThemeExtension<dynamic>>[AppVisualPreferences(glassEnabled: glassEnabled, highContrast: highContrast)],
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

@immutable
class AppVisualPreferences extends ThemeExtension<AppVisualPreferences> {
  const AppVisualPreferences({required this.glassEnabled, required this.highContrast});
  final bool glassEnabled;
  final bool highContrast;
  @override
  AppVisualPreferences copyWith({bool? glassEnabled, bool? highContrast}) => AppVisualPreferences(glassEnabled: glassEnabled ?? this.glassEnabled, highContrast: highContrast ?? this.highContrast);
  @override
  AppVisualPreferences lerp(covariant AppVisualPreferences? other, double t) {
    if (other == null) return this;
    return AppVisualPreferences(glassEnabled: t < .5 ? glassEnabled : other.glassEnabled, highContrast: t < .5 ? highContrast : other.highContrast);
  }
}

// ============================================================================
// WIDGETS — acrylic backdrop
// ============================================================================

/// A cross-platform acrylic-like backdrop with a subtle material blur.
/// The foreground widget owns its own translucent color and border.
class AcrylicBackdrop extends StatelessWidget {
  const AcrylicBackdrop({required this.child, this.blur = 24, super.key});

  final Widget child;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final AppVisualPreferences? visual = Theme.of(context).extension<AppVisualPreferences>();
    if (visual?.glassEnabled == false) return child;
    return ClipRect(child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: child));
  }
}

// ============================================================================
// WIDGETS — brand mark
// ============================================================================

class BrandMark extends StatelessWidget {
  const BrandMark({this.size = 38, this.showText = true, super.key});
  final double size;
  final bool showText;

  @override
  Widget build(BuildContext context) {
    final Widget image = Image.asset('assets/brand/AmitarSlides-logo.png', width: size * 1.36, height: size, fit: BoxFit.contain, errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) => Icon(Icons.slideshow_rounded, size: size));
    if (!showText) return image;
    return Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
      image,
      const SizedBox(width: 9),
      Text('AmitarSlides', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.3)),
    ]);
  }
}

// ============================================================================
// WIDGETS — animated heart
// ============================================================================

class PulseHeart extends StatefulWidget {
  const PulseHeart({this.enabled = true, super.key});
  final bool enabled;
  @override
  State<PulseHeart> createState() => _PulseHeartState();
}

class _PulseHeartState extends State<PulseHeart> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _scale = Tween<double>(begin: .88, end: 1.14).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  @override
  void initState() {
    super.initState();
    if (widget.enabled) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PulseHeart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _controller.repeat(reverse: true);
    } else if (!widget.enabled && oldWidget.enabled) {
      _controller.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => widget.enabled ? ScaleTransition(scale: _scale, child: const Icon(Icons.favorite_rounded, color: Color(0xFFE65A7A), size: 13)) : const Icon(Icons.favorite_rounded, color: Color(0xFFE65A7A), size: 13);
}

// ============================================================================
// WIDGETS — slide canvas
// ============================================================================

class SlideCanvas extends StatefulWidget {
  const SlideCanvas({required this.controller, this.interactive = true, this.showSelection = true, this.slideOverride, this.exportMode = false, super.key});
  final AppController controller;
  final bool interactive;
  final bool showSelection;
  final SlideModel? slideOverride;
  final bool exportMode;
  @override
  State<SlideCanvas> createState() => _SlideCanvasState();
}

class _SlideCanvasState extends State<SlideCanvas> {
  late final TransformationController _transformController;
  double _appliedZoom = 1.0;
  double _lastDocumentWidth = double.nan;
  double _lastDocumentHeight = double.nan;
  int _lastCanvasFocusRequest = -1;
  int? _mousePanPointer;
  Offset? _lastMousePanPosition;

  void _handleCanvasPointerDown(PointerDownEvent event) {
    if (!widget.interactive || widget.exportMode || event.kind != PointerDeviceKind.mouse) return;
    // Middle-button drag pans the viewport without stealing primary-button
    // drags that are reserved for selecting, moving or resizing slide objects.
    if ((event.buttons & kMiddleMouseButton) == 0) return;
    _mousePanPointer = event.pointer;
    _lastMousePanPosition = event.position;
  }

  void _handleCanvasPointerMove(PointerMoveEvent event) {
    if (_mousePanPointer != event.pointer) return;
    final Offset? previous = _lastMousePanPosition;
    if (previous == null) return;
    final Offset delta = event.position - previous;
    if (delta.distanceSquared > 0) {
      final Matrix4 translated = Matrix4.translationValues(delta.dx, delta.dy, 0)
        ..multiply(_transformController.value);
      _transformController.value = translated;
    }
    _lastMousePanPosition = event.position;
  }

  void _handleCanvasPointerSignal(PointerSignalEvent event) {
    if (!widget.interactive || widget.exportMode || event is! PointerScrollEvent || event.kind != PointerDeviceKind.mouse) return;
    // At zoom levels above 100%, the mouse wheel pans the page instead of
    // scrolling the editor shell. Register as the first resolver so ancestor
    // Scrollables cannot also consume the same wheel event.
    if (_transformController.value.getMaxScaleOnAxis() <= 1.02) return;
    GestureBinding.instance.pointerSignalResolver.register(event, _applyCanvasWheelPan);
  }

  void _applyCanvasWheelPan(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !mounted) return;
    final Offset wheel = event.scrollDelta;
    final Offset delta = HardwareKeyboard.instance.isShiftPressed
        ? Offset(-wheel.dy, 0)
        : Offset(-wheel.dx, -wheel.dy);
    if (delta.distanceSquared <= 0) return;
    _transformController.value = Matrix4.translationValues(delta.dx, delta.dy, 0)
      ..multiply(_transformController.value);
  }

  void _handleCanvasPointerFinished(PointerEvent event) {
    if (_mousePanPointer != event.pointer) return;
    _mousePanPointer = null;
    _lastMousePanPosition = null;
  }

  @override
  void initState() {
    super.initState();
    _appliedZoom = widget.exportMode ? 1.0 : widget.controller.canvasZoom.clamp(.5, 3).toDouble();
    _lastCanvasFocusRequest = widget.controller.canvasFocusRequest;
    _transformController = TransformationController(
      Matrix4.identity()..scaleByDouble(_appliedZoom, _appliedZoom, 1.0, 1.0),
    );
  }

  @override
  void didUpdateWidget(covariant SlideCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final double requested = widget.exportMode ? 1.0 : widget.controller.canvasZoom.clamp(.5, 3).toDouble();
    if ((requested - _appliedZoom).abs() > .01) {
      _appliedZoom = requested;
      _transformController.value = Matrix4.identity()..scaleByDouble(requested, requested, 1.0, 1.0);
    }
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppController controller = widget.controller;
    final bool interactive = widget.interactive;
    final bool showSelection = widget.showSelection;
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final SlideModel slide = widget.slideOverride ?? controller.currentSlide;
        if (interactive && !widget.exportMode && widget.slideOverride == null &&
            _lastCanvasFocusRequest != controller.canvasFocusRequest) {
          final int focusRequest = controller.canvasFocusRequest;
          _lastCanvasFocusRequest = focusRequest;
          WidgetsBinding.instance.addPostFrameCallback((Duration _) {
            if (!mounted || focusRequest != widget.controller.canvasFocusRequest) return;
            _appliedZoom = widget.controller.canvasZoom.clamp(.5, 3).toDouble();
            _transformController.value = Matrix4.identity()
              ..scaleByDouble(_appliedZoom, _appliedZoom, 1.0, 1.0);
          });
        }
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double documentWidth = controller.document.width;
            final double documentHeight = controller.document.height;
            if (!documentWidth.isFinite || !documentHeight.isFinite || documentWidth <= 0 || documentHeight <= 0) {
              return const Center(child: Icon(Icons.broken_image_outlined));
            }
            if (!widget.exportMode &&
                (documentWidth != _lastDocumentWidth || documentHeight != _lastDocumentHeight)) {
              _lastDocumentWidth = documentWidth;
              _lastDocumentHeight = documentHeight;
              WidgetsBinding.instance.addPostFrameCallback((Duration _) {
                if (!mounted || widget.exportMode) return;
                _appliedZoom = controller.canvasZoom.clamp(.5, 3).toDouble();
                _transformController.value = Matrix4.identity()
                  ..scaleByDouble(_appliedZoom, _appliedZoom, 1.0, 1.0);
              });
            }
            double fitExtent(double available, double documentExtent) {
              if (!available.isFinite) return documentExtent;
              if (available <= 1.0) return math.max(0.0, available).toDouble();
              final bool phoneViewport = MediaQuery.sizeOf(context).shortestSide < 600;
              final double inset = widget.exportMode
                  ? 0.0
                  : math.min(phoneViewport ? 0.0 : 2.0, available * (phoneViewport ? 0.0 : .004));
              return (available - inset).clamp(.001, available).toDouble();
            }
            final double availableWidth = widget.exportMode
                ? documentWidth
                : fitExtent(constraints.maxWidth, documentWidth);
            final double availableHeight = widget.exportMode
                ? documentHeight
                : fitExtent(constraints.maxHeight, documentHeight);
            if (availableWidth <= 0 || availableHeight <= 0) return const SizedBox.shrink();
            final double rawFitScale = widget.exportMode
                ? 1.0
                : math.min(availableWidth / documentWidth, availableHeight / documentHeight).clamp(.0001, 1.0).toDouble();
            // Slightly enlarge the visible page on phones. The surrounding
            // viewport remains narrower and pannable; the saved document size
            // and every element coordinate are never modified.
            final bool phoneCanvas = !widget.exportMode && MediaQuery.sizeOf(context).shortestSide < 600;
            final double fitScale = phoneCanvas
                ? amitarMobileSlidePreviewScale(rawFitScale)
                : rawFitScale;
            final double fittedWidth = documentWidth * fitScale;
            final double fittedHeight = documentHeight * fitScale;
            final List<SlideElement> orderedElements = slide.elements.where((SlideElement e) => e.visible).toList()
              ..sort((SlideElement a, SlideElement b) => a.zIndex.compareTo(b.zIndex));
            final List<SlideElement> backgroundElements = orderedElements
                .where((SlideElement element) => element.isBackgroundLayer).toList(growable: false);
            final List<SlideElement> foregroundElements = orderedElements
                .where((SlideElement element) => !element.isBackgroundLayer).toList(growable: false);

            final Widget slideContent = SizedBox(
              key: const ValueKey<String>('slide-canvas-content'),
              width: fittedWidth,
              height: fittedHeight,
              child: FittedBox(
                fit: BoxFit.fill,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: documentWidth,
                  height: documentHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.exportMode ? 0 : (slide.canvasRadius > 0 ? slide.canvasRadius : 7)),
                      boxShadow: widget.exportMode || slide.canvasShadow.isEmpty
                          ? const <BoxShadow>[]
                          : _amitarBoxShadows(slide.canvasShadow, 1),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(widget.exportMode ? 0 : (slide.canvasRadius > 0 ? slide.canvasRadius : 7)),
                      child: Stack(
                        key: const ValueKey<String>('slide-layer-stack'),
                        clipBehavior: Clip.hardEdge,
                        children: <Widget>[
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SlideTemplateBackgroundPainter(slide),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: interactive ? () => controller.selectElement(null) : null,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                      if (slide.backgroundImageData.isNotEmpty)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Image.memory(
                              base64Decode(slide.backgroundImageData),
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                              errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) => const SizedBox.expand(),
                            ),
                          ),
                        ),
                      // Native template backplates are real editable objects, but
                      // they must remain below the editor grid and all slide content.
                      for (final SlideElement element in backgroundElements)
                        _ElementView(
                          key: ValueKey<String>(element.id),
                          element: element,
                          preferPersian: controller.document.locale.toLowerCase().startsWith('fa'),
                          selected: showSelection && controller.selectedElementId == element.id,
                          interactive: interactive,
                          animate: !widget.exportMode && _motionEnabled(context, controller),
                          touchMode: controller.touchMode,
                          onSelect: () => controller.selectElement(element.id),
                          onMoveStart: controller.checkpoint,
                          onMove: (Offset delta) => controller.moveElement(element.id, delta.dx, delta.dy),
                          onResizeStart: controller.checkpoint,
                          onResize: (Offset delta) => controller.resizeElement(element.id, delta.dx, delta.dy),
                        ),
                      if (controller.showGrid && interactive && !widget.exportMode)
                        Positioned.fill(
                          key: const ValueKey<String>('canvas-grid-overlay'),
                          child: IgnorePointer(
                            child: CustomPaint(
                              isComplex: true,
                              willChange: false,
                              painter: _GridPainter(
                                gap: controller.gridSize.toDouble(),
                                color: _gridLineColorForBackground(_color(slide.background)),
                              ),
                            ),
                          ),
                        ),
                      for (final SlideElement element in foregroundElements)
                        _ElementView(
                          key: ValueKey<String>(element.id),
                          element: element,
                          preferPersian: controller.document.locale.toLowerCase().startsWith('fa'),
                          selected: showSelection && controller.selectedElementId == element.id,
                          interactive: interactive,
                          animate: !widget.exportMode && _motionEnabled(context, controller),
                          touchMode: controller.touchMode,
                          onSelect: () => controller.selectElement(element.id),
                          onMoveStart: controller.checkpoint,
                          onMove: (Offset delta) => controller.moveElement(element.id, delta.dx, delta.dy),
                          onResizeStart: controller.checkpoint,
                          onResize: (Offset delta) => controller.resizeElement(element.id, delta.dx, delta.dy),
                        ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(painter: _SlideBorderPainter(slide)),
                        ),
                      ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );

            // The InteractiveViewer viewport intentionally fills the whole canvas
            // area, not only the fitted slide rectangle. Flutter's scale recognizer
            // handles touch pan/pinch and precision-trackpad pan/pinch natively.
            // Mouse-wheel pan is handled above only for PointerDeviceKind.mouse,
            // so trackpad scroll/zoom is never consumed twice.
            return SizedBox.expand(
              child: MouseRegion(
                cursor: interactive && !widget.exportMode ? SystemMouseCursors.grab : SystemMouseCursors.basic,
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: _handleCanvasPointerDown,
                  onPointerMove: _handleCanvasPointerMove,
                  onPointerSignal: _handleCanvasPointerSignal,
                  onPointerUp: _handleCanvasPointerFinished,
                  onPointerCancel: _handleCanvasPointerFinished,
                  child: InteractiveViewer(
                transformationController: _transformController,
                minScale: .5,
                maxScale: 3,
                boundaryMargin: EdgeInsets.symmetric(horizontal: math.max(0.0, constraints.maxWidth) * 2.0, vertical: math.max(0.0, constraints.maxHeight) * 2.0),
                constrained: false,
                clipBehavior: Clip.hardEdge,
                panEnabled: interactive && !widget.exportMode,
                scaleEnabled: interactive && !widget.exportMode,
                // Precision touchpad two-finger scrolling translates the viewport;
                // its native pinch gesture continues to scale through the scale
                // recognizer. Do not remap scroll to zoom, which conflicts with
                // normal editor navigation on Windows/macOS/Linux laptops.
                trackpadScrollCausesScale: false,
                onInteractionEnd: interactive && !widget.exportMode
                    ? (ScaleEndDetails details) {
                        final double zoom = _transformController.value.getMaxScaleOnAxis().clamp(.5, 3).toDouble();
                        _appliedZoom = zoom;
                        unawaited(controller.setCanvasZoom(zoom));
                      }
                    : null,
                child: SizedBox(
                  // InteractiveViewer receives the actual fitted page extent. On
                  // phones this may be slightly wider/taller than its viewport,
                  // so the enlarged page is genuinely visible and pannable
                  // instead of being silently re-fitted by Center constraints.
                  width: math.max(
                    constraints.maxWidth.isFinite ? constraints.maxWidth : fittedWidth,
                    fittedWidth,
                  ),
                  height: math.max(
                    constraints.maxHeight.isFinite ? constraints.maxHeight : fittedHeight,
                    fittedHeight,
                  ),
                  child: Center(
                    child: DecoratedBox(
                      decoration: widget.exportMode
                          ? const BoxDecoration()
                          : BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              boxShadow: <BoxShadow>[
                                BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 28, offset: const Offset(0, 12)),
                              ],
                            ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(widget.exportMode ? 0 : 7),
                        child: slideContent,
                      ),
                    ),
                  ),
                ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Color _color(String hex) {
    try {
      final String value = hex.replaceFirst('#', '');
      return Color(int.parse(value.length == 6 ? 'FF$value' : value, radix: 16));
    } catch (_) {
      return Colors.white;
    }
  }
}

/// Optional diagnostic capture and PNG validation for the live editor canvas.
/// Production exports use PdfExportService.renderSlides directly so RTL,
/// typography and physical alignment cannot vary with a web/desktop viewport.
class RenderedSlideCaptureService {
  static void validateSnapshots(List<Uint8List> snapshots, int expectedSlideCount) {
    if (expectedSlideCount <= 0 || snapshots.length != expectedSlideCount) {
      throw FormatException('Rendered slide count ${snapshots.length} does not match expected visible slide count $expectedSlideCount.');
    }
    const List<int> pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
    int totalBytes = 0;
    for (int index = 0; index < snapshots.length; index++) {
      final Uint8List bytes = snapshots[index];
      if (bytes.lengthInBytes < pngSignature.length) {
        throw FormatException('Rendered slide ${index + 1} is not a PNG image.');
      }
      for (int byteIndex = 0; byteIndex < pngSignature.length; byteIndex++) {
        if (bytes[byteIndex] != pngSignature[byteIndex]) {
          throw FormatException('Rendered slide ${index + 1} is not a PNG image.');
        }
      }
      if (bytes.lengthInBytes > 20 * 1024 * 1024) {
        throw FormatException('Rendered slide ${index + 1} exceeds the 20 MB per-slide limit.');
      }
      totalBytes += bytes.lengthInBytes;
      if (totalBytes > 160 * 1024 * 1024) {
        throw const FormatException('Visual export exceeds the 160 MB combined image limit.');
      }
    }
  }

  static int _argbFromHex(String value) {
    String clean = value.trim().replaceFirst('#', '');
    if (clean.length == 6) clean = 'FF$clean';
    if (clean.length != 8) return 0xFFFFFFFF;
    return int.tryParse(clean, radix: 16) ?? 0xFFFFFFFF;
  }

  static bool _pixelMatches(int r, int g, int b, int a, int expected, {int tolerance = 30}) {
    final int er = (expected >> 16) & 0xFF;
    final int eg = (expected >> 8) & 0xFF;
    final int eb = expected & 0xFF;
    final int ea = (expected >> 24) & 0xFF;
    return (r - er).abs() <= tolerance &&
        (g - eg).abs() <= tolerance &&
        (b - eb).abs() <= tolerance &&
        (a - ea).abs() <= tolerance;
  }

  /// A PNG signature alone does not prove that the off-screen canvas was
  /// painted: an empty/white RepaintBoundary is still a valid PNG. Sample the
  /// captured pixels and compare them with the slide model before accepting it.
  /// A failed check throws into the existing model-based export fallback.
  static Future<void> validateRenderedContent(
    Uint8List png,
    SlideModel slide,
    double logicalWidth,
    double logicalHeight,
    int slideNumber,
  ) async {
    final List<SlideElement> visible = slide.elements.where((SlideElement element) =>
      element.visible && element.opacity.isFinite && element.opacity > .01 &&
      element.x.isFinite && element.y.isFinite && element.width.isFinite && element.height.isFinite &&
      element.width > 0 && element.height > 0
    ).toList(growable: false);
    final int expectedBackground = _argbFromHex(slide.background);
    final List<Rect> validationBounds = visible.map((SlideElement element) {
      final double radians = element.rotation.isFinite ? element.rotation * math.pi / 180 : 0;
      final double rotatedPadding = (math.max(element.width, element.height) *
          (math.sin(radians.abs()).abs() + math.cos(radians.abs()).abs() - 1) * .5).abs().toDouble();
      final double padding = math.max(2.0, rotatedPadding + (element.borderWidth.isFinite ? element.borderWidth.abs() : 0)).toDouble();
      return Rect.fromLTWH(element.x - padding, element.y - padding,
        element.width + padding * 2, element.height + padding * 2);
    }).toList(growable: false);
    final ui.Codec codec = await ui.instantiateImageCodec(png);
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      try {
        final ui.Image image = frame.image;
        final ByteData? raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (raw == null || image.width < 2 || image.height < 2) {
          throw StateError('Slide $slideNumber has no readable pixel buffer.');
        }
        final int step = math.max(1, math.min(image.width, image.height) ~/ 96).toInt();
        int expectedBackgroundSamples = 0;
        int matchingBackgroundSamples = 0;
        int visibleContentSamples = 0;
        final int rowBytes = image.width * 4;
        int pixelOffset(int x, int y) => y * rowBytes + x * 4;

        // Scan the full image at a bounded sampling interval for actual
        // foreground pixels. This is O(pixels), independent of object count.
        for (int y = step ~/ 2; y < image.height; y += step) {
          for (int x = step ~/ 2; x < image.width; x += step) {
            final int offset = pixelOffset(x, y);
            if (!_pixelMatches(
              raw.getUint8(offset),
              raw.getUint8(offset + 1),
              raw.getUint8(offset + 2),
              raw.getUint8(offset + 3),
              expectedBackground,
              tolerance: 34,
            )) {
              visibleContentSamples++;
            }
          }
        }

        // A small set of perimeter probes verifies the actual slide
        // background without performing an object-bounds lookup for every
        // foreground sample. Probes covered by full-bleed elements are skipped.
        final List<Offset> probes = <Offset>[
          Offset(image.width * .02, image.height * .02),
          Offset(image.width * .50, image.height * .02),
          Offset(image.width * .98, image.height * .02),
          Offset(image.width * .02, image.height * .50),
          Offset(image.width * .98, image.height * .50),
          Offset(image.width * .02, image.height * .98),
          Offset(image.width * .50, image.height * .98),
          Offset(image.width * .98, image.height * .98),
        ];
        for (final Offset probe in probes) {
          final double logicalX = probe.dx / image.width * logicalWidth;
          final double logicalY = probe.dy / image.height * logicalHeight;
          if (validationBounds.any((Rect bounds) => bounds.contains(Offset(logicalX, logicalY)))) continue;
          expectedBackgroundSamples++;
          final int x = probe.dx.round().clamp(0, image.width - 1).toInt();
          final int y = probe.dy.round().clamp(0, image.height - 1).toInt();
          final int offset = pixelOffset(x, y);
          if (_pixelMatches(
            raw.getUint8(offset),
            raw.getUint8(offset + 1),
            raw.getUint8(offset + 2),
            raw.getUint8(offset + 3),
            expectedBackground,
            tolerance: 42,
          )) {
            matchingBackgroundSamples++;
          }
        }
        if (visible.isNotEmpty && visibleContentSamples < 4) {
          throw StateError('Slide $slideNumber contains visible elements, but the captured pixels are blank.');
        }
        // For slides with content, fixed perimeter probes are not a reliable
        // oracle: full-bleed decorations, shadows, cropped circles and image
        // elements can influence pixels outside their rectangular model bounds.
        // The visible-content check above remains strict. Validate the solid
        // background independently only on genuinely empty slides.
        if (visible.isEmpty && expectedBackgroundSamples >= 4 && matchingBackgroundSamples < 4) {
          throw StateError('Slide $slideNumber background was not painted into the captured image.');
        }
        if (visible.isEmpty && expectedBackgroundSamples < 4 && matchingBackgroundSamples < 2) {
          throw StateError('Slide $slideNumber background was not painted into the captured image.');
        }
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static Future<List<Uint8List>> capture(BuildContext context, AppController controller) async {
    final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) throw StateError('The presentation export requires an active overlay.');
    final PresentationDocument document = controller.document;
    if (document.slides.isEmpty) throw const FormatException('There are no slides to capture.');
    final List<SlideModel> exportSlides = document.slides.where((SlideModel slide) => !slide.hidden).toList(growable: false);
    if (exportSlides.isEmpty) throw const FormatException('There are no visible slides to capture.');
    if (exportSlides.length > 120) throw const FormatException('Visual export is limited to 120 visible slides.');
    if (!document.width.isFinite || !document.height.isFinite || document.width <= 0 || document.height <= 0) {
      throw const FormatException('Slide dimensions are invalid for visual export.');
    }
    final double pixelRatio = math.min(2.0, math.min(2400 / document.width, 2400 / document.height)).clamp(.5, 2.0).toDouble();
    final List<Uint8List> snapshots = <Uint8List>[];
    int totalBytes = 0;
    for (int index = 0; index < exportSlides.length; index++) {
      final GlobalKey boundaryKey = GlobalKey(debugLabel: 'AmitarSlides-export-${index + 1}');
      final SlideModel slide = exportSlides[index];
      // Precache this slide's embedded images before its off-screen widget is
      // mounted. Otherwise an export can race image decoding and capture the
      // transient Image.errorBuilder/placeholder instead of the real picture.
      if (slide.backgroundImageData.isNotEmpty) {
        if (!context.mounted) throw StateError('The export view was disposed while preparing template backgrounds.');
        try {
          await precacheImage(MemoryImage(base64Decode(slide.backgroundImageData)), context);
        } catch (error) {
          throw StateError('The original background for slide ${index + 1} could not be prepared: $error');
        }
      }
      for (final SlideElement element in slide.elements) {
        if (element.visible && element.type == 'image' && element.imageData.isNotEmpty) {
          if (!context.mounted) throw StateError('The export view was disposed while preparing images.');
          try {
            await precacheImage(ResizeImage(MemoryImage(element.imageBytes()), width: 4096, height: 4096), context);
          } catch (_) {
            // Keep the editor's broken-image fallback for corrupt image data.
          }
        }
      }
      late final OverlayEntry entry;
      entry = OverlayEntry(builder: (BuildContext overlayContext) => Positioned(
        left: 0,
        top: 0,
        child: IgnorePointer(child: ExcludeSemantics(child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: document.width,
          maxWidth: document.width,
          minHeight: document.height,
          maxHeight: document.height,
          // The boundary must be painted at full opacity. A near-zero Opacity
          // still produces a valid PNG signature, so superficial validation
          // accepts an almost-transparent capture and all raster exports look
          // blank. IgnorePointer/ExcludeSemantics keep this temporary capture
          // layer non-interactive without modifying its pixels.
          child: RepaintBoundary(
            key: boundaryKey,
            child: SizedBox(
              width: document.width,
              height: document.height,
              child: Directionality(
                textDirection: document.locale.toLowerCase().startsWith('fa') ? TextDirection.rtl : TextDirection.ltr,
                child: SlideCanvas(controller: controller, slideOverride: slide, exportMode: true, interactive: false, showSelection: false),
              ),
            ),
          ),
        ))),
      ));
      overlay.insert(entry);
      try {
        await WidgetsBinding.instance.endOfFrame;
        await WidgetsBinding.instance.endOfFrame;
        final RenderObject? renderObject = boundaryKey.currentContext?.findRenderObject();
        if (renderObject is! RenderRepaintBoundary || !renderObject.hasSize) {
          throw StateError('Slide ${index + 1} could not be rendered for export.');
        }
        final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
        try {
          final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) throw StateError('PNG encoding failed for slide ${index + 1}.');
          final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          if (bytes.isEmpty || bytes.lengthInBytes > 20 * 1024 * 1024) {
            throw FormatException('Rendered slide ${index + 1} exceeds the 20 MB per-slide limit.');
          }
          totalBytes += bytes.lengthInBytes;
          if (totalBytes > 160 * 1024 * 1024) throw const FormatException('Visual export exceeds the 160 MB combined image limit.');
          final Uint8List snapshot = Uint8List.fromList(bytes);
          await validateRenderedContent(snapshot, slide, document.width, document.height, index + 1);
          snapshots.add(snapshot);
        } finally {
          image.dispose();
        }
      } finally {
        entry.remove();
      }
    }
    validateSnapshots(snapshots, exportSlides.length);
    return snapshots;
  }
}

Offset _elementLocalDeltaToSlide(Offset delta, double rotationDegrees) {
  final double radians = rotationDegrees * math.pi / 180;
  final double cosine = math.cos(radians);
  final double sine = math.sin(radians);
  return Offset(
    (delta.dx * cosine) - (delta.dy * sine),
    (delta.dx * sine) + (delta.dy * cosine),
  );
}

String firstParagraphForAlignment(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .split('\n')
    .firstWhere((String paragraph) => paragraph.trim().isNotEmpty, orElse: () => text);

BorderRadius _elementViewBorderRadius(SlideElement element) {
  if (element.shape == 'gridPattern') return BorderRadius.zero;
  return BorderRadius.only(
    topLeft: Radius.circular(element.radiusTopLeft >= 0 ? element.radiusTopLeft : element.radius),
    topRight: Radius.circular(element.radiusTopRight >= 0 ? element.radiusTopRight : element.radius),
    bottomRight: Radius.circular(element.radiusBottomRight >= 0 ? element.radiusBottomRight : element.radius),
    bottomLeft: Radius.circular(element.radiusBottomLeft >= 0 ? element.radiusBottomLeft : element.radius),
  );
}

List<String> _splitCssTopLevel(String value) {
  final List<String> result = <String>[];
  int depth = 0;
  int start = 0;
  for (int i = 0; i < value.length; i++) {
    final String char = value[i];
    if (char == '(') depth++;
    if (char == ')') depth = depth > 0 ? depth - 1 : 0;
    if (char == ',' && depth == 0) {
      result.add(value.substring(start, i).trim());
      start = i + 1;
    }
  }
  if (start < value.length) result.add(value.substring(start).trim());
  return result.where((String item) => item.isNotEmpty).toList(growable: false);
}

Color? _cssColorToken(String raw) {
  final String value = raw.trim();
  if (value == 'transparent') return const Color(0x00000000);
  if (RegExp(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(value)) {
    final String hex = value.substring(1);
    if (hex.length == 6) return Color(0xFF000000 | int.parse(hex, radix: 16));
    // CSS hex8 is RRGGBBAA, unlike the app's ARGB model colours.
    final int rgba = int.parse(hex, radix: 16);
    return Color(((rgba & 0xFF) << 24) | (rgba >> 8));
  }
  final RegExp srgb = RegExp(r'^color\(srgb\s+([-+\d.]+)\s+([-+\d.]+)\s+([-+\d.]+)(?:\s*\/\s*([-+\d.]+))?\)$', caseSensitive: false);
  final Match? srgbMatch = srgb.firstMatch(value);
  if (srgbMatch != null) {
    final double red = double.tryParse(srgbMatch.group(1) ?? '') ?? 0;
    final double green = double.tryParse(srgbMatch.group(2) ?? '') ?? 0;
    final double blue = double.tryParse(srgbMatch.group(3) ?? '') ?? 0;
    final double alpha = double.tryParse(srgbMatch.group(4) ?? '1') ?? 1;
    return Color.fromARGB(
      (alpha.clamp(0, 1) * 255).round(),
      (red.clamp(0, 1) * 255).round(),
      (green.clamp(0, 1) * 255).round(),
      (blue.clamp(0, 1) * 255).round(),
    );
  }
  final RegExp rgb = RegExp(r'^rgba?\(\s*([-+\d.]+)\s*,\s*([-+\d.]+)\s*,\s*([-+\d.]+)(?:\s*,\s*([-+\d.]+))?\s*\)$', caseSensitive: false);
  final Match? rgbMatch = rgb.firstMatch(value);
  if (rgbMatch != null) {
    return Color.fromARGB(
      (((double.tryParse(rgbMatch.group(4) ?? '1') ?? 1).clamp(0, 1)) * 255).round(),
      (double.tryParse(rgbMatch.group(1) ?? '') ?? 0).round().clamp(0, 255).toInt(),
      (double.tryParse(rgbMatch.group(2) ?? '') ?? 0).round().clamp(0, 255).toInt(),
      (double.tryParse(rgbMatch.group(3) ?? '') ?? 0).round().clamp(0, 255).toInt(),
    );
  }
  return null;
}

Gradient? _amitarGradientFromCss(String css) {
  final String source = css.trim();
  final bool radial = source.startsWith('radial-gradient(');
  if (!radial && !source.startsWith('linear-gradient(')) return null;
  final int open = source.indexOf('(');
  final int close = source.lastIndexOf(')');
  if (open < 0 || close <= open) return null;
  final List<String> parts = _splitCssTopLevel(source.substring(open + 1, close));
  if (parts.isEmpty) return null;

  double angle = 180; // CSS linear-gradient default direction is to bottom.
  Alignment radialCenter = Alignment.center;
  double radialRadius = 1.25;
  int colorStart = 0;
  final String first = parts.first.trim().toLowerCase();
  final RegExp degrees = RegExp(r'^([-+\d.]+)deg$', caseSensitive: false);
  final Match? angleMatch = degrees.firstMatch(parts.first.trim());
  if (!radial && angleMatch != null) {
    angle = double.tryParse(angleMatch.group(1) ?? '') ?? 180;
    colorStart = 1;
  } else if (!radial && first.startsWith('to ')) {
    // CSS angles are measured clockwise from the top; diagonal keywords
    // must not collapse to their horizontal/vertical component.
    const Map<String, double> directions = <String, double>{
      'to top': 0,
      'to top right': 45,
      'to right top': 45,
      'to right': 90,
      'to bottom right': 135,
      'to right bottom': 135,
      'to bottom': 180,
      'to bottom left': 225,
      'to left bottom': 225,
      'to left': 270,
      'to top left': 315,
      'to left top': 315,
    };
    angle = directions[first] ?? 180;
    colorStart = 1;
  } else if (radial && (first.startsWith('at ') || first.startsWith('circle ') || first.startsWith('ellipse '))) {
    final Match? position = RegExp(r'\bat\s+([-+\d.]+)%\s+([-+\d.]+)%').firstMatch(first);
    if (position != null) {
      final double x = ((double.tryParse(position.group(1) ?? '50') ?? 50).clamp(0, 100)) / 100;
      final double y = ((double.tryParse(position.group(2) ?? '50') ?? 50).clamp(0, 100)) / 100;
      radialCenter = Alignment(x * 2 - 1, y * 2 - 1);
    }
    radialRadius = first.startsWith('circle ') ? 1.45 : 1.25;
    colorStart = 1;
  }

  final RegExp colorPattern = RegExp(
    r'(?:color\(srgb\s+[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{6,8}|transparent)',
    caseSensitive: false,
  );
  final RegExp stopPattern = RegExp(r'([-+\d.]+)%\s*$');
  final List<Color> colors = <Color>[];
  final List<double?> parsedStops = <double?>[];
  for (final String part in parts.skip(colorStart)) {
    final Match? colorMatch = colorPattern.firstMatch(part);
    if (colorMatch == null) continue;
    final Color? color = _cssColorToken(colorMatch.group(0)!);
    if (color == null) continue;
    colors.add(color);
    final String suffix = part.substring(colorMatch.end).trim();
    final Match? stopMatch = stopPattern.firstMatch(suffix);
    parsedStops.add(stopMatch == null
        ? null
        : (double.tryParse(stopMatch.group(1) ?? '') ?? 0).clamp(0, 100) / 100);
  }
  if (colors.length < 2) return null;

  // Resolve omitted CSS color-stop positions (first=0%, last=100%, and
  // intermediate stops evenly distributed between the surrounding stops).
  List<double>? stops;
  if (parsedStops.any((double? stop) => stop != null)) {
    final List<double?> normalized = List<double?>.from(parsedStops);
    normalized[0] ??= 0;
    normalized[normalized.length - 1] ??= 1;
    int left = 0;
    while (left < normalized.length - 1) {
      int right = left + 1;
      while (right < normalized.length && normalized[right] == null) {
        right++;
      }
      if (right >= normalized.length) break;
      final double from = normalized[left] ?? 0;
      final double to = normalized[right] ?? 1;
      final int gap = right - left;
      for (int step = 1; step < gap; step++) {
        normalized[left + step] = from + (to - from) * step / gap;
      }
      left = right;
    }
    final List<double> resolved = normalized.map((double? value) => (value ?? 0).clamp(0, 1).toDouble()).toList(growable: false);
    bool monotonic = true;
    for (int i = 1; i < resolved.length; i++) {
      if (resolved[i] < resolved[i - 1]) monotonic = false;
    }
    if (monotonic) stops = resolved;
  }

  if (radial) {
    return RadialGradient(
      center: radialCenter,
      radius: radialRadius,
      colors: colors,
      stops: stops,
    );
  }
  final double radians = angle * math.pi / 180;
  final Offset vector = Offset(math.sin(radians), -math.cos(radians));
  return LinearGradient(
    begin: Alignment(-vector.dx, -vector.dy),
    end: Alignment(vector.dx, vector.dy),
    colors: colors,
    stops: stops,
  );
}

List<BoxShadow> _amitarBoxShadows(String css, double opacity) {
  final List<BoxShadow> result = <BoxShadow>[];
  final RegExp colorPattern = RegExp(r'(?:color\(srgb\s+[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{6,8})', caseSensitive: false);
  final RegExp pxPattern = RegExp(r'[-+]?(?:[0-9]*\.)?[0-9]+px', caseSensitive: false);
  for (final String token in _splitCssTopLevel(css)) {
    if (token.toLowerCase().contains('inset')) continue; // Flutter has no inset-shadow primitive; HTML/PPTX preserve the source treatment.
    final Match? colorMatch = colorPattern.firstMatch(token);
    if (colorMatch == null) continue;
    final Color? parsed = _cssColorToken(colorMatch.group(0)!);
    if (parsed == null) continue;
    final List<double> lengths = pxPattern.allMatches(token)
        .map((Match match) => double.tryParse(match.group(0)!.replaceAll('px', '')) ?? 0)
        .toList(growable: false);
    if (lengths.length < 2) continue;
    final double blur = lengths.length > 2 ? lengths[2].clamp(0, 160).toDouble() : 0;
    final double spread = lengths.length > 3 ? lengths[3].clamp(-40, 80).toDouble() : 0;
    result.add(BoxShadow(
      color: parsed.withValues(alpha: parsed.a * opacity.clamp(0, 1).toDouble()),
      offset: Offset(lengths[0].clamp(-200, 200).toDouble(), lengths[1].clamp(-200, 200).toDouble()),
      blurRadius: blur,
      spreadRadius: spread,
    ));
  }
  return result;
}

Offset _gridPatternSpacing(String cssSize, double fallback) {
  final List<Match> matches = RegExp(r'[-+]?[0-9]*\.?[0-9]+px').allMatches(cssSize).toList(growable: false);
  final double x = matches.isNotEmpty
      ? (double.tryParse(matches.first.group(0)!.replaceAll('px', '')) ?? fallback)
      : fallback;
  final double y = matches.length > 1
      ? (double.tryParse(matches[1].group(0)!.replaceAll('px', '')) ?? fallback)
      : fallback;
  return Offset(x.clamp(4, 240).toDouble(), y.clamp(4, 240).toDouble());
}

class _MeasuredGridPainter extends CustomPainter {
  const _MeasuredGridPainter({required this.color, required this.spacing, double? spacingY})
      : spacingY = spacingY ?? spacing;
  final Color color;
  final double spacing;
  final double spacingY;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final Path path = Path();
    for (double x = 0; x <= size.width; x += spacing) {
      path.moveTo(x, 0);
      path.lineTo(x, size.height);
    }
    for (double y = 0; y <= size.height; y += spacingY) {
      path.moveTo(0, y);
      path.lineTo(size.width, y);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MeasuredGridPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.spacing != spacing || oldDelegate.spacingY != spacingY;
}

class _ElementView extends StatelessWidget {
  const _ElementView({super.key, required this.element, this.preferPersian = false, required this.selected, required this.interactive, this.animate = false, this.touchMode = false, required this.onSelect, required this.onMoveStart, required this.onMove, required this.onResizeStart, required this.onResize});
  final SlideElement element;
  final bool preferPersian;
  final bool selected;
  final bool interactive;
  final bool animate;
  final bool touchMode;
  final VoidCallback onSelect;
  final VoidCallback onMoveStart;
  final ValueChanged<Offset> onMove;
  final VoidCallback onResizeStart;
  final ValueChanged<Offset> onResize;

  @override
  Widget build(BuildContext context) {
    final Widget content = _animatedContent(context, _content(context));
    return Positioned(
      left: element.x,
      top: element.y,
      width: element.width,
      height: element.height,
      child: Transform.rotate(
        angle: element.rotation * math.pi / 180,
        child: Opacity(
        opacity: element.opacity.clamp(0, 1).toDouble(),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // A tap selects without changing the viewport. An unselected
                // object's tap recognizer yields when the pointer becomes a drag,
                // allowing InteractiveViewer to pan the zoomed canvas. Once an
                // object is selected, its own drag moves the object instead.
                onTap: interactive ? onSelect : null,
                onPanStart: interactive && selected && !element.locked ? (_) => onMoveStart() : null,
                onPanUpdate: interactive && selected && !element.locked
                    ? (DragUpdateDetails details) => onMove(_elementLocalDeltaToSlide(details.delta, element.rotation))
                    : null,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: element.type == 'shape' && element.shape == 'ellipse' ? BoxShape.circle : BoxShape.rectangle,
                    border: selected ? Border.all(color: Theme.of(context).colorScheme.primary, width: 3) : (element.type == 'card' ? null : (element.borderWidth > 0 ? Border.all(color: _color(element.borderColor), width: element.borderWidth) : null)),
                    borderRadius: element.type == 'shape' && element.shape == 'ellipse' ? null : _elementViewBorderRadius(element),
                    boxShadow: element.boxShadow.isNotEmpty
                        ? _amitarBoxShadows(element.boxShadow, element.opacity)
                        : (element.type == 'card' ? <BoxShadow>[BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 16, offset: const Offset(0, 7))] : null),
                  ),
                  child: element.type == 'card'
                      ? ClipPath(clipper: _CardSurfaceClipper(element), child: content)
                      : element.type == 'shape' && element.shape == 'ellipse'
                          ? ClipOval(child: content)
                          : element.type == 'shape'
                              ? ClipRRect(borderRadius: _elementViewBorderRadius(element), child: content)
                              : ClipRRect(borderRadius: element.id.contains('-native-layout-') ? BorderRadius.zero : _elementViewBorderRadius(element), child: content),
                ),
            )),
            if (selected && interactive && !element.locked)
              Positioned(
                // The hit target deliberately stays inside the element's
                // RenderBox; Flutter does not hit-test overflow children.
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  key: ValueKey<String>('element-resize-${element.id}'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => onResizeStart(),
                  onPanUpdate: (DragUpdateDetails details) => onResize(_elementLocalDeltaToSlide(details.delta, element.rotation)),
                  child: SizedBox.square(
                    dimension: touchMode ? 40 : 30,
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _animatedContent(BuildContext context, Widget child) {
    const Set<String> supported = <String>{'fade', 'slide', 'pulse', 'rotate', 'bounce', 'zoom', 'blur', 'drop', 'wipe', 'glow', 'float', 'elastic', 'typewriter', 'swing', 'flip', 'pop', 'stretch', 'reveal', 'drift', 'wave'};
    if (!animate || !supported.contains(element.animation)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>('${element.id}-${element.animation}'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: (normalizeAnimationDuration(element.animationDuration) * 1000).round()),
      curve: element.animation == 'bounce' || element.animation == 'elastic' || element.animation == 'pop' ? Curves.elasticOut : Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? content) {
        final double t = value.clamp(0, 1).toDouble();
        final Widget body = content ?? const SizedBox.shrink();
        switch (element.animation) {
          case 'fade': return Opacity(opacity: t, child: body);
          case 'slide': return Opacity(opacity: t, child: Transform.translate(offset: Offset((1 - t) * 26, 0), child: body));
          case 'pulse': return Transform.scale(scale: .94 + (.06 * t), child: Opacity(opacity: t, child: body));
          case 'rotate': return Transform.rotate(angle: (1 - t) * -.035, child: Opacity(opacity: t, child: body));
          case 'bounce': return Transform.translate(offset: Offset(0, (1 - Curves.bounceOut.transform(t)) * -22), child: Opacity(opacity: t, child: body));
          case 'zoom': return Transform.scale(scale: .62 + .38 * t, child: Opacity(opacity: t, child: body));
          case 'blur': return ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: (1 - t) * 12, sigmaY: (1 - t) * 12), child: Opacity(opacity: t, child: body));
          case 'drop': return Transform.translate(offset: Offset(0, -(1 - Curves.bounceOut.transform(t)) * 35), child: Opacity(opacity: t, child: body));
          case 'wipe':
          case 'typewriter': return ClipRect(child: Align(alignment: _resolveTextDirection(element.direction, element.text, preferPersian: preferPersian) == 'rtl' ? Alignment.centerRight : Alignment.centerLeft, widthFactor: t == 0 ? .001 : t, child: body));
          case 'glow': return DecoratedBox(decoration: BoxDecoration(boxShadow: <BoxShadow>[BoxShadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: math.sin(t * math.pi) * .34), blurRadius: 30 * math.sin(t * math.pi), spreadRadius: 2)]), child: Opacity(opacity: t, child: body));
          case 'float': return Transform.translate(offset: Offset(0, (1 - t) * 18), child: Opacity(opacity: t, child: body));
          case 'elastic': return Transform.scale(scale: Curves.elasticOut.transform(t).clamp(.65, 1.18), child: Opacity(opacity: t, child: body));
          case 'swing': return Transform.rotate(angle: math.sin(t * math.pi * 2) * (1 - t) * .22, child: Opacity(opacity: t, child: body));
          case 'flip': return Transform(transform: Matrix4.identity()..setEntry(3, 2, .001)..rotateY((1 - t) * math.pi / 2), alignment: Alignment.center, child: Opacity(opacity: t, child: body));
          case 'pop': return Transform.scale(scale: Curves.easeOutBack.transform(t).clamp(.45, 1.16), child: Opacity(opacity: t, child: body));
          case 'stretch': return Transform.scale(scaleX: .58 + .42 * t, scaleY: 1 + .08 * math.sin(t * math.pi), child: Opacity(opacity: t, child: body));
          case 'reveal': return ClipPath(clipper: _CircularRevealClipper(progress: t), child: body);
          case 'drift': return Transform.translate(offset: Offset((1 - t) * 34, (1 - t) * 14), child: Opacity(opacity: t, child: body));
          case 'wave': return Transform.translate(offset: Offset(0, math.sin(t * math.pi * 2) * (1 - t) * 10), child: Transform.rotate(angle: math.sin(t * math.pi * 2) * (1 - t) * .08, child: Opacity(opacity: t, child: body)));
          default: return body;
        }
      },
      child: child,
    );
  }

  Widget _content(BuildContext context) {
    final Color fill = _color(element.fill);
    if (element.type == 'image') {
      if (element.imageData.isEmpty) return const ColoredBox(color: Colors.black12, child: Center(child: Icon(Icons.image_not_supported_outlined)));
      try {
        return Image.memory(base64Decode(element.imageData), cacheWidth: 4096, cacheHeight: 4096, fit: element.imageFit == 'contain' ? BoxFit.contain : BoxFit.cover, errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) => const Center(child: Icon(Icons.broken_image_outlined)));
      } catch (_) { return const Center(child: Icon(Icons.broken_image_outlined)); }
    }
    if (element.type == 'shape') {
      if (element.shape == 'gridPattern') {
        return CustomPaint(
          size: Size(element.width, element.height),
          painter: _MeasuredGridPainter(
            color: _color(element.borderColor).withValues(alpha: _color(element.borderColor).a * element.opacity.clamp(0, 1).toDouble()),
            spacing: _gridPatternSpacing(element.fillGradientSize, element.radius).dx,
            spacingY: _gridPatternSpacing(element.fillGradientSize, element.radius).dy,
          ),
        );
      }
      if (const <String>{'rectangle', 'roundedRectangle', 'round1Rect', 'round2SameRect', 'round2DiagRect', 'ellipse'}.contains(element.shape)) {
        final bool ellipse = element.shape == 'ellipse';
        return Container(
          decoration: BoxDecoration(
            color: element.fill == '#00000000' ? null : fill,
            gradient: _amitarGradientFromCss(element.fillGradient),
            shape: ellipse ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: ellipse ? null : _elementViewBorderRadius(element),
          ),
        );
      }
      return CustomPaint(
        size: Size(element.width, element.height),
        painter: _ShapePainter(shape: element.shape, fill: fill, border: _color(element.borderColor), borderWidth: element.borderWidth, radius: element.radius),
      );
    }
    if (element.type == 'card') {
      final (String title, String body) = _splitCardText(element.text);
      final int family = _cardStyleIndex(element.shape) % 10;
      final bool centered = element.alignment == 'center' || element.shape == 'quoteLargeCard' || element.shape == 'metricCard';
      final TextDirection titleDirection = _resolveTextDirection(element.direction, title, preferPersian: preferPersian) == 'ltr' ? TextDirection.ltr : TextDirection.rtl;
      final TextDirection bodyDirection = _resolveTextDirection(element.direction, body, preferPersian: preferPersian) == 'ltr' ? TextDirection.ltr : TextDirection.rtl;
      final String familyName = element.fontFamily.trim().isEmpty ? (Theme.of(context).textTheme.bodyMedium?.fontFamily ?? 'AmitarSans') : element.fontFamily;
      final TextStyle titleStyle = TextStyle(
        color: _color(element.textColor),
        fontSize: (element.fontSize * (element.shape == 'bannerCard' || element.shape == 'titleCard' ? 1.18 : (family == 9 ? 1.24 : 1.08))).clamp(6, 250).toDouble(),
        fontWeight: FontWeight.w800,
        fontStyle: element.italic ? FontStyle.italic : FontStyle.normal,
        decoration: element.underline ? TextDecoration.underline : TextDecoration.none,
        height: titleDirection == TextDirection.rtl ? 1.55 : 1.3,
        fontFamily: _safeFontFamily(familyName),
        fontFamilyFallback: _amitarFontFallback,
      );
      final TextStyle bodyStyle = TextStyle(
        color: _color(element.textColor),
        fontSize: (element.fontSize * (family == 9 ? .78 : .84)).clamp(6, 220).toDouble(),
        fontWeight: element.bold ? FontWeight.w700 : FontWeight.w400,
        fontStyle: element.italic ? FontStyle.italic : FontStyle.normal,
        decoration: element.underline ? TextDecoration.underline : TextDecoration.none,
        height: bodyDirection == TextDirection.rtl ? 1.58 : 1.38,
        fontFamily: _safeFontFamily(familyName),
        fontFamilyFallback: _amitarFontFallback,
      );
      final Widget titleWidget = title.isEmpty ? const SizedBox.shrink() : AmitarParagraphText(
        text: title, style: titleStyle, alignment: element.alignment, direction: element.direction, preferPersian: preferPersian,
      );
      final Widget bodyWidget = body.isEmpty ? const SizedBox.shrink() : AmitarParagraphText(
        text: body, style: bodyStyle, alignment: element.alignment, direction: element.direction, preferPersian: preferPersian,
      );
      final bool twoColumn = const <String>{'twoColumnCard', 'newspaperCard', 'statsGridCard', 'compareCard'}.contains(element.shape);
      final bool sidebar = const <String>{'sidebarCard', 'timelineRailCard'}.contains(element.shape);
      final bool twoRow = element.shape == 'twoRowCard' || element.shape == 'titleCard';
      final Widget cardContent;
      if (twoColumn || sidebar) {
        cardContent = Directionality(
          textDirection: titleDirection,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            Expanded(
              flex: sidebar ? 4 : 5,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 8, 4),
                child: Align(alignment: centered ? Alignment.center : AlignmentDirectional.centerStart, child: titleWidget),
              ),
            ),
            Container(width: 1, margin: const EdgeInsets.symmetric(vertical: 5), color: _color(element.borderColor).withValues(alpha: .55)),
            Expanded(
              flex: sidebar ? 6 : 7,
              child: Padding(padding: const EdgeInsetsDirectional.fromSTEB(9, 4, 5, 4), child: Center(child: bodyWidget)),
            ),
          ]),
        );
      } else if (twoRow) {
        cardContent = Column(crossAxisAlignment: element.alignment == 'center' ? CrossAxisAlignment.center : CrossAxisAlignment.stretch, children: <Widget>[
          if (title.isNotEmpty) titleWidget,
          Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 7), color: _color(element.borderColor).withValues(alpha: .55)),
          if (body.isNotEmpty) Expanded(child: Align(alignment: AlignmentDirectional.topStart, child: bodyWidget)),
        ]);
      } else {
        cardContent = Column(
          mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
          crossAxisAlignment: element.alignment == 'center' ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
          children: <Widget>[
            if (title.isNotEmpty) titleWidget,
            if (body.isNotEmpty) ...<Widget>[
              SizedBox(height: element.height * (element.shape == 'quoteLargeCard' ? .04 : .025)),
              Flexible(child: bodyWidget),
            ],
          ],
        );
      }
      final double horizontalPadding = const <String>{'sidebarCard', 'timelineRailCard', 'twoColumnCard', 'newspaperCard', 'statsGridCard', 'compareCard'}.contains(element.shape)
          ? element.width * .035
          : (element.shape == 'letterCard' || element.shape == 'scrollCard' ? element.width * .09 : element.width * (family == 1 || family == 6 ? .075 : .055));
      final double verticalPadding = element.height * (element.shape == 'scrollCard' ? .14 : (element.shape == 'letterCard' ? .09 : .075));
      return CustomPaint(
        painter: _CardSurfacePainter(element: element, fill: fill, border: _color(element.borderColor), textColor: _color(element.textColor), preferPersian: preferPersian),
        child: Padding(padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: verticalPadding), child: cardContent),
      );
    }
    if (element.type == 'table') {
      return Container(color: fill, padding: const EdgeInsets.all(14), child: _TablePreview(text: element.text, color: _color(element.textColor), headerColor: _color(element.borderColor == '#00000000' ? '#397DEB' : element.borderColor), fontSize: element.fontSize, direction: element.direction, preferPersian: preferPersian));
    }
    if (element.type == 'chart') {
      return Container(
        color: fill,
        padding: const EdgeInsets.all(12),
        child: _ChartPreview(
          text: element.text,
          chartType: element.shape,
          color: _color(element.textColor),
          accent: _color(element.borderColor == '#00000000' ? '#397DEB' : element.borderColor),
          fontSize: element.fontSize,
          direction: element.direction,
          preferPersian: preferPersian,
        ),
      );
    }
    final bool isText = element.type == 'text';
    final Color bg = element.fill == '#00000000' ? Colors.transparent : fill;
    final String requestedAlignment = element.alignment;
    final String effectiveAlignment = amitarResolveTextAlignment(requestedAlignment, element.direction, firstParagraphForAlignment(element.text), preferPersian: preferPersian);
    final String firstParagraph = element.text.split('\n').firstWhere((String paragraph) => paragraph.trim().isNotEmpty, orElse: () => element.text);
    final TextDirection blockDirection = _resolveTextDirection(element.direction, firstParagraph, preferPersian: preferPersian) == 'rtl'
        ? TextDirection.rtl
        : TextDirection.ltr;
    final AlignmentGeometry blockAlignment = switch (effectiveAlignment) {
      'center' => Alignment.center,
      'right' => Alignment.centerRight,
      'end' => AlignmentDirectional.centerEnd,
      _ => AlignmentDirectional.centerStart,
    };
    return Directionality(
      textDirection: blockDirection,
      child: Container(
        color: bg,
        padding: EdgeInsets.all(isText ? (element.id.contains('-native-layout-') ? 0 : 7) : 20),
        alignment: blockAlignment,
        child: AmitarParagraphText(
          text: element.text,
          alignment: requestedAlignment,
          direction: element.direction,
          preferPersian: preferPersian,
          style: TextStyle(
            color: _color(element.textColor), fontSize: element.fontSize,
            fontWeight: _fontWeightForElement(element.fontWeight, element.bold),
            fontStyle: element.italic ? FontStyle.italic : FontStyle.normal,
            decoration: element.underline ? TextDecoration.underline : TextDecoration.none,
            height: element.lineHeight > 0 ? element.lineHeight.clamp(.8, 3.0).toDouble() : null,
            letterSpacing: element.letterSpacing,
            fontFamily: element.fontFamily.trim().isEmpty ? Theme.of(context).textTheme.bodyMedium?.fontFamily : _safeFontFamily(element.fontFamily),
            fontFamilyFallback: _amitarFontFallback,
          ),
        ),
      ),
    );
  }

  Color _color(String hex) {
    try { final String v = hex.replaceFirst('#', ''); return Color(int.parse(v.length == 6 ? 'FF$v' : v, radix: 16)); } catch (_) { return Colors.transparent; }
  }
}

Path _buildShapePath(Rect r, String shape, double radius) {
  Path polygon(List<Offset> points) => Path()..addPolygon(points, true);
  Offset at(double x, double y) => Offset(r.left + r.width * x, r.top + r.height * y);
  Path normalized(List<(double, double)> points) => polygon(points.map((point) => at(point.$1, point.$2)).toList(growable: false));
  Path regularPolygon(int sides, {double rotation = -math.pi / 2}) {
    final List<Offset> points = List<Offset>.generate(sides, (int index) {
      final double angle = rotation + (2 * math.pi * index / sides);
      return Offset(r.center.dx + math.cos(angle) * r.width * .48, r.center.dy + math.sin(angle) * r.height * .48);
    });
    return polygon(points);
  }
  Path star(int points, {double inner = .22}) {
    final List<Offset> vertices = List<Offset>.generate(points * 2, (int index) {
      final double angle = -math.pi / 2 + index * math.pi / points;
      final double factor = index.isEven ? .48 : inner;
      return Offset(r.center.dx + math.cos(angle) * r.width * factor, r.center.dy + math.sin(angle) * r.height * factor);
    });
    return polygon(vertices);
  }
  switch (shape) {
    case 'rectangle': return Path()..addRect(r);
    case 'imagePlaceholderIcon': {
      final Path icon = Path()
        ..moveTo(r.left + r.width * .18, r.top + r.height * .30)
        ..lineTo(r.left + r.width * .82, r.top + r.height * .30)
        ..lineTo(r.left + r.width * .82, r.bottom - r.height * .18)
        ..lineTo(r.left + r.width * .18, r.bottom - r.height * .18)
        ..close()
        ..moveTo(r.left + r.width * .18, r.top + r.height * .42)
        ..lineTo(r.left + r.width * .34, r.top + r.height * .42)
        ..addOval(Rect.fromCenter(center: Offset(r.center.dx, r.center.dy + r.height * .05), width: r.width * .22, height: r.height * .22))
        ..moveTo(r.left + r.width * .08, r.top + r.height * .08)
        ..lineTo(r.right - r.width * .08, r.bottom - r.height * .08);
      return icon;
    }
    case 'circle': return Path()..addOval(r);
    case 'ellipse': return Path()..addOval(r);
    case 'triangle': return normalized(<(double,double)>[(.5,.02),(.98,.96),(.02,.96)]);
    case 'diamond': return normalized(<(double,double)>[(.5,.02),(.98,.5),(.5,.98),(.02,.5)]);
    case 'pentagon': return regularPolygon(5);
    case 'hexagon': return regularPolygon(6, rotation: -math.pi / 6);
    case 'heptagon': return regularPolygon(7);
    case 'octagon': return regularPolygon(8, rotation: -math.pi / 8);
    case 'decagon': return regularPolygon(10);
    case 'dodecagon': return regularPolygon(12, rotation: -math.pi / 12);
    case 'star4': return star(4, inner: .34);
    case 'star': return star(5, inner: .22);
    case 'star6': return star(6, inner: .25);
    case 'star8': return star(8, inner: .30);
    case 'star12': return star(12, inner: .34);
    case 'star16': return star(16, inner: .36);
    case 'heart': {
      final Path path = Path()..moveTo(r.center.dx, r.top + r.height * .92);
      path.cubicTo(r.left + r.width * .10, r.top + r.height * .64, r.left + r.width * .02, r.top + r.height * .12, r.center.dx, r.top + r.height * .25);
      path.cubicTo(r.right - r.width * .02, r.top + r.height * .12, r.right - r.width * .10, r.top + r.height * .64, r.center.dx, r.top + r.height * .92);
      return path..close();
    }
    case 'teardrop': {
      final Path path = Path()..moveTo(r.center.dx, r.top + r.height * .02);
      path.cubicTo(r.left + r.width * .08, r.top + r.height * .42, r.left + r.width * .05, r.bottom - r.height * .02, r.center.dx, r.bottom - r.height * .02);
      path.cubicTo(r.right - r.width * .05, r.bottom - r.height * .02, r.right - r.width * .08, r.top + r.height * .42, r.center.dx, r.top + r.height * .02);
      return path..close();
    }
    case 'speechBubble':
    case 'callout': {
      final double tail = shape == 'callout' ? .72 : .58;
      return Path()..moveTo(r.left, r.top)..lineTo(r.right, r.top)..lineTo(r.right, r.top + r.height * .72)..lineTo(r.left + r.width * tail, r.top + r.height * .72)..lineTo(r.left + r.width * .34, r.bottom)..lineTo(r.left + r.width * .34, r.top + r.height * .72)..lineTo(r.left, r.top + r.height * .72)..close();
    }
    case 'cloud':
    case 'cloudCallout': {
      final Path path = Path()..moveTo(r.left + r.width * .18, r.top + r.height * .72);
      path.cubicTo(r.left - r.width * .02, r.top + r.height * .60, r.left + r.width * .02, r.top + r.height * .33, r.left + r.width * .24, r.top + r.height * .30);
      path.cubicTo(r.left + r.width * .28, r.top + r.height * .06, r.left + r.width * .57, r.top + r.height * .04, r.left + r.width * .68, r.top + r.height * .27);
      path.cubicTo(r.right + r.width * .08, r.top + r.height * .15, r.right + r.width * .08, r.top + r.height * .69, r.right - r.width * .12, r.top + r.height * .75);
      path.cubicTo(r.right - r.width * .20, r.bottom - r.height * .05, r.left + r.width * .20, r.bottom - r.height * .05, r.left + r.width * .18, r.top + r.height * .72);
      if (shape == 'cloudCallout') path.lineTo(r.left + r.width * .30, r.bottom);
      return path..close();
    }
    case 'parallelogram': return normalized(<(double,double)>[(.23,.02),(.98,.02),(.77,.98),(.02,.98)]);
    case 'trapezoid': return normalized(<(double,double)>[(.22,.02),(.78,.02),(.98,.98),(.02,.98)]);
    case 'cross':
    case 'plus': {
      const double a = .35, b = .65;
      return normalized(<(double,double)>[(a,.02),(b,.02),(b,a),(.98,a),(.98,b),(b,b),(b,.98),(a,.98),(a,b),(.02,b),(.02,a),(a,a)]);
    }
    case 'chevron': return normalized(<(double,double)>[(.02,.02),(.46,.02),(.98,.5),(.46,.98),(.02,.98),(.53,.5)]);
    case 'rightAngle': return normalized(<(double,double)>[(.02,.02),(.98,.02),(.98,.27),(.27,.27),(.27,.98),(.02,.98)]);
    case 'line': return Path()..moveTo(r.left, r.center.dy)..lineTo(r.right, r.center.dy);
    case 'arrow': return normalized(<(double,double)>[(.02,.25),(.62,.25),(.62,.02),(.98,.5),(.62,.98),(.62,.75),(.02,.75)]);
    case 'leftArrow': return normalized(<(double,double)>[(.98,.25),(.38,.25),(.38,.02),(.02,.5),(.38,.98),(.38,.75),(.98,.75)]);
    case 'upArrow': return normalized(<(double,double)>[(.25,.98),(.25,.38),(.02,.38),(.5,.02),(.98,.38),(.75,.38),(.75,.98)]);
    case 'downArrow': return normalized(<(double,double)>[(.25,.02),(.75,.02),(.75,.62),(.98,.62),(.5,.98),(.02,.62),(.25,.62)]);
    case 'leftRightArrow': return normalized(<(double,double)>[(.02,.5),(.28,.18),(.28,.34),(.72,.34),(.72,.18),(.98,.5),(.72,.82),(.72,.66),(.28,.66),(.28,.82)]);
    case 'upDownArrow': return normalized(<(double,double)>[(.5,.02),(.82,.28),(.66,.28),(.66,.72),(.82,.72),(.5,.98),(.18,.72),(.34,.72),(.34,.28),(.18,.28)]);
    case 'quadArrow': return normalized(<(double,double)>[(.5,.02),(.69,.22),(.58,.22),(.58,.42),(.78,.42),(.78,.31),(.98,.5),(.78,.69),(.78,.58),(.58,.58),(.58,.78),(.69,.78),(.5,.98),(.31,.78),(.42,.78),(.42,.58),(.22,.58),(.22,.69),(.02,.5),(.22,.31),(.22,.42),(.42,.42),(.42,.22),(.31,.22)]);
    case 'bentArrow': return normalized(<(double,double)>[(.02,.18),(.62,.18),(.62,.02),(.98,.40),(.62,.76),(.62,.58),(.22,.58),(.22,.98),(.02,.98)]);
    case 'uTurnArrow': return normalized(<(double,double)>[(.14,.98),(.14,.48),(.14,.18),(.38,.02),(.72,.02),(.96,.26),(.76,.46),(.62,.28),(.38,.28),(.34,.48),(.34,.98)]);
    case 'cube': return normalized(<(double,double)>[(.5,.02),(.96,.26),(.96,.74),(.5,.98),(.04,.74),(.04,.26)]);
    case 'cylinder':
    case 'can': {
      final Path path = Path()..moveTo(r.left, r.top + r.height * .14);
      path.cubicTo(r.left, r.top - r.height * .04, r.right, r.top - r.height * .04, r.right, r.top + r.height * .14);
      path.lineTo(r.right, r.bottom - r.height * .14);
      path.cubicTo(r.right, r.bottom + r.height * .04, r.left, r.bottom + r.height * .04, r.left, r.bottom - r.height * .14);
      path.close();
      path.moveTo(r.left, r.top + r.height * .14);
      path.cubicTo(r.left, r.top + r.height * .32, r.right, r.top + r.height * .32, r.right, r.top + r.height * .14);
      return path;
    }
    case 'wave': {
      return Path()..moveTo(r.left, r.top + r.height * .35)..cubicTo(r.left + r.width * .25, r.top - r.height * .05, r.left + r.width * .25, r.top + r.height * .75, r.center.dx, r.top + r.height * .35)..cubicTo(r.right - r.width * .25, r.top - r.height * .05, r.right - r.width * .25, r.top + r.height * .75, r.right, r.top + r.height * .35)..lineTo(r.right, r.bottom - r.height * .35)..cubicTo(r.right - r.width * .25, r.bottom + r.height * .05, r.right - r.width * .25, r.bottom - r.height * .75, r.center.dx, r.bottom - r.height * .35)..cubicTo(r.left + r.width * .25, r.bottom + r.height * .05, r.left + r.width * .25, r.bottom - r.height * .75, r.left, r.bottom - r.height * .35)..close();
    }
    case 'doubleWave': {
      return Path()..moveTo(r.left, r.top + r.height * .25)..cubicTo(r.left + r.width * .22, r.top - r.height * .05, r.left + r.width * .28, r.top + r.height * .55, r.left + r.width * .50, r.top + r.height * .25)..cubicTo(r.right - r.width * .22, r.top - r.height * .05, r.right - r.width * .28, r.top + r.height * .55, r.right, r.top + r.height * .25)..lineTo(r.right, r.top + r.height * .42)..cubicTo(r.right - r.width * .22, r.top + r.height * .72, r.right - r.width * .28, r.top + r.height * .12, r.center.dx, r.top + r.height * .42)..cubicTo(r.left + r.width * .22, r.top + r.height * .72, r.left + r.width * .28, r.top + r.height * .12, r.left, r.top + r.height * .42)..close();
    }
    case 'arc': return Path()..moveTo(r.left + r.width * .08, r.bottom - r.height * .06)..cubicTo(r.left - r.width * .02, r.top + r.height * .03, r.right + r.width * .02, r.top + r.height * .03, r.right - r.width * .08, r.bottom - r.height * .06);
    case 'leftBrace': return Path()..moveTo(r.right - 2, r.top)..cubicTo(r.center.dx, r.top, r.center.dx, r.center.dy - 3, r.left + 2, r.center.dy)..cubicTo(r.center.dx, r.center.dy + 3, r.center.dx, r.bottom, r.right - 2, r.bottom);
    case 'rightBrace': return Path()..moveTo(r.left + 2, r.top)..cubicTo(r.center.dx, r.top, r.center.dx, r.center.dy - 3, r.right - 2, r.center.dy)..cubicTo(r.center.dx, r.center.dy + 3, r.center.dx, r.bottom, r.left + 2, r.bottom);
    case 'leftBracket': return Path()..moveTo(r.right - 2, r.top + 2)..lineTo(r.left + 2, r.top + 2)..lineTo(r.left + 2, r.bottom - 2)..lineTo(r.right - 2, r.bottom - 2);
    case 'rightBracket': return Path()..moveTo(r.left + 2, r.top + 2)..lineTo(r.right - 2, r.top + 2)..lineTo(r.right - 2, r.bottom - 2)..lineTo(r.left + 2, r.bottom - 2);
    case 'rightTriangle': return normalized(<(double,double)>[(.03,.03),(.03,.97),(.97,.97)]);
    case 'isoscelesTriangle': return normalized(<(double,double)>[(.5,.02),(.97,.95),(.03,.95)]);
    case 'parallelogramWide': return normalized(<(double,double)>[(.13,.02),(.98,.02),(.87,.98),(.02,.98)]);
    case 'trapezoidWide': return normalized(<(double,double)>[(.12,.02),(.88,.02),(.98,.98),(.02,.98)]);
    case 'hexagonFlat': return normalized(<(double,double)>[(.18,.02),(.82,.02),(.98,.5),(.82,.98),(.18,.98),(.02,.5)]);
    case 'octagonFlat': return normalized(<(double,double)>[(.25,.02),(.75,.02),(.98,.25),(.98,.75),(.75,.98),(.25,.98),(.02,.75),(.02,.25)]);
    case 'pentagonFlat': return normalized(<(double,double)>[(.5,.02),(.98,.38),(.80,.98),(.20,.98),(.02,.38)]);
    case 'diamondTall': return normalized(<(double,double)>[(.5,.01),(.91,.5),(.5,.99),(.09,.5)]);
    case 'kite': return normalized(<(double,double)>[(.5,.02),(.96,.43),(.5,.98),(.04,.43)]);
    case 'shield': return normalized(<(double,double)>[(.08,.02),(.92,.02),(.88,.66),(.5,.98),(.12,.66)]);
    case 'homePlate': return normalized(<(double,double)>[(.02,.02),(.72,.02),(.98,.5),(.72,.98),(.02,.98)]);
    case 'notchedRectangle': return normalized(<(double,double)>[(.12,.02),(.88,.02),(.88,.12),(.98,.12),(.98,.88),(.88,.88),(.88,.98),(.12,.98),(.12,.88),(.02,.88),(.02,.12),(.12,.12)]);
    case 'snipRoundRectangle': return normalized(<(double,double)>[(.16,.02),(.84,.02),(.98,.16),(.98,.84),(.84,.98),(.16,.98),(.02,.84),(.02,.16)]);
    case 'frame': {
      final Path path = Path()..fillType = PathFillType.evenOdd;
      path.addRect(r.deflate(r.shortestSide * .02));
      path.addRect(r.deflate(r.shortestSide * .18));
      return path;
    }
    case 'plaque': return normalized(<(double,double)>[(.12,.02),(.88,.02),(.98,.12),(.98,.88),(.88,.98),(.12,.98),(.02,.88),(.02,.12)]);
    case 'donut': {
      final Path path = Path()..fillType = PathFillType.evenOdd;
      path.addOval(Rect.fromCenter(center: r.center, width: r.width * .96, height: r.height * .96));
      path.addOval(Rect.fromCenter(center: r.center, width: r.width * .48, height: r.height * .48));
      return path;
    }
    case 'pie': {
      final Path path = Path()..moveTo(r.center.dx, r.center.dy)..lineTo(r.center.dx, r.top + r.height * .02);
      path.arcTo(r, -math.pi / 2, math.pi * 1.5, false);
      return path..close();
    }
    case 'pieWedge': {
      final Path path = Path()..moveTo(r.center.dx, r.center.dy)..lineTo(r.right - r.width * .02, r.center.dy);
      path.arcTo(r.deflate(r.shortestSide * .02), 0, math.pi * .72, false);
      return path..close();
    }
    case 'moon': {
      final Path path = Path()..moveTo(r.left + r.width * .78, r.top + r.height * .08);
      path.cubicTo(r.left + r.width * .32, r.top + r.height * .14, r.left + r.width * .20, r.bottom - r.height * .10, r.left + r.width * .77, r.bottom - r.height * .08);
      path.cubicTo(r.left + r.width * .43, r.bottom + r.height * .04, r.left + r.width * .12, r.top + r.height * .85, r.left + r.width * .78, r.top + r.height * .08);
      return path..close();
    }
    case 'sun': {
      final List<Offset> points = <Offset>[];
      for (int i = 0; i < 32; i++) {
        final double angle = -math.pi / 2 + i * math.pi / 16;
        final double factor = i.isEven ? .49 : .38;
        points.add(Offset(r.center.dx + math.cos(angle) * r.width * factor, r.center.dy + math.sin(angle) * r.height * factor));
      }
      return polygon(points);
    }
    case 'lightningBolt': return normalized(<(double,double)>[(.56,.02),(.18,.54),(.43,.54),(.31,.98),(.84,.38),(.56,.38)]);
    case 'smileyFace': {
      final Path path = Path()..fillType = PathFillType.evenOdd;
      path.addOval(r.deflate(r.shortestSide * .02));
      path.addOval(Rect.fromCenter(center: Offset(r.left + r.width * .34, r.top + r.height * .38), width: r.width * .09, height: r.height * .13));
      path.addOval(Rect.fromCenter(center: Offset(r.left + r.width * .66, r.top + r.height * .38), width: r.width * .09, height: r.height * .13));
      final Path mouth = Path()..moveTo(r.left + r.width * .25, r.top + r.height * .60)..quadraticBezierTo(r.center.dx, r.bottom - r.height * .10, r.right - r.width * .25, r.top + r.height * .60);
      path.addPath(mouth, Offset.zero);
      return path;
    }
    case 'noSymbol': {
      final Path path = Path()..fillType = PathFillType.evenOdd;
      path.addOval(r.deflate(r.shortestSide * .03));
      path.addPolygon(<Offset>[at(.22,.72),at(.30,.80),at(.80,.30),at(.72,.22)], true);
      return path;
    }
    case 'irregularSeal1': return star(16, inner: .39);
    case 'irregularSeal2': return star(12, inner: .29);
    case 'leftChevron': return normalized(<(double,double)>[(.98,.02),(.55,.02),(.02,.5),(.55,.98),(.98,.98),(.45,.5)]);
    case 'rightChevron': return normalized(<(double,double)>[(.02,.02),(.45,.02),(.98,.5),(.45,.98),(.02,.98),(.55,.5)]);
    case 'upChevron': return normalized(<(double,double)>[(.02,.78),(.02,.35),(.5,.02),(.98,.35),(.98,.78),(.5,.45)]);
    case 'downChevron': return normalized(<(double,double)>[(.02,.22),(.5,.55),(.98,.22),(.98,.65),(.5,.98),(.02,.65)]);
    case 'doubleChevron': return normalized(<(double,double)>[(.02,.02),(.25,.02),(.5,.5),(.25,.98),(.02,.98),(.27,.5),(.50,.02),(.73,.02),(.98,.5),(.73,.98),(.50,.98),(.75,.5)]);
    case 'notchedRightArrow': return normalized(<(double,double)>[(.02,.22),(.57,.22),(.57,.02),(.98,.5),(.57,.98),(.57,.78),(.02,.78),(.10,.5)]);
    case 'stripedRightArrow': return normalized(<(double,double)>[(.02,.18),(.62,.18),(.62,.02),(.98,.5),(.62,.98),(.62,.82),(.02,.82)]);
    case 'circularArrow': return normalized(<(double,double)>[(.18,.68),(.07,.55),(.10,.32),(.28,.14),(.52,.08),(.76,.18),(.91,.38),(.73,.38),(.63,.25),(.49,.21),(.34,.26),(.25,.38),(.24,.50),(.42,.50),(.42,.98)]);
    case 'leftCircularArrow': return normalized(<(double,double)>[(.82,.68),(.93,.55),(.90,.32),(.72,.14),(.48,.08),(.24,.18),(.09,.38),(.27,.38),(.37,.25),(.51,.21),(.66,.26),(.75,.38),(.76,.50),(.58,.50),(.58,.98)]);
    case 'leftRightRibbon': return normalized(<(double,double)>[(.02,.5),(.23,.18),(.23,.35),(.77,.35),(.77,.18),(.98,.5),(.77,.82),(.77,.65),(.23,.65),(.23,.82)]);
    case 'ribbon': return normalized(<(double,double)>[(.02,.12),(.98,.12),(.82,.5),(.98,.88),(.02,.88),(.18,.5)]);
    case 'notchedPentagon': return normalized(<(double,double)>[(.02,.02),(.98,.02),(.98,.72),(.5,.98),(.02,.72),(.14,.72),(.14,.16),(.86,.16),(.86,.72)]);
    case 'downArrowCallout': return normalized(<(double,double)>[(.08,.02),(.92,.02),(.92,.66),(.66,.66),(.5,.98),(.34,.66),(.08,.66)]);
    case 'upArrowCallout': return normalized(<(double,double)>[(.08,.34),(.34,.34),(.5,.02),(.66,.34),(.92,.34),(.92,.98),(.08,.98)]);
    case 'rectCallout':
    case 'wedgeRectCallout': return normalized(<(double,double)>[(.02,.02),(.98,.02),(.98,.68),(.42,.68),(.25,.98),(.28,.68),(.02,.68)]);
    case 'wedgeRoundRectCallout': {
      final Path path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, r.width, r.height * .72), Radius.circular(r.shortestSide * .10)));
      path.moveTo(r.left + r.width * .30, r.top + r.height * .68);
      path.lineTo(r.left + r.width * .21, r.bottom);
      path.lineTo(r.left + r.width * .46, r.top + r.height * .68);
      return path;
    }
    case 'wedgeEllipseCallout': {
      final Path path = Path()..addOval(Rect.fromLTWH(r.left, r.top, r.width, r.height * .72));
      path.moveTo(r.left + r.width * .31, r.top + r.height * .66);
      path.lineTo(r.left + r.width * .24, r.bottom);
      path.lineTo(r.left + r.width * .49, r.top + r.height * .66);
      return path;
    }
    case 'leftRightCallout': return normalized(<(double,double)>[(.02,.5),(.18,.25),(.18,.35),(.82,.35),(.82,.25),(.98,.5),(.82,.75),(.82,.65),(.18,.65),(.18,.75)]);
    case 'bracketPair': {
      final Path path = Path()..moveTo(r.left + r.width * .36, r.top)..lineTo(r.left + r.width * .12, r.top)..lineTo(r.left + r.width * .12, r.bottom)..lineTo(r.left + r.width * .36, r.bottom);
      path..moveTo(r.right - r.width * .36, r.top)..lineTo(r.right - r.width * .12, r.top)..lineTo(r.right - r.width * .12, r.bottom)..lineTo(r.right - r.width * .36, r.bottom);
      return path;
    }
    case 'bracePair': {
      final Path path = Path()..moveTo(r.left + r.width * .40, r.top)..cubicTo(r.center.dx, r.top, r.center.dx, r.center.dy, r.left + r.width * .10, r.center.dy)..cubicTo(r.center.dx, r.center.dy, r.center.dx, r.bottom, r.left + r.width * .40, r.bottom);
      path..moveTo(r.right - r.width * .40, r.top)..cubicTo(r.center.dx, r.top, r.center.dx, r.center.dy, r.right - r.width * .10, r.center.dy)..cubicTo(r.center.dx, r.center.dy, r.center.dx, r.bottom, r.right - r.width * .40, r.bottom);
      return path;
    }
    case 'leftRightBracket': {
      final Path path = Path()..moveTo(r.left + r.width * .38, r.top)..lineTo(r.left + r.width * .12, r.top)..lineTo(r.left + r.width * .12, r.bottom)..lineTo(r.left + r.width * .38, r.bottom);
      path..moveTo(r.right - r.width * .38, r.top)..lineTo(r.right - r.width * .12, r.top)..lineTo(r.right - r.width * .12, r.bottom)..lineTo(r.right - r.width * .38, r.bottom);
      return path;
    }
    case 'leftRightBrace': {
      final Path path = Path()..moveTo(r.left + r.width * .40, r.top)..cubicTo(r.center.dx, r.top, r.center.dx, r.center.dy, r.left + r.width * .10, r.center.dy)..cubicTo(r.center.dx, r.center.dy, r.center.dx, r.bottom, r.left + r.width * .40, r.bottom);
      path..moveTo(r.right - r.width * .40, r.top)..cubicTo(r.center.dx, r.top, r.center.dx, r.center.dy, r.right - r.width * .10, r.center.dy)..cubicTo(r.center.dx, r.center.dy, r.center.dx, r.bottom, r.right - r.width * .40, r.bottom);
      return path;
    }
    case 'arcUp': return Path()..moveTo(r.left + r.width * .05, r.bottom - r.height * .10)..cubicTo(r.left + r.width * .20, r.top, r.right - r.width * .20, r.top, r.right - r.width * .05, r.bottom - r.height * .10);
    case 'arcDown': return Path()..moveTo(r.left + r.width * .05, r.top + r.height * .10)..cubicTo(r.left + r.width * .20, r.bottom, r.right - r.width * .20, r.bottom, r.right - r.width * .05, r.top + r.height * .10);
    case 'roundedRectangle': return Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));
    default: return Path()..addRect(r);
  }
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter({required this.shape, required this.fill, required this.border, required this.borderWidth, required this.radius});
  final String shape;
  final Color fill;
  final Color border;
  final double borderWidth;
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Path path = _buildShapePath(rect, shape, radius);
    if (!_amitarOpenShapeIds.contains(shape)) canvas.drawPath(path, Paint()..color = fill..style = PaintingStyle.fill);
    if (borderWidth > 0 || shape == 'line') {
      final Paint outline = Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = shape == 'line' && borderWidth < 2 ? 2.0 : borderWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, outline);
    }
  }
  @override
  bool shouldRepaint(covariant _ShapePainter oldDelegate) => oldDelegate.shape != shape || oldDelegate.fill != fill || oldDelegate.border != border || oldDelegate.borderWidth != borderWidth || oldDelegate.radius != radius;
}


class _CardSurfaceClipper extends CustomClipper<Path> {
  const _CardSurfaceClipper(this.element);
  final SlideElement element;

  @override
  Path getClip(Size size) => _cardSurfacePath(Offset.zero & size, element);

  @override
  bool shouldReclip(covariant _CardSurfaceClipper oldClipper) =>
      oldClipper.element.shape != element.shape ||
      oldClipper.element.radius != element.radius;
}

Path _cardSurfacePath(Rect rect, SlideElement element) {
  final double fold = math.min(rect.shortestSide * .22, 42.0);
  switch (element.shape) {
    case 'plainCard':
    case 'roundedCard': {
      double corner(double requested) => requested >= 0
          ? requested.clamp(0.0, rect.shortestSide / 2).toDouble()
          : (element.shape == 'roundedCard' ? math.min(rect.shortestSide * .18, 38) : element.radius.clamp(0.0, rect.shortestSide / 2).toDouble());
      return Path()..addRRect(RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(corner(element.radiusTopLeft)),
        topRight: Radius.circular(corner(element.radiusTopRight)),
        bottomRight: Radius.circular(corner(element.radiusBottomRight)),
        bottomLeft: Radius.circular(corner(element.radiusBottomLeft)),
      ));
    }
    case 'letterCard':
    case 'foldedCard':
    case 'noteCard':
      return Path()..moveTo(rect.left, rect.top)..lineTo(rect.right - fold, rect.top)
        ..lineTo(rect.right, rect.top + fold)..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.left, rect.bottom)..close();
    case 'scrollCard': {
      final Path path = Path()..moveTo(rect.left + fold * .45, rect.top + fold * .30);
      path.cubicTo(rect.left - fold * .30, rect.top - fold * .15, rect.left + fold * 1.15, rect.top - fold * .15, rect.left + fold, rect.top + fold * .30);
      path.lineTo(rect.right - fold, rect.top + fold * .30);
      path.cubicTo(rect.right - fold * .85, rect.top - fold * .15, rect.right + fold * .30, rect.top - fold * .15, rect.right - fold * .45, rect.top + fold * .30);
      path.lineTo(rect.right - fold * .45, rect.bottom - fold * .30);
      path.cubicTo(rect.right + fold * .30, rect.bottom + fold * .15, rect.right - fold * .85, rect.bottom + fold * .15, rect.right - fold, rect.bottom - fold * .30);
      path.lineTo(rect.left + fold, rect.bottom - fold * .30);
      path.cubicTo(rect.left + fold * 1.15, rect.bottom + fold * .15, rect.left - fold * .30, rect.bottom + fold * .15, rect.left + fold * .45, rect.bottom - fold * .30);
      return path..close();
    }
    case 'ticketCard': {
      final double notch = math.min(rect.shortestSide * .10, 20.0);
      return Path()..moveTo(rect.left + notch, rect.top)..lineTo(rect.right - notch, rect.top)
        ..lineTo(rect.right - notch, rect.center.dy - notch)..cubicTo(rect.right - notch * 2.2, rect.center.dy, rect.right - notch * 2.2, rect.center.dy, rect.right - notch, rect.center.dy + notch)
        ..lineTo(rect.right - notch, rect.bottom)..lineTo(rect.left + notch, rect.bottom)
        ..lineTo(rect.left + notch, rect.center.dy + notch)..cubicTo(rect.left + notch * 2.2, rect.center.dy, rect.left + notch * 2.2, rect.center.dy, rect.left + notch, rect.center.dy - notch)..close();
    }
    default: {
      final double fallback = (element.radius.isFinite ? element.radius : 18)
          .clamp(0.0, rect.shortestSide / 2).toDouble();
      double corner(double requested) => requested >= 0
          ? requested.clamp(0.0, rect.shortestSide / 2).toDouble()
          : fallback;
      return Path()..addRRect(RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(corner(element.radiusTopLeft)),
        topRight: Radius.circular(corner(element.radiusTopRight)),
        bottomRight: Radius.circular(corner(element.radiusBottomRight)),
        bottomLeft: Radius.circular(corner(element.radiusBottomLeft)),
      ));
    }
  }
}

void _drawDashedPath(Canvas canvas, Path path, Paint paint, {double dashLength = 6, double gapLength = 4}) {
  if (!dashLength.isFinite || !gapLength.isFinite || dashLength <= 0 || gapLength < 0) return;
  for (final ui.PathMetric metric in path.computeMetrics()) {
    double distance = 0;
    while (distance < metric.length) {
      final double end = math.min(distance + dashLength, metric.length);
      canvas.drawPath(metric.extractPath(distance, end), paint);
      distance = end + gapLength;
    }
  }
}

Color? _parseTemplateCssColor(String input) {
  final String value = input.trim();
  final RegExpMatch? srgb = RegExp(r'color\(srgb\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)(?:\s*\/\s*([\d.]+))?\s*\)', caseSensitive: false).firstMatch(value);
  if (srgb != null) {
    final int r = (double.parse(srgb.group(1)!).clamp(0.0, 1.0) * 255).round();
    final int g = (double.parse(srgb.group(2)!).clamp(0.0, 1.0) * 255).round();
    final int b = (double.parse(srgb.group(3)!).clamp(0.0, 1.0) * 255).round();
    final int a = ((double.tryParse(srgb.group(4) ?? '1') ?? 1).clamp(0.0, 1.0) * 255).round();
    return Color.fromARGB(a, r, g, b);
  }
  final RegExpMatch? rgba = RegExp(r'rgba?\(\s*([\d.]+)[, ]+([\d.]+)[, ]+([\d.]+)(?:\s*[,/]\s*([\d.]+))?\s*\)', caseSensitive: false).firstMatch(value);
  if (rgba != null) {
    final int r = double.parse(rgba.group(1)!).round().clamp(0, 255);
    final int g = double.parse(rgba.group(2)!).round().clamp(0, 255);
    final int b = double.parse(rgba.group(3)!).round().clamp(0, 255);
    final int a = ((double.tryParse(rgba.group(4) ?? '1') ?? 1).clamp(0.0, 1.0) * 255).round();
    return Color.fromARGB(a, r, g, b);
  }
  if (RegExp(r'^#[0-9a-fA-F]{3}$').hasMatch(value)) {
    final String expanded = value.substring(1).split('').map((String c) => '$c$c').join();
    return Color(int.parse('FF$expanded', radix: 16));
  }
  if (RegExp(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$').hasMatch(value)) {
    final String hex = value.substring(1);
    return Color(int.parse(hex.length == 6 ? 'FF$hex' : '${hex.substring(6, 8)}${hex.substring(0, 6)}', radix: 16));
  }
  return null;
}

Shader? _templateCssGradientShader(String css, Rect rect) {
  if (css.isEmpty || rect.isEmpty) return null;
  final List<String> tokens = RegExp(r'color\(srgb[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{3,8}').allMatches(css)
      .map((RegExpMatch match) => match.group(0)!)
      .toList(growable: false);
  final List<Color> colors = tokens.map(_parseTemplateCssColor).whereType<Color>().toList(growable: false);
  if (colors.length < 2) return null;
  final List<double> stops = colors.length == 2
      ? <double>[0, 1]
      : List<double>.generate(colors.length, (int i) => i / (colors.length - 1), growable: false);
  if (css.trimLeft().toLowerCase().startsWith('radial-gradient')) {
    return RadialGradient(colors: colors, stops: stops, radius: .9).createShader(rect);
  }
  final RegExpMatch? angleMatch = RegExp(r'linear-gradient\(\s*(-?[\d.]+)deg', caseSensitive: false).firstMatch(css);
  final double angle = (double.tryParse(angleMatch?.group(1) ?? '180') ?? 180) * math.pi / 180;
  final double dx = math.sin(angle);
  final double dy = -math.cos(angle);
  return LinearGradient(
    begin: Alignment(-dx, -dy),
    end: Alignment(dx, dy),
    colors: colors,
    stops: stops,
  ).createShader(rect);
}

void _drawTemplateCssShadow(Canvas canvas, Path surface, String css, double opacity) {
  if (css.isEmpty) return;
  final RegExpMatch? match = RegExp(
    r'(?<color>color\(srgb[^)]*\)|rgba?\([^)]*\)|#[0-9a-fA-F]{3,8})\s+(?<dx>-?[\d.]+)px\s+(?<dy>-?[\d.]+)px\s+(?<blur>[\d.]+)px',
    caseSensitive: false,
  ).firstMatch(css);
  if (match == null) return;
  final Color? parsed = _parseTemplateCssColor(match.namedGroup('color') ?? '');
  if (parsed == null || parsed.a <= 0) return;
  final double dx = double.tryParse(match.namedGroup('dx') ?? '0') ?? 0;
  final double dy = double.tryParse(match.namedGroup('dy') ?? '0') ?? 0;
  final double blur = (double.tryParse(match.namedGroup('blur') ?? '0') ?? 0).clamp(0.0, 100.0).toDouble();
  canvas.drawShadow(surface.shift(Offset(dx, dy)), parsed.withValues(alpha: parsed.a * opacity), blur, true);
}

void _paintCardSurface(Canvas canvas, Rect rect, SlideElement element, Color fill, Color border, Color textColor, {bool preferPersian = false}) {
  if (rect.isEmpty || !rect.width.isFinite || !rect.height.isFinite) return;
  final int index = _cardStyleIndex(element.shape);
  final int family = index % 10;
  final int group = index ~/ 10;
  final double opacity = element.opacity.isFinite ? element.opacity.clamp(0.0, 1.0).toDouble() : 1.0;
  final Path surface = _cardSurfacePath(rect, element);
  final bool sourceTemplateCard = element.id.contains('-point-card-');
  if (sourceTemplateCard) {
    canvas.save();
    try {
      _drawTemplateCssShadow(canvas, surface, element.boxShadow, opacity);
      canvas.clipPath(surface);
      final Shader? shader = _templateCssGradientShader(element.fillGradient, rect);
      final Paint surfacePaint = Paint()..color = _applyElementOpacity(fill, opacity);
      if (shader != null) surfacePaint.shader = shader;
      canvas.drawPath(surface, surfacePaint);
      if (border.a > 0 && element.borderWidth > 0) {
        canvas.drawPath(surface, Paint()
          ..color = _applyElementOpacity(border, opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = element.borderWidth);
      }
    } finally {
      canvas.restore();
    }
    return;
  }
  final Color accent = border.a > .02 ? border : textColor.withValues(alpha: .28);
  final Paint accentPaint = Paint()..color = _applyElementOpacity(accent, opacity);
  final Paint softPaint = Paint()..color = _applyElementOpacity(accent, opacity * .13);
  final double bar = math.max(3.0, math.min(11.0, rect.shortestSide * (.018 + group * .004)));
  final bool rtl = _resolveTextDirection(element.direction, element.text, preferPersian: preferPersian) == 'rtl';
  final double railX = rtl ? rect.right - rect.width * .20 : rect.left;
  final Rect contentBounds = rect.deflate(math.max(6.0, bar * 1.7));
  if (element.id.contains('-engineering-point-card-')) {
    final RegExpMatch? match = RegExp(r'-engineering-point-card-(\d+)$').firstMatch(element.id);
    final int cardIndex = int.tryParse(match?.group(1) ?? '') ?? 0;
    const List<Color> semanticAccents = <Color>[
      Color(0xFF65A9EF),
      Color(0xFF40B98B),
      Color(0xFFE2A84C),
    ];
    final Color semanticAccent = semanticAccents[cardIndex % semanticAccents.length].withValues(alpha: opacity);
    canvas.save();
    try {
      canvas.drawShadow(surface, const Color(0x10071A30).withValues(alpha: 0.0627451), 10, true);
      canvas.clipPath(surface);
      canvas.drawPath(surface, Paint()..color = _applyElementOpacity(fill, opacity));
      canvas.drawPath(surface, Paint()
        ..color = _applyElementOpacity(border, opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1);
      final Rect rail = rtl
          ? Rect.fromLTWH(rect.right - 3.2, rect.top, 3.2, rect.height)
          : Rect.fromLTWH(rect.left, rect.top, 3.2, rect.height);
      canvas.drawRect(rail, Paint()..color = semanticAccent);
      final Rect topAccent = Rect.fromLTWH(rect.left, rect.top, rect.width, 3);
      canvas.drawRect(topAccent, Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[Colors.transparent, _applyElementOpacity(accent.withValues(alpha: .45), opacity), Colors.transparent],
        ).createShader(topAccent));
      canvas.drawLine(Offset(rect.left + 1, rect.top + .6), Offset(rect.right - 1, rect.top + .6),
        Paint()..color = _applyElementOpacity(Colors.white, opacity * .15)..strokeWidth = 1);
    } finally {
      canvas.restore();
    }
    return;
  }
  canvas.save();
  try {
    canvas.clipPath(surface);
    canvas.drawPath(surface, Paint()..color = _applyElementOpacity(fill, opacity));
    switch (element.shape) {
      case 'plainCard':
      case 'roundedCard':
        break;
      case 'letterCard':
      case 'foldedCard':
      case 'noteCard': {
        final Path fold = Path()..moveTo(rect.right - math.min(rect.shortestSide * .22, 42), rect.top)
          ..lineTo(rect.right, rect.top + math.min(rect.shortestSide * .22, 42))
          ..lineTo(rect.right - math.min(rect.shortestSide * .22, 42), rect.top + math.min(rect.shortestSide * .22, 42))..close();
        canvas.drawPath(fold, softPaint);
        canvas.drawPath(fold, Paint()..color = accent.withValues(alpha: opacity * .65)..style = PaintingStyle.stroke..strokeWidth = math.max(1, bar * .28));
        break;
      }
      case 'scrollCard': {
        final double curl = math.min(rect.shortestSide * .11, 22.0);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + curl, rect.top + curl * .25, rect.width - curl * 2, curl), Radius.circular(curl * .5)), softPaint);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + curl, rect.bottom - curl * 1.25, rect.width - curl * 2, curl), Radius.circular(curl * .5)), softPaint);
        break;
      }
      case 'titleCard':
      case 'headerBand': {
        final double headerHeight = rect.height * .25;
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, headerHeight), softPaint);
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top + headerHeight, rect.width, math.max(1.2, bar * .3)), accentPaint);
        break;
      }
      case 'sidebarCard':
      case 'timelineRailCard':
      case 'labelRail': {
        final double panelWidth = rect.width * .23;
        canvas.drawRect(Rect.fromLTWH(railX, rect.top, panelWidth, rect.height), softPaint);
        canvas.drawRect(Rect.fromLTWH(rtl ? rect.right - math.max(2.0, bar * .5) : rect.left, rect.top, math.max(2.0, bar * .5), rect.height), accentPaint);
        if (element.shape == 'timelineRailCard') {
          final double centerX = rtl ? rect.right - panelWidth * .5 : rect.left + panelWidth * .5;
          for (int i = 0; i < 3; i++) {
            canvas.drawCircle(Offset(centerX, rect.top + rect.height * (.24 + i * .26)), math.max(3.5, bar * .8), accentPaint);
          }
        }
        break;
      }
      case 'twoColumnCard':
      case 'newspaperCard':
      case 'statsGridCard':
      case 'compareCard': {
        final double x = rect.center.dx;
        canvas.drawLine(Offset(x, rect.top + rect.height * .12), Offset(x, rect.bottom - rect.height * .12), Paint()..color = accent.withValues(alpha: opacity * .72)..strokeWidth = math.max(1.0, bar * .25));
        if (element.shape == 'statsGridCard') {
          canvas.drawLine(Offset(rect.left + rect.width * .08, rect.center.dy), Offset(rect.right - rect.width * .08, rect.center.dy), Paint()..color = accent.withValues(alpha: opacity * .55)..strokeWidth = math.max(1.0, bar * .25));
        }
        break;
      }
      case 'twoRowCard': {
        canvas.drawLine(Offset(rect.left + rect.width * .08, rect.top + rect.height * .32), Offset(rect.right - rect.width * .08, rect.top + rect.height * .32), Paint()..color = accent.withValues(alpha: opacity * .72)..strokeWidth = math.max(1.0, bar * .3));
        break;
      }
      case 'ticketCard':
        canvas.drawLine(Offset(rect.left + rect.width * .16, rect.top + rect.height * .08), Offset(rect.left + rect.width * .16, rect.bottom - rect.height * .08), Paint()..color = accent.withValues(alpha: opacity * .5)..strokeWidth = 1.2);
        canvas.drawLine(Offset(rect.right - rect.width * .16, rect.top + rect.height * .08), Offset(rect.right - rect.width * .16, rect.bottom - rect.height * .08), Paint()..color = accent.withValues(alpha: opacity * .5)..strokeWidth = 1.2);
        break;
      case 'tabbedCard': {
        final Rect tab = Rect.fromLTWH(rect.left + rect.width * .08, rect.top, rect.width * .34, rect.height * .16);
        canvas.drawRRect(RRect.fromRectAndRadius(tab, const Radius.circular(7)), accentPaint);
        break;
      }
      case 'frameCard':
        canvas.drawRRect(RRect.fromRectAndRadius(contentBounds, Radius.circular(math.max(5.0, element.radius - 6))), Paint()..color = accent.withValues(alpha: opacity * .6)..style = PaintingStyle.stroke..strokeWidth = math.max(1.0, bar * .3));
        break;
      case 'quoteLargeCard': {
        final double d = math.min(rect.shortestSide * .22, 48);
        canvas.drawCircle(Offset(rtl ? rect.right - d : rect.left + d, rect.top + d), d * .52, softPaint);
        break;
      }
      case 'mediaCard':
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * .38), softPaint);
        break;
      case 'checklistCard': {
        final double x = rtl ? rect.right - rect.width * .14 : rect.left + rect.width * .14;
        for (int i = 0; i < 3; i++) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 4, rect.top + rect.height * (.25 + i * .22) - 4, 8, 8), const Radius.circular(2)), accentPaint);
        }
        break;
      }
      case 'bannerCard':
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * .14), accentPaint);
        canvas.drawRect(Rect.fromLTWH(rect.left, rect.bottom - rect.height * .09, rect.width, rect.height * .09), softPaint);
        break;
      default:
        switch (family) {
          case 0:
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left, rect.top, rect.width * (.34 + group * .12), bar), Radius.circular(bar / 2)), accentPaint);
            break;
          case 1:
            canvas.drawRect(Rect.fromLTWH(rtl ? rect.right - bar : rect.left, rect.top, bar, rect.height), accentPaint);
            break;
          case 2:
            canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * (.19 + group * .035)), softPaint);
            canvas.drawRect(Rect.fromLTWH(rect.left + rect.width * .06, rect.top + rect.height * (.19 + group * .035), rect.width * .38, math.max(1.2, bar * .35)), accentPaint);
            break;
          case 3:
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + rect.width * .07, rect.bottom - bar, rect.width * .86, bar), Radius.circular(bar / 2)), accentPaint);
            break;
          case 4:
            final double badgeWidth = rect.width * (.24 + group * .04);
            final double badgeHeight = rect.height * (.13 + group * .025);
            final Rect badge = Rect.fromLTWH(rtl ? rect.left : rect.right - badgeWidth, rect.top, badgeWidth, badgeHeight);
            canvas.drawRRect(RRect.fromRectAndRadius(badge, Radius.circular(7 + group * 2)), softPaint);
            break;
          case 5:
            canvas.drawRRect(RRect.fromRectAndRadius(contentBounds, Radius.circular(math.max(4.0, element.radius - 5))), Paint()..color = accent.withValues(alpha: opacity * .72)..style = PaintingStyle.stroke..strokeWidth = math.max(1.0, bar * .28));
            break;
          case 6:
            final double panelWidth = rect.width * (.18 + group * .035);
            canvas.drawRect(Rect.fromLTWH(railX, rect.top, panelWidth, rect.height), softPaint);
            canvas.drawRect(Rect.fromLTWH(railX, rect.top, math.max(2.0, bar * .45), rect.height), accentPaint);
            break;
          case 7:
            final double d = math.min(rect.shortestSide * (.23 + group * .025), 46 + group * 8);
            final Offset center = Offset(rtl ? rect.right - d : rect.left + d, rect.top + d);
            canvas.drawCircle(center, d * .5, softPaint);
            canvas.drawCircle(center, d * .5, Paint()..color = accent.withValues(alpha: opacity * .75)..style = PaintingStyle.stroke..strokeWidth = math.max(1.0, bar * .3));
            break;
          case 8:
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.left + rect.width * .07, rect.top + rect.height * (.31 + group * .035), rect.width * (.34 + group * .08), math.max(1.5, bar * .35)), const Radius.circular(2)), accentPaint);
            break;
          case 9:
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.right - rect.width * (.27 + group * .05), rect.bottom - bar * (2.2 + group * .25), rect.width * (.2 + group * .05), bar * .42), const Radius.circular(3)), softPaint);
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(rect.right - rect.width * (.19 + group * .04), rect.bottom - bar * 1.15, rect.width * (.12 + group * .04), bar * .34), const Radius.circular(3)), accentPaint);
            break;
        }
    }
    if (element.borderWidth > 0 && border.a > .02) {
      canvas.drawPath(surface, Paint()..color = _applyElementOpacity(border, opacity)..style = PaintingStyle.stroke..strokeWidth = element.borderWidth.clamp(.5, 40).toDouble());
    }
  } finally {
    canvas.restore();
  }
}

class _CardSurfacePainter extends CustomPainter {
  const _CardSurfacePainter({required this.element, required this.fill, required this.border, required this.textColor, this.preferPersian = false});
  final SlideElement element;
  final Color fill;
  final Color border;
  final Color textColor;
  final bool preferPersian;
  @override
  void paint(Canvas canvas, Size size) => _paintCardSurface(canvas, Offset.zero & size, element, fill, border, textColor, preferPersian: preferPersian);
  @override
  bool shouldRepaint(covariant _CardSurfacePainter oldDelegate) => oldDelegate.element != element || oldDelegate.fill != fill || oldDelegate.border != border || oldDelegate.textColor != textColor || oldDelegate.preferPersian != preferPersian;
}

class _TablePreview extends StatelessWidget {
  const _TablePreview({required this.text, required this.color, required this.headerColor, required this.fontSize, required this.direction, this.preferPersian = false});
  final String text;
  final Color color;
  final Color headerColor;
  final double fontSize;
  final String direction;
  final bool preferPersian;
  @override
  Widget build(BuildContext context) {
    final List<String> rows = text.split('\n').take(12).toList();
    final Color headerText = headerColor.computeLuminance() > .52 ? const Color(0xFF142033) : Colors.white;
    return Column(children: rows.asMap().entries.map((MapEntry<int, String> rowEntry) {
      final bool isHeader = rowEntry.key == 0;
      final String row = rowEntry.value;
      final List<String> cells = row.split('|').take(8).toList();
      final TextDirection rowDirection = _resolveTextDirection(direction, row, preferPersian: preferPersian) == 'ltr'
          ? TextDirection.ltr : TextDirection.rtl;
      return Expanded(
        child: Directionality(
          textDirection: rowDirection,
          child: Row(
            children: cells.map((String cell) => Expanded(
              child: Container(
                alignment: Alignment.center,
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: isHeader ? headerColor : Colors.transparent,
                  border: Border.all(color: headerColor.withValues(alpha: isHeader ? .9 : .25)),
                  borderRadius: BorderRadius.circular(5),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                child: Directionality(
                  textDirection: _resolveTextDirection(direction, cell, preferPersian: preferPersian) == 'ltr'
                      ? TextDirection.ltr : TextDirection.rtl,
                  child: Text(
                    cell.trim(), maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: isHeader ? headerText : color, fontSize: fontSize, fontWeight: isHeader ? FontWeight.w700 : FontWeight.w500),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )).toList(growable: false),
          ),
        ),
      );
    }).toList(growable: false));
  }
}

class _ChartPreview extends StatelessWidget {
  const _ChartPreview({
    required this.text,
    required this.chartType,
    required this.color,
    required this.accent,
    required this.fontSize,
    required this.direction,
    required this.preferPersian,
  });
  final String text;
  final String chartType;
  final Color color;
  final Color accent;
  final double fontSize;
  final String direction;
  final bool preferPersian;

  @override
  Widget build(BuildContext context) {
    final List<_ChartDataPoint> points = _parseChartDataText(text);
    if (points.isEmpty) {
      return Center(child: Text(
        preferPersian ? 'دادهٔ نمودار: برچسب | مقدار' : 'Chart data: Label | Value',
        textAlign: TextAlign.center,
        style: TextStyle(color: color.withValues(alpha: .75), fontSize: math.max(11.0, fontSize * .65).toDouble()),
      ));
    }
    final double maximum = math.max(1.0, points.map((point) => point.value.abs()).reduce((double a, double b) => math.max(a, b).toDouble())).toDouble();
    final bool rtl = _resolveTextDirection(direction, points.first.label, preferPersian: preferPersian) == 'rtl';
    if (chartType == 'bar') {
      return Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Column(
          children: points.map((point) {
            final double fraction = (point.value.abs() / maximum).clamp(.015, 1.0).toDouble();
            return Expanded(
              child: Row(children: <Widget>[
                SizedBox(width: 74, child: Text(point.label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: math.max(9.0, fontSize * .52).toDouble(), fontWeight: FontWeight.w700))),
                const SizedBox(width: 6),
                Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: fraction, minHeight: 15, backgroundColor: accent.withValues(alpha: .13), color: accent))),
                const SizedBox(width: 6),
                SizedBox(width: 45, child: Text(_localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), preferPersian), textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: math.max(9.0, fontSize * .5).toDouble(), fontWeight: FontWeight.w700))),
              ]),
            );
          }).toList(growable: false),
        ),
      );
    }
    if (chartType == 'line') {
      return Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: Column(children: <Widget>[
        Expanded(child: CustomPaint(
          painter: _ChartLinePreviewPainter(points: rtl ? points.reversed.toList(growable: false) : points, accent: accent, gridColor: color.withValues(alpha: .16)),
          child: const SizedBox.expand(),
        )),
        Row(children: points.map((point) => Expanded(child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(point.label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: math.max(8.0, fontSize * .46).toDouble(), fontWeight: FontWeight.w600)),
        ))).toList(growable: false)),
      ]));
    }
    return Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: Column(children: <Widget>[
      Expanded(child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: points.map((point) {
          final double fraction = (point.value.abs() / maximum).clamp(.04, 1.0).toDouble();
          return Expanded(child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: <Widget>[
              Text(_localizeDigits(point.value.toStringAsFixed(point.value % 1 == 0 ? 0 : 1), preferPersian), style: TextStyle(color: color, fontSize: math.max(9.0, fontSize * .5).toDouble(), fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Expanded(child: Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(
                heightFactor: fraction,
                widthFactor: .68,
                alignment: Alignment.bottomCenter,
                child: DecoratedBox(decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8))),
              ))),
            ]),
          ));
        }).toList(growable: false),
      )),
      const SizedBox(height: 5),
      Row(children: points.map((point) => Expanded(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Text(point.label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: math.max(8.0, fontSize * .46).toDouble(), fontWeight: FontWeight.w600)),
      ))).toList(growable: false)),
    ]));
  }
}

class _ChartLinePreviewPainter extends CustomPainter {
  const _ChartLinePreviewPainter({required this.points, required this.accent, required this.gridColor});
  final List<_ChartDataPoint> points;
  final Color accent;
  final Color gridColor;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;
    final double maxValue = math.max(1.0, points.map((p) => p.value.abs()).reduce((double a, double b) => math.max(a, b).toDouble())).toDouble();
    final Paint grid = Paint()..color = gridColor..strokeWidth = 1;
    for (int i = 1; i <= 3; i++) {
      final double y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final Path path = Path();
    for (int i = 0; i < points.length; i++) {
      final int visualIndex = points.length == 1 ? 0 : i;
      final double x = points.length == 1 ? size.width / 2 : size.width * visualIndex / (points.length - 1);
      final double y = size.height - (points[i].value.abs() / maxValue) * (size.height * .82) - size.height * .08;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    for (int i = 0; i < points.length; i++) {
      final int visualIndex = points.length == 1 ? 0 : i;
      final double x = points.length == 1 ? size.width / 2 : size.width * visualIndex / (points.length - 1);
      final double y = size.height - (points[i].value.abs() / maxValue) * (size.height * .82) - size.height * .08;
      canvas.drawCircle(Offset(x, y), 5, Paint()..color = accent);
      canvas.drawCircle(Offset(x, y), 5, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.2);
    }
  }
  @override
  bool shouldRepaint(covariant _ChartLinePreviewPainter oldDelegate) => oldDelegate.points != points || oldDelegate.accent != accent || oldDelegate.gridColor != gridColor;
}

Color _gridLineColorForBackground(Color background) {
  // Use a contrasting guide colour instead of fixed translucent black, which
  // disappears on dark slides and can become too dominant on pastel slides.
  return background.computeLuminance() < .38
      ? Colors.white.withValues(alpha: .24)
      : Colors.black.withValues(alpha: .17);
}

class _GridPainter extends CustomPainter {
  const _GridPainter({this.gap = 40, this.color = const Color(0x2B000000)});
  final double gap;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (!gap.isFinite || gap < 4 || !size.width.isFinite || !size.height.isFinite) return;
    final Paint minor = Paint()
      ..color = color
      ..strokeWidth = 1
      ..isAntiAlias = false;
    final Paint major = Paint()
      ..color = color.withValues(alpha: math.min(.42, color.a * 1.8).toDouble())
      ..strokeWidth = 1.35
      ..isAntiAlias = false;
    int index = 1;
    for (double x = gap; x < size.width; x += gap, index++) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), index % 5 == 0 ? major : minor);
    }
    index = 1;
    for (double y = gap; y < size.height; y += gap, index++) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), index % 5 == 0 ? major : minor);
    }
  }
  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => oldDelegate.gap != gap || oldDelegate.color != color;
}

// ============================================================================
// WIDGETS — inspector
// ============================================================================

/// Renders each newline-delimited paragraph with its own Unicode bidi base
/// direction, rather than inheriting the first paragraph's direction.
class AmitarParagraphText extends StatelessWidget {
  const AmitarParagraphText({required this.text, required this.style, this.alignment = 'start', this.direction = 'auto', this.preferPersian = false, super.key});
  final String text;
  final TextStyle style;
  final String alignment;
  final String direction;
  final bool preferPersian;

  @override
  Widget build(BuildContext context) {
    final List<String> paragraphs = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final double fontSize = style.fontSize ?? 14;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: paragraphs.map((String paragraph) {
        if (paragraph.isEmpty) return SizedBox(height: fontSize * .72);
        final String base = direction == 'rtl' || direction == 'ltr'
            ? direction
            : amitarInferTextDirection(paragraph, preferPersian: preferPersian);
        final TextDirection textDirection = base == 'rtl' ? TextDirection.rtl : TextDirection.ltr;
        final String resolved = amitarResolveTextAlignment(alignment, base, paragraph, preferPersian: preferPersian);
        final TextAlign textAlign = switch (resolved) {
          'center' => TextAlign.center,
          'justify' => TextAlign.justify,
          'right' => TextAlign.right,
          'end' => TextAlign.end,
          'start' => TextAlign.start,
          _ => TextAlign.left,
        };
        final TextStyle paragraphStyle = style.copyWith(
          fontFamily: style.fontFamily ?? (base == 'rtl' ? 'AmitarArabic' : 'AmitarSans'),
          fontFamilyFallback: style.fontFamilyFallback ?? _amitarFontFallback,
          height: style.height ?? (base == 'rtl' ? 1.58 : 1.35),
        );
        return Directionality(textDirection: textDirection, child: Text(paragraph, textDirection: textDirection, textAlign: textAlign, softWrap: true, style: paragraphStyle));
      }).toList(growable: false),
    );
  }
}

class SlideInspector extends StatelessWidget {
  const SlideInspector({required this.controller, super.key});
  final AppController controller;

  static const List<String> _transitionChoices = <String>[
    'none', 'fade', 'slide', 'zoom', 'dissolve', 'push', 'flip', 'wipe',
    'reveal', 'cover', 'uncover', 'rotate', 'blur', 'cube', 'split',
    'flash', 'glide', 'drop', 'swirl', 'curtain', 'checker',
  ];

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (BuildContext context, Widget? child) {
          final SlideElement? element = controller.selectedElement;
          final bool fa = controller.localeCode == 'fa';
          final bool locked = element?.locked ?? false;
          final ColorScheme scheme = Theme.of(context).colorScheme;
          final bool compact = MediaQuery.sizeOf(context).width < 1120;
          final bool phone = MediaQuery.sizeOf(context).shortestSide < 600;
          final ThemeData baseTheme = Theme.of(context);
          final ThemeData inspectorTheme = phone
              ? baseTheme.copyWith(
                  visualDensity: const VisualDensity(horizontal: -2.0, vertical: -2.0),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textTheme: baseTheme.textTheme.apply(fontSizeFactor: .74),
                  inputDecorationTheme: baseTheme.inputDecorationTheme.copyWith(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    labelStyle: baseTheme.textTheme.bodySmall?.copyWith(fontSize: 8.5),
                    helperStyle: baseTheme.textTheme.labelSmall?.copyWith(fontSize: 7.5),
                  ),
                  outlinedButtonTheme: OutlinedButtonThemeData(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 22),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 8.8),
                    ),
                  ),
                  filledButtonTheme: FilledButtonThemeData(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 22),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 8.8),
                    ),
                  ),
                  sliderTheme: baseTheme.sliderTheme.copyWith(
                    trackHeight: 2,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4.5),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
                  ),
                )
              : baseTheme;
          final SlideModel slide = controller.currentSlide;
          final String panelIdentity = element?.id ?? 'slide-${controller.selectedSlideIndex}';

          return AcrylicBackdrop(
            child: Container(
              width: compact ? double.infinity : 292,
              padding: EdgeInsets.all(phone ? 5 : 11),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: .82),
                border: BorderDirectional(start: BorderSide(color: scheme.outlineVariant.withValues(alpha: .5))),
              ),
              child: Theme(
                data: inspectorTheme,
                child: ListView(
                key: const ValueKey<String>('slide-properties-inspector-list'),
                children: <Widget>[
                  Row(children: <Widget>[
                    Icon(element == null ? FluentIcons.slide_grid_24_regular : _elementTypeIcon(element.type), size: 19, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      element == null
                          ? (fa ? 'ویژگی‌های اسلاید' : 'Slide properties')
                          : (fa ? 'ویژگی‌های عنصر انتخاب‌شده' : 'Selected object properties'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    )),
                    if (element != null)
                      IconButton(
                        tooltip: fa ? 'لغو انتخاب' : 'Clear selection',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => controller.selectElement(null),
                        icon: const Icon(FluentIcons.dismiss_24_regular, size: 18),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  if (element == null) ...<Widget>[
                    Text(
                      fa ? 'هیچ عنصری انتخاب نشده است؛ تنظیمات زیر روی اسلاید جاری اعمال می‌شوند.' : 'No object is selected. The settings below apply to the current slide.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'slide-background',
                      title: fa ? 'پس‌زمینه و رنگ اسلاید' : 'Slide background & color',
                      icon: FluentIcons.color_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        _sectionTitle(context, fa ? 'رنگ پس‌زمینه' : 'Background color'),
                        _colorSwatches(
                          context,
                          <String>[
                            '#172033','#FFFFFF','#2869CE','#8265E8','#E97863','#4D9870','#D85D91','#1499B7','#E5A000',
                            '#101A31','#A64C58','#7C8798','#C7D2E2','#000000','#795548','#00A6A6','#2E7D32','#66BB6A',
                            '#C62828','#EF6C00','#6A1B9A','#283593','#00838F','#5D4037','#455A64','#F5C542','#F48FB1',
                            '#80CBC4','#90CAF9','#B0BEC5',
                          ],
                          (String color) => controller.setCurrentBackground(color),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: ValueKey<String>('inspector-slide-background-custom-${slide.id}'),
                          onPressed: () => unawaited(_showQuickPaletteDialog(
                            context, slide.background, controller.setCurrentBackground,
                          )),
                          icon: const Icon(FluentIcons.color_24_regular, size: 16),
                          label: Text(fa ? 'رنگ دلخواه پس‌زمینه…' : 'Custom background colour…'),
                        ),
                        const SizedBox(height: 12),
                        _sectionTitle(context, fa ? 'حاشیهٔ اسلاید' : 'Slide border'),
                        OutlinedButton.icon(
                          key: ValueKey<String>('inspector-slide-border-color-${slide.id}'),
                          onPressed: () => unawaited(_showQuickPaletteDialog(
                            context, slide.canvasBorderColor == '#00000000' ? '#52647A' : slide.canvasBorderColor,
                            controller.setCurrentSlideBorderColor,
                          )),
                          icon: Icon(FluentIcons.border_all_24_regular, color: _ribbonColorOrNull(slide.canvasBorderColor) ?? scheme.onSurfaceVariant, size: 17),
                          label: Text(fa ? 'رنگ حاشیه…' : 'Border colour…'),
                        ),
                        const SizedBox(height: 6),
                        Row(children: <Widget>[
                          Expanded(child: Text(fa ? 'ضخامت حاشیه' : 'Border width', style: Theme.of(context).textTheme.labelMedium)),
                          Text('${slide.canvasBorderWidth.toStringAsFixed(0)} px', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                        ]),
                        Slider(
                          key: ValueKey<String>('inspector-slide-border-width-${slide.id}'),
                          value: slide.canvasBorderWidth.clamp(0, 24).toDouble(),
                          min: 0,
                          max: 24,
                          onChangeStart: (_) => controller.checkpoint(),
                          onChanged: (double value) => controller.setCurrentSlideBorderWidth(value, recordHistory: false),
                        ),
                        Row(children: <Widget>[
                          Expanded(child: Text(fa ? 'گردی گوشه‌های اسلاید' : 'Slide corner radius', style: Theme.of(context).textTheme.labelMedium)),
                          Text('${slide.canvasRadius.toStringAsFixed(0)} px', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                        ]),
                        Slider(
                          key: ValueKey<String>('inspector-slide-radius-${slide.id}'),
                          value: slide.canvasRadius.clamp(0, 100).toDouble(),
                          min: 0,
                          max: 100,
                          onChangeStart: (_) => controller.checkpoint(),
                          onChanged: (double value) => controller.setCurrentSlideRadius(value, recordHistory: false),
                        ),
                      ],
                    ),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'slide-transition',
                      title: fa ? 'گذر و زمان‌بندی اسلاید' : 'Slide transition & timing',
                      icon: FluentIcons.slide_transition_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        DropdownButtonFormField<String>(
                          key: ValueKey<String>('inspector-slide-transition-${slide.id}-${slide.transition}'),
                          initialValue: _transitionChoices.contains(slide.transition) ? slide.transition : 'fade',
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: fa ? 'افکت گذر اسلاید' : 'Slide transition effect',
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
                          ),
                          items: _transitionChoices.map((String value) => DropdownMenuItem<String>(
                            value: value,
                            child: Text(fa ? _transitionLabelFa(value) : _transitionLabelEn(value), overflow: TextOverflow.ellipsis),
                          )).toList(growable: false),
                          onChanged: (String? value) {
                            if (value != null) controller.setCurrentTransition(value);
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          key: ValueKey<String>('inspector-slide-transition-duration-${slide.id}-${slide.transitionDuration}'),
                          initialValue: _formatAnimationSeconds(slide.transitionDuration),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            labelText: fa ? 'مدت گذر (ثانیه)' : 'Transition duration (seconds)',
                            helperText: fa ? 'مقدار دلخواه از ۰٫۱ تا ۵ ثانیه' : 'Enter a value from 0.1 to 5 seconds.',
                            isDense: true,
                          ),
                          onTap: controller.checkpoint,
                          onFieldSubmitted: (String raw) {
                            final double? value = double.tryParse(raw.trim().replaceAll(',', '.'));
                            if (value != null && value.isFinite && value >= .1 && value <= 5) {
                              controller.setCurrentTransitionDuration(value);
                            }
                          },
                        ),
                      ],
                    ),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'slide-management',
                      title: fa ? 'نمایش و مدیریت اسلاید' : 'Slide visibility & management',
                      icon: FluentIcons.slide_grid_24_regular,
                      initiallyExpanded: false,
                      children: <Widget>[
                        SwitchListTile.adaptive(
                          key: ValueKey<String>('inspector-slide-visibility-${slide.id}'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(fa ? 'نمایش در ارائه' : 'Show in presentation'),
                          subtitle: Text(slide.hidden ? (fa ? 'این اسلاید در نمایش و خروجی پنهان است.' : 'This slide is hidden from presentation and exports.') : (fa ? 'این اسلاید در ارائه نمایش داده می‌شود.' : 'This slide is visible in the presentation.')),
                          value: !slide.hidden,
                          onChanged: (_) => controller.toggleCurrentSlideHidden(),
                        ),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: controller.duplicateSlide,
                            icon: const Icon(FluentIcons.copy_24_regular, size: 16),
                            label: Text(fa ? 'تکثیر اسلاید' : 'Duplicate slide'),
                          ),
                          OutlinedButton.icon(
                            onPressed: controller.selectedSlideIndex > 0 ? () => controller.moveSlide(-1) : null,
                            icon: const Icon(FluentIcons.arrow_up_24_regular, size: 16),
                            label: Text(fa ? 'انتقال به بالا' : 'Move up'),
                          ),
                          OutlinedButton.icon(
                            onPressed: controller.selectedSlideIndex < controller.document.slides.length - 1 ? () => controller.moveSlide(1) : null,
                            icon: const Icon(FluentIcons.arrow_down_24_regular, size: 16),
                            label: Text(fa ? 'انتقال به پایین' : 'Move down'),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: controller.canDeleteSelectedSlide ? controller.deleteSlide : null,
                            icon: const Icon(FluentIcons.delete_24_regular, size: 16),
                            label: Text(fa ? 'حذف اسلاید' : 'Delete slide'),
                          ),
                        ]),
                      ],
                    ),
                  ] else ...<Widget>[
                    Row(children: <Widget>[
                      Icon(_elementTypeIcon(element.type), color: scheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(
                        fa ? 'ویرایش ${_elementTypeLabel(element.type, true)}' : 'Edit ${_elementTypeLabel(element.type, false)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      )),
                      if (locked) const Icon(FluentIcons.lock_closed_24_regular, size: 18),
                    ]),
                    if (locked) ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: scheme.surfaceContainerHighest.withValues(alpha: .65), borderRadius: BorderRadius.circular(12)),
                        child: Text(fa ? 'این عنصر قفل است؛ برای ویرایش، قفل را باز کنید.' : 'This element is locked. Unlock it to edit.', style: Theme.of(context).textTheme.bodySmall),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'geometry',
                      title: fa ? 'موقعیت، اندازه و تبدیل' : 'Position, size & transform',
                      icon: FluentIcons.align_top_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        Row(children: <Widget>[
                          Expanded(child: _numberField(context, element, 'X', element.x, locked, (double value) => controller.updateElement(element.id, (SlideElement e) => e.copyWith(x: value.clamp(0, math.max(0, controller.document.width - e.width).toDouble()).toDouble()), recordHistory: true))),
                          const SizedBox(width: 7),
                          Expanded(child: _numberField(context, element, 'Y', element.y, locked, (double value) => controller.updateElement(element.id, (SlideElement e) => e.copyWith(y: value.clamp(0, math.max(0, controller.document.height - e.height).toDouble()).toDouble()), recordHistory: true))),
                        ]),
                        const SizedBox(height: 7),
                        Row(children: <Widget>[
                          Expanded(child: _numberField(context, element, fa ? 'عرض' : 'Width', element.width, locked, (double value) => controller.updateElement(element.id, (SlideElement e) => e.copyWith(width: value.clamp(36, math.max(36, controller.document.width - e.x).toDouble()).toDouble()), recordHistory: true))),
                          const SizedBox(width: 7),
                          Expanded(child: _numberField(context, element, fa ? 'ارتفاع' : 'Height', element.height, locked, (double value) => controller.updateElement(element.id, (SlideElement e) => e.copyWith(height: value.clamp(28, math.max(28, controller.document.height - e.y).toDouble()).toDouble()), recordHistory: true))),
                        ]),
                        const SizedBox(height: 12),
                        Row(children: <Widget>[
                          Expanded(child: _sectionTitle(context, fa ? 'چرخش' : 'Rotation')),
                          Text('${element.rotation.round()}°', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                        ]),
                        Slider(
                          value: element.rotation.clamp(-180, 180).toDouble(), min: -180, max: 180,
                          onChangeStart: locked ? null : (_) => controller.checkpoint(),
                          onChanged: locked ? null : (double value) => controller.updateSelected((SlideElement e) => e.copyWith(rotation: value), recordHistory: false),
                        ),
                        Row(children: <Widget>[
                          Expanded(child: _sectionTitle(context, fa ? 'شفافیت' : 'Opacity')),
                          Text('${(element.opacity * 100).round()}%', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                        ]),
                        Slider(
                          value: element.opacity.clamp(0, 1).toDouble(), min: 0, max: 1,
                          onChangeStart: locked ? null : (_) => controller.checkpoint(),
                          onChanged: locked ? null : (double value) => controller.updateSelected((SlideElement e) => e.copyWith(opacity: value), recordHistory: false),
                        ),
                      ],
                    ),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'content',
                      title: fa ? 'محتوا و نوع عنصر' : 'Content & element type',
                      icon: FluentIcons.text_t_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        if (element.type == 'text' || element.type == 'card' || element.type == 'table' || element.type == 'chart' || element.type == 'icon') ...<Widget>[
                          TextFormField(
                            key: ValueKey<String>('element-content-${element.id}'),
                            initialValue: element.text,
                            enabled: !locked,
                            minLines: 3,
                            maxLines: 9,
                            onTap: controller.checkpoint,
                            onChanged: (String value) => controller.updateElement(element.id, (SlideElement e) => e.copyWith(text: value)),
                            decoration: InputDecoration(
                              hintText: element.type == 'chart'
                                  ? (fa ? 'هر ردیف: برچسب | مقدار' : 'Each row: Label | Value')
                                  : (element.type == 'table'
                                      ? (fa ? 'هر ردیف یک ردیف جدول؛ ستون‌ها با | جدا شوند' : 'One table row per line; separate columns with |')
                                      : (fa ? 'متن یا محتوای عنصر' : 'Element text or content')),
                              helperText: element.type == 'chart'
                                  ? (fa ? 'سطر اول عنوان ستون‌هاست؛ مقادیر عددی و برچسب‌ها را ویرایش کنید.' : 'The first row contains headers. Edit labels and numeric values.')
                                  : (element.type == 'table' ? (fa ? 'سطر اول سرستون است؛ ترتیب ستون‌ها در حالت RTL به‌صورت راست‌به‌چپ نمایش داده می‌شود.' : 'The first row is the header. RTL documents display columns right-to-left.') : null),
                              alignLabelWithHint: true,
                            ),
                          ),
                          if (element.type == 'chart') ...<Widget>[
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              key: ValueKey<String>('inspector-chart-type-${element.id}-${element.shape}'),
                              initialValue: const <String>{'column', 'bar', 'line'}.contains(element.shape) ? element.shape : 'column',
                              decoration: InputDecoration(labelText: fa ? 'نوع نمودار' : 'Chart type', isDense: true),
                              items: <DropdownMenuItem<String>>[
                                DropdownMenuItem<String>(value: 'column', child: Text(fa ? 'ستونی' : 'Column')),
                                DropdownMenuItem<String>(value: 'bar', child: Text(fa ? 'میله‌ای افقی' : 'Horizontal bar')),
                                DropdownMenuItem<String>(value: 'line', child: Text(fa ? 'خطی' : 'Line')),
                              ],
                              onChanged: locked ? null : (String? value) => controller.updateSelected((SlideElement e) => e.copyWith(shape: value ?? 'column')),
                            ),
                          ],
                          if (element.type == 'table') ...<Widget>[
                            const SizedBox(height: 10),
                            _sectionTitle(context, fa ? 'ساختار جدول' : 'Table structure'),
                            const SizedBox(height: 6),
                            Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                              OutlinedButton.icon(onPressed: locked ? null : controller.addTableRow, icon: const Icon(FluentIcons.table_insert_row_24_regular, size: 16), label: Text(fa ? 'افزودن ردیف' : 'Add row')),
                              OutlinedButton.icon(onPressed: locked ? null : controller.removeTableRow, icon: const Icon(FluentIcons.table_delete_row_24_regular, size: 16), label: Text(fa ? 'حذف ردیف' : 'Remove row')),
                              OutlinedButton.icon(onPressed: locked ? null : controller.addTableColumn, icon: const Icon(FluentIcons.table_insert_column_24_regular, size: 16), label: Text(fa ? 'افزودن ستون' : 'Add column')),
                              OutlinedButton.icon(onPressed: locked ? null : controller.removeTableColumn, icon: const Icon(FluentIcons.table_delete_column_24_regular, size: 16), label: Text(fa ? 'حذف ستون' : 'Remove column')),
                            ]),
                          ],
                          if (element.type == 'chart') ...<Widget>[
                            const SizedBox(height: 10),
                            _sectionTitle(context, fa ? 'داده‌های نمودار' : 'Chart data'),
                            const SizedBox(height: 6),
                            Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                              OutlinedButton.icon(onPressed: locked ? null : controller.addChartDataPoint, icon: const Icon(Icons.add_chart, size: 16), label: Text(fa ? 'افزودن داده' : 'Add data point')),
                              OutlinedButton.icon(onPressed: locked ? null : controller.removeChartDataPoint, icon: const Icon(Icons.remove_circle_outline, size: 16), label: Text(fa ? 'حذف داده' : 'Remove data point')),
                            ]),
                          ],
                          if (element.type == 'table' || element.type == 'chart' || element.type == 'text' || element.type == 'card') ...<Widget>[
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              key: ValueKey<String>('inspector-element-direction-${element.id}-${element.direction}'),
                              initialValue: const <String>{'rtl', 'ltr', 'auto'}.contains(element.direction) ? element.direction : 'auto',
                              decoration: InputDecoration(labelText: fa ? 'جهت نوشتار عنصر' : 'Element text direction', isDense: true),
                              items: <DropdownMenuItem<String>>[
                                DropdownMenuItem<String>(value: 'rtl', child: Text(fa ? 'راست‌به‌چپ (RTL)' : 'Right-to-left (RTL)')),
                                DropdownMenuItem<String>(value: 'ltr', child: Text(fa ? 'چپ‌به‌راست (LTR)' : 'Left-to-right (LTR)')),
                                DropdownMenuItem<String>(value: 'auto', child: Text(fa ? 'تشخیص خودکار' : 'Automatic')),
                              ],
                              onChanged: locked ? null : (String? value) => controller.updateSelected((SlideElement e) => e.copyWith(direction: value ?? 'auto')),
                            ),
                          ],
                          const SizedBox(height: 12),
                          _sectionTitle(context, fa ? 'اندازهٔ قلم' : 'Font size'),
                          Slider(
                            value: element.fontSize.clamp(8, 120).toDouble(), min: 8, max: 120,
                            onChangeStart: locked ? null : (_) => controller.checkpoint(),
                            onChanged: locked ? null : (double value) => controller.updateSelected((SlideElement e) => e.copyWith(fontSize: value), recordHistory: false),
                          ),
                          Row(children: <Widget>[
                            Expanded(child: OutlinedButton.icon(onPressed: locked ? null : () => controller.updateSelected((SlideElement e) => e.copyWith(bold: !e.bold)), icon: const Icon(Icons.format_bold), label: Text(fa ? 'پررنگ' : 'Bold'))),
                            const SizedBox(width: 7),
                            Expanded(child: OutlinedButton.icon(onPressed: locked ? null : () => controller.updateSelected((SlideElement e) => e.copyWith(italic: !e.italic)), icon: const Icon(Icons.format_italic), label: Text(fa ? 'ایتالیک' : 'Italic'))),
                          ]),
                          const SizedBox(height: 9),
                          Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                            _alignButton(context, fa ? 'راست' : 'Right', 'right', locked),
                            _alignButton(context, fa ? 'وسط' : 'Center', 'center', locked),
                            _alignButton(context, fa ? 'چپ' : 'Left', 'left', locked),
                          ]),
                        ],
                        if (element.type == 'image') ...<Widget>[
                          DropdownButtonFormField<String>(
                            key: ValueKey<String>('inspector-image-fit-${element.id}-${element.imageFit}'),
                            initialValue: element.imageFit == 'contain' ? 'contain' : 'cover',
                            decoration: InputDecoration(labelText: fa ? 'نحوهٔ قرارگیری تصویر' : 'Image fit mode', isDense: true),
                            items: <DropdownMenuItem<String>>[
                              DropdownMenuItem<String>(value: 'cover', child: Text(fa ? 'پرکردن کادر' : 'Cover')),
                              DropdownMenuItem<String>(value: 'contain', child: Text(fa ? 'نمایش کامل' : 'Contain')),
                            ],
                            onChanged: locked ? null : (String? value) => controller.updateSelected((SlideElement e) => e.copyWith(imageFit: value ?? 'cover')),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(onPressed: locked ? null : controller.insertImage, icon: const Icon(FluentIcons.image_edit_24_regular), label: Text(fa ? 'جایگزینی تصویر' : 'Replace image')),
                        ],
                        if (element.type == 'shape' || element.type == 'card') ...<Widget>[
                          DropdownButtonFormField<String>(
                            key: ValueKey<String>('inspector-element-shape-${element.id}-${element.shape}'),
                            initialValue: element.type == 'card' ? _normalizeCardStyle(element.shape) : (_shapeChoices.contains(element.shape) ? element.shape : 'rectangle'),
                            isExpanded: true,
                            decoration: InputDecoration(labelText: fa ? (element.type == 'card' ? 'چیدمان کارت' : 'شکل برداری') : (element.type == 'card' ? 'Card layout' : 'Vector shape'), isDense: true),
                            items: (element.type == 'card' ? _amitarCardStyleOptions.map((option) => option.$1).toList(growable: false) : _shapeChoices)
                                .map((String shape) => DropdownMenuItem<String>(value: shape, child: Text(element.type == 'card' ? _cardStyleLabel(shape, fa) : _shapeLabel(shape, fa), overflow: TextOverflow.ellipsis)))
                                .toList(growable: false),
                            onChanged: locked ? null : (String? value) => controller.updateSelected((SlideElement e) => e.copyWith(shape: value ?? (e.type == 'card' ? 'classic' : 'rectangle'))),
                          ),
                        ],
                      ],
                    ),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'appearance',
                      title: fa ? 'رنگ و ظاهر' : 'Color & appearance',
                      icon: FluentIcons.color_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        if (element.type != 'image') ...<Widget>[
                          Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                            _inspectorColorButton(context, fa ? 'رنگ متن' : 'Text color', element.textColor, 'textColor', locked),
                            _inspectorColorButton(context, fa ? 'رنگ داخل' : 'Fill color', element.fill, 'fill', locked),
                            _inspectorColorButton(context, fa ? 'رنگ حاشیه' : 'Outline color', element.borderColor, 'borderColor', locked),
                          ]),
                        ] else ...<Widget>[
                          Text(fa ? 'برای تصویر، حالت نمایش و جایگزینی در گروه «محتوا و نوع عنصر» قرار دارد؛ ضخامت و گوشهٔ حاشیه در همین بخش تنظیم می‌شود.' : 'Image fit and replacement are in Content & element type; border thickness and corner radius are configured here.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                          _inspectorColorButton(context, fa ? 'رنگ حاشیهٔ تصویر' : 'Image outline', element.borderColor, 'borderColor', locked),
                        ],
                        const SizedBox(height: 10),
                        Row(children: <Widget>[
                          Expanded(child: _sectionTitle(context, fa ? 'ضخامت حاشیه' : 'Border width')),
                          Text(element.borderWidth.toStringAsFixed(1), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                        ]),
                        Slider(
                          value: element.borderWidth.clamp(0, 24).toDouble(), min: 0, max: 24,
                          onChangeStart: locked ? null : (_) => controller.checkpoint(),
                          onChanged: locked ? null : (double value) => controller.updateSelected((SlideElement e) => e.copyWith(borderWidth: value), recordHistory: false),
                        ),
                        if (element.type == 'shape' || element.type == 'card' || element.type == 'image') ...<Widget>[
                          Row(children: <Widget>[
                            Expanded(child: _sectionTitle(context, fa ? 'گردی گوشه‌ها' : 'Corner radius')),
                            Text(element.radius.toStringAsFixed(0), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                          ]),
                          Slider(
                            value: element.radius.clamp(0, 120).toDouble(), min: 0, max: 120,
                            onChangeStart: locked ? null : (_) => controller.checkpoint(),
                            onChanged: locked ? null : (double value) => controller.updateSelected((SlideElement e) => e.copyWith(radius: value), recordHistory: false),
                          ),
                        ],
                        if (element.type == 'shape' || element.type == 'card') ...<Widget>[
                          TextFormField(
                            key: ValueKey<String>('inspector-gradient-${element.id}-${element.fillGradient}'),
                            initialValue: element.fillGradient,
                            enabled: !locked,
                            decoration: InputDecoration(
                              labelText: fa ? 'گرادیان پیشرفتهٔ داخل' : 'Advanced fill gradient',
                              hintText: 'linear-gradient(135deg, #2869CE, #8265E8)',
                              helperText: fa ? 'اختیاری؛ خالی‌گذاشتن، رنگ ساده را فعال می‌کند.' : 'Optional; leave empty to use the solid fill color.',
                              isDense: true,
                            ),
                            onTap: locked ? null : controller.checkpoint,
                            onFieldSubmitted: (String raw) {
                              final String value = raw.trim();
                              if (value.isEmpty || value.startsWith('linear-gradient') || value.startsWith('radial-gradient')) {
                                controller.updateSelected((SlideElement e) => e.copyWith(fillGradient: value));
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            key: ValueKey<String>('inspector-shadow-${element.id}-${element.boxShadow}'),
                            initialValue: element.boxShadow,
                            enabled: !locked,
                            decoration: InputDecoration(
                              labelText: fa ? 'سایهٔ CSS (اختیاری)' : 'CSS shadow (optional)',
                              hintText: '0 8px 24px #00000022',
                              isDense: true,
                            ),
                            onTap: locked ? null : controller.checkpoint,
                            onFieldSubmitted: (String raw) => controller.updateSelected((SlideElement e) => e.copyWith(boxShadow: raw.trim())),
                          ),
                        ],
                      ],
                    ),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'animation',
                      title: fa ? 'انیمیشن و زمان‌بندی عنصر' : 'Element animation & timing',
                      icon: FluentIcons.gif_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        TextFormField(
                          key: ValueKey<String>('inspector-element-animation-duration-${element.id}-${element.animationDuration}'),
                          initialValue: _formatAnimationSeconds(element.animationDuration),
                          enabled: !locked,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: false),
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            labelText: fa ? 'زمان اجرا (ثانیه)' : 'Duration (seconds)',
                            helperText: fa ? 'فقط مقدار دلخواه را وارد کنید؛ محدود به گزینه‌های آماده نیست.' : 'Enter a custom duration. Preset choices are intentionally omitted.',
                            isDense: true,
                          ),
                          onTap: locked ? null : controller.checkpoint,
                          onFieldSubmitted: (String raw) {
                            final double? value = double.tryParse(raw.trim().replaceAll(',', '.'));
                            if (value != null && value.isFinite && value >= 0) controller.setSelectedAnimationDuration(value);
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          key: ValueKey<String>('inspector-element-animation-${element.id}-${element.animation}'),
                          initialValue: const <String>{'none','fade','slide','pulse','rotate','bounce','zoom','blur','drop','wipe','glow','float','elastic','typewriter','swing','flip','pop','stretch','reveal','drift','wave'}.contains(element.animation) ? element.animation : 'none',
                          isExpanded: true,
                          decoration: InputDecoration(labelText: fa ? 'افکت ورود' : 'Entrance effect', isDense: true),
                          items: <String>['none','fade','slide','pulse','rotate','bounce','zoom','blur','drop','wipe','glow','float','elastic','typewriter','swing','flip','pop','stretch','reveal','drift','wave']
                              .map((String value) => DropdownMenuItem<String>(value: value, child: Text(_animationLabel(value, fa))))
                              .toList(growable: false),
                          onChanged: locked ? null : (String? value) => controller.setSelectedAnimation(value ?? 'none'),
                        ),
                      ],
                    ),
                    _groupCard(
                      context,
                      identity: panelIdentity,
                      group: 'arrange',
                      title: fa ? 'لایه‌ها و عملیات' : 'Layers & actions',
                      icon: FluentIcons.layer_24_regular,
                      initiallyExpanded: true,
                      children: <Widget>[
                        Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                          OutlinedButton.icon(onPressed: locked ? null : controller.duplicateSelected, icon: const Icon(FluentIcons.copy_24_regular, size: 16), label: Text(fa ? 'تکثیر' : 'Duplicate')),
                          OutlinedButton.icon(onPressed: controller.toggleSelectedLock, icon: Icon(locked ? FluentIcons.lock_open_24_regular : FluentIcons.lock_closed_24_regular, size: 16), label: Text(locked ? (fa ? 'بازکردن قفل' : 'Unlock') : (fa ? 'قفل' : 'Lock'))),
                          OutlinedButton.icon(onPressed: locked ? null : controller.bringSelectedForward, icon: const Icon(FluentIcons.arrow_up_24_regular, size: 16), label: Text(fa ? 'جلوتر' : 'Forward')),
                          OutlinedButton.icon(onPressed: locked ? null : controller.sendSelectedBackward, icon: const Icon(FluentIcons.arrow_down_24_regular, size: 16), label: Text(fa ? 'عقب‌تر' : 'Backward')),
                          FilledButton.tonalIcon(onPressed: locked ? null : controller.removeSelected, icon: const Icon(FluentIcons.delete_24_regular, size: 16), label: Text(fa ? 'حذف عنصر' : 'Delete element')),
                        ]),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
                ),
              ),
            ),
          );
        },
      );

  static final List<String> _shapeChoices = _amitarShapeOptions.map((option) => option.$1).toList(growable: false);

  Widget _groupCard(
    BuildContext context, {
    required String identity,
    required String group,
    required String title,
    required IconData icon,
    required List<Widget> children,
    bool initiallyExpanded = false,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey<String>('inspector-group-$group-$identity'),
      margin: const EdgeInsets.only(bottom: 8),
      color: scheme.surfaceContainerLow.withValues(alpha: .72),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          maintainState: true,
          tilePadding: const EdgeInsetsDirectional.symmetric(horizontal: 11),
          childrenPadding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 13),
          leading: Icon(icon, size: 19, color: scheme.primary),
          title: Text(title, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
          children: children,
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
      );

  Widget _numberField(BuildContext context, SlideElement element, String label, double value, bool locked, ValueChanged<double> onCommit) => TextFormField(
        key: ValueKey<String>('number-${element.id}-$label'),
        initialValue: value.toStringAsFixed(0),
        enabled: !locked,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        textAlign: TextAlign.center,
        decoration: InputDecoration(labelText: label, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10)),
        onFieldSubmitted: (String raw) {
          final double? parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
          if (parsed != null && parsed.isFinite) onCommit(parsed);
        },
      );

  Widget _inspectorColorButton(BuildContext context, String label, String value, String target, bool locked) => OutlinedButton.icon(
        onPressed: locked ? null : () => unawaited(_showElementColorPicker(context, controller, target: target)),
        icon: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: _color(value), shape: BoxShape.circle, border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
        ),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        ),
      );

  Widget _colorSwatches(BuildContext context, List<String> colors, ValueChanged<String> onSelect, {bool disabled = false}) => Padding(
        padding: const EdgeInsets.only(top: 7),
        child: Wrap(spacing: 8, runSpacing: 8, children: colors.map((String color) => InkWell(
          onTap: disabled ? null : () => onSelect(color),
          borderRadius: BorderRadius.circular(20),
          child: Container(width: 28, height: 28, decoration: BoxDecoration(
            color: _color(color), shape: BoxShape.circle,
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 1.2),
          )),
        )).toList()),
      );

  Widget _alignButton(BuildContext context, String label, String alignment, bool locked) => OutlinedButton(
        onPressed: locked ? null : () => controller.updateSelected((SlideElement e) => e.copyWith(alignment: alignment)),
        child: Text(label),
      );

  String _animationLabel(String value, bool fa) {
    const Map<String, (String, String)> labels = <String, (String, String)>{
      'none': ('بدون انیمیشن', 'None'), 'fade': ('محو', 'Fade'), 'slide': ('لغزش', 'Slide'),
      'pulse': ('تپش', 'Pulse'), 'rotate': ('چرخش', 'Rotate'), 'bounce': ('جهش', 'Bounce'),
      'zoom': ('بزرگ‌نمایی', 'Zoom'), 'blur': ('تاری', 'Blur'), 'drop': ('سقوط', 'Drop'),
      'wipe': ('پاک‌شونده', 'Wipe'), 'glow': ('درخشش', 'Glow'), 'float': ('شناور', 'Float'),
      'elastic': ('الاستیک', 'Elastic'), 'typewriter': ('تایپ‌شونده', 'Typewriter'), 'swing': ('تاب‌خوردن', 'Swing'),
      'flip': ('برگشت', 'Flip'), 'pop': ('ظاهرشدن', 'Pop'), 'stretch': ('کشیدگی', 'Stretch'),
      'reveal': ('آشکارسازی', 'Reveal'), 'drift': ('رانش', 'Drift'), 'wave': ('موج', 'Wave'),
    };
    final (String faLabel, String enLabel) = labels[value] ?? (value, value);
    return fa ? faLabel : enLabel;
  }

  String _elementTypeLabel(String type, bool fa) => switch (type) {
    'text' => fa ? 'متن' : 'Text',
    'image' => fa ? 'تصویر' : 'Image',
    'shape' => fa ? 'شکل' : 'Shape',
    'card' => fa ? 'کارت' : 'Card',
    'table' => fa ? 'جدول' : 'Table',
    'chart' => fa ? 'نمودار' : 'Chart',
    'icon' => fa ? 'آیکون' : 'Icon',
    _ => fa ? 'عنصر' : 'Element',
  };

  IconData _elementTypeIcon(String type) => switch (type) {
    'text' => FluentIcons.text_t_24_regular,
    'image' => FluentIcons.image_24_regular,
    'shape' => FluentIcons.shapes_24_regular,
    'card' => FluentIcons.card_ui_24_regular,
    'table' => FluentIcons.table_24_regular,
    'chart' => FluentIcons.chart_multiple_24_regular,
    'icon' => FluentIcons.star_24_regular,
    _ => FluentIcons.select_object_24_regular,
  };

  String _shapeLabel(String shape, bool fa) {
    for (final (String id, String labelFa, String labelEn) in _amitarShapeOptions) {
      if (id == shape) return fa ? labelFa : labelEn;
    }
    return shape;
  }

  Color _color(String hex) {
    try {
      final String value = hex.replaceFirst('#', '');
      return Color(int.parse(value.length == 6 ? 'FF$value' : value, radix: 16));
    } catch (_) {
      return Colors.transparent;
    }
  }
}

// ============================================================================
// WIDGETS — slide thumbnail
// ============================================================================

class SlideThumbnail extends StatelessWidget {
  const SlideThumbnail({
    required this.slide,
    required this.slideWidth,
    required this.slideHeight,
    this.animateElements = false,
    super.key,
  });

  final SlideModel slide;
  final double slideWidth;
  final double slideHeight;
  final bool animateElements;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (BuildContext context, BoxConstraints constraints) {
      final double availableWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : slideWidth;
      final double availableHeight = constraints.maxHeight.isFinite ? constraints.maxHeight : slideHeight;
      final double scale = math.min(availableWidth / slideWidth, availableHeight / slideHeight).clamp(.001, 1.0).toDouble();
      final List<SlideElement> ordered = slide.elements.where((SlideElement e) => e.visible).toList()..sort((SlideElement a, SlideElement b) => a.zIndex.compareTo(b.zIndex));
      final List<SlideElement> backgroundElements = ordered.where((SlideElement element) => element.isBackgroundLayer).toList(growable: false);
      final List<SlideElement> foregroundElements = ordered.where((SlideElement element) => !element.isBackgroundLayer).toList(growable: false);
      return SizedBox(
        width: slideWidth * scale,
        height: slideHeight * scale,
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: slideWidth,
            maxWidth: slideWidth,
            minHeight: slideHeight,
            maxHeight: slideHeight,
            child: SizedBox(
              width: slideWidth,
              height: slideHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(slide.canvasRadius > 0 ? slide.canvasRadius : 7),
                  boxShadow: slide.canvasShadow.isEmpty ? const <BoxShadow>[] : _amitarBoxShadows(slide.canvasShadow, 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(slide.canvasRadius > 0 ? slide.canvasRadius : 7),
                  child: Stack(
                    key: const ValueKey<String>('slide-thumbnail-layer-stack'),
                    clipBehavior: Clip.hardEdge,
                    children: <Widget>[
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SlideTemplateBackgroundPainter(slide),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  if (slide.backgroundImageData.isNotEmpty)
                    Positioned.fill(child: IgnorePointer(child: Image.memory(
                      base64Decode(slide.backgroundImageData), fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true,
                      errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) => const SizedBox.expand(),
                    ))),
                  for (final SlideElement element in backgroundElements)
                    _ElementView(
                      key: ValueKey<String>('preview-${element.id}'),
                      element: element,
                      selected: false,
                      interactive: false,
                      animate: animateElements,
                      onSelect: () {},
                      onMoveStart: () {},
                      onMove: (_) {},
                      onResizeStart: () {},
                      onResize: (_) {},
                    ),
                  for (final SlideElement element in foregroundElements)
                    _ElementView(
                      key: ValueKey<String>('preview-${element.id}'),
                      element: element,
                      selected: false,
                      interactive: false,
                      animate: animateElements,
                      onSelect: () {},
                      onMoveStart: () {},
                      onMove: (_) {},
                      onResizeStart: () {},
                      onResize: (_) {},
                    ),
                  Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _SlideBorderPainter(slide)))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });

}

// ============================================================================
// WIDGETS — thumbnail strip
// ============================================================================

class SlideThumbnails extends StatelessWidget {
  const SlideThumbnails({required this.controller, this.horizontal = false, this.compact = false, super.key});
  final AppController controller;
  final bool horizontal;
  final bool compact;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (BuildContext context, Widget? child) {
      final List<Widget> items = List<Widget>.generate(controller.document.slides.length, (int index) {
        final bool selected = controller.selectedSlideIndex == index;
        final slide = controller.document.slides[index];
        return InkWell(
          onTap: () => controller.selectSlide(index),
          borderRadius: BorderRadius.circular(compact ? 10 : 14),
          child: AnimatedContainer(
            duration: _motionEnabled(context, controller) ? const Duration(milliseconds: 180) : Duration.zero,
            curve: Curves.easeOutCubic,
            width: horizontal ? 142 : double.infinity,
            height: horizontal ? 82 : compact ? 56 : 112,
            margin: compact ? const EdgeInsets.symmetric(horizontal: 2, vertical: 3) : const EdgeInsets.all(7),
            padding: EdgeInsets.all(compact ? 3 : 5),
            decoration: BoxDecoration(
              color: selected ? Theme.of(context).colorScheme.primary.withValues(alpha: .12) : Theme.of(context).colorScheme.surface.withValues(alpha: .65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .5), width: selected ? 2 : 1),
            ),
            child: Stack(children: <Widget>[
              Positioned.fill(child: SlideThumbnail(slide: slide, slideWidth: controller.document.width, slideHeight: controller.document.height)),
              PositionedDirectional(
                start: 5,
                bottom: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      _localizeDigits((index + 1).toString(), controller.localeCode == 'fa'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 8 : 10,
                      ),
                    ),
                  ),
                ),
              ),
              if (slide.hidden) const PositionedDirectional(start: 4, top: 4, child: Icon(Icons.visibility_off_outlined, size: 14)),
            ]),
          ),
        );
      });
      return horizontal ? ListView(scrollDirection: Axis.horizontal, children: items) : ListView(children: items);
    },
  );
}

// ============================================================================
// APPLICATION ROOT — public app widget
// ============================================================================

class AmitarSlidesApp extends StatelessWidget {
  const AmitarSlidesApp({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final Locale locale = Locale(controller.localeCode);
        final ThemeMode mode = controller.themeMode;
        return MaterialApp(
          title: 'AmitarSlides',
          debugShowCheckedModeBanner: false,
          locale: locale,
          supportedLocales: const <Locale>[Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.build(controller.paletteId, Brightness.light, isPersian: controller.localeCode == 'fa', interfaceDensity: controller.interfaceDensity, glassEnabled: controller.glassEffectsEnabled, highContrast: controller.highContrast),
          darkTheme: AppTheme.build(controller.paletteId, Brightness.dark, isPersian: controller.localeCode == 'fa', interfaceDensity: controller.interfaceDensity, glassEnabled: controller.glassEffectsEnabled, highContrast: controller.highContrast),
          themeMode: mode,
          themeAnimationDuration: controller.reduceMotion || !controller.animationsEnabled || (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          builder: (BuildContext context, Widget? child) {
            final MediaQueryData media = MediaQuery.of(context);
            final Widget content = Directionality(
              textDirection: controller.localeCode == 'fa' ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            );
            // Keep logical expansion mild on phones. A smaller factor makes the physical UI
            // larger and leaves tablet/desktop layout at native Flutter scale.
            if (media.size.shortestSide >= 600) return content;
            final double width = media.size.width;
            final double height = media.size.height;
            const double mobileLayoutFactor = 1.18;
            const double mobileVisualFactor = 1 / mobileLayoutFactor;
            // Layout against the expanded logical viewport first, then scale it
            // back to the physical viewport. The expanded MediaQuery keeps responsive
            // controls, dialogs and bottom sheets consistent with the allocated size.
            final MediaQueryData mobileMedia = media.copyWith(
              size: Size(width * mobileLayoutFactor, height * mobileLayoutFactor),
              padding: media.padding * mobileLayoutFactor,
              viewPadding: media.viewPadding * mobileLayoutFactor,
              viewInsets: media.viewInsets * mobileLayoutFactor,
              systemGestureInsets: media.systemGestureInsets * mobileLayoutFactor,
            );
            return ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: width * mobileLayoutFactor,
                maxWidth: width * mobileLayoutFactor,
                minHeight: height * mobileLayoutFactor,
                maxHeight: height * mobileLayoutFactor,
                child: Transform.scale(
                  scale: mobileVisualFactor,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width * mobileLayoutFactor,
                    height: height * mobileLayoutFactor,
                    child: MediaQuery(data: mobileMedia, child: content),
                  ),
                ),
              ),
            );
          },
          home: EditorScreen(controller: controller),
        );
      },
    );
  }
}
