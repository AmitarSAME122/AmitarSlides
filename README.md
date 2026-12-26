<div align="center">
  <img src="assets/brand/AmitarSlides-logo.png" alt="AmitarSlides primary logo" width="220" />
  <h1>AmitarSlides</h1>
  <p><strong>A native, bilingual workspace for designing, editing, and presenting slides.</strong></p>
  <p>From a topic-specific template family or a blank canvas to a reviewed, editable presentation.</p>
  <p><a href="README.fa.md">مستندات فارسی</a></p>
  <p>
    <img src="https://img.shields.io/badge/Cross--Platform-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android%20%7C%20iOS%20%7C%20Web-2ea44f?style=for-the-badge&amp;logo=flutter&amp;logoColor=white" alt="Cross-Platform targets: Windows, macOS, Linux, Android, iOS, Web" />
  </p>
  <p>
    <img src="https://img.shields.io/badge/Version-1.0.0-2563EB?style=flat-square" alt="Version 1.0.0" />
    <img src="https://img.shields.io/badge/Flutter-3.50.1%2B-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter 3.50.1 or newer" />
    <img src="https://img.shields.io/badge/Dart-3.14%2B-0175C2?style=flat-square&amp;logo=dart&amp;logoColor=white" alt="Dart 3.14 or newer" />
    <img src="https://img.shields.io/badge/Source%20License-MIT-6D5BD0?style=flat-square" alt="MIT source license" />
    <img src="https://img.shields.io/badge/Font%20License-OFL%201.1-16865A?style=flat-square" alt="SIL Open Font License 1.1 for bundled fonts" />
    <img src="https://img.shields.io/badge/Template%20Families-44-0F9D8A?style=flat-square" alt="44 template families" />
  </p>

  ---
  
  <img src="assets/brand/AmitarSlides-Poster.fa.png" alt="AmitarSlides product poster" width="760" />
  <p>
  <img
    src="https://img.shields.io/badge/Creator-Seyed%20Amir%20Mohammad%20Emami-2563EB?style=flat-square"
    alt="Creator: Seyed Amir Mohammad Emami"/>
</p>
</div>

---

## At a glance

| Item | Project information |
|---|---|
| Product | **AmitarSlides** |
| Release line | **1.0.0** — version intentionally preserved |
| Application framework | Flutter |
| Language and layout | Persian RTL and English LTR, with independent paragraph direction and alignment |
| Native template catalogue | **44 families · 176 variants · 3,520 authored template slides** |
| Editable project | `.amslides` |
| Personal template | `.amtemplate` |
| Export formats | HTML, PDF, PowerPoint (`.pptx`) |
| Source license | MIT; bundled fonts retain their separate SIL OFL 1.1 terms |

> **Platform-status note:** The badge above describes the product's target platforms. In this source snapshot, complete runner folders are present for **Windows, Android, and Web**. The iOS, Linux, and macOS directories are placeholders and still require their native runners and host-specific release testing. The badge is not a claim that six platform builds have been tested or published.

## Product overview

**AmitarSlides** is a Flutter-based presentation workspace. A presentation is stored as a structured document containing independent slides and editable objects—not as a single flattened picture. The workspace brings authoring, layout control, data presentation, review, saving, and export into one workflow.

The editor supports two primary writing directions: Persian right-to-left (RTL) and English left-to-right (LTR). Document direction, paragraph direction, and physical alignment remain separate settings, helping mixed-script titles, URLs, tables, and chart labels retain their intended layout.

<img src="assets/brand/AmitarSlides-Poster.fa-2.png" alt="AmitarSlides product poster" width="760" />

## Template-family catalogue

The native catalogue contains **43 subject-specific families** plus one dedicated family introducing AmitarSlides itself: **44 families in total**.

| Group | Example subject areas | Families |
|---|---|---:|
| Learning and knowledge | Education and learning | 1 |
| Business and organizations | Administration, finance, accounting, marketing, sales, HR, projects, operations, strategy, entrepreneurship, economics, banking, customer experience | 13 |
| Government, law, health, and social impact | Public health, medicine, law, public policy, social impact | 5 |
| Science, engineering, and built environment | Science, engineering, construction, architecture, energy, environment, agriculture, facilities | 8 |
| Technology, digital, and communications | Technology, software, AI, security, cloud, networking, product design, media, publishing | 9 |
| Mobility, commerce, and services | Logistics, transport, tourism, retail, events | 5 |
| Culture and performance | Arts, culture, sports | 2 |
| **Subject-family subtotal** | | **43** |
| Product introduction | AmitarSlides introduction | 1 |
| **Total** | | **44** |

