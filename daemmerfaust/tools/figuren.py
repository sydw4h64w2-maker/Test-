# Modelliert die zwei Anime-Kämpfer (Körper, Kleidung, Fäuste, Kopf, Haare) aus Abstandsfunktionen
# und schreibt sie mit Knochengewichten nach figuren.bin / figuren.json
import numpy as np, json, sys
from skimage.measure import marching_cubes
from concurrent.futures import ProcessPoolExecutor
ZIEL = sys.argv[1] if len(sys.argv) > 1 else '.'
V = lambda *a: np.array(a, float)

# ---------- Abstandsfunktionen ----------
def kapsel(p, a, b, r1, r2=None):
    r2 = r1 if r2 is None else r2; a, b = V(*a), V(*b); ab = b - a
    h = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - h[..., None] * ab, axis=-1) - (r1 + (r2 - r1) * h)
def ell(p, c, r):
    q = (p - V(*c)) / V(*r); k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / V(*r), axis=-1)
    return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -min(r))
def kasten(p, c, h, r=.0):
    q = np.abs(p - V(*c)) - V(*h) + r
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
def verein(k, *d):
    x = d[0]
    for y in d[1:]:
        h = np.clip(.5 + .5 * (y - x) / k, 0, 1) if k > 0 else (y < x) * 1.
        x = y + (x - y) * h - k * h * (1 - h)
    return x
def minus(a, b, k=.004):
    h = np.clip(.5 - .5 * (a + b) / k, 0, 1); return a + (-b - a) * h + k * h * (1 - h)
