// Reactions every piece shares. Each piece supplies its own poses; timing and flight live here.
//   poses: flail (airborne), sprawl (flat out), scared, ready
import { clip } from './anim.js';

export function reactions({ mid, height: h, depth, flail, sprawl, scared, ready, shiver, light = 1 }) {
  const lie = depth - mid, S = Math.sin;
  const still = { root: [0, 0, 0], tumble: [0, 0, 0], size: [1] };
  return {
    alert: clip(0.9, [
      { t: 0, stop: 1, root: 0, squash: 0 }, { t: 0.1, stop: 1, squash: [0.84], root: [0, 0, 0] },
      { t: 0.24, root: [0, 0.28 * light, 0], squash: [1.12], ...flail },
      { t: 0.4, stop: 1, root: [0, 0, 0], squash: [0.86], footL: 0, footR: 0, toeL: 0, toeR: 0 }, { t: 0.52, squash: [1.04] },
      { t: 0.66, stop: 1, squash: [1], ...ready }, { t: 0.9, stop: 1, ...ready },
    ], { next: 'guard', events: [[0.1, 'hop'], [0.4, 'land']] }),
    guard: { dur: 0.9, loop: true, fn: p => ({ ...ready, squash: [1 + S(p * 6.283) * 0.012] }) },
    cower: { dur: 1, loop: true, fn: (p, t) => {
      const j = S(t * 55), v = scared[shiver]; return { ...scared, [shiver]: [v[0], v[1], v[2] + j * 2] };
    } },
    stagger: clip(1.1, [
      { t: 0, ...still, squash: [0.82], ...flail }, { t: 0.12, squash: [1.08], root: [0, 0.07, -0.18], tumble: [-14, 0, 5] },
      { t: 0.3, stop: 1, root: [0, 0, -0.34], tumble: [-4, 0, -4], squash: [0.94], ...scared },
      { t: 0.5, squash: [1], tumble: [3, 0, 3] }, { t: 0.72, stop: 1, root: [0, 0, -0.34], squash: [0.95], tumble: [0, 0, 0], ...ready },
      { t: 0.84, root: [0, 0.09, -0.17], squash: [1.04] }, { t: 0.96, stop: 1, root: [0, 0, 0], squash: [0.95], ...ready }, { t: 1.08, stop: 1, squash: [1] }, // hops back into place
    ], { next: 'idle', nextFade: 0.3, events: [[0.96, 'land']] }),
    // struck: one and a quarter backflips, bounce, poof
    knock: clip(1.9, [
      { t: 0, ...still, squash: [0.74], ...flail },
      { t: 0.1, squash: [1.2], root: [-0.06, 0.34 * light, -0.3], tumble: [-70, 0, 8] },
      { t: 0.3, squash: [1.05], root: [-0.18, 0.3 + 0.42 * light, -0.85], tumble: [-240, 0, 14], ...flail },
      { t: 0.58, stop: 1, root: [-0.32, lie - 0.05, -1.4], tumble: [-450, 0, 6], squash: [0.76], ...sprawl },
      { t: 0.74, root: [-0.36, lie + 0.2 * light, -1.55], squash: [1.07], ...flail },
      { t: 0.92, stop: 1, root: [-0.4, lie, -1.66], tumble: [-450, 0, 0], squash: [0.92], ...sprawl },
      { t: 1.02, stop: 1, squash: [1] },
    ], { events: [[0.58, 'thud'], [0.92, 'land'], [1.6, 'poof']] }),
    // smashed from above: flat as a coin
    flat: clip(1.6, [
      { t: 0, ...still, squash: [0.8], ...scared }, { t: 0.06, stop: 1, squash: [0.1], ...sprawl },
      { t: 0.5, stop: 1, squash: [0.1] }, { t: 0.6, squash: [0.2] }, { t: 0.7, squash: [0.08] }, { t: 0.8, stop: 1, squash: [0.12] }, { t: 1.25, stop: 1, squash: [0.12] },
    ], { events: [[1.25, 'poof']] }),
    // magic: lifted, whirled and shrunk to nothing
    zap: clip(1.7, [
      { t: 0, ...still, squash: [0.85], ...flail }, { t: 0.12, squash: [1.15] },
      { t: 0.4, root: [0, 0.75, 0], squash: [1], tumble: [-10, 60, 6], size: [1] },
      { t: 0.8, root: [0, 0.95, 0], tumble: [10, 420, -8], size: [0.92], ...flail },
      { t: 1.4, stop: 1, root: [0, 1.05, 0], tumble: [0, 1700, 0], size: [0.06] },
    ], { events: [[1.38, 'poof']] }),
    // uppercut: over the horizon, with a twinkle
    launch: clip(1.6, [
      { t: 0, ...still, squash: [0.7], ...flail }, { t: 0.08, squash: [1.3], root: [0, 0.8, -0.1], tumble: [-40, 0, 0] },
      { t: 0.3, squash: [1.1], root: [0, 3.2, -0.9], tumble: [-330, 60, 0], size: [0.9] },
      { t: 1.1, stop: 1, root: [0, 8.2, -7], tumble: [-1500, 200, 0], size: [0.14] },
    ], { events: [[1.08, 'twinkle']] }),
    // hammered into the board in three taps, timed to the king's mace
    nail: clip(2.1, [
      { t: 0, stop: 1, ...still, squash: [0.72], ...flail }, { t: 0.07, stop: 1, root: [0, -h * 0.24, 0], squash: [0.9] }, { t: 0.2, stop: 1, squash: [1], ...scared }, { t: 0.36, stop: 1, root: [0, -h * 0.24, 0], squash: [1], ...scared },
      { t: 0.38, squash: [0.75] }, { t: 0.43, stop: 1, root: [0, -h * 0.52, 0], squash: [0.92] }, { t: 0.56, squash: [1.05] }, { t: 0.68, stop: 1, squash: [1] }, { t: 1.0, stop: 1, root: [0, -h * 0.52, 0], squash: [1] },
      { t: 1.07, stop: 1, root: [0, -h * 1.25, 0], squash: [0.9] },
    ], { events: [[1.45, 'poof']] }),
  };
}
