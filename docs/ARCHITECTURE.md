<div align="center">
  <img src="../assets/brand/AmitarSlides-logo.png" alt="AmitarSlides logo" width="150" />
  <h1>Architecture & Development</h1>
  <p><strong>Document model, Dart catalogue, layout engine, and maintenance contracts</strong></p>
  <p><a href="ARCHITECTURE.fa.md">معماری فارسی</a> · <a href="../README.md">Project overview</a></p>
</div>

---

## Architectural overview

AmitarSlides is a Flutter application built around a shared presentation document model. The UI, domain model, storage, and export services operate as one product. A template is not a static picture; it is a collection of slide definitions, editable objects, and design tokens that are materialized into `SlideModel` and `SlideElement` instances when applied.

```text
UI / Ribbon / Gallery
        │
        ▼
AppController ─── History / Selection / Autosave
        │
        ├── PresentationDocument / SlideModel
        │       └── SlideElement (text, shape, image, card, table, chart)
        │
        ├── Native Template Catalogue
        │       ├── assets/template/lib/families/*.dart
        │       ├── family_catalog.dart
        │       ├── template_family_builder.dart
        │
        └── Export Services (HTML / PDF / PPTX / Print)
```

## Project layers

| Path | Responsibility |
|---|---|
| `lib/amitar_slides.dart` | App controller, domain models, canvas, gallery, persistence, and export services |
| `lib/tools/` | Ribbon and editor interfaces for insertion, arrangement, animation, data, and slide management |
| `assets/template/lib/families/` | 44 bilingual topic-family modules |
| `assets/template/lib/families/family_catalog.dart` | Official family ordering and catalogue |
| `assets/template/lib/template_family_builder.dart` | Builds twenty native outlines and twenty visual layouts per family |
| `assets/template/lib/template_registry.dart` | Public entry point for canonical template sources |
| `test/` | Model, family, direction, persistence, UI, and export tests |

## Template lifecycle and working sessions

Built-in templates are immutable, read-only sources. Applying one creates an independent working document linked to its source through `sourceTemplateId`. The runtime-only `templateSessionUncommitted` state prevents autosave from persisting that working session until the user explicitly saves an `.amslides` project. Exports remain available during the temporary session and do not commit it. Saving as a personal template stores a separate snapshot in the personal library or an `.amtemplate` package without implicitly saving the open project.

Undo/redo history retains the temporary-session marker alongside document snapshots, so undo or redo cannot accidentally convert an unsaved built-in-template session into an autosaved project. An explicit project save commits the history session for subsequent edits and recovery.

## Document model and editability

`PresentationDocument` stores an ordered collection of slides. Each `SlideModel` has a stable ID, title, background, transition, transition duration, and elements. Each `SlideElement` has a stable ID, type, geometry, stacking order, visibility/lock state, style, content, and animation properties.

Tables and charts are not flattened into a picture or plain text. Their data remains in the element model, allowing data points, rows, and columns to be edited through commands that participate in undo/redo. Export targets can impose feature limits; these are documented in the export guide.

## Dart family contract

Each family module exposes a specification function containing an ID, Persian/English name and description, visual group, accent color, and three values for dimensions, metrics, scenarios, risks, and actions. It must also provide exactly twenty slide titles and twenty slide-focus statements in each language. Keep subject-specific content in the family module; do not replace specialist material with repeated generic prose.

The Builder turns the specification into twenty semantic outlines and four variants (two languages × two themes). Layout roles vary from cover to table, chart, line graph, risk matrix, chapter divider, and closing slide. If a family source becomes incomplete, recovery must preserve a valid deck shape and must not blank the entire gallery.

Families with a fully authored narrative can also provide optional slide-level content: `slidePurposesFa/En` for each slide description, `slidePointsFa/En` and `slideDetailsFa/En` for three key points and their explanations, and `speakerNotesFa/En` for presenter notes. Each matrix must contain exactly twenty rows with three non-empty strings per row. The `preserveAuthoredOrder` flag keeps the authored sequence; otherwise deterministic family-specific ordering is applied. The AmitarSlides product-introduction family uses this path so its story remains coherent from opening to closing.

## Language and geometry contracts

- Persian uses `direction: rtl`, Persian fonts, and right-to-left reading/alignment.
- English uses `direction: ltr`, Latin fonts, and left-to-right reading/alignment.
- Layout geometry is authored on a 1600×900 reference canvas. RTL mirroring is applied at the appropriate group/object level without corrupting logical order.
- Chart/table labels, headers, direction, and accessible text must follow the selected document language.
- Element IDs must be unique within a slide; dimensions must be positive and finite.

## Motion and visual design

Each object can have its own animation and duration; each slide owns its transition. Motion should support narrative order rather than decorate every object. System and app reduced-motion settings take precedence. Seven visual identity groups distinguish families through vector motifs and geometry, not color alone.

## Canonical source rules

- Authored family sources live only under `assets/template/` (local Dart package); do not move Dart family modules into `lib/`.
- The canonical registry lives at `assets/template/lib/template_registry.dart` and is imported through `package:amitar_template_core/template_registry.dart`; no duplicated registry copy is kept under the application `lib/`.
- No generator script, platform-scaffold helper, or standalone verification script ships in the project. The static registry bridge is produced and included as part of the maintained source tree.
- The four earlier reference documents are not runtime inputs or dependencies and must not be reintroduced.
- Product documentation is limited to five core document sets with Persian/English counterparts. Legal notices and third-party licenses remain separate and must be preserved.

## Safe-change checklist

1. Keep family IDs stable and unique. 2. Review all twenty titles and focus statements in both languages. 3. Author content for the family's own domain. 4. Review all twenty visual compositions. 5. Check RTL/LTR on-canvas and in exports. 6. Edit chart/table data through the Tools tab. 7. Run template, model, and export tests. 8. Keep the canonical registry entry point under `assets/template/lib/` and keep the root `pubspec.yaml` path dependency pointed at `assets/template`.

---

**Made with <img src="../assets/brand/heart-beat.gif" width="20" height="20" alt="Beating heart" style="vertical-align:middle" /> by Seyed Amir Mohammad Emami**
