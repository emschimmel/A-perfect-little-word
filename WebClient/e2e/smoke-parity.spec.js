import { test, expect } from '@playwright/test';

test.describe('WebClient smoke parity (around map)', () => {
  test.beforeEach(async ({ page }) => {
    await page.addInitScript(() => {
      localStorage.setItem('aplw.language', 'nl');
      localStorage.setItem('aplw.sound', 'off');
    });
  });

  test('shell, topbar and map controls load', async ({ page }) => {
    await page.goto('/');
    await expect(page.getByTestId('app-main')).toBeVisible();
    await expect(page.getByTestId('topbar-clock')).toBeVisible();
    await expect(page.getByTestId('btn-settings')).toBeVisible();
    await expect(page.getByTestId('btn-pause')).toBeVisible();
    await expect(page.getByTestId('slider-speed')).toBeVisible();
    await expect(page.getByTestId('map-canvas')).toBeVisible();
    await expect(page.getByTestId('map-zoom')).toBeVisible();
    await expect(page.getByTestId('map-rotate-left')).toBeVisible();
    await expect(page.getByTestId('map-rotate-right')).toBeVisible();
    await expect(page.getByTestId('map-reset')).toBeVisible();
    await expect(page.getByTestId('map-street-view')).toBeVisible();
  });

  test('Dutch UI has no obvious English leaks in core controls', async ({ page }) => {
    await page.goto('/');
    await expect(page.getByTestId('tab-map')).toContainText(/Kaart/i);
    await expect(page.getByTestId('tab-workers')).toContainText(/Werkers|Inwoners/i);
    await expect(page.getByTestId('tab-houses')).toContainText(/Huizen/i);
    await expect(page.getByTestId('tab-buildings')).toContainText(/Gebouwen/i);
    await expect(page.getByTestId('tab-events')).toContainText(/Gebeurtenissen/i);
    await expect(page.locator('body')).not.toContainText(/\bSawmill\b|\bBakery\b|\bForge\b|\bCarpenter\b/);
  });

  test('settings flow opens and shows key controls', async ({ page }) => {
    await page.goto('/');
    await page.getByTestId('btn-settings').click();
    await expect(page.getByTestId('settings-language')).toBeVisible();
    await expect(page.getByTestId('settings-sound')).toBeVisible();
    await expect(page.getByTestId('settings-style')).toBeVisible();
    await expect(page.getByTestId('settings-strictness')).toBeVisible();
    await expect(page.getByTestId('settings-risk-general')).toBeVisible();
    await expect(page.getByTestId('settings-hunt-animals')).toBeVisible();
    await expect(page.getByTestId('settings-event-subscription')).toBeAttached();
  });

  test('tab navigation flow shows main panels', async ({ page }) => {
    await page.goto('/');
    const tabs = [
      ['tab-map', 'tab-map'],
      ['tab-workers', 'tab-workers'],
      ['tab-houses', 'tab-houses'],
      ['tab-buildings', 'tab-buildings'],
      ['tab-farms', 'tab-farms'],
      ['tab-coops', 'tab-coops'],
      ['tab-castle', 'tab-main'],
      ['tab-fair', 'tab-fair'],
      ['tab-events', 'tab-events'],
    ];
    for (const [testId, panelId] of tabs) {
      await page.getByTestId(testId).click();
      await expect(page.locator(`#${panelId}`)).toBeVisible();
    }
    await page.getByTestId('tab-workers').click();
    await expect(page.getByTestId('workers-hide-deceased')).toBeVisible();
    await expect(page.getByTestId('risk-general')).toBeVisible();
    await page.getByTestId('tab-events').click();
    await expect(page.getByTestId('events-filter-severity')).toBeVisible();
    await expect(page.getByTestId('events-filter-type')).toBeVisible();
  });

  test('map selection opens and closes an actionable building overlay', async ({ page }) => {
    const snapshot = {
      day: 1, dayProgress: 0.5, villageName: 'Test',
      buildings: [{
        id: 12, name: 'Werkplaats', type: 'carpentry', level: 1,
        position: { x: 0, y: 0 }, assignedWorkerIDs: [],
        appearance: { wallColorHex: '#abcdef', roofColorHex: '#123456', layoutIndex: 0 }
      }]
    };
    const commands = [];
    await page.addInitScript(() => {
      localStorage.setItem('aplw.activeGameID', 'test');
      localStorage.setItem('aplw.sessionID', 'session');
      window.WebSocket = class {
        static OPEN = 1;
        static CONNECTING = 0;
        readyState = 3;
        close() {}
      };
    });
    await page.route('**/api/**', async (route) => {
      const request = route.request();
      const path = new URL(request.url()).pathname;
      if (path.endsWith('/command')) commands.push(request.postDataJSON().command);
      const data = path.endsWith('/open')
        ? { game: { id: 'test' }, sessionID: 'session', snapshot, isPaused: true, speed: 1 }
        : path.endsWith('/events') ? { events: [] }
          : path.endsWith('/command') ? { snapshot } : [];
      await route.fulfill({ json: data });
    });
    await page.goto('/');
    await page.getByTestId('tab-buildings').click();
    await page.locator('.card[data-kind="building"][data-id="12"] [data-action="open-entity"][data-kind="building"]').click();

    const panel = page.getByTestId('map-overlay-building');
    await expect(panel).toBeVisible();
    await expect(panel).toContainText('Werkplaats');
    await panel.locator('[data-action="apply-appearance"]').click();
    await expect.poll(() => commands.length).toBe(1);
    expect(commands[0]).toMatchObject({ type: 'setBuildingAppearance', id: 12, wall: '#abcdef' });
    await page.getByTestId('detail-close').click();
    await expect(panel).toBeHidden();

    const canvas = page.getByTestId('map-canvas');
    const size = await canvas.boundingBox();
    await canvas.click({ position: { x: size.width / 2, y: size.height / 2 } });
    await expect(panel).toBeVisible();
    await expect(panel).toContainText('Werkplaats');
  });

  test('coop on the map opens the same animal controls as the coop tab', async ({ page }) => {
    const snapshot = {
      day: 1, dayProgress: 0.5, villageName: 'Test',
      buildings: [{ id: 12, name: 'Kippenhok', type: 'chickenCoop', level: 1, position: { x: 0, y: 0 } }],
      coops: [{ id: 12, buildingID: 12, eggsUncollected: 4, animals: [
        { id: 21, name: 'Haan', isRooster: true, isChick: false },
        { id: 22, name: 'Hen', isRooster: false, isChick: false }
      ] }]
    };
    const commands = [];
    await page.addInitScript(() => {
      localStorage.setItem('aplw.activeGameID', 'test');
      localStorage.setItem('aplw.sessionID', 'session');
      window.WebSocket = class {
        static OPEN = 1;
        static CONNECTING = 0;
        readyState = 3;
        close() {}
      };
    });

    await page.route('**/api/**', async (route) => {
      const request = route.request();
      const path = new URL(request.url()).pathname;
      if (path.endsWith('/command')) commands.push(request.postDataJSON().command);
      const data = path.endsWith('/open')
        ? { game: { id: 'test' }, sessionID: 'session', snapshot, isPaused: true, speed: 1 }
        : path.endsWith('/events') ? { events: [] }
          : path.endsWith('/command') ? { snapshot } : [];
      await route.fulfill({ json: data });
    });
    await page.goto('/');
    await page.getByTestId('tab-coops').click();
    await page.locator('.card[data-kind="coop"] [data-action="open-entity"]').click();
    const panel = page.getByTestId('map-overlay-building');
    await expect(panel).toContainText('Kippenhok');
    await expect(panel.getByTestId('coop-add-rooster')).toBeDisabled();
    await expect(panel.getByTestId('coop-delete')).toHaveCount(0);
    await panel.getByTestId('coop-add-chick').selectOption('22');
    await expect.poll(() => commands.length).toBe(1);
    expect(commands[0]).toMatchObject({ type: 'addCoopAnimal', coopID: 12, kind: 'chick', motherID: 22 });
    await page.getByTestId('detail-close').click();
    const canvas = page.getByTestId('map-canvas');
    const size = await canvas.boundingBox();
    await canvas.click({ position: { x: size.width / 2, y: size.height / 2 } });
    await expect(panel.getByTestId('coop-add-chick')).toBeVisible();
  });

  test('market popup shows stalls and follows their sellers', async ({ page }) => {
    const snapshot = {
      day: 1, dayProgress: 0.5, villageName: 'Test',
      buildings: [{ id: 12, name: 'Markt', type: 'market', level: 1,
        position: { x: 0, y: 0 }, assignedWorkerIDs: [21], workerCapacity: 2 }],
      workers: [{ id: 21, name: 'Verkoper', kind: 'adult', activity: 'trading',
        position: { x: 1, y: 0 }, skills: [] }],
      markets: [{ id: 13, buildingID: 12, stalls: [
        { index: 0, sellerID: 21, item: 'food', price: 7 },
        { index: 1, sellerID: null, item: null, price: null }
      ] }]
    };
    await page.addInitScript(() => {
      localStorage.setItem('aplw.activeGameID', 'test');
      localStorage.setItem('aplw.sessionID', 'session');
      window.WebSocket = class {
        static OPEN = 1;
        static CONNECTING = 0;
        readyState = 3;
        close() {}
      };
    });
    await page.route('**/api/**', async (route) => {
      const path = new URL(route.request().url()).pathname;
      const data = path.endsWith('/open')
        ? { game: { id: 'test' }, sessionID: 'session', snapshot, isPaused: true, speed: 1 }
        : path.endsWith('/events') ? { events: [] } : [];
      await route.fulfill({ json: data });
    });
    await page.goto('/');
    await page.getByTestId('tab-buildings').click();
    await page.locator('.card[data-kind="building"][data-id="12"] [data-action="open-entity"][data-kind="building"]').click();
    const panel = page.getByTestId('map-overlay-building');
    await expect(panel).toContainText('Marktkramen');
    await expect(panel.locator('tbody tr')).toHaveCount(2);
    await expect(panel.locator('tbody tr').first()).toContainText('7');
    await panel.locator('tbody [data-action="open-entity"][data-kind="worker"]').click();
    await expect(panel).toContainText('Verkoper');
    await expect(panel.getByTestId('map-focus-entity')).toBeVisible();
  });
});
