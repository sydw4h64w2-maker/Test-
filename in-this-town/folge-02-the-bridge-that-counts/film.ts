// "The Bridge That Counts" (In this town, episode 2). Voice: Miles. The world is built in code: ./bridge.ts.
import { CameraPath, FPS, frameFace, frameTwo, rig, turnTo, type V3 } from "../engine/camera";
import { chunkWords, type Chunk, type Word } from "../engine/captions";
import type { Sticker } from "../engine/stickers";
import type { HeadMove } from "../engine/head-motion";
import type { SignSpec } from "../engine/sign-text";
import type { StormPlan } from "../engine/weather";
import type { ActorTouch, HeldCue } from "../engine/touch";
import { makeCharacter, type CharacterSpec } from "../engine/cast-maker";
import type { Build } from "../engine/build";
import { ACTS, BASKET, buildWorld, DECK, RIVER, SIGN, type Act, type HandPose } from "./bridge";
import words from "./voice/words.json";

export const VOICE_DIR = "voice";
export const WORDS: Word[] = (words as { w: string; s: number; e: number }[]).map((x) => ({ word: x.w, start: x.s, end: x.e }));
export const w = (i: number): number => Math.round(WORDS[i].start * FPS);
export const TOTAL = 3187;

export interface ActorDef { id: string; glb: string; clips: string; faceDir: string; anim?: string; talk: [string, string, string]; role: string }
const C = (s: CharacterSpec) => makeCharacter(s);
export const ACTORS: ActorDef[] = [
  C({ id: "nilo", role: "Nilo (hero)", age: "kid", skin: "tan", hair: "boy-curly-afro", hairColor: "dark-brown", top: "hoodie", topColor: "#ffc928", bottom: "jeans", bottomColor: "#3d6fb5", shoes: "#ff5040", backpack: "#2aa7a0", face: ["blush"] }),
  C({ id: "baby", role: "baby Nilo", age: "toddler", skin: "tan", hair: "boy-curly-afro", hairColor: "dark-brown", top: "tee", topColor: "#f4f4f2", bottom: "shorts", bottomColor: "#dfe8f0", shoes: "#c99a6b", face: ["blush"], accessories: [] }),
  C({ id: "bruno", role: "Bruno", age: "teen", skin: "light", hair: "boy-spiky-layered", hairColor: "black", top: "jacket-track", topColor: "#2f6b45", topColor2: "#e9e9ea", bottom: "trousers", bottomColor: "#26272b", shoes: "#e9e9ea" }),
  C({ id: "lina", role: "Lina", age: "kid", skin: "pale", hair: "girl-two-braids", hairColor: "ginger", top: "cardigan", topColor: "#7a4fb0", under: "#f3ead2", bottom: "skirt", bottomColor: "#3b3f66", bottomColor2: "#e8dccb", shoes: "#4a3220", face: ["freckles"] }),
  C({ id: "baker", role: "the baker", age: "adult", skin: "warm", hair: "boy-middle-part", hairColor: "black", hat: "chef-hat", top: "collared", topColor: "#f4f4f2", bottom: "trousers", bottomColor: "#4a4b4d", marks: [{ name: "bib-apron", colours: ["#d9dbd6"] }], accessories: ["moustache", "bread", "bread@L"] }),
  C({ id: "baker2", role: "the second baker", age: "adult", skin: "brown", hair: "girl-messy-bun", hairColor: "dark-brown", top: "tee-long", topColor: "#7fa3b8", bottom: "trousers", bottomColor: "#5b5f66", marks: [{ name: "bib-apron", colours: ["#f3ead2"] }], accessories: ["grocery-bag"] }),
  C({ id: "gran1", role: "a grandma", age: "elder", hair: "girl-messy-bun", hairColor: "grey", top: "cardigan", topColor: "#c9708f", under: "#f3ead2", bottom: "skirt", bottomColor: "#6b5a8f", bottomColor2: "#e8dccb", face: ["wrinkles", "glasses-round"], accessories: ["basket"] }),
  C({ id: "gran2", role: "another grandma", age: "elder", skin: "brown", hair: "girl-bob", hairColor: "white", hat: "headscarf", hatColors: ["#3d6b9a"], top: "dress-sleeves", topColor: "#4d7f86", face: ["wrinkles"], marks: [{ name: "apron", colours: ["#f3ead2"] }] }),
  C({ id: "man", role: "the last man", age: "adult", skin: "light", hair: "boy-buzz", hairColor: "brown", top: "buttoned-gingham", topColor: "#5f7f9f", topColor2: "#dfe6ee", bottom: "trousers", bottomColor: "#6b5a45", marks: ["suspenders"], face: ["glasses-square"] }),
  C({ id: "nb1", role: "a neighbour with a green vest", age: "adult", skin: "dark", hair: "boy-buzz", hairColor: "black", top: "knit-vest", topColor: "#4f7a56", bottom: "trousers", bottomColor: "#3a3d44" }),
  C({ id: "nb2", role: "a neighbour with a ponytail", age: "adult", skin: "light", hair: "girl-high-ponytail", hairColor: "blonde", top: "jacket-denim", topColor: "#456a94", bottom: "jeans", bottomColor: "#2c3a52" }),
  C({ id: "nb3", role: "a neighbour with a flat cap", age: "adult", skin: "tan", hair: "boy-faux-hawk", hairColor: "chestnut", hat: "cap", hatColors: ["#6b5a45"], top: "polo", topColor: "#d9dbd6", bottom: "trousers", bottomColor: "#5e5246", accessories: ["beard"] }),
  C({ id: "nb4", role: "a neighbour with wavy hair", age: "adult", skin: "warm", hair: "girl-long-wavy", hairColor: "auburn", top: "open-tartan", topColor: "#54707f", topColor2: "#c8ccd2", bottom: "trousers", bottomColor: "#4a3220" }),
  C({ id: "nb5", role: "a neighbour with a bucket hat", age: "adult", skin: "pale", hair: "boy-messy-shaggy", hairColor: "grey", hat: "bucket-hat", hatColors: ["#6f7a45"], top: "jacket-denim", topColor: "#7b7a5a", bottom: "trousers", bottomColor: "#3a3d44" }),
];
export const DOORS: DoorDef[] = [];
export const SETS: Record<string, SetDef> = {
  day: { set: "floating-islands", light: "day", lamps: false, props: false },
  dusk: { set: "floating-islands", light: "dusk-open", lamps: false, props: false },
  night: { set: "suburb-street", light: "night", lamps: false, props: false },
};
/** propsLight: the props' material light when it differs from the set's (props/ has day, dusk, night, interior-night) */
export interface SetDef { set: string; light: string; lamps: boolean; props: boolean; propsLight?: string;
  /** a storm over this set (weather.ts; times in film seconds; values estimated, no storm in the reference): the sky
   *  darkens, rain, wind in the trees, lightning strikes. Sets with a sky picture keep it until the storm turns. */
  storm?: StormPlan }