def schnitt(a, b, k=.004): return -verein(k, -a, -b)
def gluehkurve(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def spiegel(p): return np.concatenate([np.abs(p[..., :1]), p[..., 1:]], -1)

# ---------- Körper ----------
SCH, ELL, HGL = V(.185, 1.44, -.01), V(.475, 1.44, -.01), V(.73, 1.44, -.01)
def rumpf(p, d=0):
    s = spiegel(p)
    x = verein(.05, ell(p, (0, 1.32, -.005), (.155, .16, .098)), ell(p, (0, 1.12, 0), (.118, .15, .083)), ell(p, (0, .97, -.005), (.142, .10, .098)))
    x = verein(.035, x, ell(s, (.075, 1.36, .058), (.075, .06, .042)), ell(s, (.10, 1.40, -.05), (.09, .09, .045)))
    return verein(.03, x, kapsel(s, (.02, 1.47, -.02), (.17, 1.44, -.012), .042, .055)) - d
def arm(p, d=0, dick=1.):
    s = spiegel(p)
    x = verein(.03, ell(s, (.20, 1.437, -.01), (.072, .062, .062)), kapsel(s, SCH, ELL, .048 * dick, .039 * dick))
    x = verein(.025, x, ell(s, (.335, 1.452, -.004), (.085, .040 * dick, .042 * dick)), ell(s, (.33, 1.42, -.018), (.09, .036, .040)))
    return verein(.02, x, kapsel(s, ELL, HGL, .040 * dick, .027 * dick), ell(s, (.545, 1.442, -.008), (.085, .043 * dick, .045 * dick))) - d
def hals(p): return verein(.02, kapsel(p, (0, 1.44, -.022), (0, 1.60, .002), .050, .046), ell(spiegel(p), (.05, 1.475, -.02), (.06, .03, .03)))

def faust(p, g=1.12):
    s = spiegel(p); q = (s - HGL) / g; d = []
    d.append(kasten(q, (.045, .004, 0), (.045, .022, .042), .018))
    for i, z in enumerate((-.034, -.0115, .0115, .034)):
        l = (0, .004, .004, -.002)[i]; r = .0135
        d.append(verein(.004, kapsel(q, (.060, .012, z), (.088 + l, .012, z), r), kapsel(q, (.088 + l, .012, z), (.090 + l, -.022, z), r), kapsel(q, (.090 + l, -.022, z), (.052, -.030, z), r * .95)))
    x = verein(.0045, *d)
    x = verein(.007, x, verein(.004, kapsel(q, (.018, -.004, .040), (.052, -.026, .052), .0145, .0135), kapsel(q, (.052, -.026, .052), (.082, -.040, .020), .0135, .011)))
    return verein(.012, x, kapsel(q, (-.03, 0, 0), (.02, 0, 0), .027, .030)) * g
def hand(p, g=1.08):
    s = spiegel(p); q = (s - HGL) / g; d = [kasten(q, (.045, 0, 0), (.045, .015, .040), .013)]
    for i, z in enumerate((-.033, -.011, .011, .033)):
        L = (.060, .074, .080, .072)[i]; r = .0105; w = (i - 1.5) * .08
        d.append(verein(.003, kapsel(q, (.080, 0, z), (.08 + L * .5, -.004, z + w * L * .5), r), kapsel(q, (.08 + L * .5, -.004, z + w * L * .5), (.08 + L, -.018, z + w * L), r, r * .8)))
    x = verein(.007, *d)
    x = verein(.010, x, kapsel(q, (.018, -.006, .034), (.055, -.014, .070), .014, .012), kapsel(q, (.055, -.014, .070), (.088, -.018, .080), .012, .0095))
    return verein(.012, x, kapsel(q, (-.03, 0, 0), (.02, 0, 0), .026, .026)) * g

# ---------- Kopf: Anime-Gesicht mit spitzem Kinn ----------
def kopf(p, schmal=1.):
    s = spiegel(p)
    x = verein(.03, ell(p, (0, 1.695, -.012), (.084, .088, .100)), ell(p, (0, 1.662, .012), (.076 * schmal, .072, .080)))
    kiefer = verein(.022, kapsel(s, (.044 * schmal, 1.628, .026), (.007, 1.566, .066), .0255, .0105), kapsel(p, (0, 1.63, .045), (0, 1.568, .069), .038, .0115))
    x = verein(.022, x, kiefer)
    x = minus(x, ell(s, (.040, 1.655, .118), (.030, .017, .026)), .018)                      # Augenhöhlen
    nase = kapsel(p, (0, 1.650, .081), (0, 1.622, .1005), .0045, .0058)
    x = verein(.011, x, nase)
    ohr = minus(ell(s, (.086, 1.645, -.008), (.013, .030, .020)), ell(s, (.099, 1.648, -.002), (.008, .018, .010)), .006)
    return verein(.006, x, ohr)

# ---------- Kleidung ----------
def weste(p):
    s = spiegel(p); x = verein(.03, rumpf(p, .020), kapsel(s, (.10, 1.47, -.012), (.222, 1.452, -.012), .066, .073))
    x = verein(.02, x, ell(p, (0, .965, 0), (.170, .09, .125)))
    x = np.maximum(x, .985 - p[..., 1]); x = np.maximum(x, s[..., 0] - .243)
    offen = .030 + .060 * gluehkurve(1.05, 1.44, p[..., 1]) + .05 * gluehkurve(1.05, .9, p[..., 1])
    x = minus(x, np.maximum(s[..., 0] - offen, -(p[..., 2] - .02)), .008)
    x = minus(x, kapsel(p, (0, 1.40, .03), (0, 1.75, .02), .066, .085), .01)
    kr = np.abs(kapsel(p, (0, 1.47, -.020), (0, 1.60, -.035), .082, .098)) - .0105
    kr = np.maximum(np.maximum(kr, p[..., 1] - 1.575 + .35 * (p[..., 2] + .02)), 1.45 - p[..., 1]); kr = minus(kr, np.maximum(s[..., 0] - .055, -(p[..., 2] - .01)), .002)
    return verein(.003, x, kr)
def bein(p, r, weit=0, unten=.20):
    s = spiegel(p); x = verein(.03, kapsel(s, (.088, .93, -.002), (.10, .53, .004), .088 + weit * .3, .060 + weit * .7), kapsel(s, (.10, .53, .004), (.102, unten, -.012), .060 + weit * .7, .050 + weit))
    x = verein(.025, x, ell(s, (.102, .37, -.028), (.052 + weit, .12, .055 + weit)), ell(s, (.09, .75, .02), (.085 + weit * .4, .17, .085 + weit * .4)))
    x = np.maximum(x, unten - p[..., 1])
    return verein(.03, x, ell(p, (0, .965, -.004), (.150, .095, .108)), ell(s, (.065, .93, -.052), (.08, .08, .062))) - r
def stiefel(p, hoch=.30, r=0):
    s = spiegel(p); sch = verein(.02, kapsel(s, (.102, hoch - .045, -.018), (.102, .10, -.016), .062, .047), kapsel(s, (.102, .052, -.040), (.106, .044, .115), .046, .040), kapsel(s, (.106, .044, .07), (.108, .038, .165), .046, .032)) - r
    sch = np.maximum(sch, p[..., 1] - hoch); x = np.maximum(sch, .012 - p[..., 1])
    bund = np.maximum(np.abs(p[..., 1] - hoch + .015) - .014, np.abs(kapsel(s, (.102, hoch - .1, -.018), (.102, hoch + .1, -.018), .062)) - .010)
    return verein(.004, x, bund)
def guertel(p, y=1.005, d=.032):
    x = np.maximum(rumpf(p, d), np.abs(p[..., 1] - y - .03 * p[..., 2]) - .030)
    return verein(.006, x, kasten(p, (.045, y, .132), (.030, .026, .016), .014))
def mantel(p):
    s = spiegel(p); x = verein(.03, rumpf(p, .024), kapsel(s, (.08, 1.47, -.012), (.20, 1.455, -.012), .068, .072))
    x = np.maximum(x, .985 - p[..., 1])
    offen = .012 + .050 * gluehkurve(1.16, 1.46, p[..., 1])
    x = minus(x, np.maximum(s[..., 0] - offen, -(p[..., 2] - .02)), .008); x = minus(x, kapsel(p, (0, 1.42, .03), (0, 1.75, .02), .062, .085), .01)
    a = verein(.03, kapsel(s, (.18, 1.445, -.01), ELL, .071, .057), kapsel(s, ELL, (.69, 1.44, -.01), .057, .068)); a = np.maximum(a, s[..., 0] - .695)
    a = minus(a, kapsel(s, (.66, 1.44, -.01), (.76, 1.44, -.01), .050), .004)
    kr = np.abs(kapsel(p, (0, 1.47, -.022), (0, 1.66, -.050), .086, .118)) - .0105
    kr = np.maximum(np.maximum(kr, p[..., 1] - 1.625 + .55 * (p[..., 2] + .02)), 1.45 - p[..., 1]); kr = minus(kr, np.maximum(s[..., 0] - .062, -(p[..., 2] - .01)), .008)
    return verein(.008, verein(.035, x, a), kr)
def binden(p):
    s = spiegel(p); t = s[..., 0]; rille = .0028 * np.abs(np.sin((t * 1. + .16 * (p[..., 1] - 1.44) + .10 * p[..., 2]) * np.pi / .030)) ** .5
    x = np.maximum(arm(p, .007), .535 - t); x = np.maximum(x, t - .745)
    return x - rille

# ---------- Netz, Gewichte ----------
K = {n: i for i, n in enumerate('hueft wirbel brust hals kopf armL unterL handL armR unterR handR beinL schienL fussL beinR schienR fussR schL_h ellL_h schR_h ellR_h hueL_h knieL_h hueR_h knieR_h'.split())}
def gewichte(p):
    n = len(p); W = np.zeros((n, len(K))); x, y = p[:, 0], p[:, 1]; ax = np.abs(x); g = gluehkurve
    oben = g(.93, 1.0, y)
    r2 = g(1.02, 1.13, y); r3 = g(1.16, 1.28, y); r4 = g(1.475, 1.525, y) * (ax < .14); r5 = g(1.545, 1.59, y) * (ax < .14)
    t = [1 - r2, r2 - r3 * r2, r3 * r2 * (1 - r4), r3 * r4 * (1 - r5), r3 * r4 * r5]
    a = g(.135, .20, ax) * g(1.22, 1.30, y); a2 = g(.185, .265, ax) * (y > 1.2); u1 = g(.425, .465, ax); u2 = g(.485, .525, ax); h = g(.705, .735, ax)
    for i, b in enumerate(('hueft', 'wirbel', 'brust', 'hals', 'kopf')): W[:, K[b]] += t[i] * (1 - a) * oben
    for s, m in (('L', x > 0), ('R', x <= 0)):
        W[:, K['sch' + s + '_h']] += m * a * (1 - a2); W[:, K['arm' + s]] += m * a * a2 * (1 - u1); W[:, K['ell' + s + '_h']] += m * a * a2 * u1 * (1 - u2)
        W[:, K['unter' + s]] += m * a * a2 * u2 * (1 - h); W[:, K['hand' + s]] += m * a * a2 * h
    lr = g(-.02, .02, x); q1 = g(1.0, .93, y); q2 = g(.93, .84, y); k1 = g(.585, .545, y); k2 = g(.52, .47, y); f = g(.135, .085, y)
    un = 1 - oben
    for s, m in (('L', lr), ('R', 1 - lr)):
        W[:, K['hue' + s + '_h']] += un * m * (1 - q2); W[:, K['bein' + s]] += un * m * q2 * (1 - k1); W[:, K['knie' + s + '_h']] += un * m * q2 * k1 * (1 - k2)
        W[:, K['schien' + s]] += un * m * q2 * k2 * (1 - f); W[:, K['fuss' + s]] += un * m * q2 * k2 * f
    i = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, i, 1); return i, w / np.maximum(w.sum(1, keepdims=True), 1e-9)

