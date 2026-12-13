---
name: ui-ux-pro-max
description: "Use for UI/UX design decisions, component styling, color schemes, typography, layout, accessibility, animation, or data visualization. Trigger on 'design UI', 'build page', 'style component', 'color scheme', 'typography', 'responsive', 'accessibility'."
origin: nextlevelbuilder/ui-ux-pro-max-skill
---

# UI/UX Pro Max - Design Intelligence

Comprehensive design guide for web and mobile applications. Contains 84 styles, 192 color palettes, 74 font pairings, 192 product types with reasoning rules, 98 UX guidelines, and 25 chart types across 22 technology stacks.

## When to Apply

Use this Skill when the task involves **UI structure, visual design decisions, interaction patterns, or user experience quality control**: designing new pages, creating/refactoring UI components, choosing color/typography/spacing/layout systems, reviewing UI for UX/accessibility/consistency, implementing navigation/animation/responsive behavior, or improving perceived quality and usability.

Skip it for pure backend logic, API/database design, non-visual performance work, infrastructure/DevOps, or non-visual scripts.

## Rule Categories by Priority

| Priority | Category | Impact | Key Checks | Anti-Patterns |
|----------|----------|--------|------------|---------------|
| 1 | Accessibility | CRITICAL | Contrast 4.5:1, Alt text, Keyboard nav | Removing focus rings, Icon-only buttons |
| 2 | Touch & Interaction | CRITICAL | Min 44x44px, 8px+ spacing, Loading feedback | Hover-only, Instant state changes |
| 3 | Performance | HIGH | WebP/AVIF, Lazy loading, CLS < 0.1 | Layout thrashing, Layout Shift |
| 4 | Style Selection | HIGH | Match product type, SVG icons | Mixing styles, Emoji as icons |
| 5 | Layout & Responsive | HIGH | Mobile-first, Viewport meta | Horizontal scroll, Fixed widths |
| 6 | Typography & Color | MEDIUM | Base 16px, Line-height 1.5 | Text < 12px, Gray-on-gray |
| 7 | Animation | MEDIUM | 150-300ms duration, Meaningful motion | Decorative animation, No reduced-motion |
| 8 | Forms & Feedback | MEDIUM | Visible labels, Error near field | Placeholder-only label |
| 9 | Navigation | HIGH | Predictable back, Bottom nav <= 5 | Overloaded nav, Broken back |
| 10 | Charts & Data | LOW | Legends, Tooltips, Accessible colors | Color-only meaning |

## Supported Tech Stacks

React, Next.js, Vue, Nuxt, Svelte, Astro, SwiftUI, React Native, Flutter, Tailwind, shadcn/ui, Jetpack Compose, Angular, Laravel, JavaFX, WPF, WinUI, Avalonia, Uno Platform, UWP, Three.js, HTML/CSS

## Workflow

### Step 1: Detect Stack
Check `package.json`, `pubspec.yaml`, `composer.json`, or project config to identify the framework.

### Step 2: Determine Product Type
- SaaS, e-commerce, portfolio, dashboard, entertainment, tool, productivity

### Step 3: Select Style
Based on product type and audience:
- **Playful/B2C**: Glassmorphism, Claymorphism, Neumorphism
- **Professional/B2B**: Minimalism, Corporate, Enterprise
- **Developer**: Terminal, Monospace, Dark Mode
- **Creative**: Brutalism, Artistic, Expressive

### Step 4: Apply Color Palette
- Choose industry-specific palette
- Ensure 4.5:1 contrast ratio for text
- Use semantic color tokens

### Step 5: Typography
- Pair fonts: heading + body
- Base size: 16px minimum
- Line height: 1.5 for body text

### Step 6: Implement with Stack Guidelines

```bash
# React/Next.js example
# Use CSS variables for design tokens
:root {
  --color-primary: #3b82f6;
  --color-background: #ffffff;
  --spacing-unit: 8px;
  --font-body: 'Inter', sans-serif;
}
```

## UX Guidelines (Quick Reference)

1. **Accessibility**: WCAG 2.2 AA compliance
2. **Touch targets**: Minimum 44x44px
3. **Loading states**: Always show feedback
4. **Error messages**: Near the field, not at top
5. **Navigation**: Predictable back button
6. **Typography**: Never below 12px
7. **Color**: Don't rely on color alone
8. **Responsive**: Mobile-first breakpoints
9. **Performance**: Lazy load images
10. **Animation**: Respect reduced-motion

## Anti-Patterns

- Don't use placeholder as label
- Don't disable zoom on mobile
- Don't use horizontal scroll
- Don't mix color schemes randomly
- Don't skip alt text on images
- Don't use hover-only interactions on mobile

## Pre-Delivery Checklist

- [ ] All text has sufficient contrast (4.5:1)
- [ ] Interactive elements have visible focus states
- [ ] Touch targets are at least 44x44px
- [ ] Loading states are shown for async operations
- [ ] Error messages are clear and actionable
- [ ] Responsive at mobile (375px), tablet (768px), desktop (1024px+)
- [ ] No horizontal scrolling on any viewport
- [ ] Images have alt text
- [ ] Forms have visible labels
- [ ] Navigation is keyboard accessible

## Integration with Other Skills

| Pair With | For |
|-----------|-----|
| `awesome-design-md` | Brand-specific design systems |
| `code-review` | UI/UX review in code |
| `test-strategy` | Accessibility testing |
