// ===== SCENE: The New Kid =====
// All story times are ORIGINAL voice times (T). The video clock t is mapped to T because the pauses between lines were shortened.
const LN = SPEC.lines; // [[start,end],...]
const GAP = SPEC.gap;
const knots = (() => { const k = [[0, 0]]; let v = LN[0][0]; k.push([v, LN[0][0]]); LN.forEach(([s, e], i) => { v += e - s; k.push([v, e]); if (LN[i + 1]) { v += Math.min(GAP, LN[i + 1][0] - e); k.push([v, LN[i + 1][0]]); } }); k.push([v + 10, LN[LN.length - 1][1] + 10]); return k; })();
const toT = (t) => { let i = 0; while (i < knots.length - 2 && t > knots[i + 1][0]) i++; const [a, x] = knots[i], [b, y] = knots[i + 1]; return b > a ? lerp(x, y, (t - a) / (b - a)) : y; };

FACES.sad = { eyes: 'dot', brow: -24, lift: 8, mouth: 'wavy' };
FACES.frown = { eyes: 'dot', brow: -20, lift: 6, mouth: 'line' };
FACES.smirk = { eyes: 'dot', brow: 18, lift: -4, mouth: 'side' };
FACES.hush = { eyes: 'wide', brow: -10, lift: 16, mouth: 'none' };
FACES.mad = { eyes: 'dot', brow: 24, lift: -10, mouth: 'line' };
FACES.madcall = { eyes: 'dot', brow: 24, lift: -10, mouth: 'YELL' };
FACES.wow = { eyes: 'wide', brow: -10, lift: 24, mouth: 'o' };
FACES.soft = { eyes: 'dot', brow: -14, lift: 14, mouth: 'smile' };
FACES.proud = { eyes: 'closed', brow: 8, lift: 6, mouth: 'smile' };

const stage = makeStage({ sky: '#7cc6ff', shadow: [-22, 22, 26, -24], glow: .5 }), { scene, camera } = stage;
makeStreet(scene, { length: 150 });

