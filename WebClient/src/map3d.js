import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { t } from './ui/format.js';

function fairStallBox(parent, name, x, y, z, width, height, depth, color) {
  const mesh = new THREE.Mesh(
    new THREE.BoxGeometry(width, height, depth),
    new THREE.MeshStandardMaterial({ color, roughness: 0.95 }),
  );
  mesh.name = name;
  mesh.position.set(x, y, z);
  parent.add(mesh);
}

function fairStallShape(parent, name, geometry, x, y, z, color) {
  const mesh = new THREE.Mesh(geometry, new THREE.MeshStandardMaterial({ color, roughness: 0.95 }));
  mesh.name = name;
  mesh.position.set(x, y, z);
  parent.add(mesh);
}

function addFairStallProduct(stall, product) {
  if (!['popcorn', 'chickenSkewers', 'iceCream', 'fries'].includes(product)) return;
  const display = new THREE.Group();
  display.name = `stallProduct:${product}`;
  stall.add(display);
  for (const x of [-0.38, 0, 0.38]) {
    if (product === 'popcorn') {
      fairStallBox(display, 'popcornBox', x, 0.73, 0, 0.23, 0.18, 0.20, 0xdb4b40);
      for (const dx of [-0.07, 0, 0.07])
        fairStallShape(display, 'popcorn', new THREE.SphereGeometry(0.055, 8, 6), x + dx, 0.85, 0, 0xfff1bd);
    } else if (product === 'chickenSkewers') {
      fairStallBox(display, 'skewerStick', x, 0.70, 0, 0.30, 0.025, 0.025, 0xd5b27b);
      for (const dx of [-0.09, 0, 0.09])
        fairStallShape(display, 'skewerChicken', new THREE.SphereGeometry(0.065, 8, 6), x + dx, 0.73, 0, 0xb46a38);
    } else if (product === 'iceCream') {
      fairStallShape(display, 'iceCreamCone', new THREE.CylinderGeometry(0.09, 0.015, 0.20, 8), x, 0.75, 0, 0xd9a362);
      fairStallShape(display, 'iceCreamScoop', new THREE.SphereGeometry(0.09, 8, 6), x, 0.89, 0, 0xf5b5c5);
    } else {
      fairStallBox(display, 'friesBox', x, 0.72, 0, 0.22, 0.15, 0.18, 0xc83e32);
      for (const dx of [-0.07, 0, 0.07])
        fairStallBox(display, 'fry', x + dx, 0.86, 0, 0.035, 0.16, 0.035, 0xefcb61);
    }
  }
}

export function makeFairStalls(snapshot) {
  const group = new THREE.Group();
  group.name = 'fairFoodStalls';
  const fair = snapshot.fair;
  const availability = fair?.siteAvailability;
  const site = availability?.site;
  if (!fair?.isFairWeek || availability?.status !== 'reserved' || !site ||
      !Number.isFinite(site.origin?.x) || !Number.isFinite(site.origin?.y) ||
      !Number.isFinite(site.width) || !Number.isFinite(site.depth) ||
      site.width < 8 || site.depth < 9) return group;

  for (const [side, offset, color] of [['west', 2, 0xb94f45], ['east', 4, 0x4b8f91]]) {
    if (side === 'east' && !fair.foodStalls?.some((stall) => stall.side === side && stall.isOpen === true)) continue;
    const stall = new THREE.Group();
    stall.name = `fairFoodStall:${side}`;
    stall.position.set((site.origin.x + offset) * 2, 0, (site.origin.y + site.depth - 1) * 2);
    stall.scale.setScalar(2);
    group.add(stall);
    fairStallBox(stall, 'stallBody', 0, 0.29, 0, 1.35, 0.55, 0.7, 0xb98253);
    fairStallBox(stall, 'stallCounter', 0, 0.60, 0, 1.46, 0.08, 0.82, 0xf0d7ae);
    for (const x of [-0.62, 0.62])
      for (const z of [-0.30, 0.30])
        fairStallBox(stall, 'stallPost', x, 0.67, z, 0.07, 1.3, 0.07, 0x765039);
    fairStallBox(stall, 'stallCanopy', 0, 1.36, 0, 1.52, 0.09, 0.88, color);
    for (let i = 0; i < 4; i++)
      fairStallBox(stall, 'stallCanopyStripe', -0.57 + i * 0.38, 1.415, 0, 0.15, 0.015, 0.88, 0xf6e8cb);
    addFairStallProduct(stall, fair.stallProducts?.find((item) => item.side === side)?.product);
  }
  return group;
}