export interface DoorDef { id: string; set: string; box: [V3, V3]; hinge: V3; into: [number, number]; dark: { at: V3; w: number; h: number; normal: [number, number]; colour: string } }
// ---------------------------------------------------------------- shot table types
export interface FaceCue { f: number; face: string }
/** ActorTouch: faceTo, reach, lean, ride, moveFrom (characters touching: guide/story.md 5b, src/engine/touch.ts) */
export interface ActorCue extends ActorTouch {
  id: string;
  at: [number, number];
  /** facing, deg about up (0 = +z) */
  rot: number;
  clip: string;
  clipStart?: number;
  /** walk along the facing, units/s (walking clip 4.577) */
  walk?: number;
  /** a walk along points (units/s), facing each leg's direction: overrides at/rot/walk */
  path?: { pts: [number, number][]; speed: number };
  faces: FaceCue[];
  head?: HeadMove[];
  speech?: boolean;
  /** later clips in the shot (shot frames) */
  late?: { f: number; clip: string; t0?: number }[];
  /** stop the walk after this many shot frames */
  walkUntil?: number;
  /** ray start height for the ground (default 3; above 3 = stand on a shown prop, e.g. a cat fence) */
  from?: number;
  /** pushed out of the set's walls and floor each frame (page collision: thrown against a wall) */
  collide?: boolean;
}
/** creatures in the catalog; a new one imported with import-asset is its folder name under assets/threats */
export type ThreatKind = "grinner" | "kitten" | "cat" | "stilt-grinner" | "hill-titan" | "sky-mask" | "host-orb" | (string & {});
export interface ThreatCue {
  id: string; kind: ThreatKind;
  at: [number, number]; rot: number; clip: string; clipStart?: number;
  /** units/s along the facing (cat walk 0.959 x scale, trot 2.082 x scale; clips are in place) */
  speed?: number;
  path?: { pts: [number, number][]; speed: number };
  late?: { f: number; clip: string; t0?: number }[];
  /** grinner mouth: level of "mouth-open" from shot frame f (0 closed grin, 1 open) */
  mouth?: { f: number; level: number }[];
  scale?: number;
  from?: number;
  /** grinner: where its eyes (and, up to 30 deg, its head) look from shot frame f: a world point or an actor or
   *  threat id (that one's head) */
  look?: { f: number; at: V3 | string }[];
  /** grinner: one arm reaches toward a point or an actor from shot frame f, over `frames` (default 24) */
  reach?: { f: number; at: V3 | string; frames?: number };
  /** grinner: from this shot frame it holds still (no breathing, no bob: "the thing froze") */
  freeze?: number;
  /** the move (speed or path) starts at this shot frame, eased in */
  moveFrom?: number;
  walkUntil?: number;
  /** grinner: keep facing this (a point or an actor/threat id) whatever the path does (gliding backwards) */
  faceTo?: V3 | string;
  /** the creature talks on these words (first and last word index, both included): its mouth opens and closes on
   *  them (threat-talk.ts: grinner mouth-open, sky-mask mouth-e / mouth-o / mouth-a) */
  says?: [number, number];
}
/** text on a thing in the world (sign-text.ts): on a kit piece's text area (piece + where the piece stands, as in the
 *  set's layout.json) or on a free surface (centre, outward normal, text up, size in units) */
export interface SignCue { spec: SignSpec; piece?: string; at?: V3; rot?: number; index?: number;
  surface?: { c: V3; n: V3; up: V3; w: number; h: number; screen?: boolean; bg?: string } }
/** a crowd of more than ten people (crowd.ts: instanced, lighter copies far away): `preset` from catalog.json
 *  crowds, or people placed by `rows` x `cols` in a block centred at `at` facing `rot` */
export interface CrowdCue { id: string; preset?: string; at: [number, number]; rot: number; rows?: number; cols?: number; gap?: number; clip?: string; seed?: number }
export interface PropCue { node: "door-bell" | "saucer" | "cat-fence" | "poster-missing"; at: V3; rot: number; ground?: boolean; swing?: { from: number; deg: number; hz: number } }
export interface FilmShot {
  n: number; line: number; letter: string; set: string; name: string;
  from: number; to: number; camera: CameraPath;
  cast: ActorCue[]; threats: ThreatCue[]; props: PropCue[];
  /** hallway lamps: which of the three ceiling lamps (far, middle, near) are lit per shot frame */
  lamps?: (lf: number) => [boolean, boolean, boolean];
  foreground?: [number, number][];
  /** hinged doors of the set (DOORS): opening angle keys, degrees, eased between keys; doors not listed stay shut */
  doors?: { id: string; keys: { f: number; deg: number }[] }[];
  sticker?: Sticker["kind"];
  /** the sticker's centre on screen [x, y] (fractions; default [0.5, 0.43]): move it when it would cover a face */
  stickerAt?: [number, number];
  /** text in the world (signs, posters, screens) shown in this shot */
  signs?: SignCue[];
  /** a crowd over ten people in this shot (the named cast stays in `cast`) */
  crowd?: CrowdCue[];
  /** small props held in hands and passed between them (touch.ts handOver) */
  held?: HeldCue[];
  /** night shots light their subject with a soft moonlit key (player.ts SUBJECT_KEY); false for a planned silhouette */
  subjectLight?: boolean;
  note: string;
}

