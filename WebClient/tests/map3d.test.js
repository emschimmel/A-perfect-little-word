import assert from 'node:assert/strict';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { createServer } from 'vite';

test('fair stalls display the selected products and only the open second stall', async () => {
  globalThis.localStorage = { getItem: () => null };
  const server = await createServer({
    root: fileURLToPath(new URL('..', import.meta.url)),
    server: { middlewareMode: true },
    appType: 'custom',
  });
  try {
    const { makeFairStalls } = await server.ssrLoadModule('/src/map3d.js');
    const snapshot = (product, eastOpen = false) => ({
      fair: {
        isFairWeek: true,
        siteAvailability: { status: 'reserved', site: { origin: { x: 2, y: 3 }, width: 14, depth: 9 } },
        foodStalls: [{ side: 'west', isOpen: true }, { side: 'east', isOpen: eastOpen }],
        stallProducts: [{ side: 'west', product }, { side: 'east', product: 'fries' }],
      },
    });
    for (const product of ['popcorn', 'chickenSkewers', 'iceCream', 'fries']) {
      const root = makeFairStalls(snapshot(product));
      const west = root.getObjectByName('fairFoodStall:west');
      assert.ok(west.getObjectByName(`stallProduct:${product}`));
      assert.equal(root.getObjectByName('fairFoodStall:east'), undefined);
    }
    const root = makeFairStalls(snapshot('iceCream', true));
    assert.ok(root.getObjectByName('fairFoodStall:east').getObjectByName('stallProduct:fries'));
    assert.equal(root.getObjectByName('fairFoodStall:west').getObjectByName('stallProduct:popcorn'), undefined);
    assert.equal(makeFairStalls({}).children.length, 0);
  } finally {
    await server.close();
    delete globalThis.localStorage;
  }
});