def netz(f, lo, hi, h):
    lo, hi = V(*lo), V(*hi); n = np.ceil((hi - lo) / h).astype(int) + 1; ax = [lo[i] + np.arange(n[i]) * h for i in range(3)]
    D = np.empty(n, np.float32)
    for i in range(0, n[0], 16): D[i:i + 16] = f(np.stack(np.meshgrid(ax[0][i:i + 16], ax[1], ax[2], indexing='ij'), -1))
    v, fa, _, _ = marching_cubes(D, 0, spacing=(h,) * 3); v = v + lo; e = h * .45
    for _ in range(2):
        N = np.stack([f(v + e * a) - f(v - e * a) for a in np.eye(3)], -1); l = np.linalg.norm(N, axis=1, keepdims=True); N = N / np.maximum(l, 1e-9); v = v - np.clip(f(v)[:, None], -h, h) * N * .9
    a, b, c = v[fa[:, 0]], v[fa[:, 1]], v[fa[:, 2]]
    fn = np.cross(b - a, c - a); s = np.sign((fn * N[fa].sum(1)).sum(1)).sum()
    if s < 0: fa = fa[:, ::-1]
    fl = np.linalg.norm(fn, axis=1); fa = fa[fl > 1e-12]
    return v, N, fa

# ---------- Haare: gebogene, spitz zulaufende Strähnen ----------
def straehne(P, B, D, N0, n=11, m=8):
    """P: Kontrollpunkte (4), B: Breite, D: Dicke, N0: ungefähre Außenrichtung"""
    P = np.array(P, float); t = np.linspace(0, 1, n); b = np.stack([(1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3], 1); C = b @ P
    T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); v, nn, tt, uu = [], [], [], []
    for i in range(n):
        s = np.cross(T[i], N0); s /= np.linalg.norm(s); o = np.cross(s, T[i]); w = (min(1, .55 + 1.6 * t[i]) * (1 - t[i] ** 2.2)) ** .85; w = max(w, .015)
        for k in range(m):
            a = 2 * np.pi * k / m; ca, sa = np.cos(a), np.sin(a); f = 1 if sa > 0 else .55
            v.append(C[i] + s * B * w * np.sign(ca) * abs(ca) ** 1. + o * D * w * sa * f); q = s * ca / B + o * sa / (D * f); nn.append(q / np.linalg.norm(q)); tt.append(t[i]); uu.append(ca)
    F = [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m) for i in range(n - 1) for k in range(m)] + [(i * m + k, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(n - 1) for k in range(m)]
    v, nn = np.array(v), np.array(nn); F = np.array(F); a, b_, c = v[F[:, 0]], v[F[:, 1]], v[F[:, 2]]
    if (np.cross(b_ - a, c - a) * nn[F].sum(1)).sum() < 0: F = F[:, ::-1]
    return v, nn, F, np.array(tt)
MITTE = V(0, 1.69, -.012)
def kugel(az, el, r=(.090, .094, .106)):
    a, e = np.radians(az), np.radians(el); d = V(np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)); return MITTE + d * V(*r), d