export function createMap3D(canvas) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
  renderer.setClearColor(0xcfe8ff);

  const scene = new THREE.Scene();
  scene.fog = new THREE.Fog(0xd7ebf7, 80, 320);

  const camera = new THREE.PerspectiveCamera(55, 1, 0.1, 1200);
  const defaultCameraPos = new THREE.Vector3(35, 40, 35);
  const defaultTarget = new THREE.Vector3(0, 0, 0);
  camera.position.copy(defaultCameraPos);
  const controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  controls.dampingFactor = 0.08;
  controls.target.copy(defaultTarget);
  controls.enablePan = true;
  controls.screenSpacePanning = true;
  controls.minDistance = 8;
  controls.maxDistance = 320;
  controls.maxPolarAngle = Math.PI * 0.49;
  controls.mouseButtons = {
    LEFT: THREE.MOUSE.PAN,
    MIDDLE: THREE.MOUSE.DOLLY,
    RIGHT: THREE.MOUSE.ROTATE
  };
  controls.touches = {
    ONE: THREE.TOUCH.PAN,
    TWO: THREE.TOUCH.DOLLY_ROTATE
  };

  const ambient = new THREE.AmbientLight(0xfff6e6, 1.0);
  scene.add(ambient);
  const sun = new THREE.DirectionalLight(0xfff1cc, 1.1);
  sun.position.set(70, 110, 40);
  scene.add(sun);

  let world = { minX: -20, maxX: 20, minY: -20, maxY: 20 };
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), new THREE.MeshStandardMaterial({ color: 0x86b86a, roughness: 1 }));
  ground.rotation.x = -Math.PI / 2;
  ground.name = 'ground';
  scene.add(ground);
  let grid = new THREE.GridHelper(1, 1, 0x6e9d5b, 0x7aa866);
  grid.position.y = 0.01;
  grid.name = 'grid';
  scene.add(grid);
  const boundsLine = new THREE.LineLoop(new THREE.BufferGeometry(), new THREE.LineBasicMaterial({ color: 0x7a8a6a, transparent: true, opacity: 0.45 }));
  boundsLine.position.y = 0.03;
  scene.add(boundsLine);

  function toWorld(pos) {
    return { x: (pos?.x ?? 0) * 2, z: (pos?.y ?? 0) * 2 };
  }
  function hexColor(value, fallback) {
    return typeof value === 'string' && /^#?[0-9a-fA-F]{6}$/.test(value)
      ? parseInt(value.replace('#', ''), 16)
      : fallback;
  }
  const posOf = (o) => o?.gridPosition ?? o?.position ?? o?.location ?? null;
  const wpos = (o) => { const p = posOf(o); return p ? toWorld(p) : null; };
  function applyWorldBase(snapshot) {
    const pts = [];
    const add = (p) => { if (p && Number.isFinite(p.x) && Number.isFinite(p.y)) pts.push(p); };
    for (const r of snapshot.roads || []) add(r);
    for (const c of snapshot.squareCells || []) add(c);
    for (const f of snapshot.squareFootpaths || []) add(f);
    for (const b of snapshot.buildings || []) add(b.gridPosition ?? b.position ?? b.location);
    for (const h of snapshot.houses || []) add(h.gridPosition ?? h.position ?? h.location);
    for (const g of snapshot.gatherables || []) add(g.gridPosition ?? g.position ?? g.location);
    for (const a of snapshot.animals || []) add(a.gridPosition ?? a.position ?? a.location);
    for (const w of snapshot.workers || []) add(w.gridPosition ?? w.position ?? w.location);
    for (const m of snapshot.meadows || []) add(m.gridPosition ?? m.position ?? m.location);
    for (const c of snapshot.coops || []) add(c.gridPosition ?? c.position ?? c.location);
    if (snapshot.castle?.position) add(snapshot.castle.position);
    if (snapshot.trainStation?.position) add(snapshot.trainStation.position);
    if (snapshot.hotel?.position) add(snapshot.hotel.position);
    if (snapshot.busService?.position) add(snapshot.busService.position);
    const fairSite = snapshot.fair?.isFairWeek && snapshot.fair?.siteAvailability?.status === 'reserved'
      ? snapshot.fair.siteAvailability.site : null;
    if (fairSite?.origin && Number.isFinite(fairSite.width) && Number.isFinite(fairSite.depth)) {
      add(fairSite.origin);
      add({ x: fairSite.origin.x + fairSite.width - 1, y: fairSite.origin.y + fairSite.depth - 1 });
    }
    const xs = pts.length ? pts.map(p => p.x) : [-10, 10];
    const ys = pts.length ? pts.map(p => p.y) : [-10, 10];
    const margin = 8;
    world = { minX: Math.min(...xs) - margin, maxX: Math.max(...xs) + margin, minY: Math.min(...ys) - margin, maxY: Math.max(...ys) + margin };
    const minWX = world.minX * 2, maxWX = world.maxX * 2, minWZ = world.minY * 2, maxWZ = world.maxY * 2;
    const sizeX = Math.max(40, maxWX - minWX);
    const sizeZ = Math.max(40, maxWZ - minWZ);
    const cx = (minWX + maxWX) / 2;
    const cz = (minWZ + maxWZ) / 2;
    ground.geometry.dispose();
    ground.geometry = new THREE.PlaneGeometry(sizeX + 20, sizeZ + 20);
    ground.position.set(cx, 0, cz);

    scene.remove(grid);
    grid.geometry?.dispose?.();
    const gridSize = Math.max(sizeX, sizeZ) + 20;
    const divisions = Math.max(10, Math.round(gridSize / 2));
    grid = new THREE.GridHelper(gridSize, divisions, 0x6e9d5b, 0x7aa866);
    grid.position.set(cx, 0.01, cz);
    scene.add(grid);

    const corners = [
      new THREE.Vector3(minWX, 0, minWZ),
      new THREE.Vector3(maxWX, 0, minWZ),
      new THREE.Vector3(maxWX, 0, maxWZ),
      new THREE.Vector3(minWX, 0, maxWZ),
    ];
    boundsLine.geometry.dispose();
    boundsLine.geometry = new THREE.BufferGeometry().setFromPoints(corners);

    const weather = snapshot?.season?.weather;
    const progress = typeof snapshot?.dayProgress === 'number' ? Math.min(1, Math.max(0, snapshot.dayProgress)) : 0.5;
    const hour = progress * 24;
    const daylight = Math.max(0, Math.min(1, Math.min((hour - 6) * 0.35, (20 - hour) * 0.35)));
    const overcast = weather === 'rain' || weather === 'storm';
    const hot = weather === 'heatwave';
    const sky = daylight <= 0.02 ? 0x1f2c45 : (overcast ? 0xa8bcc8 : (hot ? 0xf2ddb8 : 0xd9edfb));
    const groundColor = daylight <= 0.02 ? 0x4f6a45 : (overcast ? 0x739064 : (hot ? 0x93b76a : 0x86b86a));
    scene.background = new THREE.Color(sky);
    scene.fog.color.setHex(sky);
    scene.fog.near = 80;
    scene.fog.far = Math.max(260, gridSize * 3);
    ground.material.color.setHex(groundColor);
    ambient.intensity = 0.45 + daylight * 0.7;
    ambient.color.setHex(daylight <= 0.02 ? 0x7e90b8 : 0xfff6e6);
    sun.intensity = overcast ? daylight * 0.55 : daylight * 1.15;
    sun.color.setHex(overcast ? 0xc9d7df : 0xfff1cc);
    sun.position.set(cx + 70, 110, cz + 40);
  }

  const root = new THREE.Group();
  scene.add(root);
  const pickables = [];
  const raycaster = new THREE.Raycaster();
  const pointer = new THREE.Vector2();
  let onPick = null;

  function clear() {
    for (const obj of [...root.children]) {
      if (obj.name === 'fairFoodStalls') {
        obj.traverse((node) => {
          node.geometry?.dispose();
          if (Array.isArray(node.material)) node.material.forEach((material) => material.dispose());
          else node.material?.dispose();
        });
      }
      root.remove(obj);
    }
    pickables.length = 0;
  }

  function mark(mesh, kind, id, label) {
    mesh.userData.pick = { kind, id, label };
    pickables.push(mesh);
    return mesh;
  }

  function box(x, z, w, h, d, color, pick) {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color, roughness: 0.95 }));
    mesh.position.set(x, h / 2, z);
    root.add(mesh);
    if (pick) mark(mesh, pick.kind, pick.id, pick.label);
    return mesh;
  }

  function colorForBuilding(type) {
    switch (type) {
      case 'house': return 0xe7d3b0;
      case 'main': return 0xc9a4d4;
      case 'school': return 0xf2d36b;
      case 'market': return 0xf0a06a;
      case 'farmPlants': return 0xa8d96f;
      case 'farmAnimals': return 0xd9b07a;
      case 'church': return 0xe8e0d0;
      case 'tavern': return 0xc98a5a;
      case 'chickenCoop': return 0xf3d38b;
      case 'trainStation': return 0x9eb6d6;
      case 'hospital': return 0xf2dddd;
      case 'carpentry': return 0xcaa06a;
      case 'woodGatherer': case 'woodGathererOffice': return 0xb7d59a;
      case 'stoneGatherer': case 'stoneGathererOffice': return 0xbfc7ce;
      case 'ironGatherer': case 'ironGathererOffice': return 0xb0a59a;
      case 'huntingLodge': case 'hunterOffice': case 'hunting': return 0xb58f63;
      case 'baker': case 'bakery': return 0xf0c98a;
      default: return 0xb8c4cc;
    }
  }

  function addHouse(h) {
    const p = wpos(h); if (!p) return;
    const wall = hexColor(h.appearance?.wallColorHex, 0xe7d3b0);
    const roof = hexColor(h.appearance?.roofColorHex, 0xb45a4a);
    const g = new THREE.Group();
    g.position.set(p.x, 0, p.z);
    g.rotation.y = ((Number(h.id) || 0) % 4) * (Math.PI / 2);
    const baseW = 1.05, baseD = 0.9, baseH = 0.68;
    const base = new THREE.Mesh(new THREE.BoxGeometry(baseW, baseH, baseD), new THREE.MeshStandardMaterial({ color: wall, roughness: 0.95 }));
    base.position.y = baseH / 2;
    g.add(base);
    const roofH = 0.52;
    const roofMesh = new THREE.Mesh(new THREE.ConeGeometry(0.86, roofH, 4), new THREE.MeshStandardMaterial({ color: roof, roughness: 0.95 }));
    roofMesh.position.y = baseH + roofH / 2;
    roofMesh.rotation.y = Math.PI / 4;
    g.add(roofMesh);
    const door = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.3, 0.04), new THREE.MeshStandardMaterial({ color: 0x6b4a2f, roughness: 1 }));
    door.position.set(-0.12, 0.15, baseD / 2 + 0.01);
    g.add(door);
    const winMat = new THREE.MeshStandardMaterial({ color: 0xcfe8ff, roughness: 0.3, emissive: 0x6688aa, emissiveIntensity: 0.15 });
    for (const wx of [0.24, 0.0]) {
      const win = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.16, 0.04), winMat);
      win.position.set(wx === 0.0 ? 0.22 : wx, 0.42, baseD / 2 + 0.01);
      g.add(win);
    }
    const chimney = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.26, 0.12), new THREE.MeshStandardMaterial({ color: 0x9a8a7a }));
    chimney.position.set(0.28, baseH + roofH * 0.55, -0.12);
    g.add(chimney);
    root.add(g);
    const pick = { kind: 'house', id: h.id, label: h.name || t('building.type.house') };
    mark(base, pick.kind, pick.id, pick.label);
    mark(roofMesh, pick.kind, pick.id, pick.label);
  }

  function addBuilding(b) {
    const p = wpos(b); if (!p) return;
    const wall = hexColor(b.appearance?.wallColorHex, colorForBuilding(b.type));
    const roof = hexColor(b.appearance?.roofColorHex, 0x8b5a44);
    const type = b.type || '';
    const label = b.name || type;
    const pick = { kind: type === 'chickenCoop' ? 'coop' : 'building', id: b.id, label };
    const g = new THREE.Group();
    g.position.set(p.x, 0, p.z);
    g.rotation.y = ((Number(b.id) || 0) % 4) * (Math.PI / 2);

    const addBase = (w, h, d, color = wall) => {
      const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), new THREE.MeshStandardMaterial({ color, roughness: 0.95 }));
      m.position.y = h / 2; g.add(m); mark(m, pick.kind, pick.id, pick.label); return m;
    };
    const addRoof = (radius, h, y, color = roof, seg = 4) => {
      const r = new THREE.Mesh(new THREE.ConeGeometry(radius, h, seg), new THREE.MeshStandardMaterial({ color, roughness: 0.95 }));
      r.position.y = y + h / 2; r.rotation.y = Math.PI / 4; g.add(r); mark(r, pick.kind, pick.id, pick.label); return r;
    };

    if (type === 'school') {
      const bh = 1.1; addBase(1.8, bh, 1.5, 0xf2d36b); addRoof(1.35, 0.6, bh, 0xb45a4a);
      const bell = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.16, 0.35, 8), new THREE.MeshStandardMaterial({ color: 0xd8c9a0 }));
      bell.position.set(0, bh + 0.75, 0); g.add(bell);
    } else if (type === 'market') {
      const bh = 0.85; addBase(1.9, bh, 1.7, 0xf0b07a);
      const canopy = new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.12, 1.9), new THREE.MeshStandardMaterial({ color: 0xd95f4a, roughness: 0.9 }));
      canopy.position.y = bh + 0.35; g.add(canopy); mark(canopy, pick.kind, pick.id, pick.label);
      for (const [dx, dz] of [[-0.8,-0.7],[0.8,-0.7],[-0.8,0.7],[0.8,0.7]]) {
        const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.05,0.05,0.35,6), new THREE.MeshStandardMaterial({color:0x8b6a4a}));
        pole.position.set(dx, bh + 0.17, dz); g.add(pole);
      }
    } else if (type === 'chickenCoop') {
      const bh = 0.7; addBase(1.2, bh, 1.0, 0xf3d38b); addRoof(0.95, 0.45, bh, 0xc96a4a);
    } else if (type === 'farmPlants' || type === 'farmAnimals') {
      const bh = 0.9; addBase(1.8, bh, 1.5, wall); addRoof(1.35, 0.55, bh, roof);
    } else {
      const bh = 1.0 + Math.min(0.8, (b.level || 1) * 0.08);
      addBase(1.6, bh, 1.4, wall);
      addRoof(1.2, 0.55, bh, roof);
    }
    root.add(g);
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
  function hash01(n) {
    const x = Math.sin((Number(n) || 0) * 127.1 + 311.7) * 43758.5453;
    return x - Math.floor(x);
  }
  function addPropBox(x,y,z,w,h,d,color, pick=null, ry=0) {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w,h,d), new THREE.MeshStandardMaterial({ color, roughness: 0.95 }));
    m.position.set(x,y,z); m.rotation.y = ry; root.add(m);
    if (pick) mark(m, pick.kind, pick.id, pick.label);
    return m;
  }

  let selected = null;
  let streetView = false;
  let onCameraChange = null;
  let walkAvatar = null; // {x,z,yaw,enabled}
  const walk = { enabled:false, x:0, z:0, yaw:0, speed:8 };

  function setWalkAvatar(next) { walkAvatar = next; }

  function renderSnapshot(snapshot, selection = null) {
    clear();
    selected = selection;
    applyWorldBase(snapshot || {});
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

    root.add(makeFairStalls(snapshot));
    for (const c of squareCells) {
      const p = toWorld(c);
      const tile = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.MeshStandardMaterial({ color: 0xd2c29a, roughness: 1 }));
      tile.rotation.x = -Math.PI / 2;
      tile.position.set(p.x, 0.015, p.z);
      root.add(tile);
    }
    const roadSet = new Set(roads.map((r) => `${r.x ?? 0},${r.y ?? 0}`));
    const hasRoad = (x, y) => roadSet.has(`${x},${y}`);
    for (const r of roads) {
      const p = toWorld(r);
      box(p.x, p.z, 2.02, 0.06, 2.02, 0x9a8f7a);
      const x = r.x ?? 0;
      const y = r.y ?? 0;
      const horiz = hasRoad(x - 1, y) || hasRoad(x + 1, y);
      const vert = hasRoad(x, y - 1) || hasRoad(x, y + 1);
      if (horiz === vert) continue;
      const stripe = new THREE.Mesh(new THREE.PlaneGeometry(0.22, 1.3), new THREE.MeshStandardMaterial({ color: 0xc8bfa8, roughness: 1 }));
      stripe.rotation.x = -Math.PI / 2;
      if (horiz) stripe.rotation.y = Math.PI / 2;
      stripe.position.set(p.x, 0.065, p.z);
      root.add(stripe);
      // simple walk-visible prop
      if (((x + y) % 7) === 0) {
        const post = new THREE.Mesh(new THREE.CylinderGeometry(0.04,0.05,0.9,6), new THREE.MeshStandardMaterial({color:0x7a6a55}));
        post.position.set(p.x + (horiz ? 0 : 0.85), 0.45, p.z + (horiz ? 0.85 : 0));
        root.add(post);
        const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.09,8,8), new THREE.MeshStandardMaterial({color:0xffefb0, emissive:0xffdd88, emissiveIntensity:0.2}));
        lamp.position.set(post.position.x, 0.92, post.position.z);
        root.add(lamp);
      }
    }
    for (const f of footpaths) {
      const p = toWorld(f);
      box(p.x, p.z, 0.9, 0.07, 0.9, 0xc2b28f);
    }

    for (const b of buildings) addBuilding(b);
    for (const h of houses) addHouse(h);
    for (const g of gatherables.slice(0, 1200)) {
      const p = wpos(g); if (!p) continue;
      const kind = g.kind || '';
      const pick = { kind: 'gatherable', id: g.id, label: kind || t('web.field.type') };
      if (kind === 'tree') {
        const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.06,0.08,0.35,6), new THREE.MeshStandardMaterial({color:0x7a5433}));
        trunk.position.set(p.x,0.175,p.z); root.add(trunk); mark(trunk,pick.kind,pick.id,pick.label);
        const crown = new THREE.Mesh(new THREE.SphereGeometry(0.28,8,8), new THREE.MeshStandardMaterial({color:0x4f8a3a}));
        crown.position.set(p.x,0.48,p.z); root.add(crown); mark(crown,pick.kind,pick.id,pick.label);
      } else if (kind === 'stone') {
        const stone = new THREE.Mesh(new THREE.DodecahedronGeometry(0.2,0), new THREE.MeshStandardMaterial({color:0x8a8f94, roughness:1}));
        stone.position.set(p.x,0.16,p.z); stone.rotation.y = (Number(g.id)||0)*0.3; root.add(stone); mark(stone,pick.kind,pick.id,pick.label);
      } else if (kind === 'iron') {
        const ore = new THREE.Mesh(new THREE.BoxGeometry(0.28,0.22,0.24), new THREE.MeshStandardMaterial({color:0x7a6d66, roughness:0.9}));
        ore.position.set(p.x,0.11,p.z); ore.rotation.y = (Number(g.id)||0)*0.4; root.add(ore); mark(ore,pick.kind,pick.id,pick.label);
      } else if (kind === 'berryBush') {
        const bush = new THREE.Mesh(new THREE.SphereGeometry(0.2,8,8), new THREE.MeshStandardMaterial({color:0x5f8a46}));
        bush.position.set(p.x,0.18,p.z); root.add(bush); mark(bush,pick.kind,pick.id,pick.label);
        const berry = new THREE.Mesh(new THREE.SphereGeometry(0.05,6,6), new THREE.MeshStandardMaterial({color:0xb04a7a}));
        berry.position.set(p.x+0.08,0.24,p.z+0.05); root.add(berry);
      } else {
        const m = new THREE.Mesh(new THREE.SphereGeometry(0.18, 8, 8), new THREE.MeshStandardMaterial({ color: colorForGatherable(kind) }));
        m.position.set(p.x, 0.18, p.z); root.add(m); mark(m, pick.kind, pick.id, pick.label);
      }
    }
    for (const a of animals.slice(0, 500)) {
      const p = wpos(a); if (!p) continue;
      const kind = a.kind || '';
      const color = kind === 'chicken' ? 0xf2efe8 : kind === 'mouse' ? 0x8a7a6a : kind === 'cat' ? 0xd6a86a : 0xb07a4a;
      const body = new THREE.Mesh(new THREE.SphereGeometry(kind==='mouse'?0.08:0.16, 8, 8), new THREE.MeshStandardMaterial({ color }));
      body.scale.set(1.2, 0.8, 1.5);
      body.position.set(p.x, kind==='mouse'?0.08:0.14, p.z);
      root.add(body);
      mark(body, 'animal', a.id, a.name || kind || t('coop.animals.title'));
    }
    const queen = snapshot.queen;
    if (queen && (queen.position || castle?.position)) {
      const p = toWorld(queen.position || castle.position);
      const g = new THREE.Group(); g.position.set(p.x,0,p.z);
      const dress = new THREE.Mesh(new THREE.ConeGeometry(0.18,0.5,8), new THREE.MeshStandardMaterial({color:0xc84aa8}));
      dress.position.y = 0.25; g.add(dress);
      const head = new THREE.Mesh(new THREE.SphereGeometry(0.1,8,8), new THREE.MeshStandardMaterial({color:0xf2d2b6}));
      head.position.y = 0.58; g.add(head);
      const crown = new THREE.Mesh(new THREE.CylinderGeometry(0.11,0.08,0.08,6), new THREE.MeshStandardMaterial({color:0xf2d24a}));
      crown.position.y = 0.7; g.add(crown);
      root.add(g); [dress,head,crown].forEach(m=>mark(m,'castle', castle?.id ?? 1, queen.name || t('building.type.castle')));
    }
    if (snapshot.jester?.position) {
      const p = toWorld(snapshot.jester.position);
      const g = new THREE.Group(); g.position.set(p.x,0,p.z);
      const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.09,0.2,4,8), new THREE.MeshStandardMaterial({color:0x8a4ad6}));
      body.position.y = 0.25; g.add(body);
      const head = new THREE.Mesh(new THREE.SphereGeometry(0.08,8,8), new THREE.MeshStandardMaterial({color:0xf2d2b6}));
      head.position.y = 0.46; g.add(head);
      root.add(g); [body,head].forEach(m=>mark(m,'castle', castle?.id ?? 1, snapshot.jester?.name || t('person.kind.adult')));
    }
    for (const w of workers.slice(0, 600)) {
      const p = wpos(w); if (!p) continue;
      const isChild = w.kind === 'child';
      const bodyColor = isChild ? 0x6fb8ff : 0x3d5f86;
      const g = new THREE.Group(); g.position.set(p.x,0,p.z);
      const body = new THREE.Mesh(new THREE.CapsuleGeometry(isChild?0.09:0.11, isChild?0.18:0.26, 4, 8), new THREE.MeshStandardMaterial({ color: bodyColor }));
      body.position.y = isChild ? 0.2 : 0.28; g.add(body);
      const head = new THREE.Mesh(new THREE.SphereGeometry(isChild?0.075:0.09, 8, 8), new THREE.MeshStandardMaterial({ color: 0xf2d2b6 }));
      head.position.y = isChild ? 0.42 : 0.56; g.add(head);
      root.add(g);
      const pick = { kind: 'worker', id: w.id, label: w.name || `${t('person.kind.adult')} ${w.id}` };
      mark(body,pick.kind,pick.id,pick.label); mark(head,pick.kind,pick.id,pick.label);
      if (Array.isArray(w.route) && w.route.length) {
        const pts = [new THREE.Vector3(p.x, 0.06, p.z), ...w.route.slice(0, 60).map(pt => { const q=toWorld(pt); return new THREE.Vector3(q.x, 0.06, q.z); })];
        const line = new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: 0x3a74d6, transparent:true, opacity:0.45 }));
        root.add(line);
      }
    }
    for (const m of meadows) {
      const p = wpos(m); if (!p) continue;
      const patch = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.16, 2.4), new THREE.MeshStandardMaterial({ color: 0x8fd06a, roughness: 1 }));
      patch.position.set(p.x, 0.08, p.z);
      root.add(patch);
      mark(patch, 'meadow', m.id, m.name || t('meadow.detail.title'));
      // simple fence/flower props for walk readability
      // closed fence on all four sides, including the street side
      for (const y of [0.22, 0.38]) {
        addPropBox(p.x,y,p.z-1.1,2.28,0.06,0.06,0xb38c5d);
        addPropBox(p.x,y,p.z+1.1,2.28,0.06,0.06,0xb38c5d);
        addPropBox(p.x-1.1,y,p.z,0.06,0.06,2.28,0xb38c5d);
        addPropBox(p.x+1.1,y,p.z,0.06,0.06,2.28,0xb38c5d);
      }
      for (const fx of [-1.1, 0, 1.1]) for (const fz of [-1.1, 0, 1.1]) {
        if (fx === 0 && fz === 0) continue;
        addPropBox(p.x+fx,0.24,p.z+fz,0.08,0.44,0.08,0x98724c);
      }
      for (let i=0;i<3;i++) {
        const fl = new THREE.Mesh(new THREE.SphereGeometry(0.08,6,6), new THREE.MeshStandardMaterial({color:[0xf4d45e,0xf28ab2,0xffffff][i%3]}));
        fl.position.set(p.x - 0.5 + i*0.5, 0.2, p.z + 0.55);
        root.add(fl);
      }
    }
    for (const c of coops) {
      const p = wpos(c); if (!p) continue;
      const x = p.x; const z = p.z;
      const g = new THREE.Group(); g.position.set(x,0,z);
      const base = new THREE.Mesh(new THREE.BoxGeometry(1.25,0.75,1.0), new THREE.MeshStandardMaterial({color:0xf3d38b, roughness:0.95}));
      base.position.y = 0.375; g.add(base);
      const roof = new THREE.Mesh(new THREE.ConeGeometry(0.95,0.45,4), new THREE.MeshStandardMaterial({color:0xc96a4a, roughness:0.95}));
      roof.position.y = 0.98; roof.rotation.y = Math.PI/4; g.add(roof);
      const fence = new THREE.Mesh(new THREE.TorusGeometry(0.85,0.03,6,18, Math.PI*1.7), new THREE.MeshStandardMaterial({color:0xc8a06a}));
      fence.rotation.x = Math.PI/2; fence.position.set(0,0.2,0.2); g.add(fence);
      root.add(g);
      mark(base, 'coop', c.buildingID ?? c.id, c.name || t('building.type.coop'));
      mark(roof, 'coop', c.buildingID ?? c.id, c.name || t('building.type.coop'));
    }
    if (castle?.position) {
      const p = toWorld(castle.position); const x = p.x; const z = p.z;
      const g = new THREE.Group(); g.position.set(x,0,z);
      const wall = hexColor(castle.appearance?.wallColorHex, 0xc9bfd8);
      const roof = hexColor(castle.appearance?.roofColorHex, 0x7a5aa8);
      const keep = new THREE.Mesh(new THREE.BoxGeometry(2.2, 1.8, 2.0), new THREE.MeshStandardMaterial({color: wall, roughness:0.95}));
      keep.position.y = 0.9; g.add(keep);
      const keepRoof = new THREE.Mesh(new THREE.ConeGeometry(1.7, 0.8, 4), new THREE.MeshStandardMaterial({color: roof, roughness:0.95}));
      keepRoof.position.y = 2.2; keepRoof.rotation.y = Math.PI/4; g.add(keepRoof);
      for (const [dx,dz] of [[-1.1,-1.0],[1.1,-1.0],[-1.1,1.0],[1.1,1.0]]) {
        const tower = new THREE.Mesh(new THREE.CylinderGeometry(0.28,0.34,1.8,8), new THREE.MeshStandardMaterial({color:0xbfb4cf}));
        tower.position.set(dx,0.9,dz); g.add(tower);
        const cap = new THREE.Mesh(new THREE.ConeGeometry(0.42,0.6,8), new THREE.MeshStandardMaterial({color:roof}));
        cap.position.set(dx,2.1,dz); g.add(cap);
      }
      const gate = new THREE.Mesh(new THREE.BoxGeometry(0.7,0.9,0.2), new THREE.MeshStandardMaterial({color:0x5a3a28}));
      gate.position.set(0,0.45,1.05); g.add(gate);
      const bridge = new THREE.Mesh(new THREE.BoxGeometry(0.9,0.08,1.2), new THREE.MeshStandardMaterial({color:0x8a6a45}));
      const open = castle.bridge === 'open' || castle.bridge === 'opening';
      bridge.position.set(0, open ? 0.2 : 0.35, 1.8);
      if (open) { bridge.rotation.x = -Math.PI / 2.6; bridge.position.set(0,0.75,1.35); }
      g.add(bridge);
      const moat = new THREE.Mesh(new THREE.RingGeometry(1.8, 2.25, 32), new THREE.MeshStandardMaterial({color:0x6aa7d8, roughness:0.2, transparent:true, opacity:0.75, side:THREE.DoubleSide}));
      moat.rotation.x = -Math.PI/2; moat.position.y = 0.03; g.add(moat);
      root.add(g);
      const pick = { kind: 'castle', id: castle.id, label: castle.name || t('building.type.castle') };
      [keep, keepRoof, gate, bridge, moat].forEach(m=>mark(m,pick.kind,pick.id,pick.label));
    }
    if (station?.position) {
      const p = toWorld(station.position); const x = p.x; const z = p.z;
      const g = new THREE.Group(); g.position.set(x,0,z);
      const base = new THREE.Mesh(new THREE.BoxGeometry(2.2,0.9,1.4), new THREE.MeshStandardMaterial({color:0xb8c9da}));
      base.position.y=0.45; g.add(base);
      const roof = new THREE.Mesh(new THREE.BoxGeometry(2.5,0.18,1.8), new THREE.MeshStandardMaterial({color:0x7f93a8}));
      roof.position.y=1.0; g.add(roof);
      root.add(g); mark(base,'station',station.id,t('station.train.name')); mark(roof,'station',station.id,t('station.train.name'));
    }
    if (hotel?.position) {
      const p = toWorld(hotel.position); const x = p.x; const z = p.z;
      const g = new THREE.Group(); g.position.set(x,0,z);
      const base = new THREE.Mesh(new THREE.BoxGeometry(1.8,1.4,1.6), new THREE.MeshStandardMaterial({color:0xe3cfad}));
      base.position.y=0.7; g.add(base);
      const roof = new THREE.Mesh(new THREE.ConeGeometry(1.5,0.7,4), new THREE.MeshStandardMaterial({color:0xb07055}));
      roof.position.y=1.75; roof.rotation.y=Math.PI/4; g.add(roof);
      root.add(g); mark(base,'hotel','hotel',t('hotel.name')); mark(roof,'hotel','hotel',t('hotel.name'));
    }
    if (bus?.position) {
      const p = toWorld(bus.position);
      const body = new THREE.Mesh(new THREE.BoxGeometry(1.1,0.55,0.6), new THREE.MeshStandardMaterial({color:0xd9b24c}));
      body.position.set(p.x,0.35,p.z); body.rotation.y = 0.2; root.add(body); mark(body,'bus',1,t('bus.route.station'));
      for (const dx of [-0.35,0.35]) for (const dz of [-0.32,0.32]) {
        const wheel = new THREE.Mesh(new THREE.CylinderGeometry(0.12,0.12,0.08,10), new THREE.MeshStandardMaterial({color:0x333333}));
        wheel.rotation.x = Math.PI/2; wheel.position.set(p.x+dx,0.12,p.z+dz); root.add(wheel);
      }
    }
    if (bus?.route?.length) {
      const pts = bus.route.slice(0, 120).map(pt => { const w=toWorld(pt); return new THREE.Vector3(w.x,0.08,w.z); });
      if (pts.length > 1) root.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: 0xd9b24c })));
    }

    if (walkAvatar?.enabled) {
      const x = Number(walkAvatar.x) || 0;
      const z = Number(walkAvatar.z) || 0;
      const yaw = Number(walkAvatar.yaw) || 0;
      const g = new THREE.Group(); g.position.set(x, 0, z); g.rotation.y = -yaw;
      const shadow = new THREE.Mesh(new THREE.CircleGeometry(0.28, 16), new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.18 }));
      shadow.rotation.x = -Math.PI/2; shadow.position.y = 0.03; g.add(shadow);
      const body = new THREE.Mesh(new THREE.CapsuleGeometry(0.16, 0.42, 4, 8), new THREE.MeshStandardMaterial({ color: 0x3f63c8, roughness: 0.8 }));
      body.position.y = 0.39; g.add(body);
      const head = new THREE.Mesh(new THREE.SphereGeometry(0.14, 10, 10), new THREE.MeshStandardMaterial({ color: 0xf2d2b6, roughness: 0.8 }));
      head.position.y = 0.76; g.add(head);
      const nose = new THREE.Mesh(new THREE.ConeGeometry(0.05, 0.16, 8), new THREE.MeshStandardMaterial({ color: 0x2f5ea8 }));
      nose.rotation.x = Math.PI/2; nose.position.set(0, 0.42, 0.22); g.add(nose);
      root.add(g);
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
        const wp = toWorld(p);
        const ring = new THREE.Mesh(new THREE.RingGeometry(0.55, 0.75, 32), new THREE.MeshBasicMaterial({ color: 0xff5533, side: THREE.DoubleSide }));
        ring.rotation.x = -Math.PI / 2;
        ring.position.set(wp.x, 0.08, wp.z);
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

  let down = null;
  canvas.addEventListener('pointerdown', (e) => {
    if (e.button !== 0) return;
    down = { x: e.clientX, y: e.clientY };
  });
  canvas.addEventListener('pointerup', (e) => {
    if (e.button !== 0 || !down) return;
    const moved = Math.hypot(e.clientX - down.x, e.clientY - down.y);
    const was = down;
    down = null;
    if (moved > 6) return;
    const hit = pick(was.x, was.y);
    if (hit && onPick) onPick(hit);
  });

  function setOnPick(fn) { onPick = fn; }
  function resetCamera() {
    streetView = false;
    controls.maxPolarAngle = Math.PI * 0.49;
    camera.position.copy(defaultCameraPos);
    controls.target.copy(defaultTarget);
    controls.update();
    onCameraChange?.();
  }
  function focusOn(x, y) {
    const tx = x * 2; const tz = y * 2;
    const offset = camera.position.clone().sub(controls.target);
    if (offset.lengthSq() < 0.0001) offset.set(18, 24, 18);
    controls.target.set(tx, 0, tz);
    camera.position.copy(controls.target).add(offset);
    controls.update();
    onCameraChange?.();
  }
  function rotateBy(delta) {
    const offset = camera.position.clone().sub(controls.target);
    const spherical = new THREE.Spherical().setFromVector3(offset);
    spherical.theta += delta;
    offset.setFromSpherical(spherical);
    camera.position.copy(controls.target).add(offset);
    controls.update();
    onCameraChange?.();
  }

  function moveBy(forward, strafe) {
    const dir = new THREE.Vector3();
    camera.getWorldDirection(dir);
    dir.y = 0;
    if (dir.lengthSq() < 0.0001) dir.set(0, 0, -1);
    dir.normalize();
    const right = new THREE.Vector3().crossVectors(dir, new THREE.Vector3(0, 1, 0)).normalize();
    const delta = new THREE.Vector3();
    delta.addScaledVector(dir, forward);
    delta.addScaledVector(right, strafe);
    controls.target.add(delta);
    camera.position.add(delta);
    controls.update();
    onCameraChange?.();
  }
  function setZoomDistance(distance) {
    const offset = camera.position.clone().sub(controls.target);
    const spherical = new THREE.Spherical().setFromVector3(offset);
    spherical.radius = Math.max(controls.minDistance, Math.min(controls.maxDistance, distance));
    offset.setFromSpherical(spherical);
    camera.position.copy(controls.target).add(offset);
    controls.update();
    onCameraChange?.();
  }
  function setStreetView(enabled) {
    streetView = !!enabled;
    const dir = new THREE.Vector3().subVectors(camera.position, controls.target).setY(0).normalize();
    if (dir.lengthSq() === 0) dir.set(1, 0, 1).normalize();
    if (streetView) {
      controls.minDistance = 2;
      controls.maxDistance = 30;
      controls.maxPolarAngle = Math.PI * 0.495;
      camera.position.copy(controls.target).addScaledVector(dir, 7).setY(3.2);
      scene.fog = new THREE.Fog(0xdbe8f2, 35, 220);
    } else {
      controls.minDistance = 12;
      controls.maxDistance = 420;
      controls.maxPolarAngle = Math.PI * 0.49;
      const dist = Math.max(20, getZoomDistance());
      camera.position.copy(controls.target).addScaledVector(dir, dist * 0.72).setY(Math.max(16, dist * 0.68));
      scene.fog = null;
    }
    controls.update();
    onCameraChange?.();
  }
  function getZoomDistance() {
    return camera.position.distanceTo(controls.target);
  }
  function getCameraPosition() { return { x: camera.position.x, y: camera.position.y, z: camera.position.z }; }
  function isStreetView() { return streetView; }
  function setOnCameraChange(fn) { onCameraChange = fn; }
  controls.addEventListener('change', () => onCameraChange?.());

  return { renderSnapshot, resize, frame, clear, setOnPick, resetCamera, focusOn, rotateBy, moveBy, setZoomDistance, setStreetView, getZoomDistance, isStreetView, setOnCameraChange, setWalkAvatar, controlsTarget: controls.target, getCameraPosition };
}
