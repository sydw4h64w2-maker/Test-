// The world of "The Bridge That Counts": a river town, the living stone bridge (face, two hands), built in code.
// The river runs along x; the bridge goes over it along z. Home (the town and the stone face) is at -z, Nilo's side +z.
import * as THREE from "three";
import { creature, foliage, houses, model, part, PALETTE, recipe, terrain, water, type Block, type BuildContext, type BuildFrame, type CreatureRecipe, type V3 } from "../engine/build";

const D = Math.PI / 180;
const cl = (x: number) => Math.min(1, Math.max(0, x));
const sm = (x: number) => { const k = cl(x); return k * k * (3 - 2 * k); };
export const DECK = 0.3, RIVER = -4, GATE_Z = -20;
/** the face: centre of the head, the point between its eyes (cameras) */
export const FACE: V3 = [0, 17, GATE_Z + 5], EYES: V3 = [0, 19.2, GATE_Z + 5.4], MOUTH: V3 = [0, 13.6, GATE_Z + 5];

const ST = { a: "#8f8b8c", b: "#7b777a", c: "#a5a1a0", dark: "#4a474d", moss: "#5d7a3c" };

// ---------------------------------------------------------------- what each shot tells the bridge to do
export interface HandPose { at: V3; yaw?: number; flip?: boolean; curl: number; base: V3; tilt?: number }
export interface Act {
  R?: (lf: number) => HandPose; L?: (lf: number) => HandPose;
  /** 0 closed .. 1 wide open */
  mouth?: (t: number, lf: number) => number;
  /** 0 furious .. 1 gentle */
  mood?: (lf: number) => number;
  /** eyes open 0..1 */
  lids?: (lf: number) => number;
  /** the tear: 0 at the eye .. 1 in the water */
  tear?: (lf: number) => number;
  /** the red shoe hangs from the R hand's finger */
  shoe?: boolean;
  /** lamp posts on this side of the bridge stand in the lens: left out of the shot */
  hide?: 1 | -1;
  /** lamps lit: 4 pairs, near Nilo's side first */
  lamps?: (lf: number) => [number, number, number, number];
}
export const ACTS = new Map<number, Act>();

// ---------------------------------------------------------------- land, river, town
export const quayed = (x: number, z: number): number => { const a = Math.abs(z); return a < 15 ? -9 : a < 17.4 ? -9 + ((a - 15) / 2.4) * 9 : 0; };
const isPath = (x: number, z: number) => Math.abs(x) < 6.5 && Math.abs(z) > 16;

const pathway = (): Block => {
  const parts: THREE.BufferGeometry[] = [];
  // quay walls along both banks
  for (const s of [-1, 1]) for (const [x, w] of [[-153, 290], [153, 290], [0, 16]] as [number, number][])
    parts.push(part.box([w, 9.4, 2.2], { at: [x, -4.45, s * 17.4], colour: ST.b }), part.box([w, 0.5, 2.8], { at: [x, 0.02, s * 17.4], colour: ST.c }));
  return { kind: "quay", solid: false, object: model(parts, { name: "quay" }) };
};

const bridgeBody = (): Block => {
  const out: [number, number][] = [[-20, 0.3], [-20, -9]];
  const arch = (c: number, r: number) => { out.push([c - r, -9]); for (let i = 0; i <= 14; i++) { const a = Math.PI - (i / 14) * Math.PI; out.push([c + r * Math.cos(a), -6.5 + 5 * Math.sin(a)]); } out.push([c + r, -9]); };
  arch(-11, 4); arch(0, 5); arch(11, 4);
  out.push([20, -9], [20, 0.3]);
  const parts = [part.extrude(out, { depth: 11.4, bevel: 0.02, colour: ST.b, rot: [0, 90, 0] })];
  // paving: big slabs, each its own grey
  const tones = ["#9b9794", "#8f8b88", "#a39f9a", "#96918f"];
  for (let i = 0; i < 16; i++) for (let j = 0; j < 4; j++)
    parts.push(part.box([2.5, 0.06, 2.42], { at: [-3.9 + j * 2.6, 0.27, -18.75 + i * 2.5], colour: tones[(i * 7 + j * 5 + ((i * j) % 3)) % 4] }));
  // parapets with blocks on top
  for (const s of [-1, 1]) {
    parts.push(part.box([0.8, 1.9, 31], { at: [s * 5.6, 1.2, 1], colour: ST.a }));
    parts.push(part.box([1.1, 0.35, 31], { at: [s * 5.6, 2.25, 1], colour: ST.c }));
    for (let i = 0; i < 4; i++) parts.push(part.roundedBox([1.4, 3.1, 1.4], { at: [s * 5.6, 1.7, -12 + i * 8.6], radius: 0.12, colour: ST.c }));
    for (let i = 0; i < 5; i++) parts.push(part.sphere([0.5, 0.28, 0.9], { at: [s * 6.0, 1.9 - (i % 3) * 0.5, -10 + i * 5.7], colour: ST.moss, detail: 10 }));
  }
  const flat = (x: number, z: number) => (Math.abs(x) < 5.2 && Math.abs(z) < 20 ? DECK : null);
  return { kind: "bridge", object: model(parts, { name: "bridge", solid: false }), ground: (x, z) => flat(x, z) };
};