def haar_held(rng):
    T = []
    def s(az, el, ziel, L, B, D=.020, bieg=.35, auf=.0):
        p, d = kugel(az, el); z = V(*ziel); z /= np.linalg.norm(z); q = p + d * .012
        T.append(straehne([p - d * .02, q + (d * (1 - bieg) + z * bieg) * L * .35, q + (d * .35 + z * .65) * L * .72 + V(0, auf, 0), q + (d * .12 + z * .88) * L * 1.06], B, D, d + z * .01 + V(.001, .002, .003)))
    # wilde Stacheln, nach hinten gekämmt, unterschiedlich lang
    for az, el, zi, L, B in [(6, 70, (.30, 1, -.75), .125, .036), (-16, 68, (-.45, 1, -.55), .150, .038), (34, 62, (.75, .85, -.65), .135, .036), (-42, 60, (-.95, .85, -.55), .140, .036), (66, 50, (1, .45, -.75), .135, .036), (-70, 50, (-1, .55, -.8), .130, .036),
        (0, 88, (.12, .85, -1), .165, .042), (60, 74, (.55, .75, -1), .165, .042), (-60, 74, (-.45, .8, -1), .170, .042), (105, 50, (.85, .38, -1), .165, .042), (-105, 50, (-.85, .42, -1), .165, .042), (140, 58, (.45, .42, -1), .190, .044), (-140, 58, (-.4, .5, -1), .185, .044), (180, 62, (0, .55, -1), .20, .046),
        (165, 32, (.22, .06, -1), .185, .044), (-165, 32, (-.25, .12, -1), .19, .044), (125, 24, (.70, -.05, -1), .15, .038), (-125, 24, (-.72, 0, -1), .15, .038), (180, 8, (.05, -.28, -1), .155, .042), (150, -6, (.42, -.5, -1), .125, .036), (-150, -6, (-.42, -.5, -1), .125, .036), (180, -22, (0, -.8, -.7), .11, .036),
        (96, 26, (.9, -.1, -.8), .11, .032), (-96, 26, (-.9, -.05, -.8), .11, .032)]: s(az, el, zi, L, B, .018)
    # Stirnfransen
    for az, el, zi, L, B in [(4, 54, (.16, -1, .55), .118, .020), (-13, 55, (-.20, -1, .52), .150, .024), (20, 54, (.45, -1, .46), .135, .021), (-31, 53, (-.62, -1, .36), .150, .024), (35, 52, (.62, -1, .34), .160, .024), (52, 48, (.55, -1, .14), .165, .024), (-51, 48, (-.60, -1, .14), .165, .024), (67, 42, (.28, -1, .0), .155, .024), (-68, 42, (-.32, -1, .0), .155, .024), (82, 34, (.10, -1, -.06), .145, .024), (-83, 34, (-.10, -1, -.06), .145, .024), (95, 26, (.05, -1, -.2), .12, .024), (-96, 26, (-.05, -1, -.2), .12, .024)]: s(az, el, zi, L, B, .012, .30)
    return T
