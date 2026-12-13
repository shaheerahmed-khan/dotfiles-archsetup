---
name: graphic-design
description: "Use for graphic design: visual design, typography, branding, logos, illustration. Trigger on 'graphic design', 'logo', 'branding', 'typography', 'visual design', 'layout', 'Illustrator', 'Inkscape', 'Canva'."
---

# Graphic Design

Visual design, typography, branding, logo design, and illustration fundamentals.

## Design Principles (Expanded)

```
Hierarchy:     Size, weight, color, contrast guide the eye
Contrast:      Light/dark, large/small, rough/smooth
Alignment:     Every element connects visually to another
Repetition:    Consistent branding across all touchpoints
Proximity:     Group related items, separate unrelated
Balance:       Symmetrical (formal) or asymmetrical (dynamic)
White Space:   Breathing room = sophistication
Grid System:   12-column, golden ratio, modular grid
```

## Typography Systems

### Font Pairing Rules
```
1. Contrast is key: serif + sans-serif, display + body
2. Maximum 2-3 fonts per design
3. Same x-height family pairs well
4. Use weight variation within same family
5. Display fonts for headlines only, never body
```

### Recommended Free Pairings
```
Headings:      Inter / Manrope / Plus Jakarta Sans
Body:          Inter / Source Sans Pro / Nunito
Mono/Code:     JetBrains Mono / Fira Code
Display:       Playfair Display / Cormorant Garamond
Creative:      Space Grotesk / Outfit / Sora
```

### Type Scale
```
Display:    72px / 80px  (hero, major headlines)
H1:         48px / 56px  (page title)
H2:         36px / 44px  (section headers)
H3:         24px / 32px  (subsections)
H4:         20px / 28px  (card titles)
Body:       16px / 24px  (default text)
Small:      14px / 20px  (captions, metadata)
Tiny:       12px / 16px  (legal, footnotes)
```

## Color Theory

```
Monochromatic: One hue, various tints/shades (clean, elegant)
Analogous:     Adjacent hues on color wheel (harmonious, calm)
Complementary: Opposite hues (vibrant, high contrast)
Triadic:       Three equidistant hues (balanced, colorful)
Split-Comp:    Complement + two adjacent (complex, balanced)

60-30-10 Rule:
  60% → Dominant color (background,大面积)
  30% → Secondary color (supporting elements)
  10% → Accent color (CTAs, highlights)
```

## Logo Design Process

```
1. Research    → Brand values, audience, competitors
2. Keywords    → 3-5 words that define the brand
3. Sketches    → 20-30 rough concepts on paper
4. Digitize    → Top 3-5 in vector (Inkscape/Figma)
5. Refine      → Color variations, lockups, spacing
6. Test        → Scale test, B&W test, small size test
7. Deliver     → SVG, PNG (transparent), PDF, favicon
```

## Brand Identity System

```
Logo:          Primary mark + wordmark + icon
Colors:        Primary + secondary + neutral + semantic
Typography:    Heading + body + mono fonts
Imagery:       Photo style, illustration style, icon style
Voice:         Tone, vocabulary, messaging guidelines
Patterns:      Background textures, graphic elements
Motion:        Animation style, transitions
Applications:  Business card, letterhead, social, merch
```

## Layout & Composition

```css
/* Golden ratio grid */
.golden-grid {
  display: grid;
  grid-template-columns: 1fr 1.618fr; /* 1:1.618 */
  gap: 2rem;
}

/* Rule of thirds overlay */
.rule-of-thirds {
  background-image:
    linear-gradient(to right, rgba(255,0,0,0.1) 1px, transparent 1px),
    linear-gradient(to bottom, rgba(255,0,0,0.1) 1px, transparent 1px);
  background-size: 33.333% 33.333%;
}

/* F-pattern (web reading) */
.f-pattern-layout {
  /* Headline spans full width */
  /* Subhead spans full width */
  /* Content in left 2/3 */
  /* Sidebar in right 1/3 */
}
```

## Free Tools

| Tool | Purpose |
|------|---------|
| Figma | UI design + prototyping (free tier) |
| Inkscape | Vector graphics (free, open source) |
| Canva | Quick graphics (free tier) |
| GIMP | Photo editing (free, open source) |
| Unsplash | Free stock photos |
| Google Fonts | Free web fonts |
| Coolors | Color palette generator |
| Adobe Color | Color wheel + harmony |
| Icons8 | Free icons (with attribution) |
| Heroicons | Free SVG icons |
| Lucide | Free icon set |

## File Formats

| Format | Use | Supports |
|--------|-----|----------|
| SVG | Web, logos, icons | Vector, infinite scale |
| PNG | Web, transparent BG | Raster, lossless |
| JPG | Photos, print | Raster, lossy (smaller) |
| PDF | Print, documents | Vector + raster |
| WebP | Web (modern) | Raster, better compression |
| AI/EPS | Print production | Vector, editable |
| PSD | Photo editing | Layered raster |

## Integration Points

| Pair With | For |
|-----------|-----|
| `web-design` | Digital design implementation |
| `ui-ux-pro-max` | UI component design |
| `awesome-design-md` | Brand-specific design languages |
| `3d-web` | 3D elements in design |