// ---------------------------------------------------------------- helpers
export const EYE = 4.45;
const eyes = (x: number, z: number, ground = 0): V3 => [x, ground + EYE, z];
/** mouth swaps of a speaking actor on its own words (as ../shot/src/clip.ts talkOn): a new mouth every 4-10 frames
 *  (M), closed in gaps of 3 frames or more; frames relative to the shot start */
export const talkOn = (from: number, to: number, base: string, mouths: [string, string, string], wordIdx: number[]): FaceCue[] => {
  const gaps = [6, 4, 8, 5, 9, 7, 4, 10, 6, 5], seq = [mouths[0], mouths[1], mouths[2], mouths[0], mouths[2], mouths[1]];
  const out: FaceCue[] = [{ f: 0, face: base }];
  let i = 0;
  for (const k of wordIdx) {
    const wd = WORDS[k], f0 = Math.round(wd.start * FPS), f1 = Math.round(wd.end * FPS);
    if (f1 <= from || f0 >= to) continue;
    for (let f = Math.max(f0, from); f < Math.min(f1, to); f += gaps[i % gaps.length], i++) out.push({ f: f - from, face: seq[i % seq.length] });
    const next = WORDS[k + 1];
    if (!wordIdx.includes(k + 1) || !next || Math.round(next.start * FPS) - f1 >= 3) out.push({ f: Math.min(f1, to) - from, face: base });
  }
  return out.sort((a, b) => a.f - b.f);
};
const TALK: [string, string, string] = ["evil-grin__talk-open", "evil-grin__talk-o", "evil-grin__talk-closed"];
const SHOUT: [string, string, string] = ["angry__talk-open", "angry__talk-o", "angry__talk-closed"];
// ---------------------------------------------------------------- places and helpers of this story
const run = (id: string, x: number, z: number, speed: number, face: string, extra: Partial<ActorCue> = {}): ActorCue => ({ id, at: [x, z], rot: 180, clip: "running", walk: speed, faces: [{ f: 0, face }], speech: false, ...extra });
const still = (id: string, x: number, z: number, rot: number, clip: string, face: string, extra: Partial<ActorCue> = {}): ActorCue => ({ id, at: [x, z], rot, clip, faces: [{ f: 0, face }], speech: false, ...extra });
/** the bridge speaks these words: its mouth opens and closes on them */
const says = (idx: number[], gain = 1) => (t: number): number => { let m = 0; for (const i of idx) { const a = WORDS[i].start, b = WORDS[i].end; if (t > a - 0.05 && t < b + 0.06) m = Math.max(m, gain * Math.sin(Math.PI * Math.min(1, Math.max(0, (t - a + 0.05) / (b - a + 0.11)))) ** 0.6); } return m; };
const lerp = (a: number, b: number, k: number) => a + (b - a) * Math.min(1, Math.max(0, k));
const ease = (k: number) => { const x = Math.min(1, Math.max(0, k)); return x * x * (3 - 2 * x); };
type Lamps = [number, number, number, number];
const DARK = (): Lamps => [0, 0, 0, 0], WARM = (): Lamps => [1, 1, 1, 1];

/** Nilo held up in front of the face: the palm, and his feet and eyes on it */
const UP: [number, number, number] = [0, 11.2, -4.6], UPF = UP[1] + 0.75, NEYE: V3 = [0, UPF + EYE, UP[2]];
const holdUp = (curl: number, y = UP[1]) => (_lf: number): HandPose => ({ at: [UP[0], y, UP[2]], yaw: 90, curl, base: [-13, -8, -5] });
const inHand = (clip: string, face: string, rot = 180, extra: Partial<ActorCue> = {}): ActorCue => ({ id: "nilo", at: [UP[0], UP[2]], rot, clip, faces: [{ f: 0, face }], from: 40, speech: false, ...extra });
/** Lina in the hand beside the bridge (line 15) */
const LH: [number, number, number] = [0.2, 5.4, -3];

type Spec = Omit<FilmShot, "n" | "line" | "letter" | "from" | "to" | "threats" | "props"> & { threats?: ThreatCue[]; props?: PropCue[]; act?: Act };
const SHOT_SPECS: ((a: number, b: number) => Spec)[] = [];
const add = (f: (a: number, b: number) => Spec) => SHOT_SPECS.push(f);

// ===== line 1 (dusk): "In this town, the old bridge counts you, and takes the last one."
add(() => ({ name: "running home, opening punch", set: "dusk",
  camera: new CameraPath(frameFace(eyes(0.6, 7, DECK - 0.3), 5.9, { yaw: 164, pitch: 12 })).openingPunch({ blurFrames: 4, punch: -9, zoom: 1.8, rise: 1.2 }),
  cast: [run("man", 0.6, 8, 5, "scared"), run("nb2", -3.2, 12.5, 5, "worried"), run("nb1", 3.4, 14, 5, "scared")],
  note: "Opening punch: townspeople run over the bridge at sunset" }));
add((a) => ({ name: "the stone face counts", set: "dusk", act: { mouth: says([6, 7]), mood: () => 0 },
  camera: new CameraPath(rig({ aim: [0, 10.6, -13], dist: 31, yaw: 3, pitch: -3 })).dollyIn({ zoom: 0.45 }),
  cast: [run("nb1", 2.6, 3, 6, "scared"), run("nb2", -2.4, 0, 6, "scared"), run("man", 0.4, 6.4, 5, "scared")],
  foreground: [[0, 400]], note: "From behind the runners: the giant stone face over the gate looks down at them" }));