def haar_rivale(rng):
    T = []
    def s(az, el, ziel, L, B, D=.014, bieg=.5, ab=.006):
        p, d = kugel(az, el); z = V(*ziel); z /= np.linalg.norm(z); q = p + d * ab
        T.append(straehne([p - d * .012, q + (d * (1 - bieg) + z * bieg) * L * .33, q + (d * .18 + z * .82) * L * .70, q + (d * .02 + z * .98) * L * 1.02], B, D, d + V(.001, .002, .003)))
    # langer Seitenscheitel, Strähnen fallen ins Gesicht
    for az, el, zi, L, B in [(6, 58, (-.50, -1, .55), .205, .025), (-10, 60, (-.62, -1, .42), .225, .027), (-30, 58, (-.75, -1, .25), .235, .027), (-50, 52, (-.62, -1, .10), .240, .026), (-68, 42, (-.35, -1, .02), .245, .024), (22, 58, (.70, -1, .42), .195, .025), (42, 54, (.80, -1, .20), .225, .026), (60, 46, (.50, -1, .08), .240, .025), (72, 42, (.25, -1, .03), .245, .026), (84, 36, (.10, -1, .0), .235, .026), (96, 30, (.02, -1, -.05), .20, .026), (-82, 36, (-.10, -1, -.0), .24, .026), (-95, 30, (-.02, -1, -.05), .20, .026), (-2, 62, (.18, -1, .62), .150, .014)]: s(az, el, zi, L, B)
    # glatt nach hinten zum Zopf gekämmt
    for az, el, zi, L, B in [(0, 80, (0, -.1, -1), .20, .050), (45, 72, (.1, -.2, -1), .20, .050), (-45, 72, (-.1, -.2, -1), .20, .050), (85, 52, (-.15, -.25, -1), .19, .048), (-85, 52, (.15, -.25, -1), .19, .048), (95, 25, (-.25, -.05, -1), .17, .044), (-95, 25, (.25, -.05, -1), .17, .044), (125, 5, (-.35, .1, -1), .13, .042), (-125, 5, (.35, .1, -1), .13, .042), (180, 65, (0, -.6, -1), .14, .055), (150, 45, (-.2, -.4, -1), .13, .050), (-150, 45, (.2, -.4, -1), .13, .050)]: s(az, el, zi, L, B, .012, .85, .002)
    for a, zi in ((160, (.35, .5, -1)), (-165, (-.5, .35, -1)), (175, (.1, .8, -1))): s(a, 78 if abs(a) < 90 else 40, zi, .09, .016, .009, .5)
    return T