// ---------------------------------------------------------------- lamps (they go out one by one)
export const LAMP_Z = [13.8, 5.2, -3.4, -12];
const lamps = (day: string[]): Block => {
  const g = new THREE.Group(), posts: [number, THREE.Object3D][] = [];
  const bulbs: THREE.MeshBasicMaterial[] = [], lights: THREE.PointLight[] = [];
  LAMP_Z.forEach((z, i) => {
    const mat = new THREE.MeshBasicMaterial({ color: "#ffd27a" }); bulbs.push(mat);
    for (const s of [-1, 1]) {
      const post = model([
        part.cylinder(0.16, 0.24, 3.6, { at: [0, 1.8, 0], colour: "#2b2f36", sides: 10 }),
        part.cone(0.75, 0.6, { at: [0, 4.75, 0], colour: "#2b2f36", sides: 4 }),
        part.box([0.9, 0.12, 0.9], { at: [0, 3.65, 0], colour: "#2b2f36" }),
      ], { at: [s * 5.6, 3.2, z], solid: false });
      const b = new THREE.Mesh(new THREE.BoxGeometry(0.7, 1.05, 0.7), mat); b.position.set(s * 5.6, 7.4, z); b.userData.solid = false;
      g.add(post, b); posts.push([s, post], [s, b]);
    }
    const l = new THREE.PointLight("#ffb865", 0, 26, 2); l.position.set(0, 7.2, z); lights.push(l); g.add(l);
  });
  return { kind: "bridge lamps", solid: false, object: g, update(f) {
    const on = ACTS.get(f.shot)?.lamps?.(f.lf) ?? [1, 1, 1, 1], d = day.includes(f.set), hide = ACTS.get(f.shot)?.hide;
    for (const [s, o] of posts) o.visible = s !== hide;
    on.forEach((k, i) => { bulbs[i].color.set(d ? "#8b97a5" : "#2a2c33").lerp(new THREE.Color("#ffd98c"), d ? 0 : k); lights[i].intensity = d ? 0 : k * 105; });
  } };
};

