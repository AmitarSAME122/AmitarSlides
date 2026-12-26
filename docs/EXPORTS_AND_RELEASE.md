<div align="center">
  <img src="../assets/brand/AmitarSlides-logo.png" alt="AmitarSlides logo" width="150" />
  <h1>Exports, Quality & Release</h1>
  <p><strong>Save formats, conversion behavior, testing, and release preparation</strong></p>
  <p><a href="EXPORTS_AND_RELEASE.fa.md">راهنمای فارسی</a> · <a href="../README.md">Project overview</a></p>
</div>

---

## Native project and persistence

The `.amslides` format is the editable project format. It preserves the document model, slides, objects, table/chart data, language settings, theme, animations, and transitions. Keep it as the source-of-truth copy for archiving and continued editing. After important changes, save and reopen the project to verify recovery.

## Exporting an unsaved working session

Export does not require saving an `.amslides` project first. The export service snapshots the current document and does not commit or autosave a temporary template session. To resume editing later, explicitly save the project as `.amslides`. Save as personal template creates a separate `.amtemplate` copy; it is not a replacement for saving the editable project.

## Export formats

| Target | Use | Validation focus |
|---|---|---|
| HTML | Static browser presentation and slide navigation | The exported deck has no editing controls; inspect fonts, viewport size, RTL/LTR, and browser motion |
| PDF | Fixed-layout sharing and print | Exact conversion depends on the host HTML print capability; Web opens the browser print window |
| PowerPoint (`.pptx`) | Continued editing in presentation software | Object mapping and advanced effects can vary by destination app |
| Print | Paper output or print-to-PDF | Preview margins, scaling, and page orientation |

### PDF renderer and host requirements

On Web, the app opens a print window synchronously from the user click, loads the standalone HTML deck, waits for the document and embedded fonts, then calls `window.print()`. In the browser print dialog, choose **Save as PDF**. If the popup is blocked, allow new windows for the site and retry.

On native hosts, the app first checks `Printing.info()` for HTML-to-PDF support. When available, the same standalone HTML, embedded fonts, and document geometry are converted. If the host does not provide that capability or conversion fails, the deterministic Canvas fallback renders one image per slide (maximum 2400 px on its longest edge) and places it on a PDF page with the document's exact aspect ratio. This fallback preserves visible layout and object positions, but text and shapes are not separately selectable or editable as vector objects. Web uses the browser print window and is independent of this native fallback.

The HTML-to-PDF path uses the standalone HTML, embedded fonts, document geometry, and page-break rules. The Canvas fallback uses the same slide dimensions and produces one page per visible slide. The navigation toolbar is removed from print output. Object animations and slide transitions become static in PDF/print output.

The HTML file retains all slides, but screen presentation mode displays only the active slide. Print mode places every slide in its own page flow. Exported HTML is static and contains no editing interface.

PowerPoint maps supported elements to separate OOXML objects. Text, tables, and shapes remain separate to the extent supported by the export mapping, but advanced effects, destination fonts, and chart behavior can vary between applications. Open the file in PowerPoint or compatible software and inspect representative slides before delivery.

## Quality gate

Run the following commands from the project root in an environment with compatible Flutter and Dart versions:

```bash
flutter pub get
dart format lib assets/template/lib test
flutter analyze
flutter test
```

Build and run the runners present in this package on their actual host platforms:

```bash
flutter build windows --release
flutter build web --release
flutter build apk --release
flutter build appbundle --release
```

In this source snapshot, Android, Windows, and Web runners are present; the iOS, Linux, and macOS folders are placeholders. To create standard native Flutter runners (without adding a custom helper script), run once from the project root:

```bash
flutter create --platforms=ios,linux,macos .
```

You can then run `flutter build linux --release`, `flutter build macos --release`, and `flutter build ios --release`. iOS and macOS require macOS and Xcode; Linux requires its desktop development dependencies. This command creates native scaffolding only and is not a substitute for release-build testing on the target host.

## Family acceptance criteria

- 44 unique family IDs, 176 variants, and exactly twenty slides per variant.
- Topic-specific title, focus, description, and sample data in Persian and English.
- Distinct compositions for cover, chapter, information slides, charts, tables, and closing.
- Correct RTL/LTR in titles, body text, tables, charts, and visual order.
- Valid object IDs and geometry; independent object animations and slide transitions.
- Chart/table data editing, save, reopen, and export behavior.
- Responsive inspection at desktop, tablet, and mobile sizes.

## Packaging and release

1. Exclude temporary files and user-local data from release packages. 2. Retain the logo, fonts, poster, and their notices/licenses. 3. Include the local Dart package at `assets/template/`, with its `pubspec.yaml` and sources under `assets/template/lib/`; keep the root path dependency and do not duplicate the registry under the app `lib/`. 4. Do not add the retired reference documents or auxiliary scripts. 5. Check the final ZIP for CRC and required files, then create checksums for every deliverable. 6. Test a clean install and reopen a sample project on every target host.

## Claim boundaries

Runner folders, dependency declarations, and shared source code do not by themselves prove a successful build. Record test status only from actual execution on each host. Do not infer a passed build from source inspection or ZIP integrity.

## Licensing and third-party assets

| Distributed component | License | Required files / notices |
|---|---|---|
| AmitarSlides application source and original project documentation | MIT | [`../LICENSE`](../LICENSE) |
| Bundled Noto and Tinos font software | SIL Open Font License 1.1 | [`../assets/fonts/OFL-1.1.txt`](../assets/fonts/OFL-1.1.txt) and [`../assets/fonts/THIRD_PARTY_NOTICES.md`](../assets/fonts/THIRD_PARTY_NOTICES.md) |
| Flutter and Dart dependencies | Each package's upstream license | Retain and follow each dependency's own license and notices. |

The MIT license for the application does not replace or relicense bundled font software or third-party packages. Keep the OFL text and font attribution notice beside redistributed fonts. Review the original license text before redistribution; this table is a release checklist, not a substitute for legal terms.


---

**Made with <img src="../assets/brand/heart-beat.gif" width="20" height="20" alt="Beating heart" style="vertical-align:middle" /> by Seyed Amir Mohammad Emami**