add(() => ({ name: "takes the last one", set: "dusk", sticker: "skull", stickerAt: [0.5, 0.24],
  act: { R: (lf) => ({ at: [1.4, lerp(13, 9.6, lf / 40), 9.5], yaw: 200, flip: true, tilt: -16, curl: lerp(0.15, 0.5, lf / 45), base: [14, -8, 14] }) },
  camera: new CameraPath(rig({ aim: [0.4, 5.6, 5.5], dist: 11.5, yaw: 162, pitch: -5 })).dollyOut({ zoom: 0.5 }),
  cast: [run("man", 0.4, 7, 4, "screaming")],
  note: "The last man runs, a giant stone hand comes down behind him" }));
// ===== line 2 (dusk)
add(() => ({ name: "sunset over the bridge", set: "dusk",
  camera: new CameraPath(rig({ aim: [0, 5.5, -2], dist: 36, yaw: 52, pitch: 17 })).dollyOut({ zoom: 0.35, rise: 1.6, frames: 30 }).dollyOut({ zoom: 0.8 }),
  cast: [run("nb1", -2, 12, 7, "scared"), run("nb3", 2, 9, 7, "worried"), run("nb4", -1, 4, 7, "scared"), run("nb5", 2.6, 0, 7, "worried"), run("baker", 0.5, 16, 7, "scared")],
  note: "Wide: the river town at sunset, everyone runs home over the bridge" }));
add(() => ({ name: "one", set: "dusk",
  camera: new CameraPath(frameFace(eyes(-1.2, 3.6), 4.7, { yaw: 172, pitch: 16 })).dollyIn({ zoom: 0.5 }),
  cast: [run("nb1", -1.2, 5, 5, "scared")], foreground: [[0, 400]], note: "One: a neighbour runs past" }));
add(() => ({ name: "two", set: "dusk",
  camera: new CameraPath(frameFace(eyes(1.2, 1.6), 7, { yaw: 205, pitch: 4 })).dollyOut({ zoom: 0.5 }),
  cast: [run("nb3", 1.2, 3, 5, "worried")], note: "Two: another neighbour runs past" }));
add((a, b) => ({ name: "three, roared the stone face", set: "dusk", act: { mouth: (t) => Math.max(says([24])(t), says([28])(t) * 1), mood: () => 0 },
  camera: new CameraPath(rig({ aim: [0, 15.6, -15], dist: 21, yaw: -14, pitch: -10 })).dollyIn({ zoom: 0.3, frames: 34 }).crashPush({ zoom: 1.9, frames: 20 }),
  cast: [], note: "The stone face roars three, crash push into its mouth" }));
// ===== line 4, 5 (dusk)
add(() => ({ name: "bakers with bread", set: "dusk", act: { hide: 1 },
  camera: new CameraPath(rig({ aim: [0.2, 3.3, 5], dist: 10, yaw: 150, pitch: 16 })).dollyOut({ zoom: 0.42, track: [0, 0, -4] }),
  cast: [run("baker", 1.6, 6.4, 5.5, "strain"), run("baker2", -2.0, 7.4, 5.5, "scared")], note: "Two bakers run with their bread" }));
add(() => ({ name: "grandmas and dogs", set: "dusk", act: { hide: -1 },
  camera: new CameraPath(rig({ aim: [0, 2.9, 2.5], dist: 13, yaw: 198, pitch: 14 })).dollyOut({ zoom: 0.4, track: [0, 0, -3.5] }),
  cast: [run("gran1", -1.6, 1.4, 6.5, "shouting"), run("gran2", 1.6, 2.6, 6.5, "strain")], foreground: [[0, 400]], note: "Two grandmas sprint in front of two dogs" }));
// ===== line 6 (day)
add(() => ({ name: "Nilo at the bridge", set: "day", act: { lids: () => 0.05 },
  camera: new CameraPath(frameFace(eyes(0, 24), 5, { yaw: 14, pitch: 16 })).dollyIn({ zoom: 0.4 }),
  cast: [still("nilo", 0, 24, 14, "standing", "worried", { head: [{ f: 14, move: "turn", deg: 40 }] })], note: "Nilo stands at the start of the bridge by day" }));
add(() => ({ name: "sign: don't be last", set: "day", act: { lids: () => 0.05 },
  camera: new CameraPath(rig({ aim: [7.9, 4.9, 25], dist: 11, yaw: -7, pitch: 3 })).dollyOut({ zoom: 0.33 }),
  cast: [still("nilo", 4.5, 25.4, 55, "hug-own-arm", "eyes-closed-sad")],
  signs: [{ spec: { text: "NILO\nMUST NOT\nCROSS", style: "painted" }, surface: { c: [SIGN[0], 5.6, SIGN[2] + 0.27], n: [0, 0, 1], up: [0, 1, 0], w: 6.6, h: 3.8, bg: "#e8dcc0" } }],
  note: "The sign beside the bridge: Nilo must not cross; Nilo beside it" }));
// ===== line 7 (day, the river)
add(() => ({ name: "the baby in the basket", set: "day",
  camera: new CameraPath(rig({ aim: [BASKET[0], RIVER + 2.4, BASKET[1]], dist: 6.6, yaw: 18, pitch: 20 })).dollyIn({ zoom: 0.35 }),
  cast: [still("baby", BASKET[0], BASKET[1], 18, "sitting", "surprised", { from: RIVER + 3 })], note: "Baby Nilo sits in a basket on the river" }));
add(() => ({ name: "one red shoe", set: "day",
  camera: new CameraPath(rig({ aim: [BASKET[0] + 0.4, RIVER + 0.8, BASKET[1] + 0.8], dist: 4.8, yaw: 22, pitch: 42 })).dollyOut({ zoom: 0.4 }),
  cast: [still("baby", BASKET[0], BASKET[1], 18, "sitting", "surprised", { from: RIVER + 3 })], note: "Close: one red shoe in the basket with the baby" }));