// ---------------------------------------------------------------- the stone face over the gate
const face = (): Block => {
  const root = new THREE.Group(); root.name = "stone face";
  const [cx, cy, cz] = [0, 17, GATE_Z];
  const P: THREE.BufferGeometry[] = [];
  for (const s of [-1, 1]) { // the two gate pillars
    for (let i = 0; i < 5; i++) P.push(part.roundedBox([4.2 - (i % 2) * 0.3, 2.35, 5.2 - (i % 2) * 0.3], { at: [s * 8.0, 1.1 + i * 2.3, cz], radius: 0.18, colour: [ST.a, ST.b, ST.c][(i + (s > 0 ? 1 : 0)) % 3] }));
    P.push(part.sphere([1.3, 2.4, 1.5], { at: [s * 8.7, cy + 0.6, cz], colour: ST.b }));                       // ears
  }
  P.push(part.roundedBox([20, 2.2, 6], { at: [0, 11.6, cz - 0.6], radius: 0.4, colour: ST.b }));               // the lintel (chin shelf)
  P.push(part.sphere([8.6, 7.6, 5.2], { at: [cx, cy, cz], colour: ST.a, detail: 36 }));                         // the head
  for (const s of [-1, 1]) P.push(part.sphere([2.3, 1.8, 1.4], { at: [s * 4.9, cy - 1.7, cz + 3.6], colour: ST.c }));     // cheeks
  P.push(part.lathe([[1.35, 0], [1.5, 0.7], [1.0, 2.2], [0.6, 3.6], [0, 4]], { at: [0, cy - 1.4, cz + 5.0], rot: [-8, 0, 0], colour: ST.c, segments: 18 })); // nose
  const rows = [[-6, 23.2], [-3.1, 24.6], [0, 25.2], [3.1, 24.6], [6, 23.2]];
  rows.forEach(([x, y], i) => P.push(part.roundedBox([2.6, 2.4, 3.6], { at: [x, y, cz], rot: [0, 0, -x * 3.2], radius: 0.25, colour: i % 2 ? ST.b : ST.c })));   // the crown of blocks
  for (const [x, y, z, r] of [[-5.6, 22.2, 2.2, 1.7], [-2.5, 23.6, 2.0, 1.3], [4.4, 22.8, 2.2, 1.9], [7.4, 20.0, 1.6, 1.2], [-8.0, 13.2, 2.4, 1.1], [1.2, 24.0, 1.8, 1.0]])
    P.push(part.sphere([r * 1.25, r * 0.6, r], { at: [x, y, cz + z], colour: ST.moss, detail: 12 }));                                                            // moss hair
  root.add(model(P, { name: "stone face body" }));
  // mouth
  const mouth = new THREE.Group(); mouth.position.set(0, cy - 3.5, cz + 4.05); root.add(mouth);
  const hole = new THREE.Mesh(part.sphere([3.3, 1, 1.1], { colour: "#1b161d" }), new THREE.MeshBasicMaterial({ color: "#1a141c" })); mouth.add(hole);
  const upper = model([-2.25, -0.75, 0.75, 2.25].map((x) => part.roundedBox([1.3, 1.0, 0.7], { at: [x, 0, 0], radius: 0.12, colour: "#cfc9bd" })), { solid: false });
  const lower = model([-1.5, 0, 1.5].map((x) => part.roundedBox([1.35, 0.95, 0.7], { at: [x, 0, 0], radius: 0.12, colour: "#bdb7ab" })), { solid: false });
  mouth.add(upper, lower);
  const lipU = model([part.tube([[-3.7, 0, 0], [-1.9, 0.55, 0.45], [0, 0.7, 0.6], [1.9, 0.55, 0.45], [3.7, 0, 0]], { radius: 0.5, colour: ST.c })], { solid: false });
  const lipD = model([part.tube([[-3.7, 0, 0], [-1.9, -0.5, 0.45], [0, -0.65, 0.6], [1.9, -0.5, 0.45], [3.7, 0, 0]], { radius: 0.6, colour: ST.c })], { solid: false });
  mouth.add(lipU, lipD);
  // eyes: dark sockets, glowing balls, a pupil, lids and brows
  const glow = new THREE.MeshBasicMaterial({ color: "#ffb52e" }), pupilM = new THREE.MeshBasicMaterial({ color: "#2a1408" });
  const lidsU: THREE.Object3D[] = [], brows: THREE.Object3D[] = [], pupils: THREE.Mesh[] = [];
  for (const s of [-1, 1]) {
    const e = new THREE.Group(); e.position.set(s * 3.3, cy + 2.0, cz + 4.15); root.add(e);
    e.add(new THREE.Mesh(new THREE.SphereGeometry(1, 24, 16).scale(2.0, 1.85, 0.75), new THREE.MeshBasicMaterial({ color: "#231d24" })));
    const ball = new THREE.Mesh(new THREE.SphereGeometry(1, 28, 18).scale(1.6, 1.5, 0.95), glow); ball.position.z = 0.18; e.add(ball);
    const pu = new THREE.Mesh(new THREE.SphereGeometry(1, 20, 14).scale(0.55, 0.68, 0.3), pupilM); pu.position.set(-s * 0.25, -0.35, 0.98); e.add(pu); pupils.push(pu);
    const lid = model([part.sphere([2.05, 1.9, 1.25], { colour: ST.b })], { solid: false }); lid.position.set(0, 2.6, 0.25); e.add(lid); lidsU.push(lid);
    const brow = model([part.roundedBox([4.4, 1.15, 1.5], { radius: 0.4, colour: ST.dark })], { solid: false }); brow.position.set(0, 2.15, 0.9); e.add(brow); brow.userData.s = s; brows.push(brow);
  }
  const eyeLight = new THREE.PointLight("#ffb040", 0, 40, 2); eyeLight.position.set(0, cy + 1.5, cz + 9); root.add(eyeLight);
  // the tear: down the outer cheek, then into the river beside the bridge
  const tear = new THREE.Mesh(part.lathe([[0, 0], [0.55, 0.35], [0.62, 0.75], [0.3, 1.4], [0, 1.9]], { colour: "#8fdcff" }), new THREE.MeshLambertMaterial({ color: "#8fdcff", emissive: "#2f8fc0", emissiveIntensity: 0.7 }));
  tear.userData.solid = false; root.add(tear);
  const ring = new THREE.Mesh(new THREE.TorusGeometry(1, 0.09, 8, 40).rotateX(Math.PI / 2), new THREE.MeshBasicMaterial({ color: "#dff6ff", transparent: true, opacity: 0.9 })); ring.userData.solid = false; root.add(ring);
  return { kind: "stone face", threat: true, solid: false, object: root, update(f: BuildFrame) {
    const a = ACTS.get(f.shot) ?? {}, m = cl(a.mouth?.(f.t, f.lf) ?? 0), mood = a.mood?.(f.lf) ?? 0, open = a.lids?.(f.lf) ?? 0.86;
    const h = 0.35 + m * 2.0; hole.scale.set(1 - 0.12 * m, h, 1);
    upper.position.set(0, h * 0.72, 0.55); lower.position.set(0, -h * 0.8, 0.5); upper.visible = lower.visible = m > 0.12;
    lipU.position.y = h * 0.8; lipD.position.y = -h * 0.8; lipU.scale.y = 1; lipD.scale.y = 1 + mood * 0.4;
    lidsU.forEach((l) => { l.position.y = 0.4 + open * 2.6; });
    brows.forEach((b) => { const s = b.userData.s as number; b.rotation.z = s * (22 - mood * 42) * D; b.position.y = 1.95 + mood * 1.0 + m * 0.25 * (1 - mood); });
    glow.color.set("#ffb52e").lerp(new THREE.Color("#ffe3a0"), mood);
    eyeLight.intensity = /night/.test(f.set) ? 120 : 0;
    const k = a.tear?.(f.lf); tear.visible = k !== undefined; ring.visible = false;
    if (k !== undefined) {
      const roll = cl(k / 0.4), drop = cl((k - 0.4) / 0.45);
      tear.position.set(4.6 + roll * 4.6, cy + 0.4 - roll * 4.6 - drop * drop * 16.6, cz + 5.0 + roll * 1.6);
      tear.visible = drop < 1;
      if (drop >= 1) { const r = (k - 0.85) / 0.15; ring.visible = true; ring.position.set(9.2, RIVER + 0.3, cz + 6.6); ring.scale.setScalar(0.6 + r * 3.4); }
    }
  } };
};

