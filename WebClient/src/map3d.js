import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { t } from './ui/format.js';

export function createMap3D(canvas) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.setClearColor(0xcfe8ff);

  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0xcfe8ff, 80, 320);

  const camera = new THREE.PerspectiveCamera(55, 1, 0.1, 1000);
  camera.position.set(35, 40, 35);
  const controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  controls.target.set(0, 0, 0);
  controls.enablePan = true;

  scene.add(new THREE.AmbientLight(0xffffff, 0.95));
  const sun = new THREE.DirectionalLight(0xfff2cc, 1.15);
  sun.position.set(60, 90, 30);
  scene.add(sun);

  const ground = new THREE.Mesh(new THREE.PlaneGeometry(400, 400), new THREE.MeshStandardMaterial({ color: 0x7fb36a }));
  ground.rotation.x = -Math.PI / 2;
  scene.add(ground);
  const grid = new THREE.GridHelper(400, 400, 0x6e9d5b, 0x6e9d5b);
  grid.position.y = 0.01;
  scene.add(grid);

  const root = new THREE.Group();
  scene.add(root);
  const pickables = [];
  const raycaster = new THREE.Raycaster();
  const pointer = new THREE.Vector2();
  let onPick = null;

  function clear() {
    for (const obj of [...root.children]) root.remove(obj);
    pickables.length = 0;
  }

  function mark(mesh, kind, id, label) {
    mesh.userData.pick = { kind, id, label };
    pickables.push(mesh);
    return mesh;
  }

  function box(x, z, w, h, d, color, pick) {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color }));
    mesh.position.set(x, h / 2, z);
    root.add(mesh);
    if (pick) mark(mesh, pick.kind, pick.id, pick.label);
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
      case 'chickenCoop': return 0xf3d38b;
      case 'trainStation': return 0x9eb6d6;
      default: return 0xb8c4cc;
    }
  }
  function colorForGatherable(kind) {
    switch (kind) {
      case 'tree': return 0x4f8a3a;
      case 'stone': return 0x8a8f94;
      case 'iron': return 0x7a6d66;
      case 'berryBush': return 0x8b4f7d;
      default: return 0x5d8b57;
    }
  }

  let selected = null;

  function renderSnapshot(snapshot, selection = null) {
    clear();
    selected = selection;
    const roads = snapshot.roads || [];
    const buildings = snapshot.buildings || [];
    const houses = snapshot.houses || [];
    const workers = snapshot.workers || [];
    const animals = snapshot.animals || [];
    const gatherables = snapshot.gatherables || [];
    const squareCells = snapshot.squareCells || [];
    const footpaths = snapshot.squareFootpaths || [];
    const meadows = snapshot.meadows || [];
    const coops = snapshot.coops || [];
    const hotel = snapshot.hotel || null;
    const bus = snapshot.busService || null;
    const castle = snapshot.castle || null;
    const station = snapshot.trainStation || null;
    const posOf = (o) => o?.gridPosition ?? o?.position ?? o?.location ?? null;

    for (const c of squareCells) {
      box((c.x ?? 0) * 2, (c.y ?? 0) * 2, 2, 0.03, 2, 0xcdbd8d);
    }
    for (const r of roads) {
      box((r.x ?? 0) * 2, (r.y ?? 0) * 2, 2, 0.05, 2, 0x9a8f7a);
    }
    for (const f of footpaths) {
      box((f.x ?? 0) * 2, (f.y ?? 0) * 2, 0.7, 0.06, 0.7, 0xb9a989);
    }

    for (const b of buildings) {
      const p = posOf(b); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 1.8, 1.2 + (b.level || 1) * 0.15, 1.8, colorForBuilding(b.type), { kind: 'building', id: b.id, label: b.name || b.type });
    }
    for (const h of houses) {
      const p = posOf(h); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 1.6, 1.1, 1.6, 0xedd6ad, { kind: 'house', id: h.id, label: h.name || t('building.type.house','House') });
    }
    for (const g of gatherables.slice(0, 800)) {
      const p = posOf(g); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.18, 8, 8), new THREE.MeshStandardMaterial({ color: colorForGatherable(g.kind) }));
      m.position.set(x, 0.18, z);
      root.add(m);
      mark(m, 'gatherable', g.id, g.kind || t('web.resource','Resource'));
    }
    for (const a of animals.slice(0, 400)) {
      const p = posOf(a); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const m = new THREE.Mesh(new THREE.SphereGeometry(0.16, 8, 8), new THREE.MeshStandardMaterial({ color: 0xb07a4a }));
      m.position.set(x, 0.16, z);
      root.add(m);
      mark(m, 'animal', a.id, a.name || a.kind || t('web.animals','Animals'));
    }
    for (const w of workers.slice(0, 500)) {
      const p = posOf(w); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const person = new THREE.Mesh(new THREE.CapsuleGeometry(0.12, 0.25, 4, 8), new THREE.MeshStandardMaterial({ color: w.kind === 'child' ? 0x6fb8ff : 0x335577 }));
      person.position.set(x, 0.25, z);
      root.add(person);
      mark(person, 'worker', w.id, w.name || `${t('worker.title','Worker')} ${w.id}`);
      if (Array.isArray(w.route) && w.route.length) {
        const pts = [new THREE.Vector3(x, 0.3, z), ...w.route.slice(0, 40).map(pt => new THREE.Vector3((pt.x ?? 0) * 2, 0.3, (pt.y ?? 0) * 2))];
        const line = new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: 0x3366cc }));
        root.add(line);
      }
    }
    for (const m of meadows) {
      const p = posOf(m); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 2.2, 0.2, 2.2, 0x8fd06a, { kind: 'meadow', id: m.id, label: m.name || t('web.meadow','Meadow') });
    }
    for (const c of coops) {
      const p = posOf(c); if (!p) continue;
      const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 1.4, 0.9, 1.4, 0xf3d38b, { kind: 'coop', id: c.buildingID ?? c.id, label: c.name || t('building.type.coop','Chicken coop') });
    }
    if (castle?.position) {
      const p = castle.position; const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 2.4, 2.2, 2.4, 0xb08ad4, { kind: 'castle', id: castle.id, label: castle.name || t('building.type.castle','Castle') });
    }
    if (station?.position) {
      const p = station.position; const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 2.0, 1.0, 2.0, 0x8aa7c2, { kind: 'station', id: station.id, label: t('web.station','Station') });
    }
    if (hotel?.position) {
      const p = hotel.position; const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      box(x, z, 2.0, 1.4, 2.0, 0xd9c08a, { kind: 'hotel', id: 'hotel', label: t('web.hotel','Hotel') });
    }
    if (bus?.position) {
      const p = bus.position; const x = (p.x ?? 0) * 2; const z = (p.y ?? 0) * 2;
      const b = box(x, z, 0.9, 0.5, 1.4, 0xd9b24c, { kind: 'bus', id: 1, label: t('web.bus','Bus') });
      b.rotation.y = 0.2;
    }
    if (bus?.route?.length) {
      const pts = bus.route.slice(0, 100).map(pt => new THREE.Vector3((pt.x ?? 0) * 2, 0.08, (pt.y ?? 0) * 2));
      if (pts.length > 1) root.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: 0xd9b24c })));
    }

    if (selected) {
      const lists = {
        worker: workers, building: buildings, house: houses, animal: animals,
        gatherable: gatherables, meadow: meadows,
        coop: coops.map((c) => ({ ...c, id: c.buildingID ?? c.id }))
      };
      let obj = (lists[selected.kind] || []).find((x) => String(x.id) === String(selected.id));
      if (selected.kind === 'castle') obj = castle;
      if (selected.kind === 'station') obj = station;
      if (selected.kind === 'bus') obj = bus;
      if (selected.kind === 'hotel') obj = hotel;
      const p = obj ? posOf(obj) : null;
      if (p) {
        const ring = new THREE.Mesh(new THREE.RingGeometry(0.7, 0.9, 32), new THREE.MeshBasicMaterial({ color: 0xff5533, side: THREE.DoubleSide }));
        ring.rotation.x = -Math.PI / 2;
        ring.position.set((p.x ?? 0) * 2, 0.08, (p.y ?? 0) * 2);
        root.add(ring);
      }
    }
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

  function pick(clientX, clientY) {
    const rect = canvas.getBoundingClientRect();
    if (!rect.width || !rect.height) return null;
    pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
    pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;
    raycaster.setFromCamera(pointer, camera);
    const hits = raycaster.intersectObjects(pickables, false);
    return hits[0]?.object?.userData?.pick || null;
  }

  canvas.addEventListener('click', (e) => {
    const hit = pick(e.clientX, e.clientY);
    if (hit && onPick) onPick(hit);
  });

  function setOnPick(fn) { onPick = fn; }
  function resetCamera() { camera.position.set(35, 40, 35); controls.target.set(0, 0, 0); controls.update(); }
  function focusOn(x, y) {
    const tx = x * 2; const tz = y * 2;
    controls.target.set(tx, 0, tz);
    camera.position.set(tx + 18, 24, tz + 18);
    controls.update();
  }
  function rotateBy(delta) {
    const offset = camera.position.clone().sub(controls.target);
    const spherical = new THREE.Spherical().setFromVector3(offset);
    spherical.theta += delta;
    offset.setFromSpherical(spherical);
    camera.position.copy(controls.target).add(offset);
    controls.update();
  }
  function setZoomDistance(distance) {
    const offset = camera.position.clone().sub(controls.target);
    const spherical = new THREE.Spherical().setFromVector3(offset);
    spherical.radius = Math.max(8, Math.min(220, distance));
    offset.setFromSpherical(spherical);
    camera.position.copy(controls.target).add(offset);
    controls.update();
  }
  function setStreetView(enabled) {
    if (enabled) {
      const dir = new THREE.Vector3().subVectors(camera.position, controls.target).setY(0).normalize();
      if (dir.lengthSq() === 0) dir.set(1, 0, 1).normalize();
      camera.position.copy(controls.target).addScaledVector(dir, 12).setY(6);
    } else {
      camera.position.set(controls.target.x + 18, 24, controls.target.z + 18);
    }
    controls.update();
  }
  function getZoomDistance() {
    return camera.position.distanceTo(controls.target);
  }

  return { renderSnapshot, resize, frame, clear, setOnPick, resetCamera, focusOn, rotateBy, setZoomDistance, setStreetView, getZoomDistance };
}