def kappe(p, tief=0.):
    x = ell(p, (0, 1.697, -.018), (.0905, .0935, .1055)); grenze = (p[..., 1] - 1.700) + .62 * (p[..., 2] - .02) * -1
    return np.maximum(x, -(p[..., 1] - 1.735 + 1.55 * np.maximum(-(p[..., 2] - .050), 0) * -1 * -1 + 0) if False else np.maximum(1.60 - p[..., 1], np.where(p[..., 2] > .0, (1.728 - p[..., 1]) - 1.6 * (.03 - np.minimum(p[..., 2], .03)), -1)))

B = lambda x0, y0, z0, x1, y1, z1: ((x0, y0, z0), (x1, y1, z1))
TEILE = {  # Name: (Funktion, Kasten, Maschenweite, Linienbreite)
 'held': {
  'haut': (lambda p: verein(.012, hals(p), np.maximum(arm(p), spiegel(p)[..., 0] - .56)), B(-.60, 1.36, -.10, .60, 1.64, .10), .0062, 1.),
  'gesicht': (lambda p: kopf(p), B(-.115, 1.54, -.13, .115, 1.80, .125), .0030, .8),
  'hemd': (lambda p: np.maximum(minus(rumpf(p, .003), kapsel(p, (0, 1.47, .02), (0, 1.75, 0), .060, .09), .01), spiegel(p)[..., 0] - .20 + .085 * gluehkurve(1.24, 1.36, p[..., 1])), B(-.24, .90, -.14, .24, 1.52, .14), .0070, 1.),
  'jacke': (weste, B(-.28, .88, -.19, .28, 1.62, .19), .0046, 1.15),
  'hose': (lambda p: bein(p, .0, .022, .225), B(-.23, .20, -.17, .23, 1.07, .17), .0075, 1.15),
  'schuhe': (lambda p: stiefel(p, .275), B(-.19, 0, -.12, .19, .30, .22), .0055, 1.1),
  'guertel': (guertel, B(-.21, .95, -.17, .21, 1.06, .17), .0055, 1.),
  'binden': (binden, B(-.77, 1.37, -.08, .77, 1.51, .07), .0045, .8),
  'faust': (lambda p: faust(p, 1.22), B(-.90, 1.36, -.09, .90, 1.51, .09), .0036, .9),
  'hand': (lambda p: hand(p), B(-.95, 1.38, -.09, .95, 1.49, .11), .0040, .8),
  'kappe': (kappe, B(-.11, 1.58, -.14, .11, 1.81, .11), .0055, .6)},
 'rivale': {
  'haut': (hals, B(-.13, 1.42, -.10, .13, 1.64, .08), .0062, 1.),
  'gesicht': (lambda p: kopf(p, .94), B(-.115, 1.54, -.13, .115, 1.80, .125), .0030, .8),
  'hemd': (lambda p: np.maximum(minus(rumpf(p, .003), kapsel(p, (0, 1.50, .03), (0, 1.75, 0), .054, .09), .01), spiegel(p)[..., 0] - .20 + .085 * gluehkurve(1.24, 1.36, p[..., 1])), B(-.24, .90, -.14, .24, 1.54, .14), .0070, 1.),
  'jacke': (mantel, B(-.72, .97, -.20, .72, 1.68, .18), .0052, 1.15),
  'hose': (lambda p: bein(p, .0, -.004, .30), B(-.21, .28, -.16, .21, 1.07, .16), .0075, 1.1),
  'schuhe': (lambda p: stiefel(p, .46, .004), B(-.19, 0, -.13, .19, .49, .23), .0060, 1.1),
  'guertel': (lambda p: guertel(p, 1.0, .034), B(-.21, .95, -.17, .21, 1.06, .17), .0055, 1.),
  'faust': (lambda p: faust(p, 1.16), B(-.90, 1.36, -.09, .90, 1.51, .09), .0036, .9),
  'hand': (lambda p: hand(p), B(-.95, 1.38, -.09, .95, 1.49, .11), .0040, .8),
  'kappe': (kappe, B(-.11, 1.58, -.14, .11, 1.81, .11), .0055, .6)}}

