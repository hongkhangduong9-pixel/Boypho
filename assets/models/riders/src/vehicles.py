# 3 xe của người chơi + mô tô CSGT. Thiết kế riêng, không chép mẫu/logo hãng.
# Hệ trục Blender: X phải, +Y tới trước (Godot -Z), Z lên.
import lib
from lib import *
from math import sin, cos, pi, radians

lib.PALETTE.update({
    "helmet": ("#eec24a", .10, .28, .20, 1),
    "leather": ("#7a4222", .05, .45, .12, 1),
    "goldpaint": ("#f0b323", .45, .28, .30, 1),
    "reflect_y": ("#f4ff3a", .10, .35, .55, 1),
})


# ---------- bánh ----------
def tyre_rim(p, c, R, w, rim, lip):
    c, Ri = V(c), R * .70
    p.add(lathe(c, [(-w * .34, Ri), (-w * .50, R * .81), (-w * .49, R * .91), (-w * .38, R * .965), (-w * .17, R * .997), (0, R),
                    (w * .17, R * .997), (w * .38, R * .965), (w * .49, R * .91), (w * .50, R * .81), (w * .34, Ri), (0, Ri * .98)], 36), "rubber")
    p.add(lathe(c, [(-w * .36, Ri + .006), (-w * .36, Ri - .026), (-w * .12, Ri - .042), (w * .12, Ri - .042), (w * .36, Ri - .026),
                    (w * .36, Ri + .006), (w * .24, Ri - .010), (-w * .24, Ri - .010)], 36), rim)
    for s in (-1, 1):
        x = s * w * .385
        p.add(lathe(c, [(x - .0025, Ri + .002), (x - .0025, Ri - .016), (x + .0025, Ri - .016), (x + .0025, Ri + .002)], 36), lip)
    p.add(lathe(c, [(-w * .50, .004), (-w * .50, .030), (-w * .30, .050), (w * .30, .050), (w * .50, .030), (w * .50, .004)], 18), rim)
    p.add(lathe(c, [(-w * .66, .002), (-w * .66, .015), (w * .66, .015), (w * .66, .002)], 10), "chrome")


def spoke(p, c, a0, r0, a1, r1, w0, w1, t, m):
    c = V(c)
    p0 = c + V((0, cos(a0) * r0, sin(a0) * r0))
    p1 = c + V((0, cos(a1) * r1, sin(a1) * r1))
    u = (p1 - p0).normalized()
    n = V((0, -u.z, u.y))
    vs = []
    for x in (-t / 2, t / 2):
        vs += [p0 + n * w0 / 2 + V((x, 0, 0)), p0 - n * w0 / 2 + V((x, 0, 0)), p1 - n * w1 / 2 + V((x, 0, 0)), p1 + n * w1 / 2 + V((x, 0, 0))]
    p.add((vs, [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]), m, bevel=.003)


def wheel(p, c, R, w, rim, style="y", disc=0, lip="chrome"):
    tyre_rim(p, c, R, w, rim, lip)
    r1 = R * .70 - .030
    for i in range(5):
        a = pi / 2 + 2 * pi * i / 5
        if style == "y":
            spoke(p, c, a, .036, a + .02, r1 * .58, .036, .028, .024, rim)
            for da in (-.27, .27):
                spoke(p, c, a + .02, r1 * .50, a + da, r1 + .006, .022, .017, .019, rim)
        elif style == "s":
            spoke(p, c, a, .038, a + .15, r1 + .006, .056, .032, .022, rim)
        else:
            for da in (-.13, .13):
                spoke(p, c, a + da * .7, .040, a + da * 1.5 + .12, r1 + .006, .024, .017, .019, rim)
    if disc:
        wheel_disc(p, c, R, w, disc)


def wheel_disc(p, c, R, w, side_):
    d = V(c) + V((side_ * (w * .5 + .008), 0, 0))
    p.add(lathe(d, [(-.0035, R * .33), (-.0035, R * .50), (.0035, R * .50), (.0035, R * .33)], 28), "silver")
    p.add(lathe(d, [(-.007, .030), (-.007, .060), (.007, .060), (.007, .030)], 18), "engine")
    for i in range(5):
        a = 2 * pi * i / 5 + .3
        spoke(p, d, a, .045, a + .25, R * .36, .022, .016, .008, "engine")
    for i in range(12):
        a = 2 * pi * i / 12
        q = d + V((0, cos(a) * R * .42, sin(a) * R * .42))
        p.add(lathe(q, [(-.005, .001), (-.005, .010), (.005, .010), (.005, .001)], 8), "frame")


def caliper(p, c, x, R, m):
    a = radians(160)
    p.add(sell(V(c) + V((x, cos(a) * R * .46, sin(a) * R * .46)), (.045, .065, .115), .4, .5, rot=rot("X", -20)), m)


# ---------- đầu xe ----------
def fender(p, c, r, a0, a1, w, m, n=14, thick=.012, bulge=.032):
    grid, c = [], V(c)
    for i in range(n + 1):
        t = i / n
        a = radians(a0 + (a1 - a0) * t)
        ww = w * (1 - .40 * abs(2 * t - 1) ** 3)
        grid.append([c + V((s * ww / 2, cos(a) * (r - bulge * s * s), sin(a) * (r - bulge * s * s))) for s in (-1 + j / 3 for j in range(7))])
    p.add(sheet(grid, thick), m)


def fork(p, axle, top, gap, lower, upper):
    axle, top = V(axle), V(top)
    mid = axle.lerp(top, .50)
    for s in (-1, 1):
        o = V((s * gap, 0, 0))
        p.add(tube([axle + o, mid + o], .028, n=12, sub=1), lower)
        p.add(tube([mid + o, top + o], .020, n=12, sub=1), upper)
        p.add(tube([mid + o - (top - axle) * .015, mid + o + (top - axle) * .03], .032, n=12, sub=1, round_caps=False), "frame")
    for q, r in ((top, .026), (mid.lerp(top, .25), .013)):
        p.add(tube([q + V((-gap - .014, 0, 0)), q + V((gap + .014, 0, 0))], r, n=10, sub=1), "frame")
    p.add(tube([top, top + (top - axle).normalized() * .09], .024, n=10, sub=1), "frame")