// ---- town
const nightMats = [];
const winMat = new THREE.MeshStandardMaterial({ color: '#a9dcf7', roughness: .3 });
const warmWin = new THREE.MeshStandardMaterial({ color: '#a9dcf7', roughness: .3, emissive: '#ffb648', emissiveIntensity: 0 });
function townHouse(x, z, yaw, color, roof, o = {}) {
  const g = group(scene, x, 0, z), white = '#fffaf0', wm = o.warm ? warmWin : winMat; g.rotation.y = yaw * D;
  const side = once('sid' + color, () => { const t = paint(8, 64, (c) => { c.fillStyle = color; c.fillRect(0, 0, 8, 64); c.fillStyle = 'rgba(90,50,20,.18)'; c.fillRect(0, 58, 8, 6); c.fillStyle = 'rgba(255,255,255,.18)'; c.fillRect(0, 0, 8, 5); }); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(1, 15); return t; });
  add(g, block(11, 13, 8, { r: .1 }), plastic('#ffffff', { map: side }), 0, 6.5, 0); add(g, block(11.4, .7, 8.4, { r: .06 }), '#b9b1a4', 0, .3, 0);
  add(g, once('gable2', () => { const q = new THREE.ExtrudeGeometry(new THREE.Shape([new THREE.Vector2(-5.5, 0), new THREE.Vector2(5.5, 0), new THREE.Vector2(0, 4.6)]), { depth: 8, bevelEnabled: false }); q.translate(0, 0, -4); return shaded(q, .05); }), color, 0, 13, 0);
  for (const s of [-1, 1]) { add(g, block(8.1, .4, 9.6, { r: .1 }), roof, s * 3.1, 15.3, 0, 0, 0, s * -40); add(g, block(8.1, .36, .3, { r: .05 }), white, s * 3.05, 15.1, 4.75, 0, 0, s * -40); }
  add(g, block(1.2, 3, 1.2, { r: .08 }), '#a5563f', 3, 17, -1);
  for (const [a, b] of [[-2.7, 9.9], [2.7, 9.9], [2.7, 4.1]]) { add(g, block(2.7, 3.2, .2, { r: .05 }), white, a, b, 4.05); add(g, block(2.2, 2.7, .1, { r: .02 }), wm, a, b, 4.14); add(g, block(2.2, .13, .12, { r: .03 }), white, a, b, 4.2); add(g, block(.13, 2.7, .12, { r: .03 }), white, a, b, 4.2); add(g, block(3, .5, .7, { r: .08 }), roof, a, b - 1.75, 4.3); for (let i = 0; i < 4; i++) add(g, ball(.24), ['#ff6f91', '#ffc928', '#ffffff', '#ff5040'][i], a - 1 + i * .66, b - 1.4, 4.4); }
  // door: frame, room behind it, hinged leaf
  add(g, block(4.1, 6.7, .24, { r: .08 }), white, -2.4, 3.35, 4.05);
  const room = add(g, block(3.3, 6.1, .06, { r: .01, shade: 0 }), new THREE.MeshBasicMaterial({ color: '#3a2a22' }), -2.4, 3.15, 4.16); room.castShadow = false;
  const hinge = group(g, -4.02, 3.15, 4.24); const dc = o.door || roof; add(hinge, block(3.26, 6.06, .2, { r: .07 }), dc, 1.62, 0, 0); for (const b of [-1.5, 1.4]) add(hinge, block(2.3, 2.1, .1, { r: .06 }), dc, 1.62, b, .1); add(hinge, ball(.18), '#ffd667', 2.85, -.1, .22);
  add(g, block(4.6, .36, 2.2, { r: .1 }), '#d9d6ce', -2.4, .12, 5); add(g, block(5, .3, 2.2, { r: .1 }), roof, -2.4, 7.2, 5, 10);
  return { g, hinge, room, open: (k) => { hinge.rotation.y = -105 * k * D; } };
}
const HR = 15, HL = -15;
const HS = {
  nilo: townHouse(HR, 0, -90, '#ffe48f', '#e2574c', { warm: true, door: '#2aa7a0' }),
  mayor: townHouse(HR, -14, -90, '#9ec7ff', '#3d57b8', { door: '#c73a3a' }),
  neigh: townHouse(HR, 14, -90, '#ffb3c4', '#8b4bb0', { door: '#6d3fa0' }),
  r4: townHouse(HR, 28, -90, '#b9eab0', '#3b8f5b'),
  l1: townHouse(HL, 0, 90, '#c9b6ff', '#5c4bb5', { door: '#ff9a3c' }),
  l2: townHouse(HL, -14, 90, '#ffd0a1', '#c9603a'),
  l3: townHouse(HL, 14, 90, '#a8ecdf', '#23858a', { door: '#ffb01f' }),
  l4: townHouse(HL, 28, 90, '#fff0a8', '#d2893a'),
};
// the mayor's sign
const sign = (parent, txt, x, y, z, w, h, bg, fg, size) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshStandardMaterial({ map: paint(Math.round(w * 110), Math.round(h * 110), (c, a, b) => { c.fillStyle = bg; c.fillRect(0, 0, a, b); chalk(c, txt, a / 2, (b - size) / 2, size, fg); }), roughness: .7 })); add(parent, block(w + .35, h + .35, .2, { r: .08 }), '#ffd667', x, y, z); m.position.set(x, y, z + .12); parent.add(m); return m; };
sign(HS.mayor.g, 'MAYOR', -2.4, 8.55, 5.9, 4.4, 1.5, '#27408f', '#ffffff', 90);
for (const [x, z, s, c] of [[9.6, 6.9, .8], [9.6, -7, .85, '#6cc95a'], [9.4, 21, .9], [-9.6, -7, .8, '#6cc95a'], [-9.6, 7, .85], [-9.6, 21, .8], [22, 7, 1.4], [23, -7, 1.5], [-23, 7, 1.5], [-22, -7, 1.3], [12, -29, 1.3], [-12.5, -30, 1.2, '#6cc95a'], [17, -38, 1.6], [-18, -37, 1.6]]) PROPS.tree(scene, x, z, s, c);
for (const [x, z] of [[10, 3.8], [10, -10.4], [10, 17.8], [-10, 4.6], [-10, -18], [7, -33], [-7, -33.5]]) PROPS.bush(scene, x, z, .8);
for (let i = 0; i < 26; i++) { const r = rng(i + 3), s = i % 2 ? 1 : -1; add(scene, ball(.2), ['#ff6f91', '#ffc928', '#ffffff'][i % 3], s * (8.2 + r() * 1.2), .15, -24 + i * 2.1).castShadow = false; }
// square at the end of the street, with the hill behind
add(scene, tube(12.5, .5, { seg: 48 }), '#e8d3ab', 0, -.02, -32); add(scene, tube(9.6, .5, { seg: 48 }), '#f3e4c4', 0, .02, -32);
const hillGeo = once('hill', () => shaded(new THREE.SphereGeometry(1, 48, 24), .3));
for (const [x, z, a, b, c] of [[0, -82, 40, 19, 34, '#67c455'], [-48, -92, 44, 14, 36], [50, -94, 46, 16, 38], [-78, -30, 40, 12, 50], [80, -30, 40, 12, 50], [-78, 50, 40, 12, 50], [80, 50, 40, 12, 50], [0, 100, 90, 14, 34]]) add(scene, hillGeo, x ? '#57b548' : '#67c455', x, -1, z).scale.set(a, b, c);
for (const [x, z, y] of [[-17, -66, 12], [18, -68, 12], [-26, -72, 11.5], [27, -75, 11.6]]) PROPS.tree(scene, x, z, 1.5).position.y = y;
const clouds = [[-16, 34, -90, 2.4], [18, 42, -100, 2.8], [34, 26, 10, 2], [38, 32, -24, 2.4], [-34, 28, 0, 2.2]].map((c) => PROPS.cloud(scene, ...c));
clouds[2].rotation.y = clouds[3].rotation.y = -Math.PI / 2; clouds[4].rotation.y = Math.PI / 2;
const stars = (() => { const r = rng(4), p = []; for (let i = 0; i < 420; i++) { const a = r() * TAU, e = .12 + r() * 1.1; p.push(200 * Math.cos(a) * Math.cos(e), 200 * Math.sin(e), 200 * Math.sin(a) * Math.cos(e)); } const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3)); const m = new THREE.Points(g, new THREE.PointsMaterial({ color: '#ffffff', size: 5, sizeAttenuation: false })); m.frustumCulled = false; scene.add(m); return m; })();
const moon = add(scene, ball(7, { shade: 0 }), glowing('#fff6d8', 1.25), -26, 74, -140); moon.castShadow = false;
// bench
const bench = group(scene, 0, .25, -32); for (const z of [-.5, 0, .5]) add(bench, block(6, .18, .42, { r: .06 }), '#d98b45', 0, 1.42, z); for (const y of [2.2, 2.8]) add(bench, block(6, .46, .16, { r: .06 }), '#d98b45', 0, y, -.85, -8); for (const x of [-2.4, 2.4]) { add(bench, block(.24, 1.4, 1.3, { r: .06 }), '#3f4657', x, .7, 0); add(bench, block(.24, 1.9, .2, { r: .06 }), '#3f4657', x, 2.1, -.98, -8); }
// street lamps, far to near
const lamps = []; for (const z of [-24, -17.5, -7, 0, 7, 21]) for (const s of [-1, 1]) { const g = group(scene, s * 5, 0, z + 1); add(g, tube(.13, 8), '#3f4657', 0, 4, 0); add(g, tube(.35, .4), '#3f4657', 0, .3, 0); add(g, tube(.6, .3, { top: .2 }), '#3f4657', 0, 9.25, 0); const m = new THREE.MeshBasicMaterial({ color: '#fff' }); const b = add(g, ball(.55), m, 0, 8.6, 0); b.castShadow = false; const pool = new THREE.Mesh(new THREE.CircleGeometry(4.4, 32), new THREE.MeshBasicMaterial({ map: once('pool', () => paint(128, 128, (c) => { const q = c.createRadialGradient(64, 64, 0, 64, 64, 64); q.addColorStop(0, 'rgba(255,190,90,.75)'); q.addColorStop(1, 'rgba(255,190,90,0)'); c.fillStyle = q; c.fillRect(0, 0, 128, 128); })), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending })); pool.rotation.x = -Math.PI / 2; pool.position.set(-s * .6, .3, 0); g.add(pool); lamps.push({ m, pool, z, g, s }); }
lamps.sort((a, b) => a.z - b.z);
const setLamps = (f) => lamps.forEach((l, i) => { const k = f(i); l.m.color.set('#cfd4dd').lerp(new THREE.Color(2.6, 1.9, .9), k); l.pool.material.opacity = k * .7; l.pool.visible = k > .01; });
// Nilo's mailbox, plate towards the road (-x)
const MB = [7.6, 3.6]; const mail = group(scene, MB[0], .15, MB[1]); mail.rotation.y = -Math.PI / 2;
add(mail, block(.4, 2.6, .4, { r: .06 }), '#a8673a', 0, 1.3, 0); add(mail, block(4.1, 2.7, 1.7, { r: .4 }), '#2f7be0', 0, 3.8, 0); add(mail, block(.16, 1.1, .16, { r: .05 }), '#ff5040', 2.2, 4.6, 0); add(mail, block(.16, .5, .7, { r: .05 }), '#ff5040', 2.2, 5.0, .3);
const plateTex = [[], ['GO'], ['GO HOME!'], ['GO HOME!', 'FROM'], ['GO HOME!', 'FROM', 'BRUNO']].map((L) => paint(720, 420, (c) => { c.fillStyle = '#fffdf6'; c.fillRect(0, 0, 720, 420); const P = { 0: [70, 24], 1: [58, 138], 2: [150, 236] }; L.forEach((s, i) => { chalk(c, s, i === 0 && s === 'GO' ? 175 : 360, P[i][1], P[i][0], '#e0202c', i + 3); }); }));
const plate = new THREE.Mesh(new THREE.PlaneGeometry(3.6, 2.1), new THREE.MeshStandardMaterial({ map: plateTex[0], roughness: .7, emissive: '#ffffff', emissiveMap: plateTex[0], emissiveIntensity: .12 })); plate.position.set(0, 3.8, .87); mail.add(plate);
const setPlate = (i) => { plate.material.map = plate.material.emissiveMap = plateTex[i]; };

