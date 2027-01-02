// CI only. ci.sh copies this into the simulator build, never into a release.
// Each launch of the app performs the next step, by pressing the same buttons
// a player would, and records what it saw where ci.sh can read it.
const step = Number(localStorage.getItem('smoke.step') ?? 0) + 1;
localStorage.setItem('smoke.step', String(step));

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const button = (text) => [...document.querySelectorAll('button')].find((b) => b.textContent.includes(text) && !b.disabled);
const has = (text) => document.body.innerText.toLowerCase().includes(text.toLowerCase());
const report = (value) => window.Capacitor.Plugins.Preferences.set({ key: `smoke.${step}`, value });

async function until(test, ms = 20000) {
  for (let t = 0; t < ms; t += 200) {
    const found = test();
    if (found) return found;
    await sleep(200);
  }
  throw new Error('timed out waiting for ' + test);
}

// Take whatever turn is on offer for a while: pass if possible, else the first
// button or legal card in the player's panel.
async function takeTurns(ms) {
  let taken = 0;
  for (let t = 0; t < ms; t += 500) {
    const options = [...document.querySelectorAll('.bottom-panel button:not(:disabled)')];
    const pick = options.find((b) => /pass/i.test(b.textContent)) ?? options[0];
    if (pick) {
      pick.click();
      taken++;
    }
    await sleep(500);
  }
  return taken;
}

const steps = {
  1: async () => {
    await until(() => button('Play vs Bots'));
    return 'home';
  },
  2: async () => {
    (await until(() => button('Play vs Bots'))).click();
    await until(() => document.querySelector('.game-screen'));
    const taken = await takeTurns(12000);
    if (!taken) throw new Error('no turn was offered');
    return `solo, ${taken} actions`;
  },
  3: async () => {
    await until(() => button('Resume game'));
    return 'saved game offered after a restart';
  },
  4: async () => {
    (await until(() => button('Play Online'))).click();
    (await until(() => button('Create room'))).click();
    await until(() => button('Invite friends'));
    (await until(() => button('Start game'))).click();
    await until(() => document.querySelector('.game-screen'));
    if (has('older build')) throw new Error('server version warning shown');
    return 'online game started';
  },
  // ci.sh opens an invite link while this waits.
  5: async () => {
    await until(() => has("You're invited") && has('TEST28'), 30000);
    return 'invite link opened the app';
  },
  6: async () => {
    (await until(() => button('Statistics'))).click();
    await until(() => has('Your statistics') && button('Game Center'));
    // Nobody is signed in to Game Center here, so this only shows that the
    // app's own plugin is there and answers.
    const { sent } = await window.Capacitor.Plugins.GameCenter.report({ scores: [], achievements: [] });
    return `statistics shown, Game Center ${sent ? 'signed in' : 'signed out'}`;
  },
  7: async () => {
    (await until(() => button('How to play'))).click();
    (await until(() => button('guided game'))).click();
    (await until(() => button('Next'))).click();
    (await until(() => button('Next'))).click();
    (await until(() => button('Bid 16'))).click();
    await until(() => has('secret trump suit'));
    return 'guided game started';
  },
};

try {
  await report('ok: ' + (await steps[step]()));
} catch (err) {
  await report('FAILED: ' + err.message);
}
