---
name: 3d-web
description: "Use for 3D web development: Three.js, WebGL, shaders, 3D animations. Trigger on 'Three.js', 'WebGL', '3D', 'GLSL', 'shader', 'GLTF', 'Blender', '3D web', 'WebXR', '3D graphics'."
---

# 3D Web & Animation

Three.js, WebGL, shaders, and immersive 3D web experiences.

## Tech Stack

```
Rendering:   Three.js / WebGL / WebGPU
Animation:   GSAP / anime.js / CSS 3D
Physics:     Cannon.js / Rapier / Ammo.js
Models:      Blender → GLTF/GLB
Shaders:     GLSL / ShaderMaterial
VR/AR:       WebXR / A-Frame
```

## Three.js Basics

```javascript
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

// Scene setup
const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(75, window.innerWidth / window.innerHeight, 0.1, 1000);
const renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });

renderer.setSize(window.innerWidth, window.innerHeight);
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.toneMapping = THREE.ACESFilmicToneMapping;
document.body.appendChild(renderer.domElement);

// Controls
const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;

// Lighting
const ambientLight = new THREE.AmbientLight(0xffffff, 0.5);
const directionalLight = new THREE.DirectionalLight(0xffffff, 1);
directionalLight.position.set(5, 5, 5);
scene.add(ambientLight, directionalLight);

// Geometry + Material
const geometry = new THREE.IcosahedronGeometry(1, 0);
const material = new THREE.MeshStandardMaterial({
  color: 0x89b4fa,
  metalness: 0.3,
  roughness: 0.4,
  wireframe: false
});
const mesh = new THREE.Mesh(geometry, material);
scene.add(mesh);

// Animation loop
function animate() {
  requestAnimationFrame(animate);
  mesh.rotation.x += 0.005;
  mesh.rotation.y += 0.01;
  controls.update();
  renderer.render(scene, camera);
}
animate();

// Responsive
window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});
```

## Shader Material

```glsl
// Vertex shader
varying vec2 vUv;
varying vec3 vNormal;
void main() {
  vUv = uv;
  vNormal = normalize(normalMatrix * normal);
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}

// Fragment shader
uniform float uTime;
uniform vec3 uColor;
varying vec2 vUv;
varying vec3 vNormal;

void main() {
  float intensity = pow(0.7 - dot(vNormal, vec3(0.0, 0.0, 1.0)), 2.0);
  vec3 color = uColor + intensity * 0.5;
  gl_FragColor = vec4(color, 1.0);
}
```

```javascript
// Custom shader material
const shaderMaterial = new THREE.ShaderMaterial({
  uniforms: {
    uTime: { value: 0 },
    uColor: { value: new THREE.Color(0x89b4fa) }
  },
  vertexShader: vertexShader,
  fragmentShader: fragmentShader,
  transparent: true,
  side: THREE.DoubleSide
});
```

## Loading Models

```javascript
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const loader = new GLTFLoader();
loader.load('/models/scene.glb', (gltf) => {
  const model = gltf.scene;
  model.scale.set(0.5, 0.5, 0.5);
  model.position.y = -1;
  scene.add(model);

  // Animation
  const mixer = new THREE.AnimationMixer(model);
  const action = mixer.clipAction(gltf.animations[0]);
  action.play();
});
```

## Post-Processing

```javascript
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';

const composer = new EffectComposer(renderer);
composer.addPass(new RenderPass(scene, camera));

const bloomPass = new UnrealBloomPass(
  new THREE.Vector2(window.innerWidth, window.innerHeight),
  1.5, 0.4, 0.85
);
composer.addPass(bloomPass);

// In animation loop:
composer.render(); // instead of renderer.render(scene, camera)
```

## Performance Tips

```
✓ Use BufferGeometry (not Geometry)
✓ Merge static meshes (BufferGeometryUtils.mergeGeometries)
✓ Use InstancedMesh for repeated objects
✓ LOD (Level of Detail) for distant objects
✓ Texture compression (KTX2/Basis)
✓ Frustum culling (automatic in Three.js)
✓ Limit draw calls (< 1000)
✓ Use requestAnimationFrame properly
✓ Dispose: geometry.dispose(), material.dispose(), texture.dispose()
```

## Free Tools

| Tool | Purpose |
|------|---------|
| Three.js | 3D rendering library |
| Blender | 3D modeling (free, open source) |
| glTF Viewer | Preview GLTF models |
| ShaderToy | Test GLSL shaders |
| Poly Haven | Free HDRIs, textures, models |
| Ready Player Me | Free avatar creation |
| Spline | Browser-based 3D design |

## Integration Points

| Pair With | For |
|-----------|-----|
| `web-design` | Landing pages with 3D |
| `motion-graphics` | GSAP + Three.js animation |
| `parallax` | Scroll-driven 3D effects |
| `ts-best-practices` | Typed Three.js code |