def bau(a):
    f, n = a; fn, (lo, hi), h, lw = TEILE[f][n]; v, N, F = netz(fn, lo, hi, h); i, w = gewichte(v)
    if n in ('gesicht', 'kappe'): i = np.zeros_like(i); w = np.zeros_like(w); i[:, 0] = K['kopf']; w[:, 0] = 1
    ax = np.abs(v[:, 0]); occ = np.zeros(len(v))                       # gemalte Schattenbereiche: unterm Kinn, Achseln, Schritt
    if n == 'haut': occ = -1.1 * gluehkurve(1.50, 1.54, v[:, 1]) * (ax < .1)
    if n in ('hemd', 'jacke'): occ = -.7 * gluehkurve(1.40, 1.34, v[:, 1]) * gluehkurve(.12, .17, ax) * gluehkurve(1.2, 1.3, v[:, 1])
    if n == 'hose': occ = -.8 * gluehkurve(.06, .02, ax) * gluehkurve(.95, .85, v[:, 1])
    if n == 'gesicht':   # glatte Ersatznormalen, damit der Schatten sauber wie gezeichnet fällt
        E_ = (v - V(0, 1.665, -.012)) / V(.085, .115, .100) ** 1.; E_ /= np.linalg.norm(E_, axis=1, keepdims=True); m = gluehkurve(.0, .05, v[:, 2])[:, None] * gluehkurve(1.545, 1.60, v[:, 1])[:, None]; S = N * (1 - m) + E_ * m; Ns = S / np.linalg.norm(S, axis=1, keepdims=True)
        occ = -.9 * gluehkurve(1.578, 1.558, v[:, 1]) * gluehkurve(.06, .03, v[:, 2]); k = gluehkurve(.010, .004, np.abs(v[:, 0])) ; lwv = lw * np.where((v[:, 2] > .075) & (v[:, 1] > 1.60) & (v[:, 1] < 1.67) & (ax < .03), .45, 1.)
    else: Ns = N; lwv = np.full(len(v), lw)
    return f, n, dict(v=v, n=N, s=Ns, i=i, w=w, f=F, l=lwv, o=occ, t=np.zeros(len(v)))
def haare(name, fn):
    S = fn(np.random.default_rng(3)); v, N, F, t, z = [], [], [], [], 0
    for a, b, c, d in S: v.append(a); N.append(b); F.append(c + z); t.append(d); z += len(a)
    v, N, F, t = map(np.concatenate, (v, N, F, t)); i = np.zeros((len(v), 4), int); w = np.zeros((len(v), 4)); i[:, 0] = K['kopf']; w[:, 0] = 1
    e = (v - MITTE); e /= np.linalg.norm(e, axis=1, keepdims=True); s = N * .55 + e * .45; s /= np.linalg.norm(s, axis=1, keepdims=True)
    return name, 'haar', dict(v=v, n=N, s=s, i=i, w=w, f=F, l=np.full(len(v), .9) * (1 - .6 * t), o=np.zeros(len(v)), t=t)

if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex: R = list(ex.map(bau, [(f, n) for f in TEILE for n in TEILE[f]]))
    R += [haare('held', haar_held), haare('rivale', haar_rivale)]
    kopfd, roh, z = {'knochen': K, 'teile': []}, [], 0
    for f, n, m in R:
        A = np.concatenate([m['v'], m['n'], m['s'], m['i'], m['w'], m['l'][:, None], m['o'][:, None], m['t'][:, None]], 1).astype('<f4').tobytes(); Fb = m['f'].astype('<u4').tobytes()
        kopfd['teile'].append(dict(figur=f, name=n, a=z, nv=len(m['v']), f=z + len(A), nf=len(m['f']))); roh += [A, Fb]; z += len(A) + len(Fb); print(f, n, len(m['v']), len(m['f']))
    open(ZIEL + '/figuren.bin', 'wb').write(b''.join(roh)); json.dump(kopfd, open(ZIEL + '/figuren.json', 'w')); print(z / 1e6, 'MB')
