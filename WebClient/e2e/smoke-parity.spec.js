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
});
