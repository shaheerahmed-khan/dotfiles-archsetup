---
name: motion-graphics
description: "Use for animation, VFX, kinetic typography, and motion design. Trigger on 'motion graphics', 'animation', 'GSAP', 'Lottie', 'After Effects', 'kinetic typography', 'VFX', 'transition', 'keyframe'. GSAP, Lottie."
---

# Motion Graphics

Animation, kinetic typography, transitions, and visual effects for web.

## Animation Technologies

```
CSS:         @keyframes, transitions, transforms (lightweight)
GSAP:        Professional timeline animation (industry standard)
Lottie:      After Effects → JSON (small file size)
Framer Motion: React animation library
anime.js:    Lightweight JS animation
ScrollMagic: Scroll-triggered animations
```

## CSS Animations

```css
/* Keyframes */
@keyframes fadeInUp {
  from { opacity: 0; transform: translateY(30px); }
  to { opacity: 1; transform: translateY(0); }
}

@keyframes pulse {
  0%, 100% { transform: scale(1); }
  50% { transform: scale(1.05); }
}

@keyframes shimmer {
  0% { background-position: -200% 0; }
  100% { background-position: 200% 0; }
}

/* Apply */
.animate-fade-in {
  animation: fadeInUp 0.6s ease-out forwards;
  opacity: 0; /* start hidden */
}

.animate-pulse { animation: pulse 2s ease-in-out infinite; }

/* Staggered children */
.stagger > * {
  animation: fadeInUp 0.5s ease-out forwards;
  opacity: 0;
}
.stagger > *:nth-child(1) { animation-delay: 0.1s; }
.stagger > *:nth-child(2) { animation-delay: 0.2s; }
.stagger > *:nth-child(3) { animation-delay: 0.3s; }
```

## GSAP

```javascript
import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';

gsap.registerPlugin(ScrollTrigger);

// Timeline
const tl = gsap.timeline({ defaults: { ease: 'power3.out' } });

tl.from('.hero-title', { y: 100, opacity: 0, duration: 1 })
  .from('.hero-subtitle', { y: 50, opacity: 0, duration: 0.8 }, '-=0.5')
  .from('.hero-cta', { scale: 0, opacity: 0, duration: 0.6 }, '-=0.3');

// Scroll-triggered
gsap.from('.card', {
  scrollTrigger: {
    trigger: '.card',
    start: 'top 80%',
    end: 'top 20%',
    scrub: 1
  },
  y: 100,
  opacity: 0,
  stagger: 0.2
});

// Physics-based spring
gsap.to('.element', {
  x: 300,
  duration: 2,
  ease: 'elastic.out(1, 0.3)'
});
```

## Framer Motion (React)

```typescript
import { motion, AnimatePresence } from 'framer-motion';

// Basic animation
<motion.div
  initial={{ opacity: 0, y: 20 }}
  animate={{ opacity: 1, y: 0 }}
  exit={{ opacity: 0, y: -20 }}
  transition={{ duration: 0.5, ease: 'easeOut' }}
>
  Content
</motion.div>

// Staggered list
<motion.ul>
  {items.map((item, i) => (
    <motion.li
      key={item.id}
      initial={{ opacity: 0, x: -50 }}
      animate={{ opacity: 1, x: 0 }}
      transition={{ delay: i * 0.1 }}
    >
      {item.text}
    </motion.li>
  ))}
</motion.ul>

// Hover/tap
<motion.button
  whileHover={{ scale: 1.05 }}
  whileTap={{ scale: 0.95 }}
  transition={{ type: 'spring', stiffness: 400 }}
>
  Click me
</motion.button>

// Page transitions
<AnimatePresence mode="wait">
  <motion.div
    key={location.pathname}
    initial={{ opacity: 0, rotateY: -90 }}
    animate={{ opacity: 1, rotateY: 0 }}
    exit={{ opacity: 0, rotateY: 90 }}
    transition={{ duration: 0.3 }}
  >
    <Outlet />
  </motion.div>
</AnimatePresence>
```

## Kinetic Typography

```css
/* Reveal animation */
.reveal-text {
  background: linear-gradient(90deg, #cba6f7, #89b4fa);
  -webkit-background-clip: text;
  background-clip: text;
  -webkit-text-fill-color: transparent;
  animation: revealText 1.5s ease-out forwards;
}

@keyframes revealText {
  from { clip-path: inset(0 100% 0 0); }
  to { clip-path: inset(0 0 0 0); }
}

/* Typewriter */
.typewriter {
  overflow: hidden;
  border-right: 2px solid #89b4fa;
  white-space: nowrap;
  animation: typing 3s steps(40) forwards, blink 0.8s step-end infinite;
}

@keyframes typing {
  from { width: 0; }
  to { width: 100%; }
}

@keyframes blink {
  50% { border-color: transparent; }
}
```

## Transition Patterns

| Pattern | Use Case | Duration |
|---------|----------|----------|
| Ease-in-out | General purpose | 300-500ms |
| Spring | Bouncy, playful | 400-800ms |
| Ease-out | Entering elements | 200-400ms |
| Ease-in | Exiting elements | 200-400ms |
| Linear | Mechanical/constant | varies |

## Performance Rules

```
✓ Animate transform and opacity only (GPU-accelerated)
✓ Use will-change sparingly (only during animation)
✓ Prefer CSS transitions over JS for simple hover states
✓ Use requestAnimationFrame for JS animations
✓ Avoid animating layout properties (width, height, margin)
✓ Use transform: translate3d() to force GPU layer
✓ Limit simultaneous animations (< 10 complex)
✓ Clean up GSAP/Framer listeners on unmount
```

## Free Tools

| Tool | Purpose |
|------|---------|
| GSAP | Professional web animation |
| LottieFiles | Free Lottie animations |
| Framer Motion | React animations |
| Figma Motion | Design prototyping |
| Blender | 3D animation (free) |
| Rive | Interactive animations |
| CSS Triggers | Check GPU-accelerated properties |

## Integration Points

| Pair With | For |
|-----------|-----|
| `3d-web` | Three.js + GSAP combo |
| `parallax` | Scroll-driven motion |
| `web-design` | UI micro-interactions |
| `ui-ux-pro-max` | Animation guidelines |