// ---- people
const mx = (a, b, k) => { const o = mix(a, b, k); for (const q of ['x', 'y', 'z', 'yaw']) if (!(q in a) && !(q in b)) delete o[q]; return o; };
const kid = (s) => { const K = makeKid(s); scene.add(K.root); return K; };
const cookie = (p, x, y, z, s = 1) => { const g = group(p, x, y, z); g.scale.setScalar(s); add(g, tube(.42, .16, { seg: 22 }), '#d99a4e'); for (const [a, b] of [[.15, .1], [-.17, .14], [0, -.2], [.24, -.12], [-.22, -.1]]) add(g, ball(.07), '#4a2a18', a, .09, b); return g; };
const NS = { skin: '#c98a5c', hair: ['curly', '#33201a'], face: { brow: '#2c1a14', blush: true } };
const nilo = kid({ ...NS, shirt: '#ffc928', hoodie: true, pants: '#3d6fb5', shoes: '#ff5040', pack: '#2aa7a0' });
const niloP = kid({ ...NS, shirt: '#8fd0ff', stripe: '#ffffff', pants: '#8fd0ff', shoes: '#ff9ab5' });
const dish = group(nilo.trunk, 0, .95, 2.05); add(dish, tube(.8, .12, { top: 1.15, seg: 32 }), '#ffffff'); for (const [x, y, z] of [[-.45, .16, .2], [.45, .16, .25], [0, .16, -.45], [.05, .32, .15], [-.3, .32, -.2], [.35, .32, -.2], [0, .48, 0]]) cookie(dish, x, y, z, .95);
const gift = cookie(niloP.elbowR, 0, -1.2, .35, 1.5); gift.rotation.x = 1.2;
const bruno = kid({ skin: '#ffd9b8', hair: ['swoop', '#e8b23c'], shirt: '#d8343c', collar: '#ffffff', badge: ['star', '#ffd667'], pants: '#2b3350', shoes: '#1f2434', face: { brow: '#a8741d', freckles: true } });
const bucket = group(bruno.elbowL, 0, -1.6, 0); add(bucket, tube(.5, .9, { top: .62 }), '#c5ccd6', 0, -.2, 0); add(bucket, tube(.55, .06), '#e0202c', 0, .24, 0); add(bucket, once('hdl', () => shaded(new THREE.TorusGeometry(.56, .04, 6, 24, Math.PI), .1)), '#6d7685', 0, .25, 0);
const brush = group(bruno.elbowR, 0, -.9, .1); add(brush, tube(.08, 1.5), '#d99a4e', 0, 0, .7, 90); add(brush, block(.34, .34, .5, { r: .08 }), '#e0202c', 0, 0, 1.6);
const mom = kid({ skin: '#f5c79f', hair: ['bob', '#7a3b22'], shirt: '#8b4bb0', skirt: '#ffb3c4', pants: '#000000', shoes: '#ffffff' }); mom.root.scale.setScalar(1.12);
const mom2 = kid({ skin: '#8a5638', hair: ['buns', '#221510'], shirt: '#ff8a3c', skirt: '#2aa7a0', pants: '#000000', shoes: '#ffffff' }); mom2.root.scale.setScalar(1.12);
const COL = [['#22c08b', 'spiky', '#5a3420', '#f5c79f'], ['#2f7be0', 'pony', '#c9603a', '#ffd9b8'], ['#ff6f91', 'long', '#2a1d1a', '#c98a5c'], ['#8d55ff', 'short', '#2a1d1a', '#8a5638'], ['#ff8a3c', 'bob', '#e8b23c', '#ffd9b8'], ['#14b8c4', 'curly', '#7a3b22', '#f5c79f'], ['#ffd23f', 'buns', '#2a1d1a', '#e8b088'], ['#e84a5f', 'short', '#c9603a', '#ffd9b8'], ['#59b84a', 'long', '#7a3b22', '#f5c79f'], ['#4a5bd0', 'spiky', '#e8b23c', '#ffd9b8']];
const kids = COL.map(([c, h, hc, sk], i) => kid({ skin: sk, shirt: c, stripe: i % 4 === 3 ? '#ffffff' : undefined, hair: [h, hc], pants: ['#3a3f55', '#5b4a8a', '#34628f'][i % 3], shoes: ['#ffffff', '#ff5040', '#ffc928'][i % 3], face: { freckles: i % 3 === 0 } }));
const everyone = [nilo, niloP, bruno, mom, mom2, ...kids];
const put = (K, p) => { K.root.visible = true; pose(K, p); };
const walk = (ph, a = .6) => mx(POSES.stand(0), POSES.run(ph), a);
const HUSH = { armL: [84, -34, 74], armR: [84, -34, 74], face: 'hush' };
const CARRY = { armL: [58, -12, 28], armR: [58, -12, 28] };