def handlebar(p, y, z, half, m="frame"):
    p.add(tube([(-half, y - .04, z), (-half * .62, y + .008, z + .004), (-half * .25, y + .045, z + .018),
                (half * .25, y + .045, z + .018), (half * .62, y + .008, z + .004), (half, y - .04, z)], .017, n=10), m)
    for s in (-1, 1):
        p.add(tube([(s * (half - .078), y - .028, z + .001), (s * (half + .028), y - .047, z)], .026, n=12, sub=1), "rubber")
        p.add(tube([(s * (half + .030), y - .047, z), (s * (half + .048), y - .050, z)], .021, n=10, sub=1), "chrome")
        p.add(tube([(s * (half - .135), y + .012, z + .002), (s * (half - .07), y + .040, z - .004), (s * (half + .022), y + .012, z - .012)], .0075, n=7), "silver")
        p.add(sell((s * (half - .108), y - .012, z + .004), (.058, .052, .050), .6, .6), "frame")


def mirrors(p, base, head, size, m, e=.75):
    for s in (-1, 1):
        b, h = V((s * base[0], base[1], base[2])), V((s * head[0], head[1], head[2]))
        p.add(tube([b, b.lerp(h, .5) + V((s * .035, 0, .015)), h - V((0, 0, size[2] * .30))], .009, n=8), "frame")
        p.add(sell(h, size, e, e), m)
        p.add(sell(h + V((0, -size[1] * .42, 0)), (size[0] * .84, size[1] * .30, size[2] * .78), e, e), "mirror")


def pegs(p, y, z, inner=.09, outer=.265):
    for s in (-1, 1):
        p.add(tube([(s * inner, y, z), (s * (inner + .07), y, z)], .013, n=8, sub=1), "engine")
        p.add(tube([(s * (inner + .06), y, z), (s * outer, y, z)], .022, n=12, sub=1), "rubber")


def spring(p, a, b, rc, turns, rw, m):
    a, b = V(a), V(b)
    d = b - a
    n1 = d.normalized().orthogonal().normalized()
    n2 = d.normalized().cross(n1)
    k = 8
    p.add(tube([a + d * (i / (turns * k)) + (n1 * cos(2 * pi * i / k) + n2 * sin(2 * pi * i / k)) * rc for i in range(turns * k + 1)], rw, n=6, sub=1, round_caps=False), m)


def shock(p, a, b, coil="chrome"):
    a, b = V(a), V(b)
    p.add(tube([a, b], .015, n=10, sub=1), "chrome")
    p.add(tube([a.lerp(b, .55), b], .027, n=12, sub=1), "frame")
    spring(p, a.lerp(b, .10), a.lerp(b, .82), .033, 7, .0070, coil)
    for q in (a, b):
        p.add(tube([q + V((-.022, 0, 0)), q + V((.022, 0, 0))], .019, n=10, sub=1), "engine")


def hull(p, stations, m, e=.65, n=18):
    """stations: (y, z_giữa, nửa_rộng, nửa_cao)"""
    p.add(loft([[V((sp(cos(a), e) * hw, y, zc + sp(sin(a), e) * hh)) for a in (2 * pi * j / n for j in range(n))] for y, zc, hw, hh in stations]), m)


def axis_rot(d):
    d = V(d).normalized()
    x = (X - d * X.dot(d)).normalized()
    return Matrix((x, d, x.cross(d))).transposed()


def exhaust(p, header, a, b, r0, r1, m, shield="frame"):
    p.add(tube(header, .020, n=10), "chrome")
    a, b = V(a), V(b)
    d = (b - a).normalized()
    p.add(tube([a, a.lerp(b, .22), b], [r0 * .55, r1 * .86, r1], n=20, sub=1), m)
    p.add(tube([b - d * .010, b + d * .028], r1 * .90, n=20, sub=1, round_caps=False), "chrome")
    p.add(tube([b + d * .022, b + d * .038], r1 * .55, n=14, sub=1, round_caps=False), "frame")
    mid = a.lerp(b, .58)
    side_ = V((1 if a.x > 0 else -1, 0, 0))
    p.add(sell(mid + side_ * r1 * .86, (.024, (b - a).length * .52, r1 * 1.35), .4, .5, rot=axis_rot(d)), shield)


def engine(p, kind, cover="silver"):
    p.add(sell((0, -.085, .322), (.215, .31, .190), .55, .75), "engine")
    for s in (-1, 1):
        p.add(lathe((s * .103, -.110, .315), [(0, .001), (0, .090), (s * .022, .084), (s * .036, .060), (s * .036, .001)], 26), cover)
        p.add(lathe((s * .141, -.110, .315), [(0, .001), (0, .032), (s * .012, .025), (s * .012, .001)], 16), "chrome")
        for i in range(5):
            a = 2 * pi * i / 5 + .5
            p.add(sell((s * .134, -.110 + cos(a) * .068, .315 + sin(a) * .068), (.016, .016, .016)), "chrome")
    if kind == "flat":
        p.add(sell((0, .105, .338), (.125, .21, .105), .4, .6), "engine")
        for i in range(6):
            p.add(sell((0, .045 + i * .027, .338), (.190 - .006 * i, .011, .152 - .004 * i), .35, .55), "silver")
        p.add(sell((0, .218, .338), (.142, .058, .120), .45, .65), "silver")
        p.add(lathe((0, .246, .338), [(0, .001), (0, .036), (.014, .030), (.014, .001)], 16, axis="y"), "chrome")
    else:
        R, c = rot("X", -18), V((0, .085, .445))
        p.add(sell(c, (.165, .140, .20), .35, .45, rot=R), "engine")
        for i in range(5):
            p.add(sell(c + R @ V((0, 0, -.058 + i * .029)), (.198, .165, .010), .3, .4, rot=R), "engine")
        p.add(sell(c + R @ V((0, 0, .112)), (.150, .135, .062), .4, .5, rot=R), cover)
        p.add(tube([(.06, .15, .52), (.09, .25, .55), (.07, .32, .56)], .014, n=8), "rubber")