Each family provides four variants: Persian light, Persian dark, English light, and English dark. With 20 slides per variant, the catalogue contains **176 presentation variants and 3,520 authored template slides**. Family content and slide composition are tailored to each subject rather than relying on a single generic sequence.

### Dedicated AmitarSlides introduction deck

The product-introduction family contains a specific 20-slide narrative: product promise, value, roadmap, audiences, document model, template catalogue, charts, tables, editor workspace, object editing, RTL/LTR behavior, motion, quality review, saving, delivery workflow, HTML, PDF and PowerPoint, input methods, idea-to-file workflow, and closing summary. Its Persian and English copy, point details, and speaker notes are authored for this product family.

## Core capabilities

- **Template gallery:** browse and search native families, then choose content language and light/dark presentation styling.
- **Blank-deck authoring:** start with an empty presentation without accepting a preset layout.
- **Editable slide objects:** work with text, shapes, cards, images, tables, charts, and graphs as independent document elements.
- **Layout and layers:** move, resize, rotate, align, reorder, lock, and hide selected objects.
- **Background and slide frame:** customize slide background, template backplates, grid visibility, border color, border width, and corner radius.
- **Data authoring:** insert and edit tables and chart data, including labels and values.
- **Motion:** configure object animations and slide transitions independently.
- **Typography and direction:** control font, size, weight, text direction, and left/center/right/justified alignment.
- **Project continuity:** save and reopen `.amslides` projects; save personal `.amtemplate` copies without overwriting built-in families.
- **Presentation and export:** deliver static HTML, host-compatible PDF, or editable PowerPoint objects where the export mapping supports them.

## Suggested workflow

1. Define the objective and audience.
2. Choose a subject family or start with a blank deck.
3. Replace sample copy and sample data with reviewed content.
4. Add, remove, and reorder slides; edit their objects, backgrounds, and frames.
5. Review RTL/LTR, typography, table and chart labels, spacing, and slide order.
6. Save the editable project as `.amslides`, then export a delivery copy for the intended destination.

## Saving and export formats

| Format | Purpose | Important behavior |
|---|---|---|
| `.amslides` | Editable project source | Reopen the same presentation and continue editing. |
| `.amtemplate` | Reusable personal template | A separate copy; it does not replace the project file. Built-in families are not overwritten. |
| HTML | Browser presentation | Static presentation with slide navigation; no editing interface is included. |
| PDF | Sharing and print | On Web, the browser print dialog opens. On native hosts, HTML-to-PDF is used when available; otherwise a Canvas raster fallback preserves page geometry and visible placement, but text is not selectable. |
| PowerPoint (`.pptx`) | Continued editing in presentation software | Supported objects are mapped to separate OOXML elements. Advanced effects and some font/chart behavior can vary between applications. Review the exported file in a compatible presentation app before delivery. |

## Platform targets and runner status

| Platform | Status in this source snapshot | Release note |
|---|---|---|
| Windows | Runner present | Build and test on Windows. |
| Android | Runner present | Build and test on Android devices/emulators. |
| Web | Runner present | Validate browser behavior, printing, and download permissions. |
| iOS | Placeholder | Requires native runner setup, macOS, Xcode, signing, and device/simulator validation. |
| Linux | Placeholder | Requires native desktop runner setup and Linux build dependencies. |
| macOS | Placeholder | Requires native runner setup, macOS, Xcode, and signing. |

Runner presence is not equivalent to a successful release build. Do not mark an operating system as fully supported until its runner, build, launch, file operations, and export paths have been tested on the corresponding host.

## Project structure