// ---- the fog
const fogMat = new THREE.MeshStandardMaterial({ color: '#f4f7ff', roughness: 1, emissive: '#aab8ea', emissiveIntensity: .1, vertexColors: true });
const fog = group(scene), fb = group(fog); const fballs = [];
for (const [x, y, z, r] of [[0, 0, 0, 1], [-.85, -.35, -.1, .66], [.85, -.35, -.1, .66], [-.5, .55, -.35, .62], [.45, .62, -.35, .6], [0, .85, -.4, .5], [-1.3, -.62, -.2, .42], [1.3, -.62, -.2, .42], [-.45, -.72, .2, .52], [.5, -.74, .2, .5], [0, -.8, .25, .5], [0, 0, -.7, .8]]) { const m = add(fb, once('fogball', () => shaded(new THREE.SphereGeometry(1, 40, 28), .22)), fogMat, x, y, z); m.scale.setScalar(r); fballs.push([m, x, y, z, r]); }
const ffMat = new THREE.MeshBasicMaterial({ map: faceTexture('sad'), transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4 });
const ff = new THREE.Mesh(new THREE.SphereGeometry(1.012, 40, 24, 48 * D, 84 * D, 62 * D, 48 * D), ffMat); ff.renderOrder = 3; fb.add(ff);
const fogCookie = cookie(fb, .5, -.72, 1.0, .7); fogCookie.rotation.x = 1.35;
function putFog(t, { x = 0, y = 0, z = 0, s = 1, yaw = 0, pitch = 0, face = 'sad', cook = false }) { fog.visible = true; fog.position.set(x, y + s * .06 * Math.sin(t * 2.2), z); fog.scale.setScalar(s); fog.rotation.set(pitch * D, yaw * D, 0, 'YXZ'); fballs.forEach(([m, a, b, c, r], i) => { if (i) m.position.set(a + .05 * Math.sin(t * 1.9 + i * 2), b + .06 * Math.sin(t * 2.3 + i), c); }); ffMat.map = faceTexture(face); fogCookie.visible = cook; }
// puffs: one pool of instances used for the bank, the climbing fog and pops
const NP = 220, puffs = new THREE.InstancedMesh(once('fogball', () => 0), fogMat, NP); puffs.frustumCulled = false; puffs.castShadow = puffs.receiveShadow = true; scene.add(puffs);
let np = 0; const PM = new THREE.Matrix4(); const puff = (x, y, z, s) => { if (np < NP && s > .01) puffs.setMatrixAt(np++, PM.makeScale(s, s * .92, s).setPosition(x, y, z)); };
const RB = (() => { const r = rng(77); return [...Array(120)].map(() => [r(), r(), r(), r()]); })();
function bank(t, zf, k = 1, depth = 18, h = 3.2, half = 9) { for (let i = 0; i < 100; i++) { const [a, b, c, d] = RB[i], z = zf - c * depth; puff((a * 2 - 1) * half + Math.sin(t * 1.1 + i) * .4, (b * h * (.35 + c * .9) + .25 * Math.sin(t * 2 + i * 1.7)) * k, z + .5 * Math.sin(t * 1.4 + i), (1 + d * 1.5) * k); } }
function climb(t, x, z, h, y0 = 0, w = 1) { if (h <= 0) return; for (let i = 0; i < 34; i++) { const q = (i + .5) / 34, a = i * 2.4 + t * 1.2, y = q * h; const rad = (1.25 + .16 * Math.sin(i * 3)) * (y > 4 ? .8 : 1) * w; puff(x + Math.cos(a) * rad, y0 + y + .1 * Math.sin(t * 3 + i), z + Math.sin(a) * rad * .85, .42 + .22 * RB[i][0] + (q < .3 ? .22 : 0)); } }
function tail(t, x, y, z, n = 14) { for (let i = 0; i < n; i++) { const [a, b, c, d] = RB[i + 40], f = (t * .9 + a) % 1; puff(x + (b * 2 - 1) * .75, y - f * 1.0 + .3, z + (c * 2 - 1) * .5 - f * .3, (.55 + .25 * d) * (1 - f * .55)); } }
function pop(t, t0, x, y, z, s = 1) { const a = t - t0; if (a < 0 || a > .9) return; const e = easeOut(a / .9); for (let i = 0; i < 40; i++) { const [p, q, r, d] = RB[i], th = p * TAU; puff(x + Math.cos(th) * (.5 + 3 * e * r) * s, y + (q * 4 - 1.6) * (.5 + e) * s, z + Math.sin(th) * (.5 + 2.4 * e * r) * s, (.8 + d * .7) * s * Math.sin(Math.PI * Math.min(1, .3 + .7 * a / .9))); } }

// ---- light
const doorLight = new THREE.PointLight('#ffb34d', 0, 26, 1.4); doorLight.position.set(8.5, 5, -2.4); scene.add(doorLight);
const cA = new THREE.Color(), cB = new THREE.Color(), mixC = (a, b, k) => cA.set(a).lerp(cB.set(b), k);
function light(n, cx, cz, dusk = 0) {
  scene.background.copy(mixC('#7cc6ff', '#26397e', n)); if (dusk) scene.background.lerp(new THREE.Color('#ffb48a'), dusk);
  stage.sun.color.copy(mixC('#fff2dc', '#b9ccff', n)); if (dusk) stage.sun.color.lerp(new THREE.Color('#ffc08a'), dusk);
  stage.sun.intensity = lerp(1.85, 1.0, n); stage.hemi.intensity = lerp(1.3, .85, n); stage.hemi.color.copy(mixC('#ffffff', '#a9bcff', n)); stage.hemi.groundColor.copy(mixC('#e6cfae', '#44589c', n)); scene.environmentIntensity = lerp(.32, .2, n);
  stage.sun.target.position.set(cx, 0, cz); stage.sun.position.set(cx - 11, 31, cz + 24); if (n > .5) stage.sun.position.x = cx - 16;
  clouds.forEach((c) => { c.visible = n < .5; }); stars.visible = moon.visible = n > .5; fogMat.emissiveIntensity = lerp(.06, .34, n);
  winMat.color.copy(mixC('#a9dcf7', '#3b4f94', n)); warmWin.color.copy(mixC('#a9dcf7', '#ffcf7a', n)); warmWin.emissiveIntensity = n * .9;
}
const C = (t, keys) => { const c = track(t, keys); camera.position.set(c[0], c[1], c[2]); camera.lookAt(c[3], c[4], c[5]); };
let shake = 0;