def radiator(p, y, z, w=.23, h=.17):
    p.add(box((0, y, z), (w, .040, h)), "frame", bevel=.008)
    for i in range(10):
        p.add(box((0, y + .022, z - h / 2 + h * (i + .5) / 10), (w * .90, .005, h * .038)), "silver")
    for s in (-1, 1):
        p.add(box((s * w * .52, y, z), (.018, .055, h * 1.06)), "engine", bevel=.005)


def swingarm(p, piv, axle, gap, m, case=True):
    (py, pz), (ay, az) = piv, axle
    for s in (-1, 1):
        p.add(tube([(s * gap * .92, py, pz), (s * gap, (py + ay) / 2, (pz + az) / 2 - .012), (s * gap, ay, az)], .024, n=10), m)
        p.add(sell((s * gap, ay, az), (.032, .080, .062), .5, .6), "engine")
    p.add(tube([(-gap, py - .08, pz), (gap, py - .08, pz)], .018, n=8, sub=1), m)
    if case:
        p.add(sell((-gap - .012, (py + ay) / 2, (pz + az) / 2 + .006), (.030, abs(ay - py) + .05, .088), .45, .75), "plastic")
        p.add(lathe((-gap - .012, ay, az), [(-.018, .001), (-.018, .078), (.012, .078), (.012, .001)], 20), "plastic")


def plate(p, y, z, tilt, top, bottom):
    R, c = rot("X", tilt), V((0, y, z))
    geo = box(c, (.20, .014, .145), R)
    surf = Part("tmp", None)
    surf.add(geo, "plate", .006)
    p.add(geo, "plate", .006)
    p.add(box(c + R @ V((0, .012, 0)), (.215, .012, .160), R), "frame", bevel=.006)
    for body_, v in ((top, .030), (bottom, -.032)):
        text(p, [surf], body_, .047, lambda u, w, v=v: c + R @ V((u, -1, w + v)), R @ Y, "ink", offset=.0025, width=.17, cuts=0)


def side_text(p, surf, body_, h, y, z, m, width=None, offset=.004, cuts=1):
    for s in (1, -1):
        text(p, surf, body_, h, lambda u, v, s=s: V((2 * s, y + u * s, z + v)), V((-s, 0, 0)), m, offset=offset, width=width, cuts=cuts)


def side_decal(p, surf, poly, m, offset=.003):
    for s in (1, -1):
        decal(p, surf, poly, lambda u, v, s=s: V((2 * s, u, v)), V((-s, 0, 0)), m, offset=offset)


def stripe(a, b, w0, w1=None):
    """dải mảnh trong mặt phẳng hông (y, z)"""
    a2, b2 = V((a[0], a[1], 0)), V((b[0], b[1], 0))
    u = (b2 - a2).normalized()
    n = V((-u.y, u.x, 0))
    w1 = w0 if w1 is None else w1
    return [tuple((q + n * s)[:2]) for q, s in ((a2, w0 / 2), (b2, w1 / 2), (b2, -w1 / 2), (a2, -w0 / 2))]


# ---------- khung chung 3 xe người chơi (chung điểm ngồi, tay lái, gác chân) ----------
FA, RA = V((0, .68, .29)), V((0, -.66, .30))


def player_base():
    M = Model()
    M.node("Chassis")
    M.node("FrontForkAssembly", None, (0, .55, 0))
    d = {n: M.part(n, "Chassis") for n in ("Frame", "BodyMain", "BodyWing", "TailFairing", "Taillight")}
    d["RearWheel"] = M.part("RearWheel", "Chassis", RA)
    d["FrontWheel"] = M.part("FrontWheel", "FrontForkAssembly", FA)
    d["Fork"] = M.part("Fork", "FrontForkAssembly")
    d["Cowl"] = M.part("Cowl", "FrontForkAssembly")
    return M, d


def controls(fr):
    pegs(fr, .04, .335)
    fr.add(tube([(-.12, -.04, .27), (-.19, .10, .265), (-.19, .16, .27)], .010, n=8), "chrome")
    fr.add(tube([(-.24, .165, .27), (-.17, .165, .27)], .014, n=8, sub=1), "rubber")
    fr.add(tube([(.12, -.04, .27), (.17, .12, .25), (.20, .16, .26)], .010, n=8), "chrome")
    fr.add(tube([(-.11, -.05, .22), (-.15, -.38, .19)], .013, n=8, sub=1), "frame")


