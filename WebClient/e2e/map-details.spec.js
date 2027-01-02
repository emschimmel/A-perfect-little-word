import { test, expect } from '@playwright/test';

async function setup(page, snapshot, fail = [], update = () => {}, websocket = false) {
  const commands = [];
  await page.addInitScript((websocket) => {
    localStorage.setItem('aplw.language', 'nl');
    localStorage.setItem('aplw.activeGameID', 'test');
    localStorage.setItem('aplw.sessionID', 'session');
    window.WebSocket = class {
      static OPEN = 1;
      static CONNECTING = 0;
      readyState = websocket ? 1 : 3;
      send(data) {
        window.sentCommands = [...(window.sentCommands || []), JSON.parse(data)];
        setTimeout(() => this.onmessage?.({ data: JSON.stringify({ error: 'socket afgewezen' }) }), 0);
      }
      close() {}
    };
  }, websocket);
  await page.route('**/api/**', async (route) => {
    const request = route.request();
    const path = new URL(request.url()).pathname;
    if (path.endsWith('/command')) {
      const command = request.postDataJSON().command;
      commands.push(command);
      if (fail.includes(command.type)) return route.fulfill({ status: 400, json: { error: 'afgewezen' } });
      update(command);
      return route.fulfill({ json: { snapshot, visitorInventory: [] } });
    }
    const data = path.endsWith('/open')
      ? { game: { id: 'test' }, sessionID: 'session', snapshot, visitorInventory: [], isPaused: true, speed: 1 }
      : path.endsWith('/events') ? { events: [] } : [];
    await route.fulfill({ json: data });
  });

  await page.goto('/');
  return commands;
}

async function open(page, tab, kind, id) {
  await page.getByTestId(`tab-${tab}`).click();
  await page.locator(`#tab-${tab} .card[data-kind="${kind}"][data-id="${id}"] [data-action="open-entity"][data-kind="${kind}"]`).click();
  return page.getByTestId('map-overlay-building');
}

test('house duration distinguishes occupied, empty and unavailable snapshots', async ({ page }) => {
  const house = (id, fields) => ({
    id, name: `Huis ${id}`, level: 1, position: { x: id * 2, y: 0 }, capacity: 2,
    residentIDs: [], residentNames: [], inventory: [], riskLevel: 0, ...fields
  });
  await setup(page, {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    houses: [
      house(1, { residentIDs: [21], residentNames: ['Bewoner'], occupiedDays: 0, emptyDays: 9 }),
      house(2, { emptyDays: 3 }),
      house(3, {})
    ],
    workers: [{ id: 21, name: 'Bewoner', activity: 'idle', position: { x: 1, y: 0 } }]
  });
  for (const [id, value] of [[1, '0 dagen bewoond'], [2, '3 dagen leeg'], [3, 'Niet beschikbaar']]) {
    const panel = await open(page, 'houses', 'house', id);
    await expect(panel.locator('.stat').filter({ hasText: 'Duur' })).toContainText(value);
  }
});

test('workplace duration includes today and uses only available market history', async ({ page }) => {
  const building = (id, fields) => ({
    id, name: `Gebouw ${id}`, type: 'forge', level: 1, position: { x: id * 2, y: 0 },
    assignedWorkerIDs: [], workerCapacity: 1, ...fields
  });
  await setup(page, {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    buildings: [
      building(10, { hasWorkedToday: true, consecutiveActiveDays: 2, consecutiveIdleDays: 3 }),
      building(11, { hasWorkedToday: false, consecutiveActiveDays: 0, consecutiveIdleDays: 3 }),
      building(12, { type: 'market' }),
      building(13, { type: 'market' }),
      building(14, { hasWorkedToday: true })
    ],
    markets: [
      { id: 30, buildingID: 12, unusedDays: 5, prices: [], stalls: [] },
      { id: 31, buildingID: 13, prices: [], stalls: [] }
    ]
  });
  for (const [id, value] of [
    [10, '2 volledige dagen in gebruik + vandaag'], [11, '3 Dagen ongebruikt'],
    [12, '5 Dagen ongebruikt'], [13, 'Niet beschikbaar'],
    [14, 'Niet beschikbaar volledige dagen in gebruik + vandaag']
  ]) {
    const panel = await open(page, 'buildings', 'building', id);
    await expect(panel.locator('.stat').filter({ hasText: 'Duur' })).toContainText(value);
  }
});