// ===== line 8, 9 (day)
add(() => ({ name: "nobody gave him a number", set: "day", act: { lids: () => 0.05 },
  camera: new CameraPath(rig({ aim: [-1, 3.4, 27], dist: 12, yaw: 22, pitch: 17 })).dollyOut({ zoom: 0.4 }),
  cast: [still("nilo", -2.6, 28, 35, "head-down", "eyes-closed-sad"), still("nb1", 1.5, 25.0, 200, "walking", "neutral", { walk: 3.2 }), still("nb4", 2.8, 19.4, 195, "walking", "smile", { walk: 3.2 })],
  signs: [], note: "Nilo stands alone while neighbours walk past him to the bridge" }));
add(() => { const N: [number, number] = [-2, 27], B: [number, number] = [2.4, 27]; return { name: "Bruno laughs at Nilo", set: "day", act: { lids: () => 0.05 },
  camera: new CameraPath(frameTwo({ at: N }, { at: B }, { side: -1, turn: 14, pitch: 6 })).dollyIn({ zoom: 0.35, frames: 40 }).dollyIn({ zoom: 0.9 }),
  cast: [still("nilo", ...N, 90, "standing", "worried", { faceTo: [{ f: 0, at: "bruno" }] }), { id: "bruno", at: B, rot: -90, clip: "pointing", late: [{ f: 42, clip: "clapping" }], faceTo: [{ f: 0, at: "nilo" }], faces: [...talkOn(w(67), w(70), "smug", TALK, [67, 68, 69]), { f: w(70) - w(67), face: "laughing" }] }],
  foreground: [[0, 400]], note: "Bruno points at Nilo and laughs" }; });
// ===== line 10, 11, 12 (dusk)
add(() => ({ name: "Nilo watches the count", set: "dusk", act: { mouth: says([75, 78]) },
  camera: new CameraPath(rig({ aim: [0.6, 7.8, 4], dist: 34, yaw: 10, pitch: 2 })).dollyIn({ zoom: 0.4, frames: 52 }).dollyOut({ zoom: 0.8 }),
  cast: [still("nilo", 2.3, 22.6, 180, "standing", "worried"), run("nb5", 2.3, 3, 6, "scared"), run("nb2", -2.2, -3.5, 6, "scared"), run("man", 0, 11.5, 5, "scared")],
  foreground: [[0, 400]], note: "Behind Nilo at the edge of the bridge: the count goes on every evening without him" }));
add(() => ({ name: "one is missing", set: "dusk", act: { mouth: says([80, 81, 82]) },
  camera: new CameraPath(rig({ aim: [0, 16.4, -15], dist: 15, yaw: 10, pitch: -14 })).dollyOut({ zoom: 0.6 }),
  cast: [], note: "The stone face shouts that one is missing" }));
add(() => ({ name: "the giant hand rises", set: "dusk", act: { R: (lf) => ({ at: [9.5 - 7.5 * ease((lf - 8) / 34), lerp(-1, 10.6, ease(lf / 48)), 2], yaw: 270, flip: true, tilt: lerp(-60, 4, ease(lf / 55)), curl: 0.2, base: [15, -8, 2] }) },
  camera: new CameraPath(rig({ aim: [2.5, 6.4, 1.6], dist: 17, yaw: 196, pitch: -9 })).dollyOut({ zoom: 0.4, rise: 1 }),
  cast: [run("man", -0.4, 4.4, 2.6, "terrified")], note: "A giant stone hand rises from the river over the last man" }));
add(() => ({ name: "grabbed", set: "dusk", act: { R: (lf) => ({ at: [0, lerp(2.4, 6.8, ease((lf - 10) / 70)), 2], yaw: 180, curl: lerp(0.55, 1, lf / 14), base: [14, -8, 8] }) },
  camera: new CameraPath(rig({ aim: [0, 6.0, 1.6], dist: 15, yaw: 194, pitch: 15 })).dollyOut({ zoom: 0.4 }),
  cast: [still("man", 0, 2, 180, "arms-up-panic", "screaming", { from: 40 })], note: "The stone hand closes around the last man and lifts him" }));
add(() => ({ name: "the river goes quiet", set: "dusk",
  camera: new CameraPath(rig({ aim: [0, 2, 8], dist: 30, yaw: 38, pitch: 20 })).dollyOut({ zoom: 0.3 }),
  cast: [still("nilo", 1.2, 21, 190, "hand-over-mouth", "scared")], note: "The empty bridge and the quiet river; Nilo stares" }));
// ===== line 13 (night; the turn)
add(() => ({ name: "Bruno is the slowest", set: "night", act: { mood: () => 0, hide: 1 },
  camera: new CameraPath(rig({ aim: [0.3, 3.7, 8], dist: 10.5, yaw: 158, pitch: 16 })).dollyOut({ zoom: 0.4, track: [0, 0, -3], frames: 60 }).dollyOut({ zoom: 0.9 }),
  cast: [run("lina", -2.2, 7.4, 4.2, "strain"), run("bruno", 2.1, 11.2, 3.6, "scared")], note: "Night: Bruno runs behind Lina, he is the last one" }));
add((a) => ({ name: "he trips Lina", set: "night", act: { mood: () => 0, hide: 1 },
  camera: new CameraPath(rig({ aim: [0, 2.9, -1], dist: 13, yaw: 152, pitch: 15 })).dollyIn({ zoom: 0.4 }),
  cast: [{ id: "lina", at: [-2.0, 0.2], rot: 180, clip: "running", walk: 4, walkUntil: 20, late: [{ f: 16, clip: "dive-prone" }], faces: [{ f: 0, face: "surprised" }, { f: 16, face: "screaming" }], speech: false },
    { id: "bruno", at: [2.2, 1.8], rot: 180, clip: "kicking", late: [{ f: 26, clip: "running" }], walk: 4, faces: [{ f: 0, face: "angry" }, { f: 26, face: "evil-grin" }], speech: false }],
  note: "Bruno trips Lina and runs past her" }));
