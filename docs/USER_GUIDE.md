<div align="center">
  <img src="../assets/brand/AmitarSlides-logo.png" alt="AmitarSlides logo" width="150" />
  <h1>User Guide</h1>
  <p><strong>From template selection to final presentation</strong></p>
  <p><a href="USER_GUIDE.fa.md">راهنمای فارسی</a> · <a href="../README.md">Project overview</a></p>
</div>

---

## 1. Create a presentation

Open the app and choose one of two paths from Home: **Blank presentation** to start from zero, or **Template gallery** to select one of the 43 subject categories or the AmitarSlides introduction family. A blank deck has no required family or layout; begin with text, images, shapes, cards, tables, or charts. Rename the presentation in the top title field.

## 2. Choose a family and variant

The gallery contains 44 subject families. In the gallery window:

1. Search for a topic or browse its category.
2. Choose Persian or English content.
3. Choose the light or dark appearance.
4. Review the preview and apply the family.

Each selection creates a twenty-slide deck. Titles, copy, metrics, scenarios, and sample data are specific to the selected subject. All content remains editable after application.

## 3. Safe template workflow and resumable files

Built-in templates are immutable sources. Applying one creates an independent working copy:

- **Save project (`.amslides`):** stores slides, text, images, tables, charts, settings, animations, and transitions in one editable file. Reopen it with **Open project** to continue.
- **Save as a personal template (`.amtemplate`):** adds a separate copy to the personal-template library. It can be exported, imported, or deleted there. It does not replace the built-in source or commit the open project.
- **Export without saving:** HTML, PDF, and PowerPoint can be generated directly from a snapshot of the current editing session. The temporary template session is not committed. If the project is not explicitly saved, its temporary template changes reset to the built-in source on the next launch.

Saving a personal template is different from saving a project. Use `.amslides` when you need to resume editing the exact presentation later.

## 4. Edit slides and layers

Select a slide from the slide navigator. Select an object on the canvas to expose its properties. Depending on the object, you can edit text, typeface, color, size, position, rotation, border, opacity, and stacking order. Use the Layers panel for precise selection, locking, and visibility control.

Use the **Insert** ribbon to add text, images, shapes, cards, tables, charts, and graphs. Objects are independent and can be moved, resized, or removed separately.

### Panning the canvas while zoomed

Above 100% zoom, dragging the mouse over empty canvas space or an unselected object pans the viewport without changing slide coordinates. Select an object first and then drag it to move the object itself. Hold the middle mouse button and drag to pan without changing the selection. The mouse wheel pans vertically while zoomed; `Shift` plus the wheel pans horizontally. At 100% zoom, wheel scrolling remains available to the surrounding editor.

## 5. Tools tab and data palettes

The **Tools** tab contains three groups:

| Palette | Purpose |
|---|---|
| Charts | Insert column/bar charts, add or remove data points, and choose a color treatment |
| Tables | Insert a table, add/remove rows and columns, and apply a table style |
| Graphs | Insert a line graph or convert the selected chart to line/column presentation |

Select a chart or table to edit its data through the content panel. Template data is illustrative and should be replaced with project-specific values. Structural edits use app commands so they can be included in undo/redo history.

## 6. Persian RTL and English LTR

Persian paragraphs and reading order should be RTL; English should be LTR. The chosen variant sets the default direction, while individual paragraphs can resolve or set their own direction. In tables and charts, headers, labels, and alignment should follow the document language. URLs, code, product names, and Latin phrases embedded in Persian text should retain their own direction where appropriate.

## 7. Animation and transitions

Each object can have its own animation. Each slide owns its transition and transition duration. Use motion to guide the narrative rather than animating every object decoratively. System and app reduced-motion preferences should take precedence over nonessential effects.

## 8. Keyboard and shortcuts

Canvas shortcuts apply only when the canvas or editor background owns focus. When a text field or interactive control has focus, the key is handled by that control.

| Key | Action |
|---|---|
| Backspace | Deletes text in a field; never deletes the selected canvas object |
| Delete | Removes the selected canvas object |
| Ctrl/⌘ + S | Save the `.amslides` project |
| Ctrl/⌘ + Z | Undo a canvas edit; text fields keep their own text undo |
| Ctrl/⌘ + Shift + Z or Ctrl + Y | Redo |
| Ctrl/⌘ + D | Duplicate the selected object or slide |
| F5 | Present from the current slide |
| Arrow keys | Move the selected object or navigate slides, depending on focus |
| Alt + ↑/↓ | Select the adjacent object |

### Keyboard, precision touchpad, and touch

- Text fields retain Backspace/Delete, cursor arrows, Home/End, and their native undo/redo shortcuts. The editor never treats Backspace as object deletion.
- On a focused canvas, Delete removes the selected object; arrows move it by one logical unit (Shift+Arrow moves by ten); without a selected object, arrows navigate slides in the current reading direction.
- Ctrl/Command+S saves the project; Ctrl/Command+Z and Ctrl/Command+Shift+Z undo/redo; Ctrl/Command+D duplicates the selected object or current slide; Ctrl/Command+0 fits the canvas; Ctrl/Command+Plus/Minus changes zoom.
- Precision touchpad two-finger scroll pans the zoomed canvas; native pinch zoom remains enabled. A physical mouse wheel pans only while zoomed, and Shift+wheel pans horizontally.
- Touchscreen users can pan with one finger on empty canvas, move a selected object, resize with the larger touch handle, and pinch with two fingers to zoom. Editing controls keep their own gesture and keyboard focus.

## 9. Save, recover, and export

- **Native project:** save as `.amslides` to retain editable objects and structured data.
- **HTML:** for browser-based presentation and slide navigation.
- **PDF:** on Web, the browser print window opens and you choose Save as PDF. On native hosts, HTML conversion is attempted first; if unavailable, the Canvas fallback places one image (up to 2400 px on its longest edge) per slide in the PDF. This preserves visible layout and page ratio, but fallback text is not selectable.
- **PowerPoint:** for further editing in compatible software; preservation of advanced effects depends on destination-format mapping.
- **Print:** use the host print workflow to create paper output or a print-to-PDF file.

For important exports, open the result in its destination app and inspect fonts, RTL/LTR, line wrapping, tables, charts, and slide order.

## 10. Everyday troubleshooting

- **The gallery is empty:** restart the app and read the status message. If the catalogue remains incomplete, extract a clean project package and do not mix files from different builds.
- **A font looks different:** ensure bundled font assets are present and test the export on another host.
- **Table or chart data is malformed:** use the separators expected by the content panel and review the preview after editing.
- **Motion is distracting:** enable reduced motion or choose simpler object animations and slide transitions.

---

**Made with <img src="../assets/brand/heart-beat.gif" width="20" height="20" alt="Beating heart" style="vertical-align:middle" /> by Seyed Amir Mohammad Emami**
