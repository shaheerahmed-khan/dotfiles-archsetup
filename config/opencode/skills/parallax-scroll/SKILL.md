---
name: parallax-scroll
description: "Use for parallax scrolling, smooth scroll, and scroll-driven animations. Trigger on 'parallax', 'smooth scroll', 'ScrollTrigger', 'Lenis', 'scroll animation', 'scroll-driven', 'sticky', 'scroll hijack'."
---

# Parallax & Smooth Scroll

Scroll-driven animations, parallax effects, and smooth scrolling experiences.

## Tech Stack

```
Smooth Scroll: Lenis / locomotive-scroll / locomotive-scroll
Animation:     GSAP ScrollTrigger / CSS scroll-driven animations (new)
Scroll Input:  Intersection Observer / scroll event
Physics:       Rubber-band, momentum, inertia
```

## Lenis + GSAP Setup

```javascript
import Lenis from 'lenis';
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';

gsap.registerPlugin(ScrollTrigger);

// Lenis smooth scroll
const lenis = new Lenis({
  duration: 1.2,
  easing: (t) => Math.min(1, 1.001 - Math.pow(2, -10 * t)),
  orientation: 'vertical',
  gestureOrientation: 'vertical',
  smoothWheel: true,
});

// Connect Lenis to GSAP ScrollTrigger
lenis.on('scroll', ScrollTrigger.update);
gsap.ticker.add((time) => { lenis.raf(time * 1000); });
gsap.ticker.lagSmoothing(0);

// Scroll-to with Lenis
lenis.scrollTo('#section', { offset: 0 });
```

## Parallax Effects

```javascript
// Background parallax (slower scroll)
gsap.to('.bg-image', {
  scrollTrigger: {
    trigger: '.hero',
    start: 'top top',
    end: 'bottom top',
    scrub: true
  },
  y: 200,  // moves slower than scroll
  ease: 'none'
});

// Foreground parallax (faster scroll)
gsap.to('.foreground-element', {
  scrollTrigger: {
    trigger: '.section',
    start: 'top bottom',
    end: 'bottom top',
    scrub: 1
  },
  y: -100  // moves faster than scroll
});

// Multi-layer parallax
function createParallax(trigger, layers) {
  layers.forEach(({ selector, speed }) => {
    gsap.to(selector, {
      scrollTrigger: {
        trigger,
        start: 'top bottom',
        end: 'bottom top',
        scrub: true
      },
      y: speed * 100,
      ease: 'none'
    });
  });
}

createParallax('.scene', [
  { selector: '.mountains', speed: 0.2 },
  { selector: '.trees', speed: 0.5 },
  { selector: '.character', speed: 0.8 },
]);
```

## Scroll-Triggered Animations

```javascript
// Reveal on scroll
gsap.from('.reveal', {
  scrollTrigger: {
    trigger: '.reveal',
    start: 'top 80%',
    end: 'top 50%',
    toggleActions: 'play none none reverse'
  },
  y: 60,
  opacity: 0,
  duration: 0.8,
  ease: 'power3.out'
});

// Pin section during animation
gsap.to('.pinned-content', {
  scrollTrigger: {
    trigger: '.pin-section',
    start: 'top top',
    end: '+=1000',
    pin: true,
    scrub: 1
  },
  scale: 0.8,
  opacity: 0.5
});

// Progress indicator
gsap.to('.progress-bar', {
  scrollTrigger: {
    trigger: 'body',
    start: 'top top',
    end: 'bottom bottom',
    scrub: 0.3
  },
  scaleX: 1,
  transformOrigin: 'left center'
});

// Horizontal scroll section
const horizontalSections = gsap.utils.toArray('.horizontal-scroll');
horizontalSections.forEach(section => {
  const items = section.querySelectorAll('.item');
  gsap.to(items, {
    xPercent: -100 * (items.length - 1),
    ease: 'none',
    scrollTrigger: {
      trigger: section,
      start: 'top top',
      end: '+=3000',
      pin: true,
      scrub: 1
    }
  });
});
```

## CSS Scroll-Driven Animations (Modern)

```css
/* View timeline (element enters viewport) */
.reveal {
  animation: reveal linear both;
  animation-timeline: view();
  animation-range: entry 0% entry 100%;
}

@keyframes reveal {
  from { opacity: 0; transform: translateY(50px); }
  to { opacity: 1; transform: translateY(0); }
}

/* Scroll timeline (scroll progress) */
.progress {
  animation: grow-width linear;
  animation-timeline: scroll(root);
}

@keyframes grow-width {
  from { width: 0%; }
  to { width: 100%; }
}

/* Sticky with scroll-driven rotation */
.sticky-element {
  position: sticky;
  top: 0;
  animation: rotate-on-scroll linear;
  animation-timeline: scroll();
}

@keyframes rotate-on-scroll {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}
```

## Performance

```
✓ Use transform only (translateY, rotate, scale, opacity)
✓ GPU-accelerate: will-change: transform
✓ Use Lenis for consistent smooth scroll (not CSS scroll-behavior)
✓ Debounce scroll event listeners (or use ScrollTrigger)
✓ Use Intersection Observer for visibility checks
✓ requestAnimationFrame for custom scroll handlers
✓ Avoid layout thrashing (read then write)
✓ Limit simultaneous parallax layers (3-5 max)
```

## Common Patterns

| Pattern | Trigger | Effect |
|---------|---------|--------|
| Hero parallax | Scroll start | BG moves slower |
| Reveal cards | 80% viewport | Fade + slide up |
| Sticky section | Section enters | Pin + animate inside |
| Text reveal | Scroll progress | Clip-path or opacity |
| Scale on scroll | Scroll progress | Element grows/shrinks |
| Horizontal scroll | Vertical scroll | Horizontal gallery |
| Progress bar | Page scroll | Top bar fills |

## Free Resources

| Resource | Purpose |
|----------|---------|
| Lenis | Smooth scroll library |
| GSAP | Animation + ScrollTrigger |
| CSS Scroll Animations | Native scroll-driven |
| Locomotive Scroll | Alternative smooth scroll |
| Awwwards | Inspiration gallery |

## Integration Points

| Pair With | For |
|-----------|-----|
| `motion-graphics` | GSAP animation techniques |
| `3d-web` | 3D parallax scenes |
| `web-design` | Landing page scroll UX |
| `ui-ux-pro-max` | Scroll interaction patterns |