test('house cat and farm type actions apply the returned snapshot', async ({ page }) => {
  const snapshot = {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    houses: [{ id: 1, name: 'Huis', level: 1, position: { x: 0, y: 0 }, capacity: 2,
      residentIDs: [], residentNames: [], inventory: [], riskLevel: 0, catCount: 0 }],
    animals: [],
    buildings: [{ id: 10, name: 'Akker', type: 'farmPlants', level: 1, position: { x: 2, y: 0 },
      assignedWorkerIDs: [], workerCapacity: 1, farmType: 'grain', farmStock: 0 }]
  };
  const commands = await setup(page, snapshot, [], (command) => {
    if (command.type === 'addCat') {
      snapshot.houses[0].catCount = 1;
      snapshot.animals.push({ id: 50, name: 'Mies', kind: 'cat', homeID: 1 });
    }
    if (command.type === 'setFarmType') snapshot.buildings[0].farmType = command.farmType;
  });
  let panel = await open(page, 'houses', 'house', 1);
  await panel.getByTestId('house-add-cat').click();
  await expect(panel).toContainText('Mies');
  expect(commands[0]).toMatchObject({ type: 'addCat', houseID: 1 });
  panel = await open(page, 'farms', 'building', 10);
  await panel.getByTestId('farm-type').selectOption('corn');
  await expect(panel.getByTestId('farm-type')).toHaveValue('corn');
  expect(commands[1]).toMatchObject({ type: 'setFarmType', id: 10, farmType: 'corn' });
});

test('house popup shows household state, disables a full cat house and restores rejected risk', async ({ page }) => {
  const snapshot = {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    houses: [{ id: 1, name: 'Huis', level: 2, position: { x: 0, y: 0 }, capacity: 4,
      residentIDs: [21], residentNames: ['Bewoner'], householdBudget: 10, inventory: [],
      isStarving: false, taxPerDay: 2, riskLevel: 2, effectiveRisk: 1.25, catCount: 5, collectedToday: [] }],
    workers: [{ id: 21, name: 'Bewoner', activity: 'idle', position: { x: 1, y: 0 } }]
  };
  const commands = await setup(page, snapshot, ['setHouseRisk']);
  const panel = await open(page, 'houses', 'house', 1);
  await expect(panel).toContainText('1 / 4');
  await expect(panel).toContainText('Hongerwaarschuwing');
  await expect(panel).toContainText('1,25');
  await expect(panel.getByTestId('house-add-cat')).toBeDisabled();
  const risk = panel.getByTestId('house-risk');
  await risk.fill('4');
  await expect.poll(() => commands.length).toBe(1);
  expect(commands[0]).toMatchObject({ type: 'setHouseRisk', houseID: 1, level: 4 });
  await expect(panel.getByTestId('house-risk')).toHaveValue('2');
  await expect(page.locator('body')).toContainText('afgewezen');
  await panel.locator('[data-action="open-entity"][data-kind="worker"]').click();
  await expect(panel).toContainText('Bewoner');
  await expect(panel.getByTestId('map-focus-entity')).toBeVisible();
});

test('a rejected websocket risk change keeps the last snapshot value', async ({ page }) => {
  const snapshot = {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    houses: [{ id: 1, name: 'Huis', level: 1, position: { x: 0, y: 0 }, capacity: 2,
      residentIDs: [], residentNames: [], inventory: [], riskLevel: 1 }]
  };
  await setup(page, snapshot, [], () => {}, true);
  const panel = await open(page, 'houses', 'house', 1);
  await panel.getByTestId('house-risk').fill('3');
  await expect(panel.getByTestId('house-risk')).toHaveValue('1');
  await expect(page.locator('body')).toContainText('socket afgewezen');
  const commands = await page.evaluate(() => window.sentCommands);
  expect(commands).toContainEqual({ type: 'command', command: { type: 'setHouseRisk', houseID: 1, level: 3 } });
});