// ---- shots: [start in T, name, act]
const fly = (t, a, b, A, B, e = smooth) => { const k = e(a, b, t); return A.map((v, i) => lerp(v, B[i], k)); };
const BR = [-1.7, 3], NI = [1.75, 3];           // where Bruno and Nilo meet in the road
function together(t, { climbTo = 0, bF = 'scared', nF = 'focus', fogOpt, legs = false, nArm } = {}) {
  put(bruno, { x: BR[0], z: BR[1], y: legs ? 0 : .7, armR: [64, 14, 6], armL: [30, 40, 40 + 10 * Math.sin(t * 9)], lean: 2 * Math.sin(t * 5), roll: 3 * Math.sin(t * 4), head: [0, 14, 5 * Math.sin(t * 5)], face: bF }); bruno.legL.visible = bruno.legR.visible = legs; if (!legs) tail(t, BR[0], 1.9, BR[1], 20);
  put(niloP, { x: NI[0], z: NI[1], armL: [64, 14, 6], armR: nArm || [10, 14, 20], legL: [0, 8, 4], legR: [0, 8, 4], lean: 1.5 * Math.sin(t * 3), head: [0, -6, 0], face: nF });
  climb(t, NI[0], NI[1], climbTo); if (fogOpt) putFog(t, fogOpt);
}
const SHOTS = [
  [-1, 'hook', (t) => { light(1, 0, -4); setLamps(() => .9); const g = 2.72;
    if (t < g) put(kids[0], { ...mx(POSES.stand(t), POSES.panic(t), smooth(1.1, 1.5, t)), z: -2, face: t < 1.1 ? 'worry' : 'scared' }); pop(t, g - .06, 0, 2.6, -2, 1.15);
    putFog(t, { z: lerp(-14, -9.5, smooth(0, 2.6, t)), y: 8.6, s: 4.2, pitch: 14, face: t > 1.2 && t < 2.5 ? 'madcall' : 'mad' }); bank(t, lerp(-13, -7, smooth(0, 2.6, t)));
    C(t, [[0, [1.6, 3.4, 12.5, 0, 5.4, -4]], [2.6, [.6, 3, 9.6, 0, 5.2, -4]], [3.6, [.4, 3.2, 10, 0, 5.2, -4]]]); shake = .1 * wobble(t - g, 40, 6); }],
  [3.46, 'hush', (t) => { light(0, 0, 0); setLamps(() => 0);
    put(kids[1], { x: -2.7, z: 1, yaw: 8, ...mx(POSES.stand(t), { ...HUSH, head: [0, 14 * Math.sin(t * 5), 0] }, back((t - 3.7) / .25)) }); put(mom2, { x: 0, z: -1.6, ...mx(POSES.stand(t), { ...HUSH, head: [0, -14 * Math.sin(t * 5), 0] }, back((t - 3.95) / .25)) }); put(kids[3], { x: 2.7, z: 1, yaw: -8, ...mx(POSES.stand(t), { ...HUSH, head: [0, 14 * Math.sin(t * 5 + 1), 0] }, back((t - 4.2) / .25)) });
    C(t, [[3.4, [0, 5, 15.5, 0, 3.0, 0]], [6, [0, 4.6, 13, 0, 2.8, 0]]]); }],
  [5.95, 'mom', (t) => { light(0, -6, 0); setLamps(() => 0); HS.l1.open(1);
    const y = smooth(6.9, 7.1, t); put(mom, { x: -7.6, z: 2.4, yaw: 62, ...mx(POSES.stand(t), { armL: [140, -14, 60], armR: [140, -14, 60], lean: 8, head: [-8 + 3 * Math.sin(t * 20), 0, 0], face: 'yell2' }, y), }); put(mom2, { x: -7.9, z: 6.6, yaw: 78, ...mx(POSES.stand(t, 2), { ...POSES.point(t), face: 'yell' }, y) });
    C(t, [[5.9, [6.4, 5.2, 9, -8, 3.6, 4.4]], [8, [4.6, 4.8, 8.4, -8, 3.6, 4.4]]]); }],
  [8.0, 'ten', (t) => { light(0, 0, -2); setLamps(() => 0);
    kids.forEach((K, i) => { const row = Math.floor(i / 3.34), col = i - Math.round(row * 3.34); put(K, { ...POSES.run(t * 17 + i * 1.9), x: [-2.6, 0, 2.6, 4][col] * (1 + .04 * row) + (row % 2 ? .8 : -.3), z: -13 - row * 4.2 + (t - 8) * 8.6, face: i % 2 ? 'happy' : 'yell' }); });
    C(t, [[7.9, [0, 9, 13.5, 0, 3.4, -5]], [10.2, [0, 8.4, 15.5, 0, 3.2, -3]]]); }],
  [10.05, 'arrive', (t) => { light(0, 6, 2); setLamps(() => 0); dish.visible = false; const k = clamp((t - 10.1) / 1.7), at = smooth(11.7, 12.1, t);
    put(nilo, { x: 6, z: lerp(-9, -.4, k), yaw: lerp(0, -78, at), ...mx(walk(t * 13), { armL: [165 + 14 * Math.sin(t * 14), 14, 20], armR: [0, 6, 8], face: 'happy' }, at), ...(at < .5 ? { face: 'grin' } : {}) });
    C(t, [[10, [-9.5, 5, -2, 9, 4.2, -1.2]], [12.2, [-7.6, 4.8, 1.8, 9, 4.0, 1.4]], [12.9, [-6.4, 4.6, 2.4, 9, 3.9, 2.2]], [13.4, [-1.6, 4.1, 3.4, 8, 3.4, 3.5]], [14.4, [-1.2, 4.1, 3.5, 8, 3.4, 3.55]]]); }],
  [14.45, 'carry', (t) => { light(0, 6, 4); setLamps(() => 0); const z = lerp(15, -8, (t - 14.4) / 2.6);
    put(nilo, { ...walk(t * 15, .7), ...CARRY, x: 6, z, yaw: 180 + 24, face: 'happy', head: [0, 14, 0], lean: 2 });
    C(t, [[14.4, [-3.2, 4.8, 5.5, 6, 3.4, 13]], [17, [-3.2, 4.8, -17, 6, 3.2, -9.5]]]); }],
  [16.95, 'closed', (t) => { light(0, 8, 11); setLamps(() => 0); const c = clamp((t - 17.72) / .13), turn = smooth(18.25, 18.65, t); HS.neigh.open(.95 * (1 - c * c));
    if (c < 1) put(mom, { x: 11.3, z: 11.6, y: .3, yaw: -90, ...POSES.stand(t), face: 'mad' });
    put(nilo, { x: 6.5, z: lerp(13.6, 11.8, turn), yaw: lerp(110, 262, turn), ...CARRY, ...(turn > .5 ? { face: 'sad', head: [14, 0, 0], lean: 5 } : { face: 'happy' }), roll: 5 * wobble(t - 17.86, 20, 5) });
    C(t, [[16.9, [-6.2, 5, 9, 9, 4.0, 12]], [18.2, [-5.8, 5, 9.4, 9, 4.0, 12]], [20, [-3.4, 4.2, 11, 8, 3.2, 11.7]]]); shake = .22 * wobble(t - 17.85, 46, 7); }],
  [20.12, 'bruno', (t) => { light(0, 6, -14); setLamps(() => 0); bucket.visible = brush.visible = false;
    put(bruno, { x: 5, z: -14.6, yaw: -90, y: .18, armL: [-12, 44, 92], armR: [-12, 44, 92], legL: [0, 9, 0], legR: [0, 9, 0], lean: -5, head: [-6, lerp(20, 0, back((t - 20.3) / .4)), 4 * Math.sin(t * 2)], face: t > 22 ? 'proud' : 'smirk' });
    C(t, [[20.1, [-7.4, 1.8, -13.2, 7, 4.8, -14.8]], [23.1, [-4.4, 1.9, -14, 7, 4.6, -14.7]]]); }],
  [23.12, 'warn', (t) => { light(0, 0, 4); setLamps(() => 0); bucket.visible = brush.visible = false; const s = smooth(25.1, 25.35, t);
    put(bruno, { x: -2.4, z: 3.4, yaw: 56, ...mx({ armR: [92 + 4 * Math.sin(t * 9), 6, 2], armL: [0, 30, 70], face: 'mad' }, { armL: [150, 30, 30 + 14 * Math.sin(t * 12)], armR: [150, 30, 30 - 14 * Math.sin(t * 12)], lean: 10 }, s), face: s > .5 ? 'yell2' : (Math.sin(t * 16) > 0 ? 'go' : 'mad') });
    [[2, 1.2], [6, 3], [7, 1.9]].forEach(([i, x], j) => put(kids[i], { x: [1.2, 3.2, 1.9][j], z: [1.2, 3, -1.4][j], yaw: [-40, -50, -30][j], ...mx(POSES.stand(t, j), POSES.panic(t, j), smooth(25.3 + j * .1, 25.6 + j * .1, t)), ...(t < 25.3 ? { face: 'worry' } : {}) }));
    dish.visible = true; put(nilo, { x: 6, z: -11, yaw: -20, ...CARRY, head: [12, 0, 0], face: 'sad' });
    C(t, [[23, [.4, 5.2, 18.6, .6, 3.3, 0]], [26.6, [.4, 4.8, 16.8, .6, 3.2, 0]]]); }],
  [26.65, 'bench', (t) => { light(0, 0, -32, .28); setLamps(() => 0); const w = clamp(Math.sin((t - 27.4) * 2.2)) * (t > 27.4 && t < 28.8 ? 1 : 0);
    put(nilo, { ...POSES.sit(t), y: .25, z: -31.9, ...CARRY, head: [12, 10 * Math.sin(t * 1.4), 0], lean: 6, face: 'sad' }); nilo.pack = 0;
    putFog(t, { x: 0, y: 21, z: -80, s: 4.4, pitch: 8, face: 'sad' });
    C(t, [[26.6, [1.6, 4.2, -21, 0, 4.4, -32]], [31, [0, 4.2, -18.4, 0, 5.2, -32]]]); }],
  [31.05, 'hill', (t) => { light(0, 0, -45, .5); setLamps(() => 0); put(nilo, { ...POSES.sit(t), y: .25, z: -31.9, ...CARRY, head: [12, 0, 0], face: 'sad' });
    putFog(t, { x: 0, y: 21, z: -80, s: 4.4, pitch: 6, yaw: 8 * Math.sin(t * .9), face: t > 33.9 ? 'frown' : 'sad' });
    C(t, [[31, [0, 5, -18.4, 0, 6.4, -32]], [32.2, [0, 9, -26, 0, 16, -70]], [33.4, [0, 20, -56, 0, 20, -80]], [35.4, [0, 20.6, -60, 0, 19.6, -80]]]); }],
  [35.25, 'creep', (t) => { light(1, 2, 0); setLamps(() => 1); const z = lerp(-8, 1.5, (t - 35.2) / 3.9), s = Math.sin(t * 5);
    put(bruno, { x: 5.6, z, y: .18, yaw: -12, ...mx(POSES.crouch(), walk(t * 5, .7), .55), armL: [28, 22, 30], armR: [60 + 10 * s, 8, 80], lean: 22, head: [-18, 26 * Math.sin(t * 2.4), 0], face: t > 37 ? 'smirk' : 'sideeye' });
    C(t, [[35.2, [1.4, 5, 7, 5.6, 3.2, -6]], [39.2, [1, 4.4, 12.5, 5.4, 3.2, 2]]]); }],
  [39.15, 'paint', (t) => { light(1, 4, 3); setLamps(() => 1); setPlate(t < 41.45 ? 0 : t < 41.85 ? 1 : t < 42.5 ? 2 : t < 42.85 ? 3 : 4); const on = t > 41.2 && t < 43.2, q = on ? Math.sin(t * 24) : 0;
    put(bruno, { x: 5.6, z: .5, y: .18, yaw: 42, armR: [92 + 13 * q, -8, 14], armL: [10, 14, 20], lean: 6, head: [0, 6, 2 * q], face: 'smirk' }); for (const [g, v] of [[bucket, 1], [brush, 1]]) g.visible = !!v;
    C(t, [[39.1, [-7, 5, 1.6, 8, 3.8, 2.1]], [41.3, [-5.6, 4.8, 2, 8, 3.6, 2.3]], [43.6, [-4.8, 4.7, 2.2, 8, 3.5, 2.4]]]); }],
  [43.55, 'froze', (t) => { light(1, 4, 3); setLamps(() => 1); setPlate(4); brush.visible = false; const k = back((t - 43.9) / .2);
    put(bruno, { x: 4.6, z: 2, y: .18, yaw: -90, armL: [20, 60 * k, 20], armR: [20, 60 * k, 20], sq: 1 + .06 * wobble(t - 43.95, 30, 6), head: [-4, Math.sin(t * 40) * 1.5 * k, 0], face: k > .5 ? 'shock' : 'proud' });
    C(t, [[43.5, [-4.4, 4.6, 2, 5, 4, 2]], [43.95, [-3, 4.5, 2, 5, 4, 2]], [45, [-1.8, 4.5, 2, 5, 4.05, 2]]]); }],
  [45.0, 'name', (t) => { light(1, 4, 3); setLamps(() => 1); setPlate(4); brush.visible = false; plate.material.emissiveIntensity = .12 + .35 * smooth(45.3, 46, t);
    put(bruno, { x: 6, z: -.9, y: .18, yaw: 34, ...POSES.stand(t), armL: [128, -26, 104], armR: [128, -26, 104], face: 'scared', head: [0, 8, 2 * Math.sin(t * 24)] });
    C(t, [[45, [-5.2, 4.8, 2.2, 8, 3.6, 2.4]], [46.4, [-2.2, 4.4, 3.5, 8, 3.4, 3.55]], [48.2, [-.4, 4.2, 3.6, 8, 3.4, 3.6]]]); }],
  [48.2, 'lamps', (t) => { light(1, 0, -6); const n = lamps.length / 2; setLamps((i) => { const o = 48.5 + Math.floor(i / 2) * .4; return t < o ? 1 : t < o + .16 ? (Math.sin(t * 90) > 0 ? .8 : .1) : 0; }); setPlate(4); bucket.visible = brush.visible = false;
    put(bruno, { x: 0, z: 3, yaw: 180, ...POSES.stand(t), armL: [10, 26, 30], armR: [10, 26, 30], lean: -4, head: [0, 12 * Math.sin(t * 3), 0] });
    C(t, [[48.2, [1.4, 6.4, 17, 0, 4.8, -8]], [51.2, [.8, 6, 14.6, 0, 5, -8]]]); }],
  [51.15, 'roll', (t) => { light(1, 0, -10); setLamps(() => 0); setPlate(4); const k = smooth(51.1, 53.3, t), z = lerp(-60, -9, k);
    putFog(t, { z: z - 3, y: lerp(18, 9, k), s: 6, pitch: 8, face: 'mad' }); bank(t, z + 2, 1.15, 26, 5, 11);
    C(t, [[51.1, [0, 7, 14, 0, 8, -20]], [53.3, [0, 4.6, 15.5, 0, 6.6, -8]]]); shake = .04 * Math.sin(t * 50) * k; }],
  [53.3, 'read', (t) => { light(1, 4, 2); setLamps(() => 0); setPlate(4); plate.material.emissiveIntensity = .4;
    putFog(t, { x: 7.6, z: lerp(-6, -2.9, smooth(53.2, 54, t)), y: 7.2, s: 3.1, yaw: -52, pitch: 14, face: 'mad' }); bank(t, -1.2, .7, 9, 2, 9);
    C(t, [[53.2, [-11, 5, 1.4, 8, 4.9, .7]], [54.7, [-9.6, 4.9, 1.4, 8, 4.8, .8]]]); }],
  [54.75, 'call', (t) => { light(1, 0, -8); setLamps(() => 0); const o = t > 54.95 && t < 55.75;
    putFog(t, { z: -8, y: 7, s: 5 * (1 + (o ? .05 * Math.sin((t - 54.95) * 20) : 0)), pitch: 4, face: o ? 'madcall' : 'mad' }); bank(t, -5, 1, 14, 3, 9);
    C(t, [[54.7, [0, 5, 7, 0, 6, -8]], [56.6, [0, 5, 4.6, 0, 6.2, -8]]]); shake = o ? .08 * Math.sin(t * 60) : 0; }],
  [56.6, 'run', (t) => { light(1, 0, 2); setLamps(() => 0); const z = -4 + (t - 56.6) * 3.2, f = smooth(57.9, 58.5, t), l = t > 59.55; bucket.visible = brush.visible = false;
    if (!l) put(bruno, { ...POSES.run(t * 19), z, y: f * .4, face: 'scared' }); else put(bruno, { ...POSES.panic(t), z, y: 1.1 + .2 * Math.sin(t * 6), air: true, lean: 10 }); bruno.legL.visible = bruno.legR.visible = !l;
    if (f > 0 && !l) climb(t, 0, z, 1.25 * f, 0, .9); if (l) { tail(t, 0, 2.9, z, 34); pop(t, 59.5, 0, 1.6, z, .55); }
    putFog(t, { z: z - 11, y: 8.4, s: 4.4, pitch: 14, face: 'mad' }); bank(t, z - 7, 1, 16, 3, 9);
    C(t, [[56.6, [1, 3.4, 9, 0, 4.4, -6]], [58, [.8, 3.4, 11.4, 0, 3.6, 0]], [60.4, [.4, 4.6, 18, 0, 4.0, 6]]]); }],
  [60.35, 'bang', (t) => { light(1, 8, -15); setLamps(() => 0); bucket.visible = brush.visible = false; const q = Math.sin((t - 60.5) * 17);
    const hit = t < 61.95 || (t > 62.3 && t < 63.1); put(bruno, { x: 8.2, z: -16.4, y: 1.0 + .12 * Math.sin(t * 5), air: true, yaw: t > 62.55 ? lerp(90, 250, smooth(62.55, 62.95, t)) : 90, ...(t > 62.7 ? { ...POSES.panic(t), face: 'scared' } : { armL: [120 + (hit ? 26 * q : 0), 4, 24], armR: [120 - (hit ? 26 * q : 0), 4, 24], lean: 8 }) }); bruno.legL.visible = bruno.legR.visible = false; tail(t, 8.2, 2.7, -16.4, 30);
    HS.mayor.hinge.rotation.y = -.02 * Math.max(0, q) * (t < 61.95 ? 1 : 0);
    C(t, [[60.3, [-6, 5.6, -13.6, 10, 4.9, -16]], [63.9, [-3.6, 5, -14.6, 10, 4.7, -16.3]]]); shake = t < 61.95 ? .04 * q : 0; }],
  [63.9, 'open', (t) => { light(1, 8, -1); setLamps(() => 0); setPlate(4); const k = back((t - 64.65) / .5); HS.nilo.open(clamp(k, 0, 1.05)); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 34 * clamp(k); gift.visible = false;
    if (t > 64.7) put(niloP, { x: 10.6, z: -2.2, y: .3, yaw: -90, ...POSES.stand(t), armR: [20, 24, 30], face: 'wow' });
    C(t, [[63.8, [-6, 5, -1, 11, 4.6, -1.6]], [65.7, [-3, 4.6, -1.6, 11, 4.2, -2]]]); }],
  [65.65, 'grab', (t) => { light(1, 1, 2); setLamps(() => 0); HS.nilo.open(1); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 30; bucket.visible = brush.visible = gift.visible = false; const k = clamp((t - 65.7) / 2.0), g = smooth(67.65, 67.95, t);
    together(t, { nF: 'go', fogOpt: { z: -7.5, y: 9.4, s: 4.2, pitch: 16, face: 'mad' } }); bank(t, -3.4, 1, 14, 3, 10);
    if (g < 1) put(niloP, { ...mx({ ...POSES.run(t * 18), yaw: -62, face: 'go' }, { armL: [64, 14, 6], yaw: 0, face: 'go' }, g), x: lerp(9.5, NI[0], k), z: lerp(-1.6, NI[1], k) });
    C(t, [[65.6, [2, 5, 16.5, 2.2, 4.2, 0]], [67.7, [.2, 4.6, 14.4, .2, 4.2, 0]], [69.2, [0, 4.4, 12.8, 0, 4.0, 1]]]); shake = .1 * wobble(t - 67.95, 40, 7); }],
  [69.2, 'climb', (t) => { light(1, 1, 2); setLamps(() => 0); bucket.visible = brush.visible = gift.visible = false; HS.nilo.open(1); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 26;
    together(t, { climbTo: track(t, [[69.3, 0], [70.6, 1.9], [71.6, 3.5], [72, 3.7]]), nF: t > 71.4 ? 'wince' : t > 70 ? 'worry' : 'focus', fogOpt: { z: -6.5, y: 9.6, s: 4.2, pitch: 18, face: 'mad' } }); bank(t, -2.6, 1, 14, 3, 10);
    C(t, [[69.2, [.6, 2.6, 14.4, .3, 2.6, 2]], [72.6, [.6, 5, 13.2, .4, 4.2, 2]]]); }],
  [72.6, 'cannot', (t) => { light(1, 1, 2); setLamps(() => 0); bucket.visible = brush.visible = gift.visible = false; HS.nilo.open(1); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 26;
    together(t, { climbTo: 3.7, nF: t > 74 ? 'focus' : 'wince', bF: 'worry', fogOpt: { x: .4 * Math.sin(t * 2), z: -4.6, y: 9.6, s: 3.9, pitch: 18, yaw: 8 * Math.sin(t * 2.6), face: t < 73.1 ? 'mad' : t < 73.95 ? 'madcall' : 'shock' } }); bank(t, -2.6, 1, 14, 3, 10);
    C(t, [[72.6, [.4, 4.4, 14, .3, 5.4, 0]], [76.4, [.2, 4.4, 12.6, .2, 5.4, 0]]]); }],
  [76.3, 'close', (t) => { light(1, 0, 0); setLamps(() => 0); putFog(t, { z: -4, y: 6.4, s: 3.6, face: t < 77.9 ? 'frown' : 'sad', yaw: -6 }); bank(t, -5.5, 1, 10, 2.4, 9);
    C(t, [[76.3, [.8, 5.4, 9.5, 0, 5.6, -4]], [79.2, [.2, 5.5, 6.6, 0, 5.6, -4]]]); }],
  [79.15, 'fogbench', (t) => { light(.0, 0, -32, .55); setLamps(() => 0); putFog(t, { z: -31.5, y: 3.0, s: 1.35, face: 'sad', pitch: 8, yaw: 6 * Math.sin(t) });
    C(t, [[79.1, [1.2, 4.2, -21.5, 0, 4, -32]], [81.5, [.2, 4.2, -20, 0, 4.2, -32]]]); }],
  [81.45, 'cookie', (t) => { light(1, 0, 2); setLamps(() => 0); bucket.visible = brush.visible = false; HS.nilo.open(1); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 26; const k = back((t - 82.2) / .5);
    put(niloP, { x: -2.2, z: 3, yaw: 66, ...mx({ armR: [10, 10, 20] }, { armR: [112, 0, 6] }, k), armL: [4, 12, 14], head: [-12, 0, 0], face: t > 84.7 && t < 85.6 ? (Math.sin(t * 20) > 0 ? 'grin' : 'happy') : 'soft' }); climb(t, -2.2, 3, 1.5);
    putFog(t, { x: 2.9, z: .4, y: 5.4, s: 2.5, yaw: -46, pitch: 10, face: t > 84.9 ? 'wow' : 'sad' }); bank(t, -3.5, .8, 12, 2.4, 10);
    C(t, [[81.4, [0, 4.8, 18.2, .3, 4.0, 1]], [85.8, [.2, 4.6, 16.4, .4, 4.0, 1]]]); }],
  [85.85, 'stopped', (t) => { light(1, 0, 0); setLamps(() => 0); putFog(86, { z: -4, y: 6.4, s: 3.6, face: 'wow' }); bank(86, -5.5, 1, 10, 2.4, 9);
    C(t, [[85.8, [0, 5.4, 5.6, 0, 5.9, -4]], [87.4, [0, 5.6, 4.2, 0, 5.9, -4]]]); }],
  [87.4, 'shrink', (t) => { light(1, 1, 2); bucket.visible = brush.visible = gift.visible = false; HS.nilo.open(1); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 26; setLamps((i) => smooth(89.2 + (11 - i) * .06, 89.4 + (11 - i) * .06, t));
    const free = t > 88.35, a = t - 88.35, s = track(t, [[89, 3.6], [90, .95], [90.3, 1]]), y = track(t, [[89, 8.4], [90, 2.0], [90.4, 1.7]]);
    put(niloP, { x: 3.0, z: 2, yaw: -10, ...POSES.stand(t), head: [-10 * (1 - smooth(89, 90, t)), -16, 0], face: t > 89 ? 'wow' : 'soft' });
    if (!free) { put(bruno, { x: -3.0, z: 2, y: 1, ...POSES.panic(t) }); bruno.legL.visible = bruno.legR.visible = false; tail(t, -3, 2.4, 2, 24); } else { const f = Math.max(0, 1 - 16 * a * a); put(bruno, { x: -3.0, z: 2, y: f, yaw: 12, ...(a < .3 ? POSES.land() : mx(POSES.land(), { ...POSES.stand(t), head: [0, 18, 0] }, smooth(.35, .7, a))), face: a < .4 ? 'wince' : 'shock' }); pop(t, 88.3, -3, 1.5, 2, .6); }
    putFog(t, { z: lerp(-6, .6, smooth(89, 90, t)), y, s, pitch: lerp(14, 0, smooth(89, 90, t)), face: t > 89.9 ? 'soft' : 'wow' }); bank(t, -3, 1 - smooth(88.6, 89.8, t), 12, 2.6, 10);
    C(t, [[87.4, [0, 4.8, 16, 0, 5.0, 0]], [89, [0, 4.6, 15.4, 0, 4.6, 0]], [90.7, [0, 4, 13, 0, 3.1, 0]]]); }],
  [90.65, 'name2', (t) => { light(1, 0, 2); setLamps(() => 1); bucket.visible = brush.visible = gift.visible = false; HS.nilo.open(1); HS.nilo.room.material.color.set(1.5, 1.05, .5); doorLight.intensity = 26; const h = smooth(92.9, 93.5, t);
    putFog(t, { z: 2.6, y: 1.75, s: 1.05, cook: true, face: t < 91.1 ? 'soft' : t < 92.9 ? (Math.sin(t * 17) > 0 ? 'soft' : 'sad') : 'blink' });
    put(niloP, { x: 2.75, z: 1.2, yaw: -34, ...POSES.stand(t), armR: [30, -4, 30], armL: [40, 6, 30], head: [12, 0, 0], face: h > .5 ? 'happy' : 'soft' }); put(bruno, { x: -2.75, z: 1.2, yaw: 34, ...POSES.stand(t, 2), armR: [-10, 8, 100], armL: [6, 8, 10], head: [12, 0, 4], face: h > .5 ? 'smile' : 'awkward' });
    C(t, [[90.6, [0, 4.2, 15.4, 0, 2.5, 1]], [93.6, [0, 3.7, 13.4, 0, 2.3, 1.2]], [95, [0, 3.9, 13.9, 0, 2.5, 1.2]]]); }],
];
// ---- captions, at most three words
const caps = (SPEC.caps || []).map(([text, a, b, big]) => [a, b, caption(text, { t0: a, t1: b, y: 1270, size: Math.min(big ? 150 : 112, 930 / (text.length * .70)), hit: 1.18 })]);
const qm = [0, 1, 2].map((i) => caption('?', { t0: 74.0 + i * .2, t1: 76.25, x: [330, 760, 545][i], y: [330, 300, 215][i], size: [170, 200, 150][i], tilt: [-10, 9, 0][i] }));