add(() => ({ name: "Lina, Nilo's only friend", set: "night", act: { hide: 1 },
  camera: new CameraPath(rig({ aim: [-2.6, 2.6, 13], dist: 7, yaw: 92, pitch: 10 })).dollyIn({ zoom: 0.35, frames: 24 }).whip(turnTo([0.4, 4.0, 21.6]), { frames: 11, subject: "nilo" }).dollyIn({ zoom: 0.9 }),
  cast: [still("lina", -2.6, 13, 92, "kneeling", "crying-open", { clipStart: 1.0 }), still("nilo", 0.4, 21.6, 160, "arms-out-wide", "screaming")], note: "Lina on her knees, whip to Nilo on his side of the bridge" }));
// ===== line 14, 15
add(() => ({ name: "the bridge screams", set: "night", act: { mouth: (t) => Math.max(says([111, 112, 113])(t), says([116])(t)) },
  camera: new CameraPath(rig({ aim: [0, 16.2, -15], dist: 22, yaw: -18, pitch: -14 })).dollyOut({ zoom: 0.35, frames: 58 }).crashPush({ zoom: 2.0, frames: 22 }),
  cast: [], note: "Night: the glowing stone face screams, crash push" }));
add(() => ({ name: "the hand closes around Lina", set: "night", act: { R: (lf) => ({ at: [LH[0], LH[1] + 0.9 * ease(lf / 70), LH[2]], yaw: 0, curl: lerp(0.3, 1, ease((lf - 18) / 34)), base: [14, -8, -5] }) },
  camera: new CameraPath(rig({ aim: [LH[0], LH[1] + 3.2, LH[2]], dist: 14, yaw: 38, pitch: 14 })).dollyIn({ zoom: 0.4 }),
  cast: [still("lina", LH[0], LH[2], 38, "arms-up-panic", "screaming", { from: 40 })], foreground: [[0, 400]], note: "The stone hand closes around Lina" }));
// ===== line 16, 17
add(() => ({ name: "Nilo at the edge", set: "night",
  camera: new CameraPath(rig({ aim: [0, 12, -12], dist: 27.5, yaw: 3, pitch: -14 })).dollyIn({ zoom: 0.35, frames: 34 }).whip(turnTo([0, 4.0, 22]), { frames: 14, subject: "nilo" }).dollyIn({ zoom: 0.6 }),
  cast: [still("nilo", 0, 22, 180, "standing", "scared", { late: [{ f: 30, clip: "hands-together" }] })], note: "The bridge at night, whip round to Nilo at its edge: he never touched it" }));
add(() => ({ name: "he runs onto it", set: "night",
  camera: new CameraPath(rig({ aim: [0, 3.9, 14], dist: 6.4, yaw: 170, pitch: 5 })).dollyOut({ zoom: 0.9, track: [0, 0, -6] }),
  cast: [run("nilo", 0, 16, 8, "angry")], note: "Nilo runs onto the bridge, straight at the lens" }));
// ===== line 18
add((a, b) => ({ name: "the lamps go out one by one", set: "night", act: { lamps: (lf) => [lf < 20 ? 1 : 0, lf < 36 ? 1 : 0, lf < 52 ? 1 : 0, lf < 68 ? 1 : 0] },
  camera: new CameraPath(rig({ aim: [0, 6.6, 0], dist: 21, yaw: 7, pitch: 9 })).dollyIn({ zoom: 0.33 }),
  cast: [still("nilo", 0, 8, 180, "running", "scared", { walk: 3 })], foreground: [[0, 400]], note: "Behind Nilo: the lamps on the bridge go out one by one" }));
// ===== line 19
add(() => ({ name: "take me instead", set: "night", act: { lamps: DARK },
  camera: new CameraPath(frameFace(eyes(0, 0, -0.1), 3.5, { yaw: 184, pitch: -4 })).dollyOut({ zoom: 0.45 }),
  cast: [{ id: "nilo", at: [0, 0], rot: 180, clip: "arms-out-wide", faces: talkOn(w(144), w(149), "angry", SHOUT, [144, 145, 146]) }], note: "Nilo shouts up at the face" }));
add(() => ({ name: "I don't count anyway", set: "night", act: { lamps: DARK, L: () => ({ at: [-6.6, 8.6, -7], yaw: 20, curl: 1, base: [-14, -8, -9] }) },
  camera: new CameraPath(rig({ aim: [-0.6, 9.4, -9], dist: 26, yaw: 14, pitch: -9 })).dollyOut({ zoom: 0.35, frames: 30 }).dollyIn({ zoom: 0.6 }),
  cast: [{ id: "nilo", at: [1.0, 2], rot: 180, clip: "arms-out-wide", faces: talkOn(w(149), w(153), "angry", SHOUT, [149, 150, 151, 152]) }], foreground: [[0, 400]], note: "Low behind Nilo: he shouts up at it, tiny" }));
// ===== line 20
add(() => ({ name: "it drops Lina", set: "night", act: { lamps: DARK, hide: 1, R: (lf) => ({ at: [2.6, 9.5 + 2 * ease((lf - 16) / 30), -3], yaw: 0, tilt: 28, curl: lerp(1, 0, lf / 16), base: [14, -8, -5] }) },
  camera: new CameraPath(rig({ aim: [0, 4.4, 1.2], dist: 13, yaw: 24, pitch: 6 })).dollyOut({ zoom: 0.4 }),
  cast: [still("lina", -1.8, 2.6, 0, "land", "scared", { late: [{ f: 30, clip: "kneeling" }] }), still("nilo", 1.7, 3.4, -90, "reaching", "worried", { faceTo: [{ f: 0, at: "lina" }] })], foreground: [[0, 400]], note: "The hand opens, Lina lands on the bridge beside Nilo" }));
add(() => ({ name: "and grabs him", set: "night", act: { lamps: DARK, R: (lf) => ({ at: [0, 1.0 + 3.2 * ease((lf - 12) / 26), 0], yaw: 180, curl: lerp(0.2, 1, ease(lf / 16)), base: [14, -8, 6] }) },
  camera: new CameraPath(rig({ aim: [0, 5.2, 0], dist: 15, yaw: 168, pitch: 4 })).dollyOut({ zoom: 0.6 }),
  cast: [still("nilo", 0, 0, 180, "arms-up-panic", "screaming", { from: 40 })], note: "The stone hand closes around Nilo" }));