# ---------- skin 1: xe số đen bạc (xe mặc định) ----------
def bike_hacma():
    M, d = player_base()
    fr, bm, wg, tf, tl, fk, cw = (d[k] for k in ("Frame", "BodyMain", "BodyWing", "TailFairing", "Taillight", "Fork", "Cowl"))
    wheel(d["FrontWheel"], FA, .29, .074, "gloss", "s", disc=1, lip="chrome")
    wheel(d["RearWheel"], RA, .30, .096, "gloss", "s", lip="chrome")
    d["RearWheel"].add(lathe(RA, [(-.052, .001), (-.052, .080), (.052, .080), (.052, .001)], 24), "silver")
    fork(fk, FA, (0, .50, .90), .068, "silver", "frame")
    caliper(fk, FA, .062, .29, "silver")
    fender(fk, FA, .325, 36, 154, .135, "gloss")
    # chóa đèn liền tay lái
    handlebar(cw, .40, 1.00, .36)
    cw.add(tube([(0, .50, .89), (0, .47, .99)], .048, n=12, sub=1), "gloss")
    pod = Part("tmp", None)
    geo = sell((0, .495, .990), (.310, .230, .205), .75, .80)
    pod.add(geo, "gloss")
    cw.add(geo, "gloss")
    cw.add(sell((0, .592, .975), (.205, .070, .140), .65, .65), "chrome")
    cw.add(sell((0, .620, .975), (.170, .040, .110), .75, .75), "lamp")
    for s in (-1, 1):
        cw.add(sell((s * .140, .558, .968), (.050, .070, .055), .7, .7), "amber")
        side_decal_pod = [(.42, 1.035), (.56, 1.020), (.555, 1.008), (.42, 1.018)]
    side_decal(cw, [pod], side_decal_pod, "silver")
    cw.add(lathe((0, .430, 1.078), [(0, .001), (0, .056), (.022, .048), (.022, .001)], 24, axis="z"), "chrome")
    cw.add(lathe((0, .430, 1.098), [(0, .001), (0, .040), (.004, .040), (.004, .001)], 24, axis="z"), "screen")
    mirrors(cw, (.15, .46, 1.05), (.365, .40, 1.255), (.130, .048, .092), "gloss", .85)
    # yếm trước
    grid = []
    for z, w, y in zip((.915, .84, .75, .65, .55, .46, .39), (.080, .135, .190, .220, .205, .160, .115), (.455, .462, .455, .430, .392, .342, .300)):
        grid.append([V((t * w, y - .115 * t * t * (w / .2), z)) for t in (-1 + j / 6 for j in range(13))])
    geo = sheet(grid, .020)
    shield = Part("tmp", None)
    shield.add(geo, "gloss")
    wg.add(geo, "gloss")
    front = lambda u, v: V((-u, 2, v))
    for s in (-1, 1):
        decal(wg, [shield], [(s * .075, .875), (s * .180, .665), (s * .150, .475), (s * .162, .475), (s * .197, .665), (s * .085, .880)], front, -Y, "silver")
    text(wg, [shield], "HẮC MÃ", .042, lambda u, v: V((-u, 2, v + .735)), -Y, "chrome", width=.24, cuts=2)
    decal(wg, [shield], star(.030, at=(0, .815)), front, -Y, "chrome")
    for i in range(3):
        decal(wg, [shield], stripe((-.055 + i * .008, .60 - i * .030), (.055 - i * .008, .60 - i * .030), .009), front, -Y, "frame")
    # khung + hông
    fr.add(tube([(0, .47, .88), (0, .36, .62), (0, .16, .52), (0, -.06, .56)], .052, n=12), "gloss")
    hull(bm, [(.16, .595, .055, .07), (.08, .600, .105, .125), (-.06, .615, .130, .150), (-.22, .625, .135, .145), (-.36, .660, .130, .115), (-.47, .70, .100, .072)], "gloss", .55)
    bm.mirror(panel([(.15, .57, .132), (.02, .74, .148), (-.30, .765, .153), (-.60, .785, .112), (-.62, .735, .108), (-.42, .615, .146), (-.22, .465, .142), (.05, .450, .132)], x0=.10), "gloss", bevel=.010)
    side_decal(bm, [bm], stripe((.09, .545), (-.20, .665), .016, .030), "silver")
    side_decal(bm, [bm], stripe((-.20, .665), (-.58, .755), .030, .006), "silver")
    side_decal(bm, [bm], stripe((.06, .505), (-.30, .625), .006), "chrome")
    side_text(bm, [bm], "HẮC MÃ 110", .058, -.20, .712, "chrome", width=.34, offset=.006)
    hull(fr, [(.17, .765, .045, .020), (.10, .783, .088, .040), (-.05, .795, .112, .050), (-.25, .800, .122, .055), (-.40, .815, .122, .055), (-.52, .835, .106, .048), (-.575, .842, .070, .030)], "seat", .75)
    for s in (-1, 1):
        fr.add(tube([(s * .088, .08, .800), (s * .120, -.24, .822), (s * .118, -.42, .838), (s * .090, -.55, .852)], .0055, n=6), "silver")
    hull(tf, [(-.30, .712, .122, .068), (-.46, .735, .122, .072), (-.63, .755, .106, .062), (-.76, .766, .086, .050), (-.855, .772, .055, .034)], "gloss", .55)
    side_decal(tf, [tf], stripe((-.40, .712), (-.82, .772), .030, .006), "silver")
    tl.add(sell((0, -.868, .772), (.105, .040, .062), .6, .6), "tail")
    for s in (-1, 1):
        fr.add(tube([(s * .045, -.80, .73), (s * .120, -.825, .722)], .010, n=8, sub=1), "frame")
        fr.add(sell((s * .132, -.828, .722), (.058, .055, .042), .7, .7), "amber")
    fr.add(tube([(-.138, -.36, .835), (-.158, -.56, .862), (-.122, -.80, .868), (0, -.915, .852), (.122, -.80, .868), (.158, -.56, .862), (.138, -.36, .835)], .0135, n=10), "chrome")
    fender(fr, RA, .345, 92, 150, .125, "gloss", bulge=.025)
    fr.add(tube([(0, -.93, .50), (0, -.965, .545)], .026, n=10, sub=1), "frame")
    plate(fr, -.985, .535, -10, "59-M1", "068.86")
    engine(fr, "flat", "silver")
    exhaust(fr, [(.055, .20, .30), (.115, .15, .205), (.145, -.05, .200), (.160, -.28, .255)], (.162, -.28, .255), (.180, -.92, .405), .046, .058, "chrome")
    swingarm(fr, (-.12, .33), (RA.y, RA.z), .082, "gloss")
    for s in (-1, 1):
        shock(fr, (s * .122, -.63, .335), (s * .132, -.47, .725))
    controls(fr)
    return M


