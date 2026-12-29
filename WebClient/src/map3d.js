import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

export function createMap3D(canvas) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.setClearColor(0xcfe8ff);

  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0xcfe8ff, 60, 260);

  const camera = new THREE.PerspectiveCamera(55, 1, 0.1, 800);
  camera.position.set(35, 40, 35);
  const controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  controls.target.set(0, 0, 0);

  scene.add(new THREE.AmbientLight(0xffffff, 0.9));
  const sun = new THREE.DirectionalLight(0xfff2cc, 1.15);
  sun.position.set(60, 90, 30);
  scene.add(sun);

  const ground = new THREE.Mesh(new THREE.PlaneGeometry(300, 300), new THREE.MeshStandardMaterial({ color: 0x7fb36a }));
  ground.rotation.x = -Math.PI / 2;
  scene.add(ground);
  const grid = new THREE.GridHelper(300, 300, 0x6e9d5b, 0x6e9d5b);
  grid.position.y = 0.01;
  scene.add(grid);

  const root = new THREE.Group();
  scene.add(root);

  function clear() {
    for (const obj of [...root.children]) root.remove(obj);
  }

  function box(x, z, w, h, d, color) {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color }));
    mesh.position.set(x, h / 2, z);
    root.add(mesh);
    return mesh;
  }

  function colorForBuilding(type) {
    switch (type) {
      case 'house': return 0xe7c89a;
      case 'main': return 0xc9a4d4;
      case 'school': return 0xf2d36b;
      case 'market': return 0xf0a06a;
      case 'farmPlants': return 0xa8d96f;
      case 'farmAnimals': return 0xd9b07a;
      case 'church': return 0xded7c8;
      case 'tavern': return 0xc98a5a;
      default: return 0xb8c4cc;
    }
  }

  function renderSnapshot(snapshot) {
    clear();
    const roads = snapshot.roads || [];
    const buildings = snapshot.buildings || [];
    const houses = snapshot.houses || [];
    const workers = snapshot.workers || [];
    const animals = snapshot.animals || [];
    const gatherables = snapshot.gatherables || [];

    for (const r of roads) {
      const x = (r.x ?? 0) * 2;
      const z = (r.y ?? 0) * 2;
      box(x, z, 2, 0.05, 2, 0x9a8f7a);
    }

    const posOf = (o) => o?.gridPosition ?? o?.position ?? o?.location ?? null;
    for (const b of buildings) {
      const p = posOf(b); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 1.8, 1.2 + (b.level || 1) * 0.15, 1.8, colorForBuilding(b.type));
    }
    for (const h of houses) {
      const p = posOf(h); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 1.6, 1.1, 1.6, 0xedd6ad);
    }
    for (const g of gatherables.slice(0, 500)) {
      const p = posOf(g); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.18, 8, 8), new THREE.MeshStandardMaterial({ color: 0x4f8a3a }));
      m.position.set(x, 0.18, z);
      root.add(m);
    }
    for (const a of animals.slice(0, 300)) {
      const p = posOf(a); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.16, 8, 8), new THREE.MeshStandardMaterial({ color: 0xb07a4a }));
      m.position.set(x, 0.16, z);
      root.add(m);
    }
    for (const w of workers.slice(0, 400)) {
      const p = posOf(w); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const person = new THREE.Mesh(new THREE.CapsuleGeometry(0.12, 0.25, 4, 8), new THREE.MeshStandardMaterial({ color: w.kind === 'child' ? 0x6fb8ff : 0x335577 }));
      person.position.set(x, 0.25, z);
      root.add(person);
    }
    controls.target.set(0, 0, 0);
  }

  function resize(width, height) {
    renderer.setSize(width, height, false);
    camera.aspect = width / Math.max(height, 1);
    camera.updateProjectionMatrix();
  }

  function frame() {
    controls.update();
    renderer.render(scene, camera);
  }

  return { renderSnapshot, resize, frame, clear };
}
