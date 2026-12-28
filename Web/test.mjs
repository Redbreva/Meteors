// What the shared browser test (BBCGameKit/Web/test.mjs) needs to know about this game.
export default {
  // How far the ship must have turned, in 64ths of a circle: the arrows turn it and don't move it. It has no mouse.
  stepRight: 15, stickRight: 20, mouse: false,
  // Spare ships, so that a hit doesn't end the game while something else is being tested.
  steady: 'webGame.game.test_set(2, 5)',
  beforeFiring: 'webGame.game.test_set(2, 5)',
  // Before the ship is left to its fate, so that the game asks for a name.
  goodScore: 'webGame.game.test_set(0, 30000); webGame.game.test_set(1, 0)',
  // Every frame of the forty minutes: more ships, a clear sheet every minute, and saucers of both sizes.
  keepGoing: `if (g.test_state(4) === 1) {
    if (i % 1500 === 0) g.test_set(2, 5);
    if (i % 3600 === 3000) g.test_set(3, 0);
    if (i % 2700 === 600) g.test_set(4, i / 2700 & 1);
    if (i % 400 === 50) g.game_key(126, 1, 0);
    if (i % 400 === 90) g.game_key(126, 0, 0);
    if (i % 1100 === 700) { g.game_key(4, 1, 104); webGame.step(1 / 60); g.game_key(4, 0, 0); }
  }`,
};