# ---------- skin 2: côn tay xanh ----------
def bike_tiachop():
    M, d = player_base()
    fr, bm, wg, tf, tl, fk, cw = (d[k] for k in ("Frame", "BodyMain", "BodyWing", "TailFairing", "Taillight", "Fork", "Cowl"))
    wheel(d["FrontWheel"], FA, .29, .086, "blue", "y", disc=1)
    wheel(d["RearWheel"], RA, .30, .118, "blue", "y", disc=-1)
    fork(fk, FA, (0, .50, .90), .072, "engine", "chrome")
    caliper(fk, FA, .062, .29, "gold")
    caliper(fr, RA, -.080, .30, "gold")
    fender(fk, FA, .325, 44, 142, .120, "blue")
    side_decal(fk, [fk], [(.66, .605), (.82, .565), (.815, .552), (.66, .590)], "white")
    handlebar(cw, .40, 1.00, .36)
    # mặt nạ sắc cạnh
    cw.add(tube([(0, .49, .90), (0, .52, .97)], .040, n=10, sub=1), "frame")
    face = Part("tmp", None)
    geo = sell((0, .535, .975), (.245, .180, .195), .45, .55, rot=rot("X", -12))
    face.add(geo, "blue")
    cw.add(geo, "blue")
    cw.add(sell((0, .612, .962), (.175, .060, .120), .40, .55, rot=rot("X", -12)), "gloss")
    cw.add(sell((0, .642, .958), (.125, .030, .070), .50, .60, rot=rot("X", -12)), "lamp")
    for s in (-1, 1):
        cw.add(box((s * .082, .628, 1.005), (.062, .020, .012), rot("Y", -s * 24)), "lamp")
        cw.add(tube([(s * .11, .55, .935), (s * .175, .545, .925)], .008, n=8, sub=1), "frame")
        cw.add(sell((s * .188, .545, .925), (.050, .060, .032), .6, .6), "amber")
    side_decal(cw, [face], [(.46, .940), (.59, .985), (.59, .965), (.46, .915)], "white")
    cw.add(sheet([[V((t * w, y - .03 * t * t, z)) for t in (-1, -.5, 0, .5, 1)] for y, z, w in ((.585, 1.062, .085), (.545, 1.122, .075), (.490, 1.172, .052))], .008), "smoke")
    cw.add(box((0, .435, 1.065), (.11, .030, .060), rot("X", 58)), "frame", bevel=.008)
    cw.add(box((0, .429, 1.078), (.085, .012, .038), rot("X", 58)), "screen")
    mirrors(cw, (.19, .45, 1.04), (.372, .42, 1.235), (.135, .042, .074), "gloss", .6)
    # bình + yếm khí
    hull(bm, [(.34, .795, .068, .065), (.23, .832, .122, .100), (.09, .830, .132, .104), (-.05, .795, .108, .076), (-.13, .762, .075, .040)], "blue", .6)
    bm.add(lathe((0, .11, .938), [(0, .001), (0, .038), (.012, .032), (.012, .001)], 20, axis="z"), "chrome")
    decal(bm, [bm], [(-.022, .26), (.022, .26), (.022, -.06), (-.022, -.06)], lambda u, v: V((u, v, 2)), -Z, "gloss")
    geo = panel([(.475, .865, .100), (.425, .625, .150), (.255, .465, .170), (.020, .450, .142), (.075, .640, .156), (-.070, .735, .136), (.150, .825, .142), (.300, .885, .115)], x0=.085)
    wg.mirror(geo, "blue", bevel=.010)
    side_decal(wg, [wg], [(.405, .640), (.262, .485), (.040, .468), (.060, .560), (.250, .575), (.350, .690)], "grey")
    side_decal(wg, [wg], [(.435, .750), (.300, .645), (.335, .645), (.230, .562), (.382, .650), (.347, .650), (.440, .732)], "white", offset=.006)
    side_text(wg, [wg], "TIA CHỚP", .050, .318, .778, "white", width=.22, offset=.008)
    wg.mirror(panel([(.45, .84, .105), (.40, .66, .12), (.36, .66, .115), (.40, .84, .10)], x0=.078), "gloss", bevel=.006)
    radiator(fr, .345, .50, .20, .165)
    fr.add(tube([(0, .48, .88), (0, .30, .72), (0, .05, .66), (0, -.18, .62)], .048, n=12), "frame")
    engine(fr, "upright", "silver")
    bm.mirror(panel([(.29, .315, .085), (.17, .185, .115), (-.17, .175, .120), (-.25, .245, .095), (-.10, .235, .122), (.17, .265, .112)], x0=.055), "gloss", bevel=.010)
    side_decal(bm, [bm], stripe((.19, .225), (-.15, .205), .014), "blue")
    bm.mirror(panel([(-.02, .735, .132), (-.30, .770, .136), (-.54, .825, .108), (-.55, .780, .100), (-.36, .630, .125), (-.14, .545, .130)], x0=.06), "gloss", bevel=.010)
    side_decal(bm, [bm], stripe((-.10, .660), (-.50, .790), .030, .008), "grey")
    side_text(bm, [bm], "150", .058, -.235, .668, "white", offset=.008)
    hull(fr, [(-.03, .772, .070, .028), (-.14, .790, .110, .045), (-.30, .800, .116, .048), (-.39, .835, .106, .050), (-.47, .875, .096, .045), (-.59, .890, .086, .040), (-.645, .895, .050, .024)], "seat", .75)
    hull(tf, [(-.36, .748, .120, .052), (-.52, .800, .108, .058), (-.67, .842, .084, .048), (-.80, .878, .055, .034), (-.885, .898, .020, .016)], "blue", .5)
    side_decal(tf, [tf], stripe((-.42, .735), (-.82, .875), .022, .004), "white")
    tl.add(sell((0, -.855, .858), (.085, .050, .040), .5, .6, rot=rot("X", -20)), "tail")
    fender(fr, RA, .352, 98, 150, .112, "frame", bulge=.022)
    for s in (-1, 1):
        fr.add(tube([(s * .03, -.93, .50), (s * .110, -.945, .50)], .009, n=8, sub=1), "frame")
        fr.add(sell((s * .122, -.945, .50), (.048, .052, .034), .6, .6), "amber")
        fr.add(tube([(s * .10, -.45, .83), (s * .128, -.62, .875), (s * .07, -.82, .912)], .012, n=8), "frame")
    plate(fr, -.985, .545, -12, "51-T2", "150.99")
    exhaust(fr, [(.05, .17, .36), (.12, .14, .235), (.145, -.10, .225), (.170, -.32, .300)], (.172, -.32, .300), (.215, -.92, .555), .050, .070, "silver")
    swingarm(fr, (-.12, .34), (RA.y, RA.z), .088, "frame", case=False)
    fr.add(tube([(-.115, -.12, .36), (-.115, -.66, .345)], .016, n=8, sub=1), "plastic")
    shock(fr, (0, -.46, .37), (0, -.30, .70), "red")
    controls(fr)
    return M