test('house storage opens the real transfer dialog and reports a rejected transfer', async ({ page }) => {
  const snapshot = {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    houses: [{ id: 1, name: 'Huis', level: 1, position: { x: 0, y: 0 }, capacity: 2,
      residentIDs: [], residentNames: [], inventory: [], riskLevel: 0,
      visitorHouseStock: { amounts: [{ kind: 'wood', quantity: 3 }] } }]
  };
  const commands = await setup(page, snapshot, ['visitorTakeHouseStock']);
  const panel = await open(page, 'houses', 'house', 1);
  await panel.locator('[data-action="house-storage"][data-storage="chest"]').click();
  const dialog = page.locator('dialog[open]');
  await expect(dialog).toContainText('3 / 0');
  await dialog.locator('[data-transfer="take"]').click();
  await expect.poll(() => commands.length).toBe(1);
  expect(commands[0]).toMatchObject({ type: 'visitorTakeHouseStock', houseID: 1, kind: 'wood', quantity: 1 });
  await expect(page.locator('body')).toContainText('afgewezen');
  await expect(page.locator('dialog[open] [data-transfer="take"]')).toBeEnabled();
});

test('school and workplace show snapshot state and follow assigned residents', async ({ page }) => {
  const snapshot = {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    buildings: [
      { id: 10, name: 'School', type: 'school', level: 1, status: 'active', position: { x: 0, y: 0 }, assignedWorkerIDs: [21], workerCapacity: 2, producedToday: [] },
      { id: 11, name: 'Smederij', type: 'forge', level: 2, status: 'upgrading', position: { x: 2, y: 0 }, assignedWorkerIDs: [], workerCapacity: 1, producedToday: [{ resource: 'iron', amount: 3 }], upgradeProgress: 0.5, upgradeTargetLevel: 3 }
    ],
    workers: [{ id: 21, name: 'Leraar', activity: 'teaching', position: { x: 1, y: 0 } },
      { id: 22, name: 'Leerling', activity: 'playing', position: { x: 1, y: 1 } }],
    school: { buildingID: 10, teacherIDs: [21], pupilIDs: [22], playgroundIDs: [22], isInSession: false }
  };
  await setup(page, snapshot);
  let panel = await open(page, 'buildings', 'building', 10);
  await expect(panel).toContainText('School geopend');
  await expect(panel).toContainText('Speeltuin');
  await expect(panel).toContainText('Leerling');
  await panel.locator('[data-action="open-entity"][data-kind="worker"]').click();
  await expect(panel).toContainText('Leraar');
  panel = await open(page, 'buildings', 'building', 11);
  await expect(panel).toContainText('50%');
  await expect(panel).toContainText('IJzer: 3');
  await expect(panel).not.toContainText('farm.card.care');
});

test('farm and market show real stock and prices; rejected farm changes revert', async ({ page }) => {
  const snapshot = {
    day: 1, dayProgress: 0.5, villageName: 'Test',
    buildings: [
      { id: 10, name: 'Akker', type: 'farmPlants', level: 1, status: 'active', position: { x: 0, y: 0 },
        assignedWorkerIDs: [], workerCapacity: 1, farmType: 'grain', farmStock: 7,
        farmFoodInventory: { amounts: [{ kind: 'bread', quantity: 7 }] }, producedToday: [],
        hasWorkedToday: false, consecutiveIdleDays: 2 },
      { id: 11, name: 'Onbekende akker', type: 'farmPlants', level: 1, position: { x: 2, y: 0 }, assignedWorkerIDs: [] },
      { id: 12, name: 'Markt', type: 'market', level: 1, position: { x: 4, y: 0 }, assignedWorkerIDs: [], workerCapacity: 2 }
    ],
    markets: [{ id: 30, buildingID: 12, isOpen: false, prices: [{ item: 'food', price: 8 }], stalls: [] }]
  };
  const commands = await setup(page, snapshot, ['setFarmType']);
  let panel = await open(page, 'farms', 'building', 10);
  await expect(panel).toContainText('Brood 7 — 7 Voedsel');
  await expect(panel).toContainText('Vandaag nog niet verzorgd');
  await panel.getByTestId('farm-type').selectOption('corn');
  await expect.poll(() => commands.length).toBe(1);
  expect(commands[0]).toMatchObject({ type: 'setFarmType', id: 10, farmType: 'corn' });
  await expect(panel.getByTestId('farm-type')).toHaveValue('grain');
  await expect(page.locator('body')).toContainText('afgewezen');
  panel = await open(page, 'farms', 'building', 11);
  await expect(panel.getByTestId('farm-type')).toBeDisabled();
  panel = await open(page, 'buildings', 'building', 12);
  await expect(panel).toContainText('Markt geopend');
  await expect(panel).toContainText('Voedsel: 8');
});