```text
AmitarSlides/
├── assets/
│   ├── brand/                 # Product logo, poster, and creator signature
│   ├── fonts/                 # Bundled fonts, OFL text, and third-party notices
│   └── template/              # Local Dart package: amitar_template_core
│       └── lib/
│           ├── families/      # 44 native family specifications + catalogue
│           ├── template_family_builder.dart
│           └── template_registry.dart
├── lib/
│   ├── amitar_slides.dart     # Document model, controller, canvas, and app flow
│   ├── services/              # Persistence and export services
│   └── tools/                 # Ribbon and editing tools
├── test/                      # Model, gallery, editor, and export regression tests
├── docs/                      # Four further bilingual documentation sets
├── android/ windows/ web/     # Runners included in this snapshot
├── ios/ linux/ macos/         # Placeholder directories in this snapshot
└── pubspec.yaml
```

The canonical template family specifications and registry live in `assets/template/` and are imported through `package:amitar_template_core/template_registry.dart`. Family modules are not duplicated in the root app's `lib/` directory. This source package does not include auxiliary generator or release-validation scripts.

## Developer quick start

The SDK constraints are declared in `pubspec.yaml`: Flutter **3.50.1 or newer** and Dart **3.14 or newer**.

```bash
flutter pub get
dart format lib assets/template/lib test
flutter analyze
flutter test
```

Run the application on a platform with a complete runner. For the runners included in this snapshot:

```bash
flutter run -d windows
flutter build windows --release
flutter build web --release
flutter build apk --release
```

For iOS, Linux, or macOS, create and review the platform runner on its required host before treating that target as release-ready. See [Exports and release](docs/EXPORTS_AND_RELEASE.md) for the release quality gate.

## The five core documentation sets

| Document set | فارسی | English |
|---|---|---|
| Product overview | [معرفی محصول](README.fa.md) | This document |
| User guide | [راهنمای کاربر](docs/USER_GUIDE.fa.md) | [User guide](docs/USER_GUIDE.md) |
| Template catalogue | [کاتالوگ خانواده‌ها](docs/TEMPLATE_CATALOG.fa.md) | [Template catalogue](docs/TEMPLATE_CATALOG.md) |
| Architecture | [معماری و توسعه](docs/ARCHITECTURE.fa.md) | [Architecture](docs/ARCHITECTURE.md) |
| Exports and release | [خروجی، کیفیت و انتشار](docs/EXPORTS_AND_RELEASE.fa.md) | [Exports and release](docs/EXPORTS_AND_RELEASE.md) |

## Licensing at a glance

<table>
  <thead>
    <tr><th>Component</th><th>License</th><th>Notice / source</th></tr>
  </thead>
  <tbody>
    <tr><td><strong>AmitarSlides application source and original project documentation</strong></td><td><img src="https://img.shields.io/badge/MIT-6D5BD0?style=flat-square" alt="MIT" /></td><td><a href="LICENSE">LICENSE</a></td></tr>
    <tr><td><strong>Bundled Noto and Tinos font software</strong></td><td><img src="https://img.shields.io/badge/SIL%20OFL-1.1-16865A?style=flat-square" alt="SIL Open Font License 1.1" /></td><td><a href="assets/fonts/OFL-1.1.txt">OFL-1.1.txt</a> · <a href="assets/fonts/THIRD_PARTY_NOTICES.md">Font notices</a></td></tr>
    <tr><td><strong>Flutter and Dart third-party packages</strong></td><td>Each package's own upstream license</td><td>See the relevant package's published license and notices.</td></tr>
  </tbody>
</table>

- The repository's application source is provided under the MIT License in [`LICENSE`](LICENSE).
- Bundled font software is separately licensed under the SIL Open Font License, Version 1.1. The accompanying font notice records upstream family and designer credits; keep both font-license files with redistributed font assets.
- Third-party Flutter/Dart dependencies retain their respective upstream license terms. The root MIT license does not relicense those packages or override their notices.
- Review the applicable license before redistributing modified source, font files, or dependency binaries. This README is a navigation summary, not a substitute for the license texts.

## Credits

**Made with <img src="assets/brand/heart-beat.gif" width="22" height="22" alt="Beating heart" style="vertical-align:middle" /> by Seyed Amir Mohammad Emami**

---

<p align="center"><sub>AmitarSlides 1.0.0 · Native template families · Persian RTL / English LTR</sub></p>
