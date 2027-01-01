// Runs the App Store Connect setup against a small stand-in for Apple's API.
import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { generateKeyPairSync } from 'node:crypto';
import { createServer } from 'node:http';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { ACHIEVEMENTS, LEADERBOARDS } from '../src/native/gameCenterItems.ts';

type Item = { type: string; id: string; attributes: Record<string, unknown>; parent?: string };

const script = fileURLToPath(new URL('../ios/game-center/setup.mjs', import.meta.url));
const { privateKey } = generateKeyPairSync('ec', { namedCurve: 'P-256' });

test('sets up Game Center once, and leaves what exists alone', async () => {
  const items: Item[] = [
    { type: 'apps', id: 'app', attributes: { name: 'Kunukku 28' } },
    { type: 'bundleIds', id: 'watch', attributes: { identifier: 'com.twentyeightgame.app.watchkitapp' } },
    { type: 'bundleIds', id: 'phone', attributes: { identifier: 'com.twentyeightgame.app' } },
    { type: 'appStoreVersions', id: 'v1', attributes: { versionString: '1.0' }, parent: 'app' },
  ];
  let writes = 0;
  let uploaded = 0;
  // The part of a path after an id, and the kind of thing it lists.
  const related: Record<string, string> = {
    bundleIdCapabilities: 'bundleIdCapabilities', gameCenterDetail: 'gameCenterDetails',
    gameCenterLeaderboardsV2: 'gameCenterLeaderboards', gameCenterAchievementsV2: 'gameCenterAchievements',
    image: 'gameCenterAchievementImages', appStoreVersions: 'appStoreVersions', gameCenterAppVersion: 'gameCenterAppVersions',
  };
  const single = ['gameCenterDetail', 'image', 'gameCenterAppVersion'];

  const server = createServer(async (req, res) => {
    const chunks: Buffer[] = [];
    for await (const chunk of req) chunks.push(chunk as Buffer);
    const body = Buffer.concat(chunks);
    const [, , type, id, relation] = new URL(req.url!, 'http://x').pathname.split('/');
    const answer = (data: unknown, status = 200) => res.writeHead(status).end(JSON.stringify({ data }));
    if (type === 'upload') {
      uploaded += body.length;
      return answer(null);
    }
    if (req.method === 'GET') {
      const kind = relation === 'versions' ? type.replace(/s$/, 'Versions')
        : relation === 'localizations' ? type.replace('Versions', 'Localizations')
        : relation ? related[relation] : type;
      const found = items.filter((i) => i.type === kind && (!relation || i.parent === id));
      if (!single.includes(relation)) return answer(found);
      return found[0] ? answer(found[0]) : res.writeHead(404).end('{"errors":[]}');
    }
    writes++;
    const { data, included } = JSON.parse(body.toString());
    if (req.method === 'PATCH') {
      const item = items.find((i) => i.id === id)!;
      if (data.attributes.uploaded) item.attributes.assetDeliveryState = { state: 'COMPLETE' };
      return answer(item);
    }
    const parents = Object.values(data.relationships as Record<string, { data: { id: string } }>);
    const item: Item = { type, id: `n${items.length}`, attributes: { ...data.attributes }, parent: parents[0].data.id };
    items.push(item);
    for (const extra of included ?? []) {
      items.push({ type: extra.type, id: `n${items.length}`, attributes: { version: 1 }, parent: item.id });
    }
    if (type === 'gameCenterAchievementImages') {
      const half = Math.floor(data.attributes.fileSize / 2);
      item.attributes.uploadOperations = [[0, half], [half, data.attributes.fileSize - half]].map(([offset, length]) => ({
        method: 'PUT', url: `${base}/v1/upload`, offset, length, requestHeaders: [{ name: 'Content-Type', value: 'image/png' }],
      }));
    }
    return answer(item, 201);
  });
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${(server.address() as { port: number }).port}`;
  const run = async (...args: string[]) =>
    (
      await promisify(execFile)(process.execPath, [script, ...args], {
        env: {
          ...process.env, ASC_API: base, ASC_KEY_ID: 'k', ASC_ISSUER_ID: 'i',
          ASC_PRIVATE_KEY: privateKey.export({ type: 'pkcs8', format: 'pem' }) as string,
        },
      })
    ).stdout;

  try {
    assert.match(await run(), /Nothing was changed/);
    assert.equal(writes, 0);

    await run('--apply');
    const count = (type: string) => items.filter((i) => i.type === type).length;
    assert.equal(count('gameCenterLeaderboards'), LEADERBOARDS.length);
    assert.equal(count('gameCenterLeaderboardLocalizations'), LEADERBOARDS.length);
    assert.equal(count('gameCenterAchievements'), ACHIEVEMENTS.length);
    assert.equal(count('gameCenterAchievementLocalizations'), ACHIEVEMENTS.length);
    assert.equal(count('gameCenterAppVersions'), 1);
    assert.equal(items.find((i) => i.type === 'bundleIdCapabilities')?.parent, 'phone');
    const images = items.filter((i) => i.type === 'gameCenterAchievementImages');
    assert.equal(images.length, ACHIEVEMENTS.length);
    assert.equal(uploaded, images.reduce((sum, i) => sum + (i.attributes.fileSize as number), 0));

    const before = writes;
    assert.match(await run('--apply'), /Everything is in place/);
    assert.equal(writes, before);
  } finally {
    server.close();
  }
});