// ---------------------------------------------------------------- a giant hand
const SEG = [2.0, 1.7, 1.4], PALM = 0.7;
const finger = (w: number, tone: string): { root: THREE.Group; joints: THREE.Group[] } => {
  const root = new THREE.Group(), joints: THREE.Group[] = []; let at: THREE.Object3D = root;
  SEG.forEach((l, i) => {
    const j = new THREE.Group(); if (i) j.position.z = SEG[i - 1]; at.add(j); joints.push(j);
    const r = w * (1 - i * 0.1);
    j.add(model([part.roundedBox([r, r * 0.95, l * 1.04], { at: [0, 0, l / 2], radius: r * 0.28, colour: [tone, ST.b, ST.c][i] }), ...(i === 2 ? [part.roundedBox([r * 0.6, 0.16, 0.7], { at: [0, -r * 0.46, l * 0.72], radius: 0.06, colour: ST.dark })] : [])], {}));
    at = j;
  });
  return { root, joints };
};
/** the shoe that hangs from its finger: Nilo's other baby shoe */
export const shoeModel = (): THREE.Mesh => {
  const r = recipe("red shoe", "#ff4030", { light: "#f6f2ea" });
  r.add(part.sphere([0.085, 0.075, 0.17], { at: [0, 0.075, 0.03] }), "main").add(part.cylinder(0.08, 0.085, 0.13, { at: [0, 0.13, -0.07] }), "main")
    .add(part.roundedBox([0.18, 0.045, 0.37], { at: [0, 0.022, 0.02], radius: 0.02 }), "light").add(part.torus(0.075, 0.018, { at: [0, 0.195, -0.07], rot: [90, 0, 0] }), "light")
    .add(part.tube([[-0.05, 0.15, 0.06], [0, 0.165, 0.08], [0.05, 0.15, 0.06]], { radius: 0.011 }), "light").add(part.tube([[-0.055, 0.13, 0.11], [0, 0.15, 0.13], [0.055, 0.13, 0.11]], { radius: 0.011 }), "light");
  return r.model({});
};
const TIP = new THREE.Vector3();
/** it hangs on a string from the R hand's finger (listed after the hand, which sets TIP) */
const hangingShoe = (shots: () => number[]): Block => {
  const g = new THREE.Group(), shoe = shoeModel(); shoe.name = "red shoe"; shoe.scale.multiplyScalar(1.25);
  const string = model([part.cylinder(0.05, 0.05, 1, { at: [0, -0.5, 0], colour: "#f2ead8", sides: 8 })], { solid: false }); g.add(shoe, string);
  return { kind: "red shoe", solid: false, object: g, shots: shots(), update(f) { const sw = 7 * Math.sin(f.t * 3.1) * D;
    string.position.copy(TIP); string.scale.set(1, 1.5, 1); string.rotation.set(0, 0, sw);
    shoe.position.set(TIP.x + 1.5 * Math.sin(sw), TIP.y - 2.5, TIP.z + 0.25); shoe.rotation.set(0, 0.9 + 0.35 * Math.sin(f.t * 2.2), sw); } };
};
const hand = (side: "R" | "L", held: string[]): Block => {
  const s = side === "R" ? 1 : -1, root = new THREE.Group(); root.name = `stone hand ${side}`;
  const g = new THREE.Group(); root.add(g);
  g.add(model([
    part.roundedBox([5.6, 1.5, 5.0], { radius: 0.5, colour: ST.a }), part.roundedBox([4.4, 1.3, 1.6], { at: [0, 0, -3.0], radius: 0.45, colour: ST.b }),
    part.sphere([1.2, 0.4, 0.8], { at: [-s * 1.4, -0.62, 0.4], colour: ST.moss, detail: 10 }), part.sphere([0.8, 0.35, 0.6], { at: [s * 1.2, -0.64, -1.2], colour: ST.moss, detail: 10 }),
  ], {}));
  const fs = [-2.1, -0.7, 0.7, 2.1].map((x, i) => { const f = finger(1.25, i % 2 ? ST.a : ST.c); f.root.position.set(x, 0, 2.4); g.add(f.root); return f; });
  const th = finger(1.3, ST.a); th.root.position.set(-s * 2.6, 0, -1.2); th.root.rotation.y = -s * 62 * D; g.add(th.root);
  const arm = model([part.cylinder(1.5, 2.1, 1, { at: [0, 0.5, 0], colour: ST.b, sides: 12 })], { solid: false }); root.add(arm);
  const wrist = model([part.sphere([2.0, 1.9, 1.9], { at: [0, 0, -0.1], colour: ST.b })], { solid: false }); g.add(wrist); wrist.position.z = -3.9;
  let P: HandPose | undefined; const inv = new THREE.Matrix4(), v = new THREE.Vector3();
  return { kind: `stone hand ${side}`, threat: true, solid: false, joins: held, object: root,
    update(f) {
      P = ACTS.get(f.shot)?.[side]?.(f.lf); root.visible = !!P; if (!P) return;
      const flip = P.flip ? 180 : 0;
      g.position.set(...P.at); g.rotation.set(((P.tilt ?? 0) + 0) * D, (P.yaw ?? 0) * D, flip * D, "YXZ");
      const c = P.curl;
      fs.forEach((x, i) => { const k = c * (1 - 0.04 * i); x.joints[0].rotation.x = -65 * k * D; x.joints[1].rotation.x = -65 * k * D; x.joints[2].rotation.x = -32 * k * D; });
      th.joints[0].rotation.x = -58 * c * D; th.joints[1].rotation.x = -60 * c * D; th.joints[2].rotation.x = -25 * c * D;
      g.updateMatrixWorld(true);
      const w = v.set(0, 0, -4.2).applyMatrix4(g.matrix).clone(), b = new THREE.Vector3(...P.base), d = w.clone().sub(b);
      arm.position.copy(b); arm.scale.set(1, d.length(), 1); arm.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.clone().normalize());
      const on = side === "R" && !!ACTS.get(f.shot)?.shoe; 
      if (on) { root.updateMatrixWorld(true); TIP.set(0, -0.5, 1.1).applyMatrix4(fs[3].joints[2].matrixWorld); }
    },
    ground(x, z, from) {
      if (!P || P.flip) return null;
      inv.copy(g.matrix).invert(); v.set(x, P.at[1], z).applyMatrix4(inv);
      const y = P.at[1] + PALM + 0.05; return Math.abs(v.x) < 2.7 && Math.abs(v.z) < 2.5 && y < from ? y : null;
    } };
};