// ===== line 21
add((a) => ({ name: "lifted up", set: "night", act: { lamps: DARK, R: (lf) => ({ at: [0, lerp(4.5, UP[1], ease(lf / 50)), UP[2]], yaw: 90, curl: 1, base: [-13, -8, -5] }), mood: () => 0 },
  camera: new CameraPath(rig({ aim: [0, 13, -8], dist: 20, yaw: 28, pitch: -10 })).dollyOut({ zoom: 0.5, rise: 2 }),
  cast: [inHand("arms-up-panic", "terrified")], note: "The hand lifts Nilo up to the stone face" }));
add(() => ({ name: "two huge glowing eyes", set: "night", act: { lamps: DARK, R: holdUp(1), mood: (lf) => 0.1 * ease(lf / 60) },
  camera: new CameraPath(rig({ aim: [-0.6, 17.2, -13], dist: 23, yaw: 17, pitch: 2 })).dollyIn({ zoom: 0.35 }),
  cast: [inHand("hands-up-surrender", "terrified")], foreground: [[0, 400]], note: "Over Nilo: the two huge glowing eyes of the stone face" }));
// ===== line 22, 23
add(() => ({ name: "Nilo can't breathe", set: "night", act: { lamps: DARK, R: holdUp(1.02) },
  camera: new CameraPath(frameFace([NEYE[0], NEYE[1] - 0.2, NEYE[2]], 4.5, { yaw: 186, pitch: 8 })).dollyIn({ zoom: 0.4 }),
  cast: [inHand("grabbed", "strain")], note: "Close: Nilo in the stone fingers" }));
add(() => ({ name: "Bruno begs", set: "night", act: { lamps: DARK },
  camera: new CameraPath(frameTwo({ at: [-2.2, 11] }, { at: [2.2, 11] }, { side: -1, turn: 10, pitch: 12 })).dollyOut({ zoom: 0.33 }),
  cast: [still("bruno", 2.2, 11, 180, "hands-together", "crying-open"), still("lina", -2.2, 11, 180, "hands-on-head", "crying-teary")], note: "Bruno begs with folded fingers next to Lina" }));
// ===== line 24, 25
add((a) => ({ name: "it counts again, softly", set: "night", act: { lamps: DARK, R: holdUp(0.9), mood: (lf) => 0.15 + 0.7 * ease((lf - 20) / 80), mouth: (t) => 0.34 * says([180, 183, 184, 186])(t) },
  camera: new CameraPath(rig({ aim: [0.6, 16.4, -13], dist: 31, yaw: -20, pitch: 0 })).dollyIn({ zoom: 0.07, frames: 70 }).dollyIn({ zoom: 0.3 }),
  cast: [inHand("hands-up-surrender", "scared")], foreground: [[0, 400]], note: "The face turns soft and counts very quietly, Nilo in its hand" }));
add(() => ({ name: "no scream", set: "night", act: { lamps: DARK, R: holdUp(0.7), mood: () => 1, mouth: () => 0.05 },
  camera: new CameraPath(frameFace([NEYE[0], NEYE[1] - 0.2, NEYE[2]], 4.4, { yaw: 172, pitch: 5 })).dollyOut({ zoom: 0.4 }),
  cast: [inHand("standing", "surprised")], note: "Nilo looks up, surprised" }));
// ===== line 26
add(() => ({ name: "the other hand opens", set: "night", act: { mood: () => 1, lamps: (lf) => [ease((lf - 10) / 20), ease((lf - 20) / 20), ease((lf - 30) / 20), ease((lf - 40) / 20)], L: (lf) => ({ at: [0, 1.2, 4.5], yaw: 0, curl: lerp(1, 0.06, ease((lf - 10) / 34)), base: [-14, -8, -2] }) },
  camera: new CameraPath(rig({ aim: [0, 3.9, 4.8], dist: 13.5, yaw: 16, pitch: 17 })).dollyOut({ zoom: 0.35 }),
  cast: [still("man", 1.4, 5.7, 0, "standing", "surprised", { from: 40 }), still("nb3", -1.6, 3.2, 0, "standing", "eyes-closed-sad", { from: 40, late: [{ f: 34, clip: "waving" }] })], note: "The other stone hand opens; the taken people stand in it" }));
add(() => ({ name: "everyone walks out, safe", set: "night", act: { mood: () => 1, lamps: WARM, hide: -1, L: () => ({ at: [0, 1.2, -12], yaw: 0, curl: 0.04, base: [-14, -8, -14] }) },
  camera: new CameraPath(rig({ aim: [0, 4.0, 6], dist: 13.5, yaw: -4, pitch: 14 })).dollyOut({ zoom: 0.45, frames: 50 }).dollyOut({ zoom: 0.9 }),
  cast: [still("man", 2.3, 9.5, 0, "walking", "happy-grin", { walk: 2.6 }), still("nb3", -2.3, 9.5, 0, "walking", "crying-teary", { walk: 2.6 }), still("nb5", 2.5, 3, 0, "walking", "smile", { walk: 2.6 }), still("nb4", -2.5, 3, 0, "walking", "excited", { walk: 2.6 }), still("gran2", 0, -3.4, 0, "walking", "happy-grin", { walk: 2.6 })],
  foreground: [[0, 400]], note: "Everyone it ever took walks out over the bridge" }));
// ===== line 27, 28, 29, 30
add((a, b) => ({ name: "one stone tear", set: "night", act: { mood: () => 1, lamps: WARM, tear: (lf) => lf / (b - a) },
  camera: new CameraPath(rig({ aim: [5.8, 11.5, -13], dist: 23, yaw: 26, pitch: -3 })).dollyOut({ zoom: 0.33 }),
  cast: [], note: "One tear rolls down the stone cheek into the river" }));
