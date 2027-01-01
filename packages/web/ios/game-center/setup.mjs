// Creates the app's leaderboards and achievements in App Store Connect from
// src/native/gameCenterItems.ts, and turns Game Center on for the version being
// prepared. Run by the Game Center workflow.
//
//   node setup.mjs           says what is missing and changes nothing
//   node setup.mjs --apply   adds it
//
// It only ever adds: whatever already exists is left as it is, so it can be run
// again after a failure, and wording changed on Apple's site is kept. It does
// not submit anything for review. Needs ASC_PRIVATE_KEY, ASC_KEY_ID
// and ASC_ISSUER_ID.
import { sign } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { ACHIEVEMENTS, LEADERBOARDS } from '../../src/native/gameCenterItems.ts';

const BUNDLE_ID = 'com.twentyeightgame.app';
const LOCALE = 'en-US';
const API = process.env.ASC_API ?? 'https://api.appstoreconnect.apple.com';
const apply = process.argv.includes('--apply');

const { ASC_PRIVATE_KEY, ASC_KEY_ID, ASC_ISSUER_ID } = process.env;
if (!ASC_PRIVATE_KEY || !ASC_KEY_ID || !ASC_ISSUER_ID) throw new Error('The App Store Connect key is missing.');

function token() {
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const body = [
    encode({ alg: 'ES256', kid: ASC_KEY_ID, typ: 'JWT' }),
    encode({ iss: ASC_ISSUER_ID, iat: now, exp: now + 600, aud: 'appstoreconnect-v1' }),
  ].join('.');
  return `${body}.${sign('sha256', Buffer.from(body), { key: ASC_PRIVATE_KEY, dsaEncoding: 'ieee-p1363' }).toString('base64url')}`;
}

async function request(method, path, body) {
  const response = await fetch(API + path, {
    method,
    headers: { Authorization: `Bearer ${token()}`, 'Content-Type': 'application/json' },
    body: body && JSON.stringify(body),
  });
  const text = await response.text();
  if (!response.ok) {
    const errors = (() => {
      try {
        return JSON.parse(text).errors.map((e) => `${e.title}: ${e.detail}`).join('\n  ');
      } catch {
        return text.slice(0, 500);
      }
    })();
    throw Object.assign(new Error(`${method} ${path} answered ${response.status}\n  ${errors}`), { status: response.status });
  }
  return text ? JSON.parse(text).data : null;
}

const get = (path) => request('GET', path);
// For a single related thing that may not exist yet.
const find = (path) => get(path).catch((err) => (err.status === 404 ? null : Promise.reject(err)));
const create = (version, type, attributes, relationships, included) =>
  request('POST', `/${version}/${type}`, { data: { type, attributes, relationships }, ...(included && { included }) });
const link = (type, id) => ({ data: { type, id } });

let missing = 0;
// Does one step, or only says it would.
async function add(what, step) {
  missing++;
  console.log(`${apply ? 'Adding' : 'Missing'}: ${what}`);
  return apply ? step() : null;
}

// Creates an item if needed, and gives back its version's English text, which
// is where Apple keeps the name, the description and the picture.
async function ensureItem(existing, { type, versionType, textType, label, id, attributes, text, detail }) {
  let item = existing.find((e) => e.attributes.vendorIdentifier === id);
  item ??= await add(label, () =>
    create(
      'v2',
      type,
      { referenceName: label, vendorIdentifier: id, ...attributes },
      { gameCenterDetail: link('gameCenterDetails', detail.id), versions: { data: [{ type: versionType, id: '${version}' }] } },
      [{ type: versionType, id: '${version}' }]
    )
  );
  if (!item) return null;
  const versions = await get(`/v2/${type}/${item.id}/versions?limit=50`);
  const version = versions.sort((a, b) => b.attributes.version - a.attributes.version)[0];
  const texts = await get(`/v2/${versionType}/${version.id}/localizations?limit=50`);
  return (
    texts.find((t) => t.attributes.locale === LOCALE) ??
    (await add(`${label}: English text`, () =>
      create('v2', textType, { locale: LOCALE, ...text }, { version: link(versionType, version.id) })
    ))
  );
}