// ---------------------------------------------------------------- small things
/** the basket the baby came in */
export const BASKET: [number, number] = [-24, 4], BASKET_FLOOR = RIVER + 0.35;
const basket = (sets: string[]): Block => {
  const m = model([
    part.lathe([[0, 0], [1.7, 0], [2.1, 0.5], [2.3, 1.5], [2.1, 1.5], [1.9, 0.5], [0, 0.3]], { colour: "#a8743a", smooth: false }),
    part.torus(2.25, 0.2, { at: [0, 1.5, 0], rot: [90, 0, 0], colour: "#6e4524" }), part.torus(2.2, 0.12, { at: [0, 0.9, 0], rot: [90, 0, 0], colour: "#8a5a2c" }),
    part.sphere([1.7, 0.35, 1.7], { at: [0, 0.32, 0], colour: "#dfe8f0" }),
  ], { name: "basket" });
  m.position.set(BASKET[0], RIVER - 0.35, BASKET[1]);
  return { kind: "basket", solid: false, object: m, sets, ground: (x, z) => (Math.hypot(x - BASKET[0], z - BASKET[1]) < 1.7 ? RIVER + 0.32 : null) };
};
/** the one shoe the baby wore, on the basket's rim side (close shot) */
const babyShoe = (sets: string[]): Block => {
  const m = shoeModel(); m.position.set(BASKET[0] + 0.55, RIVER + 0.5, BASKET[1] + 1.05); m.rotation.y = 1.45; m.scale.multiplyScalar(1.2); m.name = "red shoe";
  return { kind: "red shoe", solid: false, object: m, sets };
};
export const SIGN: V3 = [9.6, 0, 25];
const board = (): Block => ({ kind: "sign", solid: false, object: model([
  part.cylinder(0.28, 0.32, 4.4, { at: [-2.4, 2.2, 0], colour: PALETTE.woodDark, sides: 8 }), part.cylinder(0.28, 0.32, 4.4, { at: [2.4, 2.2, 0], colour: PALETTE.woodDark, sides: 8 }),
  part.roundedBox([7.2, 4.2, 0.5], { at: [0, 5.6, 0], radius: 0.12, colour: PALETTE.wood }), part.box([7.6, 0.4, 0.8], { at: [0, 7.8, 0], colour: PALETTE.woodDark }),
], { name: "sign", at: SIGN }) });