# ---------- skin 3: thể thao đen vàng ----------
def bike_hovang():
    M, d = player_base()
    fr, bm, wg, tf, tl, fk, cw = (d[k] for k in ("Frame", "BodyMain", "BodyWing", "TailFairing", "Taillight", "Fork", "Cowl"))
    wheel(d["FrontWheel"], FA, .29, .082, "goldpaint", "y", disc=1, lip="gold")
    wheel(d["RearWheel"], RA, .30, .112, "goldpaint", "y", disc=-1, lip="gold")
    fork(fk, FA, (0, .50, .90), .072, "frame", "goldpaint")
    caliper(fk, FA, .062, .29, "red")
    caliper(fr, RA, -.078, .30, "red")
    fender(fk, FA, .325, 40, 150, .132, "black")
    for s in (-1, 1):
        decal(fk, [fk], [(s * .030, .56), (s * .042, .56), (s * .022, .86), (s * .012, .86)], lambda u, v: V((u, v, 2)), -Z, "gold")
    handlebar(cw, .40, 1.00, .36)
    cw.add(tube([(0, .48, .90), (0, .51, .97)], .045, n=10, sub=1), "frame")
    nose = Part("tmp", None)
    st = [(.43, .985, .118, .100), (.52, .975, .140, .098), (.60, .955, .112, .072), (.665, .935, .050, .036), (.692, .928, .012, .012)]
    hull(nose, st, "black", .5)
    hull(cw, st, "black", .5)
    for s in (-1, 1):
        cw.add(sell((s * .070, .636, .948), (.085, .050, .030), .4, .5, rot=rot("Z", -s * 34) @ rot("Y", -s * 16)), "lamp")
        cw.add(box((s * .072, .634, .974), (.096, .030, .010), rot("Z", -s * 34) @ rot("Y", -s * 16)), "gold")
        cw.add(sell((s * .142, .520, .945), (.022, .100, .030), .5, .6), "amber")
    decal(cw, [nose], [(-.014, .46), (.014, .46), (.004, .68), (-.004, .68)], lambda u, v: V((u, v, 2)), -Z, "gold")
    side_decal(cw, [nose], [(.44, 1.015), (.62, .975), (.62, .965), (.44, .998)], "gold")
    cw.add(sell((0, .635, .895), (.070, .065, .026), .4, .5), "goldpaint")
    cw.add(sheet([[V((t * w, y - .035 * t * t, z)) for t in (-1, -.5, 0, .5, 1)] for y, z, w in ((.555, 1.068, .082), (.515, 1.125, .068), (.470, 1.165, .040))], .008), "smoke")
    cw.add(box((0, .420, 1.070), (.10, .028, .055), rot("X", 58)), "frame", bevel=.008)
    cw.add(box((0, .414, 1.082), (.076, .012, .034), rot("X", 58)), "screen")
    mirrors(cw, (.16, .47, 1.05), (.372, .42, 1.255), (.145, .044, .068), "black", .5)
    geo = panel([(.515, .905, .088), (.475, .700, .142), (.330, .475, .178), (.050, .430, .150), (.120, .600, .160), (-.050, .705, .142), (.090, .775, .132), (.300, .890, .116)], x0=.085)
    wg.mirror(geo, "black", bevel=.010)
    side_decal(wg, [wg], [(.470, .688), (.328, .492), (.062, .448), (.075, .468), (.318, .517), (.455, .690)], "gold")
    for i in range(3):
        y0 = .385 - i * .068
        side_decal(wg, [wg], [(y0 + .030, .665 - i * .012), (y0 - .050, .555 - i * .010), (y0 - .022, .560 - i * .010), (y0 + .062, .668 - i * .012)], "goldpaint", offset=.005)
    side_text(wg, [wg], "HỔ VÀNG", .050, .318, .765, "gold", width=.22, offset=.008)
    wg.mirror(panel([(.49, .87, .095), (.43, .66, .125), (.385, .66, .118), (.44, .87, .09)], x0=.072), "gloss", bevel=.006)
    radiator(fr, .350, .50, .20, .165)
    fr.add(tube([(0, .48, .88), (0, .30, .72), (0, .05, .66), (0, -.18, .62)], .048, n=12), "frame")
    hull(bm, [(.32, .800, .068, .060), (.20, .825, .122, .088), (.04, .815, .130, .092), (-.11, .765, .095, .048)], "black", .55)
    bm.add(lathe((0, .10, .908), [(0, .001), (0, .040), (.012, .033), (.012, .001)], 20, axis="z"), "goldpaint")
    for s in (-1, 1):
        decal(bm, [bm], [(s * .040, .28), (s * .058, .28), (s * .046, -.05), (s * .030, -.05)], lambda u, v: V((u, v, 2)), -Z, "gold")
    engine(fr, "upright", "goldpaint")
    bm.mirror(panel([(.37, .325, .065), (.29, .175, .100), (-.12, .165, .120), (-.24, .240, .092), (-.02, .250, .124), (.23, .330, .095)], x0=.050), "black", bevel=.010)
    side_decal(bm, [bm], stripe((.27, .200), (-.14, .190), .016, .006), "gold")
    bm.mirror(panel([(-.02, .735, .132), (-.30, .772, .136), (-.56, .822, .106), (-.57, .775, .098), (-.36, .625, .126), (-.14, .540, .132)], x0=.06), "black", bevel=.010)
    side_decal(bm, [bm], stripe((-.08, .600), (-.52, .792), .012, .004), "gold")
    side_text(bm, [bm], "VÀNG 155", .040, -.265, .712, "gold", width=.22, offset=.008)
    hull(fr, [(-.03, .772, .070, .028), (-.14, .790, .110, .045), (-.30, .800, .116, .048), (-.39, .832, .106, .050), (-.47, .870, .096, .045), (-.59, .884, .086, .040), (-.645, .890, .050, .024)], "seat", .75)
    for s in (-1, 1):
        fr.add(tube([(s * .085, -.07, .806), (s * .114, -.28, .826), (s * .104, -.40, .864), (s * .090, -.55, .908), (s * .048, -.63, .914)], .0058, n=6), "gold")
    hull(tf, [(-.36, .746, .122, .055), (-.53, .797, .110, .060), (-.69, .832, .084, .048), (-.82, .864, .052, .030), (-.905, .884, .014, .012)], "black", .5)
    side_decal(tf, [tf], [(-.42, .760), (-.84, .875), (-.82, .858), (-.50, .742)], "gold")
    tl.add(sell((0, -.872, .846), (.085, .052, .038), .5, .6, rot=rot("X", -18)), "tail")
    fr.add(tube([(-.11, -.46, .862), (-.142, -.64, .905), (-.095, -.84, .935), (0, -.945, .935), (.095, -.84, .935), (.142, -.64, .905), (.11, -.46, .862)], .0135, n=10), "goldpaint")
    fender(fr, RA, .352, 98, 150, .112, "black", bulge=.022)
    for s in (-1, 1):
        fr.add(tube([(s * .03, -.93, .50), (s * .110, -.945, .50)], .009, n=8, sub=1), "frame")
        fr.add(sell((s * .122, -.945, .50), (.048, .052, .034), .6, .6), "amber")
    plate(fr, -.985, .545, -12, "29-B1", "999.68")
    exhaust(fr, [(.05, .17, .36), (.12, .14, .235), (.145, -.10, .225), (.170, -.32, .295)], (.172, -.32, .295), (.205, -.92, .470), .048, .066, "gloss", shield="goldpaint")
    swingarm(fr, (-.12, .34), (RA.y, RA.z), .086, "frame", case=False)
    fr.add(tube([(-.112, -.12, .36), (-.112, -.66, .345)], .016, n=8, sub=1), "plastic")
    shock(fr, (0, -.46, .37), (0, -.30, .70), "goldpaint")
    controls(fr)
    return M