async function ensureImage(label, text, file) {
  const image = await find(`/v2/gameCenterAchievementLocalizations/${text.id}/image`);
  const state = image?.attributes.assetDeliveryState?.state;
  if (image && state !== 'AWAITING_UPLOAD' && state !== 'FAILED') return;
  await add(`${label}: picture`, async () => {
    // Left over from an upload that did not finish.
    if (image) await request('DELETE', `/v2/gameCenterAchievementImages/${image.id}`);
    const bytes = readFileSync(new URL(`images/${file}`, import.meta.url));
    const reserved = await create(
      'v2',
      'gameCenterAchievementImages',
      { fileName: file, fileSize: bytes.length },
      { localization: link('gameCenterAchievementLocalizations', text.id) }
    );
    for (const part of reserved.attributes.uploadOperations) {
      const sent = await fetch(part.url, {
        method: part.method,
        headers: Object.fromEntries(part.requestHeaders.map((h) => [h.name, h.value])),
        body: bytes.subarray(part.offset, part.offset + part.length),
      });
      if (!sent.ok) throw new Error(`Uploading ${file} answered ${sent.status}`);
    }
    await request('PATCH', `/v2/gameCenterAchievementImages/${reserved.id}`, {
      data: { type: 'gameCenterAchievementImages', id: reserved.id, attributes: { uploaded: true } },
    });
  });
}

const [app] = await get(`/v1/apps?filter[bundleId]=${BUNDLE_ID}`);
if (!app) throw new Error(`No app with the bundle id ${BUNDLE_ID}.`);
console.log(`App: ${app.attributes.name}`);

// The filter also matches longer ids, such as the watch app's.
const bundle = (await get(`/v1/bundleIds?filter[identifier]=${BUNDLE_ID}&limit=200`)).find(
  (b) => b.attributes.identifier === BUNDLE_ID
);
if (!bundle) throw new Error(`${BUNDLE_ID} is not registered as an identifier.`);
const capabilities = await get(`/v1/bundleIds/${bundle.id}/bundleIdCapabilities`);
if (!capabilities.some((c) => c.attributes.capabilityType === 'GAME_CENTER')) {
  await add('Game Center on the app identifier', () =>
    create('v1', 'bundleIdCapabilities', { capabilityType: 'GAME_CENTER' }, { bundleId: link('bundleIds', bundle.id) })
  );
}

const detail =
  (await find(`/v1/apps/${app.id}/gameCenterDetail`)) ??
  (await add('Game Center for the app', () => create('v1', 'gameCenterDetails', undefined, { app: link('apps', app.id) })));
const list = (what) => (detail ? get(`/v1/gameCenterDetails/${detail.id}/${what}?limit=200`) : []);

const leaderboards = await list('gameCenterLeaderboardsV2');
for (const item of LEADERBOARDS) {
  await ensureItem(leaderboards, {
    type: 'gameCenterLeaderboards',
    versionType: 'gameCenterLeaderboardVersions',
    textType: 'gameCenterLeaderboardLocalizations',
    label: item.name,
    id: item.id,
    detail,
    attributes: { defaultFormatter: 'INTEGER', submissionType: 'BEST_SCORE', scoreSortType: 'DESC' },
    text: {
      name: item.name,
      description: item.description,
      formatterSuffixSingular: item.unit[0],
      formatterSuffix: item.unit[1],
    },
  });
}

const achievements = await list('gameCenterAchievementsV2');
for (const item of ACHIEVEMENTS) {
  const text = await ensureItem(achievements, {
    type: 'gameCenterAchievements',
    versionType: 'gameCenterAchievementVersions',
    textType: 'gameCenterAchievementLocalizations',
    label: item.name,
    id: item.id,
    detail,
    attributes: { points: item.points, showBeforeEarned: true, repeatable: false },
    text: { name: item.name, beforeEarnedDescription: item.before, afterEarnedDescription: item.after },
  });
  if (text) await ensureImage(item.name, text, item.image);
}

const [release] = await get(
  `/v1/apps/${app.id}/appStoreVersions?filter[platform]=IOS&filter[appVersionState]=PREPARE_FOR_SUBMISSION`
);
if (!release) {
  console.log('No version is being prepared, so Game Center was not turned on for one.');
} else {
  const label = `Game Center on version ${release.attributes.versionString}`;
  let enabled = await find(`/v1/appStoreVersions/${release.id}/gameCenterAppVersion`);
  enabled ??= await add(label, () =>
    create('v1', 'gameCenterAppVersions', undefined, { appStoreVersion: link('appStoreVersions', release.id) })
  );
  if (enabled?.attributes?.enabled === false) {
    await add(`${label}: turned on`, () =>
      request('PATCH', `/v1/gameCenterAppVersions/${enabled.id}`, {
        data: { type: 'gameCenterAppVersions', id: enabled.id, attributes: { enabled: true } },
      })
    );
  }
}

console.log(missing === 0 ? 'Everything is in place.' : apply ? 'Done.' : 'Nothing was changed. Run it with "apply" to add these.');
