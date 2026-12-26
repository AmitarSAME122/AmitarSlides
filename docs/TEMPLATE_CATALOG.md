<div align="center">
  <img src="../assets/brand/AmitarSlides-logo.png" alt="AmitarSlides logo" width="150" />
  <h1>Template Family Catalogue</h1>
  <p><strong>43 independent subject categories + one product-introduction family</strong></p>
  <p><a href="TEMPLATE_CATALOG.fa.md">کاتالوگ فارسی</a> · <a href="../README.md">Project overview</a></p>
</div>

---

## Catalogue structure

Each family is a broad, independent category for a particular presentation type. Families are not derived from the four earlier technical reference documents; their content must be authored for the subject itself. The catalogue contains 43 subject families and one family introducing AmitarSlides.

| Subject group | Families | Count |
|---|---|---:|
| Learning and knowledge | Education and learning | 1 |
| Business and organizations | Administration; finance; accounting/audit; marketing/brand; sales; HR; project management; operations; strategy; entrepreneurship/startups; economics/trade; banking/investment; customer experience | 13 |
| Public sector, law, health, and social impact | Public health; medicine/clinical research; law/compliance; public administration/policy; nonprofit/social impact | 5 |
| Science, engineering, and built environment | Science/research; engineering/manufacturing; civil construction; architecture/urbanism; energy/utilities; environment/sustainability; agriculture/food; real estate/facilities | 8 |
| Technology, digital, and communications | Technology/innovation; software engineering; AI/data science; cybersecurity/privacy; cloud infrastructure; networking/telecom; product design/UX; media/communications; journalism/publishing | 9 |
| Mobility, commerce, and services | Logistics/supply chain; transport/mobility; hospitality/tourism; retail/e-commerce; events/production | 5 |
| Culture and performance | Arts/culture; sports/performance | 2 |
| **Subject total** | | **43** |
| Product introduction | AmitarSlides | 1 |
| **Overall total** | | **44** |

## Four variants per family

| Variant ID | Language | Direction | Appearance |
|---|---|---|---|
| `fa-light` | Persian | RTL | Light |
| `fa-dark` | Persian | RTL | Dark |
| `en-light` | English | LTR | Light |
| `en-dark` | English | LTR | Dark |

The catalogue therefore contains 176 variants. Each variant contains twenty slides, giving 3,520 template slides in total.

## Dedicated AmitarSlides introduction family

The `amitar_slides_intro` family has its own authored content and a fixed narrative order. Unlike general subject families, every slide has directly authored bilingual titles, focus, purpose, three key points, point details, and speaker notes.

| Slide | Topic | Narrative role |
|---:|---|---|
| 1 | Introducing and getting started with AmitarSlides | Cover and promise |
| 2 | Product value at a glance | Executive overview |
| 3 | Guided product tour | Agenda |
| 4 | Audiences and scenarios | Use cases |
| 5 | Document and slide model | Content architecture |
| 6 | 44 families and four variants | Catalogue |
| 7 | Charts and data storytelling | Column/bar chart |
| 8 | Structured tables | Editable table |
| 9 | Workspace and ribbon | Interface |
| 10 | Text and object controls | Editing |
| 11 | Persian, English, and alignment | RTL/LTR |
| 12 | Animation and transitions | Motion |
| 13 | Presentation quality review | Trend graph |
| 14 | Safe project and template saving | File lifecycle |
| 15 | From authoring to delivery | Chapter divider |
| 16 | Static HTML | Browser presentation |
| 17 | PDF and PowerPoint | Export |
| 18 | Keyboard, trackpad, and touch | Input and interaction |
| 19 | From idea to finished file | Action plan |
| 20 | Create your next presentation | Closing |

The order is intentionally preserved so the product story remains coherent from introduction to conclusion. Its three data-focused slides use the same independent-object model as other presentation families.

## Twenty-slide narrative sequence

| # | Narrative role | Example visual composition |
|---:|---|---|
| 1 | Cover and title | Hero cover with subject motif |
| 2 | Executive summary | Three KPI blocks |
| 3 | Agenda and presentation map | Chapter rail |
| 4 | Context and audience | Asymmetric split |
| 5 | Problem definition | Focus panel and callout |
| 6 | Objectives | Milestones and progress rule |
| 7 | Metrics | Column chart |
| 8 | Comparison | Multi-column table |
| 9 | Evidence | Quote/data panel and insight cards |
| 10 | Case study | Two-panel narrative |
| 11 | Process | Timeline |
| 12 | Solution | Feature panel with side cards |
| 13 | Trend | Line graph |
| 14 | Risk | Four-quadrant matrix |
| 15 | Chapter divider | Full-width chapter band |
| 16 | Roadmap | Stages and milestones |
| 17 | Controls | Checklist |
| 18 | Impact and value | KPI card and explanatory panel |
| 19 | Action plan | Action/ownership table |
| 20 | Conclusion | Closing hero |

The narrative roles provide continuity, but element density and composition are not identical between slides. Text, metrics, scenarios, risks, and actions come from each family's domain-specific source. Seven visual identity groups also distinguish related families through more than color alone.

## Family-specific order and proportions

The twenty-slide sequence is not identical across families. Cover, summary, and agenda keep their opening roles, and the closing slide remains last; the sixteen middle narrative roles are deterministically ordered per family ID. Each family composition profile also coordinates card dimensions, spacing, positions, dependent text, decorative shapes, and labels so content stays aligned with its visual elements. The four language/theme variants retain the same narrative order within a family, so switching language or light/dark mode does not rearrange the story.

## IDs and maintenance

Every family has a stable machine-readable ID such as `education_learning`, `finance_management`, or `technology_innovation`. Family Dart sources live in `assets/template/lib/families/`; the composition engine is `assets/template/lib/template_family_builder.dart`; ordering is maintained in `family_catalog.dart`. The application imports `package:amitar_template_core/template_registry.dart`; no duplicated registry copy is kept under `lib/`.

See the [User Guide](USER_GUIDE.md) for applying and editing families, and [Architecture](ARCHITECTURE.md) for the internal source layout.

---

**Made with <img src="../assets/brand/heart-beat.gif" width="20" height="20" alt="Beating heart" style="vertical-align:middle" /> by Seyed Amir Mohammad Emami**