# ---------- mô tô CSGT ----------
PFA, PRA = V((0, .76, .31)), V((0, -.72, .31))


def police_parts(M):
    M.node("Bike")
    b = M.part("Body", "Bike")
    fw, rw = M.part("FrontWheel", "Bike", PFA), M.part("RearWheel", "Bike", PRA)
    br, bb = M.part("BeaconRed", "Bike"), M.part("BeaconBlue", "Bike")
    hr, hb = M.part("RedHalo", "Bike"), M.part("BlueHalo", "Bike")
    wheel(fw, PFA, .31, .104, "gloss", "t", disc=1)
    wheel_disc(fw, PFA, .31, .104, -1)
    wheel(rw, PRA, .31, .136, "gloss", "t", disc=-1)
    fork(b, PFA, (0, .55, .98), .095, "silver", "chrome")
    caliper(b, PFA, .078, .31, "gold")
    caliper(b, PFA, -.078, .31, "gold")
    fender(b, PFA, .352, 34, 162, .170, "white", bulge=.045)
    nose = Part("tmp", None)
    st = [(.945, .875, .045, .045), (.89, .872, .135, .110), (.79, .850, .205, .185), (.64, .815, .242, .262), (.47, .780, .245, .285), (.33, .750, .190, .245)]
    hull(nose, st, "white", .72, 24)
    hull(b, st, "white", .72, 24)
    geo = panel([(.55, .740, .245), (.46, .410, .212), (.15, .300, .200), (-.12, .360, .175), (-.07, .720, .205), (.30, .830, .240)], x0=.11)
    low = Part("tmp", None)
    low.mirror(geo, "white", .016)
    b.mirror(geo, "white", bevel=.016)
    side_decal(b, [nose, low], [(.86, .840), (.45, .800), (-.08, .665), (-.08, .625), (.45, .755), (.855, .815)], "navy", offset=.006)
    side_decal(b, [nose, low], [(.82, .795), (.45, .735), (-.08, .605), (-.08, .590), (.45, .718), (.815, .782)], "reflect_y", offset=.006)
    side_text(b, [low, nose], "CSGT", .112, .305, .560, "navy", width=.31, offset=.008, cuts=0)
    for s in (1, -1):
        place = lambda u, v, s=s: V((2 * s, .405 + u * s, .670 + v))
        shield = [(-.050, .050), (.050, .050), (.046, -.012), (0, -.058), (-.046, -.012)]
        decal(b, [low, nose], shield, place, V((-s, 0, 0)), "badge", offset=.008)
        decal(b, [low, nose], [(x * .72, y * .72 + .006) for x, y in shield], place, V((-s, 0, 0)), "red", offset=.011)
        decal(b, [low, nose], star(.022, at=(0, .006)), place, V((-s, 0, 0)), "badge", offset=.014)
    # kính chắn gió
    shape = ((.740, 1.030, .185), (.675, 1.150, .180), (.600, 1.280, .160), (.525, 1.385, .120), (.490, 1.425, .060))
    b.add(sheet([[V((t * w, y - .085 * t * t, z - .02 * t * t)) for t in (-1 + j / 4 for j in range(9))] for y, z, w in shape], .008), "clear")
    b.add(tube([V((t * w, y - .085 * t * t, z - .02 * t * t)) for t, (y, z, w) in zip((-1, -1, -1, -1, -1, 0, 1, 1, 1, 1, 1), list(shape) + [(.490, 1.428, .06)] + list(shape)[::-1])], .008, n=8, sub=3), "frame")
    b.add(sell((0, .62, 1.035), (.34, .20, .07), .6, .8), "gloss")
    for s in (-1, 1):
        b.add(sell((s * .082, .905, .895), (.115, .070, .080), .6, .7, rot=rot("Z", -s * 18)), "chrome")
        b.add(sell((s * .085, .932, .895), (.088, .040, .056), .7, .8, rot=rot("Z", -s * 18)), "lamp")
        b.add(tube([(s * .19, .66, 1.01), (s * .34, .62, 1.11)], .022, n=10, sub=1), "white")
    mirrors(b, (.30, .625, 1.085), (.405, .600, 1.140), (.125, .080, .082), "white", .7)
    br.add(sell((-.165, .862, .905), (.070, .055, .040), .5, .6, rot=rot("Z", 30)), "beaconR")
    bb.add(sell((.165, .862, .905), (.070, .055, .040), .5, .6, rot=rot("Z", -30)), "beaconB")
    handlebar(b, .44, 1.10, .385)
    hull(b, [(.35, .905, .120, .075), (.21, .950, .165, .092), (.03, .935, .155, .090), (-.10, .892, .110, .058)], "white", .65)
    decal(b, [b], [(-.030, .30), (.030, .30), (.022, -.06), (-.022, -.06)], lambda u, v: V((u, v, 2)), -Z, "navy", offset=.004)
    hull(b, [(-.06, .862, .080, .034), (-.18, .874, .130, .050), (-.36, .890, .135, .052), (-.52, .915, .126, .050), (-.605, .926, .080, .030)], "seat", .75)
    hull(b, [(-.28, .780, .140, .075), (-.55, .815, .150, .085), (-.78, .840, .132, .072), (-.93, .848, .080, .046)], "white", .6)
    # thùng hông
    for s in (-1, 1):
        geo = sell((s * .278, -.700, .605), (.170, .470, .355), .32, .38)
        bag = Part("tmp", None)
        bag.add(geo, "white")
        b.add(geo, "white")
        place = lambda u, v, s=s: V((2 * s, -.700 + u * s, .605 + v))
        d = V((-s, 0, 0))
        text(b, [bag], "CSGT", .098, lambda u, v: place(u, v + .045), d, "navy", width=.34, cuts=0)
        text(b, [bag], "TRAFFIC POLICE", .040, lambda u, v: place(u, v - .062), d, "navy", width=.38, cuts=0)
        decal(b, [bag], [(-.215, -.108), (.215, -.108), (.215, -.135), (-.215, -.135)], place, d, "reflect_y")
        decal(b, [bag], [(-.215, .128), (.215, .128), (.215, .116), (-.215, .116)], place, d, "navy")
        b.add(tube([(s * .366, -.51, .69), (s * .366, -.89, .69)], .006, n=6, sub=1), "silver")
        back = lambda u, v, s=s: V((s * .278 + u, -2, .605 + v))
        for i in range(3):
            decal(b, [bag], [(-.060, -.10 + i * .07), (0, -.06 + i * .07), (.060, -.10 + i * .07), (.060, -.072 + i * .07), (0, -.032 + i * .07), (-.060, -.072 + i * .07)], back, Y, "red" if i % 2 == 0 else "reflect_y")
    # cột đèn ưu tiên thấp, không che tầm nhìn
    for s, part, halo, m, hm in ((1, br, hr, "beaconR", "haloR"), (-1, bb, hb, "beaconB", "haloB")):
        x = s * .175
        b.add(tube([(x, -.885, .86), (x, -.915, 1.120)], .013, n=10, sub=1), "chrome")
        b.add(lathe((x, -.915, 1.120), [(0, .001), (0, .056), (.020, .056), (.020, .001)], 20, axis="z"), "frame")
        part.add(lathe((x, -.915, 1.140), [(0, .001), (0, .046), (.042, .044), (.070, .028), (.078, .001)], 20, axis="z"), m)
        halo.add(sell((x, -.915, 1.175), (.19, .19, .15), 1, 1, nu=8, nv=14), hm)
    b.add(tube([(-.12, -.93, .875), (0, -.99, .875), (.12, -.93, .875)], .016, n=8), "chrome")
    b.add(sell((0, -.965, .835), (.140, .045, .060), .5, .6), "tail")
    plate(b, -.990, .665, -6, "CSGT", "113-88")
    b.add(tube([(0, -.93, .80), (0, -.975, .70)], .020, n=8, sub=1), "frame")
    fender(b, PRA, .356, 90, 150, .150, "white", bulge=.030)
    # máy, khung bảo vệ, còi, pô
    engine(b, "upright", "chrome")
    b.add(sell((0, -.090, .375), (.285, .420, .235), .5, .7), "engine")
    for s in (-1, 1):
        b.add(lathe((s * .142, -.110, .365), [(0, .001), (0, .112), (s * .024, .104), (s * .040, .072), (s * .040, .001)], 28), "chrome")
        b.add(lathe((s * .182, -.110, .365), [(0, .001), (0, .045), (s * .012, .036), (s * .012, .001)], 16), "frame")
    geo = panel([(.03, .865, .172), (-.30, .860, .176), (-.50, .775, .166), (-.42, .605, .160), (-.17, .540, .170), (.02, .680, .182)], x0=.09)
    b.mirror(geo, "white", bevel=.014)
    side_decal(b, [b], stripe((.00, .690), (-.40, .775), .030, .014), "navy", offset=.006)
    side_decal(b, [b], stripe((.00, .655), (-.40, .742), .010, .006), "reflect_y", offset=.006)
    for s in (-1, 1):
        b.add(sell((s * .125, .000, .420), (.060, .300, .170), .4, .6), "engine")
        b.add(tube([(s * .09, .40, .62), (s * .262, .455, .50), (s * .262, .440, .33), (s * .10, .34, .26)], .017, n=10), "chrome")
        exhaust(b, [(s * .06, .18, .37), (s * .14, .13, .235), (s * .165, -.12, .225), (s * .200, -.36, .285)], (s * .202, -.36, .285), (s * .245, -.96, .375), .046, .060, "chrome", shield="silver")
        shock(b, (s * .140, -.69, .345), (s * .150, -.52, .745))
    b.add(lathe((0, .66, .655), [(0, .001), (0, .030), (.050, .052), (.060, .046), (.056, .001)], 18, axis="y"), "chrome")
    b.add(tube([(0, .50, .90), (0, .30, .68), (0, .02, .62), (0, -.30, .68)], .060, n=12), "frame")
    swingarm(b, (-.12, .35), (PRA.y, PRA.z), .105, "engine", case=False)
    pegs(b, .00, .385, .12, .29)
    return b