const DOG = (main: string): CreatureRecipe => ({
  name: "dog", main, accent: "#f3ead2",
  body: [[part.capsule(0.15, 0.42, { rot: [90, 0, 0], at: [0, 0.46, 0] }), "main"], [part.sphere([0.13, 0.12, 0.2], { at: [0, 0.4, 0.12] }), "accent"]],
  head: { pivot: [0, 0.58, 0.3], parts: [
    [part.sphere([0.16, 0.16, 0.16], { at: [0, 0.72, 0.38] }), "main"], [part.sphere([0.09, 0.075, 0.13], { at: [0, 0.67, 0.53] }), "accent"], [part.sphere(0.035, { at: [0, 0.7, 0.65] }), "#16130f"],
    [part.sphere([0.045, 0.13, 0.08], { at: [0.16, 0.7, 0.35], rot: [0, 0, 14] }), "mainShade"], [part.sphere([0.045, 0.13, 0.08], { at: [-0.16, 0.7, 0.35], rot: [0, 0, -14] }), "mainShade"]],
    jaw: { pivot: [0, 0.63, 0.44], parts: [[part.sphere([0.05, 0.02, 0.1], { at: [0, 0.6, 0.54] }), "#e0607a"]], open: 18 }, eyes: { at: [0.075, 0.76, 0.51], r: 0.028, kind: "bead" } },
  legs: { hips: [[0.1, 0.42, 0.22], [0.1, 0.42, -0.22]], thick: [0.06, 0.045], foot: "pad", swing: 34 },
  chains: [{ name: "tail", at: [0, 0.55, -0.34], dir: [0, 0.7, -0.6], length: 0.3, segments: 4, radius: [0.04, 0.025], curl: -10 }],
});

