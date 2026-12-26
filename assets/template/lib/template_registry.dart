// Canonical public entry point for all built-in native-Dart presentation families.
// The family catalogue and composition builder live only in assets/template/.
import 'families/family_catalog.dart';
import 'template_family_builder.dart';

export 'families/family_catalog.dart' show nativeTemplateFamilySpecs;
export 'template_family_builder.dart'
    show
        buildNativeRecoveryLayouts,
        buildNativeTemplateBundles,
        nativeFamilyCount,
        nativeFamilySlideCount,
        nativeTemplateVariantCount;

final List<Map<String, Object?>> nativeTemplateBundles = buildNativeTemplateBundles(
  familySpecs: nativeTemplateFamilySpecs,
);
