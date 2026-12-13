---
name: web-design
description: "Use for UI/UX design, responsive layouts, color theory, typography, design systems, Figma workflows. Trigger on 'web design', 'UI/UX', 'design system', 'responsive', 'typography', 'color scheme', 'Figma', 'wireframe', 'mockup'."
---

# Web Design

UI/UX design principles, responsive layouts, design systems, and accessibility.

## Design Principles

```
Hierarchy:    Most important elements are most prominent
Contrast:     Differentiate elements, draw attention
Balance:      Symmetrical or asymmetrical visual weight
Proximity:    Related items close, unrelated items apart
Repetition:   Consistent patterns create unity
Alignment:    Visual connection between elements
White Space:  Breathing room improves comprehension
```

## Typography Scale

```css
/* Modular scale (1.25 ratio) */
:root {
  --text-xs:   0.64rem;    /* 10.24px */
  --text-sm:   0.8rem;     /* 12.8px */
  --text-base: 1rem;       /* 16px */
  --text-lg:   1.25rem;    /* 20px */
  --text-xl:   1.563rem;   /* 25px */
  --text-2xl:  1.953rem;   /* 31.25px */
  --text-3xl:  2.441rem;   /* 39px */
  --text-4xl:  3.052rem;   /* 48.83px */

  /* Line heights */
  --leading-tight:  1.25;
  --leading-normal: 1.5;
  --leading-loose:  1.75;
}
```

## Color Systems

### Catppuccin Mocha (Developer Reference)
```css
:root {
  --ctp-rosewater: #f5e0dc;
  --ctp-flamingo:  #f2cdcd;
  --ctp-pink:      #f5c2e7;
  --ctp-mauve:     #cba6f7;
  --ctp-red:       #f38ba8;
  --ctp-maroon:    #eba0ac;
  --ctp-peach:     #fab387;
  --ctp-yellow:    #f9e2af;
  --ctp-green:     #a6e3a1;
  --ctp-teal:      #94e2d5;
  --ctp-sky:       #89dceb;
  --ctp-sapphire:  #74c7ec;
  --ctp-blue:      #89b4fa;
  --ctp-lavender:  #b4befe;
  --ctp-text:      #cdd6f4;
  --ctp-overlay1:  #bac2de;
  --ctp-surface0:  #313244;
  --ctp-base:      #1e1e2e;
  --ctp-mantle:    #181825;
  --ctp-crust:     #11111b;
}
```

## Responsive Layout (CSS Grid + Flexbox)

```css
/* Mobile-first responsive grid */
.grid {
  display: grid;
  grid-template-columns: 1fr;
  gap: 1rem;
}

@media (min-width: 640px) {
  .grid { grid-template-columns: repeat(2, 1fr); }
}

@media (min-width: 1024px) {
  .grid { grid-template-columns: repeat(3, 1fr); }
}

/* Flexbox centering */
.center {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 100vh;
}

/* Container queries (modern) */
.card-container {
  container-type: inline-size;
}

@container (min-width: 400px) {
  .card { flex-direction: row; }
}
```

## Accessibility (WCAG 2.1)

```
Level A:   Minimum — alt text, keyboard nav, semantic HTML
Level AA:  Standard — color contrast 4.5:1, focus indicators, skip links
Level AAA: Enhanced — 7:1 contrast, sign language, context-sensitive help

Quick Wins:
✓ Use semantic HTML (nav, main, article, aside, button)
✓ All images have alt text (decorative: alt="")
✓ Color contrast ≥ 4.5:1 for text, ≥ 3:1 for large text
✓ All interactive elements keyboard-accessible
✓ Focus visible indicators (never outline: none without replacement)
✓ ARIA labels for icon-only buttons
✓ Form inputs have associated labels
✓ Skip to main content link
```

## Design System Tokens

```json
{
  "color": {
    "primary": { "50": "#f0f9ff", "500": "#3b82f6", "900": "#1e3a5f" },
    "neutral": { "50": "#fafafa", "500": "#737373", "900": "#171717" }
  },
  "spacing": {
    "xs": "0.25rem", "sm": "0.5rem", "md": "1rem",
    "lg": "1.5rem", "xl": "2rem", "2xl": "3rem"
  },
  "radius": {
    "sm": "0.25rem", "md": "0.5rem", "lg": "1rem", "full": "9999px"
  },
  "shadow": {
    "sm": "0 1px 2px rgba(0,0,0,0.05)",
    "md": "0 4px 6px rgba(0,0,0,0.1)",
    "lg": "0 10px 15px rgba(0,0,0,0.1)"
  }
}
```

## Free Tools

| Tool | Purpose |
|------|---------|
| Figma | Design & prototyping (free tier) |
| Tailwind CSS | Utility-first CSS |
| shadcn/ui | React component library |
| Radix UI | Accessible primitives |
| Heroicons | SVG icon set |
| Google Fonts | Free web fonts |
| Coolors | Color palette generator |
| Contrast Checker | WebAIM contrast tool |

## Integration Points

| Pair With | For |
|-----------|-----|
| `fullstack-dev` | Frontend implementation |
| `ui-ux-pro-max` | Advanced design decisions |
| `awesome-design-md` | Brand-specific design languages |
| `ts-best-practices` | Component TypeScript patterns |