add(() => ({ name: "a tiny red shoe on its finger", set: "night", act: { mood: () => 1, lamps: WARM, shoe: true, R: () => ({ at: [-1.2, 8.8, 0], yaw: 0, tilt: 0, curl: 0.03, base: [13, -8, -6] }) },
  camera: new CameraPath(rig({ aim: [-0.1, 5.4, 8.0], dist: 10, yaw: 22, pitch: 2 })).dollyIn({ zoom: 0.4 }),
  cast: [], note: "A tiny red shoe hangs from the stone finger" }));
add(() => ({ name: "the same as his", set: "night", act: { mood: () => 1, lamps: WARM, shoe: true, R: () => ({ at: [-1.2, 8.8, 0], yaw: 0, curl: 0.03, base: [13, -8, -6] }) },
  camera: new CameraPath(rig({ aim: [-0.2, 3.6, 8.4], dist: 8.5, yaw: 30, pitch: 8 })).dollyOut({ zoom: 0.4 }),
  cast: [still("nilo", -1.6, 8.6, 60, "hand-over-mouth", "crying-teary")], note: "Nilo in his red shoes beside the tiny red shoe" }));
add(() => ({ name: "you were the one missing", set: "night", act: { mood: () => 1, lamps: WARM, R: holdUp(0.32), lids: () => 0.8, mouth: (t) => 0.42 * says([224, 228, 229, 230, 231, 232])(t) },
  camera: new CameraPath(rig({ aim: [-0.4, 15.8, -11], dist: 25, yaw: 19, pitch: 0 })).dollyIn({ zoom: 0.3, frames: 80 }).dollyIn({ zoom: 0.07 }),
  cast: [inHand("standing", "crying-teary", 180, { late: [{ f: 70, clip: "reaching" }] })], foreground: [[0, 400]], note: "The gentle stone face whispers to Nilo in its open hand" }));

export const HERO = "nilo";
const CUTS: [number, number, string, number?][] = [
  [0, 1, "B"], [3, 1, "D", 0.55], [9, 1, "B"],
  [13, 2, "C"],
  [22, 3, "B"], [23, 3, "B"], [24, 3, "D"],
  [29, 4, "B"], [34, 5, "B"],
  [40, 6, "B"], [44, 6, "E"],
  [47, 7, "B"], [57, 7, "F"],
  [60, 8, "B"], [67, 9, "B"],
  [72, 10, "D"], [80, 11, "D"],
  [83, 12, "D"], [88, 12, "D"], [96, 12, "C"],
  [97, 13, "B"], [104, 13, "B"], [108, 13, "B"],
  [111, 14, "D"], [117, 15, "D"],
  [123, 16, "B"], [132, 17, "B"], [137, 18, "B"],
  [144, 19, "A"], [149, 19, "D"],
  [153, 20, "B"], [157, 20, "D"],
  [160, 21, "D"], [163, 21, "D"],
  [169, 22, "A"], [172, 23, "B"],
  [178, 24, "D"], [189, 25, "A"],
  [193, 26, "B"], [198, 26, "B"],
  [205, 27, "D"], [211, 28, "F"], [220, 29, "B"], [224, 30, "D"],
];
const cutAt = (k: number): number => (CUTS[k][3] !== undefined ? Math.round(CUTS[k][3]! * FPS) : w(CUTS[k][0]));
const span = (k: number): [number, number] => [k === 0 ? 0 : cutAt(k), CUTS[k + 1] ? cutAt(k + 1) : TOTAL];

if (SHOT_SPECS.length !== CUTS.length) throw new Error(`film.ts: ${SHOT_SPECS.length} shot specs for ${CUTS.length} cuts`);
export const SHOTS: FilmShot[] = SHOT_SPECS.map((f, k) => {
  const [a, b] = span(k);
  const { act, ...s } = f(a, b);
  ACTS.set(k + 1, act ?? {});
  return { n: k + 1, line: CUTS[k][1], letter: CUTS[k][2], from: a, to: b, threats: [], props: [], ...s };
});
const shotNo = (name: string) => SHOTS.find((s) => s.name === name)!;
export const BUILD: Build = (ctx) => { const d = shotNo("grandmas and dogs");
  return buildWorld(ctx, { keys: ["day", "dusk", "night"], day: ["day"], dusk: ["dusk"], dogs: { shot: d.n, from: d.from / FPS, to: d.to / FPS }, held: ["nilo", "lina", "man", "nb3"], lit: (t) => (SHOTS.find((s) => t * FPS < s.to - 1e-6)?.set === "day" ? 0 : 0.45) }); };

export const CAPTIONS: Chunk[] = chunkWords(WORDS, { keys: {
  takes: "red", sunset: "orange", three: "yellow", never: "red", shoe: "red", number: "yellow", missing: "red", hand: "red", tripped: "red", screamed: "red",
  lamps: "yellow", instead: "yellow", glowing: "yellow", softly: "cyan", safe: "green", tear: "cyan", same: "yellow",
} });
export const STICKERS: Sticker[] = SHOTS.filter((s) => s.sticker).map((s) => ({ kind: s.sticker!, start: s.from / FPS, end: s.to / FPS, ...(s.stickerAt ? { at: s.stickerAt } : {}) }));
/** face names each actor needs (to preload) */
export const facesUsed = (): Record<string, string[]> => {
  const m: Record<string, Set<string>> = {};
  for (const s of SHOTS) for (const c of s.cast) for (const f of c.faces) (m[c.id] ??= new Set()).add(f.face);
  return Object.fromEntries(Object.entries(m).map(([k, v]) => [k, [...v]]));
};
export const setsUsed = (): string[] => [...new Set(SHOTS.map((s) => s.set))];
export const WALK_SPEED = 4.577;
export const THUMB = shotNo("two huge glowing eyes").from + 40;
export const SOUND = { turnWord: 97, stingWords: [9, 28, 82, 99, 116, 167, 219] };