function renderAt(t0) {
  const t = toT(t0); np = 0; shake = 0; everyone.forEach((K) => { K.root.visible = false; K.legL.visible = K.legR.visible = true; }); fog.visible = false; dish.visible = bucket.visible = brush.visible = gift.visible = true; doorLight.intensity = 0; setPlate(0); plate.material.emissiveIntensity = .12;
  for (const k in HS) { HS[k].open(0); HS[k].room.material.color.set('#3a2a22'); }
  let s = SHOTS[0]; for (const q of SHOTS) if (t >= q[0]) s = q; const side = ['mom', 'arrive', 'carry', 'closed', 'bruno', 'paint', 'froze', 'name', 'read', 'bang', 'open'].includes(s[1]); lamps.forEach((l) => { l.g.visible = !side && !(s[1] === 'creep' && l.s > 0 && l.z >= 0); }); s[2](t);
  puffs.count = np; puffs.instanceMatrix.needsUpdate = true;
  camera.position.x += .05 * Math.sin(t0 * 1.3) + shake * .5; camera.position.y += .04 * Math.sin(t0 * 1.7) + shake; camera.updateMatrixWorld();
  stage.render(); caps.forEach(([, , f]) => f(t)); qm.forEach((f) => f(t));
}
window.addEventListener('hf-seek', (e) => renderAt(e.detail.time));
window.__shots = SHOTS.map((s) => [s[0], s[1]]);
renderAt(0);
window.__ready = true;
</script>
</div>
</body></html>