// ---------------------------------------------------------------- everything
export const buildWorld = (ctx: BuildContext, o: { keys: string[]; day: string[]; dusk: string[]; dogs: { shot: number; from: number; to: number }; held: string[]; lit: (t: number) => number }): Block[] => {
  for (const k of o.keys) ctx.hidePlace(k);
  const grassy = (x: number, _y: number, z: number) => (isPath(x, z) ? "#8f8067" : Math.abs(z) < 17.4 ? "#4c4a44" : (Math.floor(x / 9) + Math.floor(z / 9)) % 2 ? "#4b8a3a" : "#458236");
  const shade: Record<string, number> = {}; for (const k of o.keys) shade[k] = o.day.includes(k) ? 1 : o.dusk.includes(k) ? 0.8 : 0.65;
  const land = terrain({ size: [360, 260], center: [0, 0], detail: 1, height: quayed, colour: grassy, shade });
  const far = terrain({ size: [1600, 1600], center: [0, 0], detail: 0.12, height: (x, z) => (Math.abs(x) < 185 && Math.abs(z) < 135 ? -14 : Math.abs(z) < 28 ? -14 : -0.1), colour: () => "#477f39", shade });
  far.ground = undefined;
  const night = o.keys.filter((k) => !o.day.includes(k));
  const river = (sets: string[], key: string) => water({ level: RIVER, opaque: true, area: { center: [0, 0], size: [700, 35] }, sky: ctx.sky(key), sun: ctx.light(key), sets, waves: [{ dirDeg: 90, length: 9, height: 0.12, steep: 0.2, speed: 2 }, { dirDeg: 70, length: 5, height: 0.07, steep: 0.2, speed: 1.6 }],
    ...(key === "night" ? { colours: { shallow: "#123c5c", deep: "#0b2742" } } : key === "dusk" ? { colours: { shallow: "#2a6f8c", deep: "#184a68" } } : {}) });
  const walls = [PALETTE.plaster, "#b5543a", PALETTE.stoneGrey, "#d8c9a8", PALETTE.offWhite, "#8c7a66"], roofs = [PALETTE.slate, "#6b3428", "#4a4b4d"];
  const row = (z: number, face: number, xs: number[]) => xs.map((x, i) => ({ at: [x, z + ((i * 7) % 3) * 2] as [number, number], rotDeg: face, storeys: 1 + ((i * 5 + (face ? 1 : 0)) % 3), wall: walls[(i * 5 + (face ? 2 : 0)) % 6], roof: roofs[i % 3], size: [17, 14] as [number, number] }));
  const list = [...row(-46, 0, [-74, -53, -32, 32, 53, 74]), ...row(-70, 0, [-42, -21, 0, 21, 42]), ...row(50, 180, [-66, -44, -22, 24, 46, 68])];
  const trees = foliage({ on: () => 0, list: [
    { at: [-19, -27] }, { at: [20, -28], kind: "conifer" }, { at: [-40, -26], kind: "bush" }, { at: [44, -27] }, { at: [-26, 31] }, { at: [-50, 30], kind: "conifer" }, { at: [-14, 28], kind: "bush" }] });
  const d = o.dogs, dog = (m: string, x: number, z: number, i: number) => { const b = creature(DOG(m), { at: [x, z], facing: 180, scale: 1.15, on: () => DECK, shots: [d.shot], acts: [{ clip: "walk", from: d.from, to: d.to, path: [[x, z], [x, z - 5.5 - i]] }] }); return b; };
  return [land, far, pathway(), bridgeBody(), lamps(o.day), face(), hand("R", o.held), hand("L", o.held), hangingShoe(() => [...ACTS].filter(([, a]) => a.shoe).map(([n]) => n)), board(),
    river(o.day, "day"), river(o.dusk, "dusk"), river(night.filter((k) => !o.dusk.includes(k)), "night"),
    houses({ list, lit: o.lit, lights: 0, porch: false }), trees,
    basket(["day"]), babyShoe(["day"]), dog("#b9793c", -3.1, 9.0, 0), dog("#5c4a3d", 2.9, 10.2, 1)];
};
