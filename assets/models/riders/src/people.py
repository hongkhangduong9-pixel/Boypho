# Boy phố (không mũ bảo hiểm) và CSGT. Cùng hàm dựng cho tư thế ngồi xe và cho ragdoll.
import math
import random
from math import sin, cos, pi, radians

from lib import *

TORSO = [(0, .128, .095), (.10, .150, .110), (.28, .132, .098), (.50, .160, .115), (.70, .190, .126), (.86, .204, .112), (.95, .160, .092), (1.0, .062, .058)]


# ---------- thân ----------
def spine(H, C, N, right):
    H, C, N, right = V(H), V(C), V(N), V(right)

    def at(t):
        c = H.lerp(C, t / .5) if t <= .5 else C.lerp(N, (t - .5) / .5)
        k = min(max((t - .3) / .4, 0.0), 1.0)
        up = (C - H).normalized().lerp((N - C).normalized(), k * k * (3 - 2 * k)).normalized()
        x = (right - up * right.dot(up)).normalized()
        return c, x, up.cross(x), up
    return at


def widths(t, st):
    for (t0, w0, d0), (t1, w1, d1) in zip(st, st[1:]):
        if t0 <= t <= t1:
            k = (t - t0) / (t1 - t0)
            return w0 + (w1 - w0) * k, d0 + (d1 - d0) * k
    return st[-1][1], st[-1][2]


def surf_pt(at, st, t, a, grow=1.0, e=.78):
    c, x, f, up = at(t)
    hw, hd = widths(t, st)
    p = c + x * (sp(cos(a), e) * hw * grow) + f * (sp(sin(a), e) * hd * grow)
    n = (x * (sp(cos(a), 2 - e) / hw) + f * (sp(sin(a), 2 - e) / hd)).normalized()
    return p, n, up


def shell_geo(at, st, t0=0.0, t1=1.0, grow=1.0, n=26, steps=14):
    return loft([[surf_pt(at, st, t0 + (t1 - t0) * i / steps, 2 * pi * j / n, grow)[0] for j in range(n)] for i in range(steps + 1)])


# ---------- dán hình / chữ theo pháp tuyến ----------
def frame_at(p, n, up):
    n = V(n).normalized()
    v = (V(up) - n * V(up).dot(n)).normalized()
    u = v.cross(n)
    p = V(p)
    return (lambda a, b: p + n * .25 + u * a + v * b), -n


def stamp(part, surf, p, n, up, poly, m, offset=.003, cuts=2):
    place, d = frame_at(p, n, up)
    decal(part, surf, poly, place, d, m, offset=offset, cuts=cuts)


def stamp_text(part, surf, p, n, up, body_, h, m, width=None, offset=.004, cuts=2):
    place, d = frame_at(p, n, up)
    text(part, surf, body_, h, place, d, m, offset=offset, width=width, cuts=cuts)


def flower(r, at=(0, 0), turn=0.0):
    return [(at[0] + r * (.52 + .48 * abs(cos(2.5 * a))) * cos(a + turn), at[1] + r * (.52 + .48 * abs(cos(2.5 * a))) * sin(a + turn))
            for a in (2 * pi * i / 30 for i in range(30))]


def circle(r, n=10, at=(0, 0)):
    return [(at[0] + r * cos(2 * pi * i / n), at[1] + r * sin(2 * pi * i / n)) for i in range(n)]


def limb(p, pts, radii, m, n=14):
    p.add(tube(pts, radii, n=n, sub=4), m)


# ---------- boy phố ----------
def boy_torso(p, H, C, N, right=X):
    at = spine(H, C, N, right)
    geo = shell_geo(at, TORSO)
    surf = Part("tmp", None)
    surf.add(geo, "shirt")
    p.add(geo, "shirt")
    # sơ mi mở cúc, lộ áo ba lỗ trắng
    q, n, up = surf_pt(at, TORSO, .56, pi / 2)
    stamp(p, [surf], q, n, up, [(-.010, -.170), (.010, -.170), (.030, -.040), (.066, .180), (-.066, .180), (-.030, -.040)], "tank", offset=.004, cuts=4)
    for s in (-1, 1):
        stamp(p, [surf], q, n, up, [(s * .010, -.170), (s * .022, -.170), (s * .043, -.040), (s * .080, .180), (s * .066, .180), (s * .030, -.040)], "flower2", offset=.006, cuts=4)
    # hoa trên áo (chừa lưng giữa cho chữ)
    rnd = random.Random(7)
    spots = []
    for i, t in enumerate((.20, .36, .52, .68, .83)):
        for k in range(10):
            a = 2 * pi * (k + .5 * (i % 2)) / 10
            back = -sin(a)
            front = sin(a)
            if (back > .30 and t > .30) or (front > .80):
                continue
            spots.append((t + rnd.uniform(-.035, .035), a + rnd.uniform(-.12, .12)))
    for x_, t_ in ((-1, .16), (1, .16), (0, .14), (-.45, .22), (.45, .22)):
        spots.append((t_, -pi / 2 + x_ * .55))
    for t, a in spots:
        q, n, up = surf_pt(at, TORSO, t, a)
        r, turn = rnd.uniform(.021, .030), rnd.uniform(0, 1.2)
        stamp(p, [surf], q, n, up, flower(r, turn=turn), "flower", offset=.004, cuts=1)
        stamp(p, [surf], q, n, up, circle(r * .30, 8), "flower2", offset=.006, cuts=0)
    # lưng áo
    q, n, up = surf_pt(at, TORSO, .66, -pi / 2)
    stamp_text(p, [surf], q + up * .060, n, up, "BOY PHỐ", .058, "flower", width=.295, offset=.005)
    stamp_text(p, [surf], q - up * .048, n, up, "68", .118, "tank", offset=.005)
    # cổ, cổ áo, dây chuyền
    c, x, f, up = at(1.0)
    p.add(tube([c - up * .04, c + up * .115], .050, n=14, sub=1), "skin")
    for s in (-1, 1):
        a_, b_ = c + x * (s * .060) + f * .030 + up * .020, c + x * (s * .018) + f * .068 + up * .004
        d_, e_ = c + x * (s * .105) + f * .055 - up * .012, c + x * (s * .062) + f * .108 - up * .060
        p.add(sheet([[a_, d_], [b_, e_]], .009), "shirt")
    loop = []
    for j in range(25):
        a = 2 * pi * j / 24
        drop = max(sin(a), 0) ** 3
        loop.append(c + x * (cos(a) * .072) + f * (sin(a) * .066 + drop * .052) + up * (.008 - drop * .095))
    p.add(tube(loop, .0075, n=8, sub=1, round_caps=False), "chain")
    low = loop[6]
    p.add(sell(low + f * .006 - up * .020, (.032, .014, .038), .8, .8), "chain")
    # hông quần + thắt lưng
    c, x, f, up = at(0)
    p.add(sell(c - up * .008, (.278, .205, .150), .75, .85), "jeans")
    p.add(shell_geo(at, TORSO, .015, .075, 1.075, steps=2), "frame")
    q, n, up = surf_pt(at, TORSO, .045, pi / 2, 1.085)
    p.add(sell(q, (.050, .016, .030), .5, .5), "chain")
    # vạt áo bay ra sau
    c, x, f, up = at(.06)
    for s in (-1, 1):
        grid = []
        for i in range(7):
            k = i / 6
            row = []
            for j in range(4):
                jj = j / 3
                base = c + x * (s * (.020 + jj * .115)) - f * (.095 - jj * jj * .035)
                row.append(base - f * (.105 * k) + x * (s * .028 * k) + up * (.022 * k + .012 * sin(k * pi * 1.4 + jj * 2)))
            grid.append(row)
        p.add(sheet(grid, .008), "shirt")


def upper_arm(p, S, E):
    S, E = V(S), V(E)
    p.add(sell(S, (.122, .116, .116), .9, .9), "shirt")
    m = S.lerp(E, .60)
    limb(p, [S, S.lerp(m, .5), m], [.061, .056, .050], "shirt")
    p.add(tube([S.lerp(E, .55), S.lerp(E, .65)], .0535, n=14, sub=1, round_caps=False), "flower2")
    limb(p, [S.lerp(E, .60), E], [.043, .038], "skin")
    p.add(sell(E, (.076, .076, .076), 1, 1), "skin")


def forearm(p, E, W, side_):
    E, W = V(E), V(W)
    limb(p, [E, E.lerp(W, .45), W], [.039, .040, .027], "skin")
    if side_ < 0:  # đồng hồ tay trái
        p.add(tube([E.lerp(W, .80), E.lerp(W, .89)], .0335, n=14, sub=1, round_caps=False), "chain")
    else:  # vòng tay
        p.add(tube([E.lerp(W, .84), E.lerp(W, .88)], .0305, n=14, sub=1, round_caps=False), "frame")


def grip_hand(p, H, side_, m="skin"):
    H = V(H)
    p.add(sell(H + V((0, -.016, .022)), (.076, .062, .042), .6, .7, rot=rot("X", 20)), m)
    for i in range(4):
        dx = side_ * (-.025 + i * .0167)
        p.add(tube([H + V((dx, -.022, .030)), H + V((dx, .018, .028)), H + V((dx, .034, -.002)), H + V((dx, .014, -.028))], .0098, n=8), m)
    p.add(tube([H + V((-side_ * .034, -.026, .012)), H + V((-side_ * .046, -.006, -.022)), H + V((-side_ * .030, .018, -.030))], .0125, n=8), m)


def open_hand(p, W, E, side_, m="skin"):
    W = V(W)
    d = (W - V(E)).normalized()
    c = W + d * .040
    across = V((0, 1, 0)).cross(d).normalized()
    p.add(sell(c, (.060, .044, .078), .7, .8, rot=rot("Y", math.degrees(math.atan2(d.x, d.z)))), m)
    for i in range(4):
        o = across * (-.022 + i * .0147)
        p.add(tube([c + o + d * .020, c + o * 1.25 + d * .070], .0095, n=8, sub=1), m)
    p.add(tube([c - across * side_ * .028, c - across * side_ * .058 + d * .038], .011, n=8, sub=1), m)


def thigh(p, Hp, K, side_):
    Hp, K = V(Hp), V(K)
    limb(p, [Hp, Hp.lerp(K, .5), K], [.086, .076, .063], "jeans", 16)
    p.add(sell(K, (.127, .127, .127), 1, 1), "jeans")
    o = V((side_, 0, 0))
    p.add(tube([Hp + o * .084, Hp.lerp(K, .5) + o * .075, K + o * .062], .0052, n=6), "jeans2")


def shin(p, K, A, side_):
    K, A = V(K), V(A)
    geo = tube([K, K.lerp(A, .5), A], [.061, .056, .047], n=16, sub=4)
    surf = Part("tmp", None)
    surf.add(geo, "jeans")
    surf.add(sell(K, (.127, .127, .127), 1, 1), "jeans")
    p.add(geo, "jeans")
    p.add(tube([A.lerp(K, .03), A.lerp(K, .15)], .054, n=14, sub=1, round_caps=False), "jeans2")
    # gối rách
    up = (K - A).normalized()
    front = (V((0, 1, .35)) - up * V((0, 1, .35)).dot(up)).normalized()
    q = K + front * .064 - up * .012
    stamp(p, [surf], q, front, up, [(-.038, .004), (-.020, .024), (.010, .018), (.040, .026), (.030, .000), (.042, -.018), (.006, -.014), (-.022, -.022)], "skin", offset=.004, cuts=3)
    for v in (.006, -.007):
        stamp(p, [surf], q, front, up, [(-.040, v + .002), (.042, v + .006), (.042, v + .001), (-.040, v - .003)], "tank", offset=.0065, cuts=4)


def dep(p, F, side_):
    """dép tổ ong huyền thoại"""
    F = V(F)
    p.add(sell(F + V((0, .022, -.040)), (.122, .268, .044), .35, .5), "sole")
    geo = sell(F + V((0, .076, -.012)), (.118, .140, .074), .75, .85, nu=10, nv=18)
    surf = Part("tmp", None)
    surf.add(geo, "sole")
    p.add(geo, "sole")
    for du, dv in ((-.030, .004), (0, .030), (.030, .004), (0, .000), (-.017, -.027), (.017, -.027), (-.017, .040), (.017, .040)):
        decal(p, [surf], circle(.0105, 6), lambda a, b, du=du, dv=dv: F + V((a + du, .076 + b + dv, .3)), -Z, "hex", offset=.0025, cuts=0)
    p.add(tube([F + V((-.058, .030, -.022)), F + V((-.054, -.070, .004)), F + V((0, -.098, .010)), F + V((.054, -.070, .004)), F + V((.058, .030, -.022))], .0115, n=8), "sole")
    p.add(sell(F + V((0, -.004, -.006)), (.082, .170, .060), .7, .8), "skin")


def pw(pts):
    def f(a):
        for (a0, v0), (a1, v1) in zip(pts, pts[1:]):
            if a0 <= a <= a1:
                return v0 + (v1 - v0) * (a - a0) / (a1 - a0)
        return pts[-1][1]
    return f


def dome_pt(c, radii, az, el):
    a, e = radians(az), radians(el)
    return V(c) + V((sin(a) * cos(e) * radii[0], cos(a) * cos(e) * radii[1], sin(e) * radii[2]))


def dome_geo(c, radii, low, thick, na=32, ne=7):
    grid = []
    for i in range(na + 1):
        az = 360 * i / na
        lo = low(abs((az + 180) % 360 - 180))
        grid.append([dome_pt(c, radii, az, lo + (89 - lo) * j / ne) for j in range(ne + 1)])
    return sheet(grid, thick)


def boy_head(face, hair, glasses, c):
    c = V(c)
    face.add(sell(c, (.240, .250, .272), .92, .96, nu=16, nv=26), "skin")
    face.add(sell(c + V((0, .028, -.066)), (.170, .172, .120), .85, .92), "skin")
    for s in (-1, 1):
        face.add(sell(c + V((s * .122, -.006, -.012)), (.034, .054, .074), .9, .9), "skin")
        face.add(sell(c + V((s * .137, -.002, -.012)), (.012, .028, .042), 1, 1), "skin2")
        face.add(sell(c + V((s * .047, .1185, .012)), (.050, .022, .036), 1, 1), "eye")
        face.add(sell(c + V((s * .045, .1290, .010)), (.022, .010, .024), 1, 1), "pupil")
        rise = .011 if s > 0 else 0.0
        face.add(tube([c + V((s * .082, .110, .050 + rise * .4)), c + V((s * .052, .126, .061 + rise)), c + V((s * .016, .128, .048 + rise * .6))], [.0060, .0078, .0046], n=6), "hairdark")
    face.add(sell(c + V((0, .128, -.026)), (.036, .048, .046), .9, .9), "skin2")
    face.add(sell(c + V((.006, .1180, -.069)), (.054, .016, .021), .7, .8), "teeth")
    face.add(tube([c + V((-.037, .114, -.062)), c + V((-.008, .1255, -.081)), c + V((.022, .127, -.079)), c + V((.046, .111, -.053))], .0066, n=6), "lip")
    face.add(sell(c + V((.138, -.006, -.046)), (.018, .018, .018), 1, 1), "chain")
    # kính đen gọng vàng (văng ra khi té)
    for s in (-1, 1):
        o = c + V((s * .051, .141, .013))
        glasses.add(sell(o, (.078, .016, .048), .45, .6), "lens")
        glasses.add(tube([o + V((cos(a) * .042, .005, sin(a) * .026)) for a in (2 * pi * j / 12 for j in range(13))], .0046, n=6, sub=1, round_caps=False), "chain")
        glasses.add(tube([c + V((s * .091, .141, .030)), c + V((s * .128, .078, .030)), c + V((s * .136, -.004, .012))], .0052, n=6), "chain")
    glasses.add(tube([c + V((-.012, .148, .026)), c + V((0, .154, .033)), c + V((.012, .148, .026))], .0048, n=6), "chain")
    # tóc: hai bên cạo sát, đỉnh nhuộm vàng vuốt ngược bay theo gió
    hair.add(dome_geo(c + V((0, -.004, .004)), (.127, .133, .142), pw([(0, 42), (50, 30), (80, 6), (105, 2), (140, -24), (180, -32)]), .010), "hairdark")
    cap, radii = c + V((0, -.006, .008)), (.134, .141, .152)
    hair.add(dome_geo(cap, radii, pw([(0, 45), (60, 40), (100, 36), (140, 22), (180, 12)]), .016), "hair")
    rnd = random.Random(11)
    for az in (-56, -37, -19, 0, 19, 37, 56):
        a, j = radians(az), rnd.uniform(-.018, .018)
        hair.add(tube([dome_pt(cap, radii, az, 47), c + V((sin(a) * .098, cos(a) * .072, .180 - abs(az) / 1100)),
                       c + V((sin(a) * .122, -.050, .180 - abs(az) / 800 + j)), c + V((sin(a) * .148, -.178 - j, .128 - abs(az) / 900 + j))],
                      [.022, .037, .027, .003], n=9, sub=4), "hair")
    for az in (-98, -70, 70, 98, -132, 132, -163, 163):
        a, j = radians(az), rnd.uniform(-.012, .018)
        hair.add(tube([dome_pt(cap, radii, az, 46), c + V((sin(a) * .140, cos(a) * .120 - .045, .108 + j)), c + V((sin(a) * .148, cos(a) * .120 - .138, .060 + j * 2))],
                      [.026, .023, .003], n=9, sub=4), "hair")
    for dx, h in ((-.034, -.020), (.000, .006), (.034, -.010)):  # mái vuốt
        hair.add(tube([c + V((dx + .006, .108, .100)), c + V((dx - .006, .150, .176 + h)), c + V((dx - .012, .082, .226 + h)), c + V((dx - .006, -.046, .222 + h)), c + V((dx + .022, -.150, .190 + h))],
                      [.019, .029, .028, .018, .003], n=9, sub=4), "hair")


BOY = {"H": (0, -.22, .875), "C": (0, -.115, 1.135), "N": (0, -.045, 1.295), "head": (0, -.004, 1.462)}


def boy():
    M = Model()
    M.node("Rider")
    M.node("Head", "Rider", BOY["head"])
    torso = M.part("Torso", "Rider")
    boy_torso(torso, BOY["H"], BOY["C"], BOY["N"])
    at = spine(BOY["H"], BOY["C"], BOY["N"], X)
    nc, x, f, up = at(1.0)
    for s, side_name in ((-1, "L"), (1, "R")):
        arm, leg = M.part("Arm" + side_name, "Rider"), M.part("Leg" + side_name, "Rider")
        S = nc + x * (s * .183) - up * .072
        H = V((s * .332, .358, 1.000))
        W = H + V((0, -.040, .028))
        E = ik(S, W, .270, .255, S + V((s * .30, -.15, -.22)))
        upper_arm(arm, S, E)
        forearm(arm, E, W, s)
        grip_hand(arm, H, s)
        Hp = V(BOY["H"]) + V((s * .095, 0, -.012))
        F = V((s * .218, .062, .420))
        A = F + V((0, -.038, .062))
        K = ik(Hp, A, .405, .395, Hp + V((s * .13, .8, .40)))
        thigh(leg, Hp, K, s)
        shin(leg, K, A, s)
        dep(leg, F, s)
    boy_head(M.part("Face", "Head"), M.part("Hair", "Head"), M.part("Glasses", "Head"), BOY["head"])
    return M


# ---------- thân ragdoll: mỗi mảnh nằm trong hệ trục của "xương" (xem ragdoll.gd) ----------
P = [V((x, 0, y)) for x, y in ((0, 1.75), (0, 1.45), (0, .9), (-.35, 1.2), (-.55, .9), (.35, 1.2), (.55, .9), (-.2, .5), (-.25, .08), (.2, .5), (.25, .08))]


def to_bone(part, a, b):
    up = (a - b).normalized()
    x = (X - up * X.dot(up)).normalized()
    f = x.cross(up)
    mid = (a + b) / 2
    part.verts = [V(((v - mid).dot(x), -(v - mid).dot(f), (v - mid).dot(up))) for v in part.verts]


def boy_ragdoll():
    M = Model()
    M.node("Parts")
    torso = M.part("Torso", "Parts")
    boy_torso(torso, P[2], (P[1] + P[2]) / 2, P[1])
    to_bone(torso, P[1], P[2])
    neck = M.part("Neck", "Parts")
    neck.add(tube([P[1] - V((0, 0, .05)), P[1].lerp(P[0], .72)], .052, n=12, sub=1), "skin")
    to_bone(neck, P[0], P[1])
    for s, side_name, el, ha, kn, fo in ((-1, "L", 3, 4, 7, 8), (1, "R", 5, 6, 9, 10)):
        u, l = M.part("ArmU" + side_name, "Parts"), M.part("ArmL" + side_name, "Parts")
        upper_arm(u, P[1] + V((s * .175, 0, -.065)), P[el])
        forearm(l, P[el], P[ha], s)
        open_hand(l, P[ha], P[el], s)
        to_bone(u, P[1], P[el])
        to_bone(l, P[el], P[ha])
        t, sh = M.part("LegU" + side_name, "Parts"), M.part("LegL" + side_name, "Parts")
        thigh(t, P[2] + V((s * .092, 0, -.012)), P[kn], s)
        F = P[fo] + V((0, .012, -.012))
        shin(sh, P[kn], F + V((0, -.038, .062)), s)
        dep(sh, F, s)
        to_bone(t, P[2], P[kn])
        to_bone(sh, P[kn], P[fo])
    return M


# ---------- CSGT ----------
OFF = {"H": (0, -.24, .945), "C": (0, -.145, 1.230), "N": (0, -.075, 1.400), "head": (0, -.036, 1.558)}
BROAD = [(t, w * 1.08, d * 1.08) for t, w, d in TORSO]
SHIELD = [(-.040, .040), (.040, .040), (.037, -.010), (0, -.046), (-.037, -.010)]


def officer_torso(p):
    at = spine(OFF["H"], OFF["C"], OFF["N"], X)
    geo = shell_geo(at, BROAD)
    surf = Part("tmp", None)
    surf.add(geo, "uniform")
    p.add(geo, "uniform")
    q, n, up = surf_pt(at, BROAD, .68, -pi / 2)
    stamp_text(p, [surf], q + up * .012, n, up, "CSGT", .112, "navy", width=.30, offset=.005)
    stamp(p, [surf], q - up * .070, n, up, [(-.140, .010), (.140, .010), (.140, -.012), (-.140, -.012)], "reflect", offset=.005, cuts=4)
    q, n, up = surf_pt(at, BROAD, .56, pi / 2)
    stamp(p, [surf], q, n, up, [(-.006, -.14), (.006, -.14), (.006, .17), (-.006, .17)], "uniform2", offset=.004, cuts=4)
    for i in range(4):
        stamp(p, [surf], q - up * .10 + up * (.075 * i), n, up, circle(.0095), "badge", offset=.007, cuts=0)
    for s in (-1, 1):
        q, n, up = surf_pt(at, BROAD, .74, pi / 2 - s * .62)
        stamp(p, [surf], q, n, up, [(-.040, .012), (.040, .012), (.040, -.008), (0, -.018), (-.040, -.008)], "uniform2", offset=.0045, cuts=2)
        q, n, up = surf_pt(at, BROAD, .93, pi / 2 - s * .62)
        stamp(p, [surf], q, n, up, [(-.022, .026), (.022, .030), (.026, -.022), (-.018, -.026)], "red", offset=.006, cuts=2)
        stamp(p, [surf], q, n, up, star(.011), "badge", offset=.009, cuts=0)
        # cầu vai
        c, x, f, up = at(.93)
        o = c + x * (s * .172) + up * .045
        R = rot("Y", s * 20)
        p.add(box(o, (.095, .062, .016), R), "red", bevel=.006)
        p.add(box(o + R @ V((0, 0, .010)), (.090, .012, .004), R), "badge")
        p.add(sell(o + R @ V((s * .024, .018, .012)), (.018, .018, .008), 1, 1), "badge")
    # thẻ tên, huy hiệu ngực
    q, n, up = surf_pt(at, BROAD, .66, pi / 2 + .62)
    stamp(p, [surf], q, n, up, SHIELD, "badge", offset=.006)
    stamp(p, [surf], q, n, up, [(a * .66, b * .66 + .004) for a, b in SHIELD], "red", offset=.009)
    q, n, up = surf_pt(at, BROAD, .66, pi / 2 - .62)
    stamp(p, [surf], q, n, up, [(-.035, .012), (.035, .012), (.035, -.012), (-.035, -.012)], "tank", offset=.006)
    # dây chéo + thắt lưng da nâu
    pts = [surf_pt(at, BROAD, .93 - .80 * k, pi / 2 - .70 + 1.40 * k, 1.045)[0] for k in (i / 8 for i in range(9))]
    p.add(tube(pts, .0115, n=8), "leather")
    p.add(shell_geo(at, BROAD, .07, .15, 1.085, steps=2), "leather")
    q, n, up = surf_pt(at, BROAD, .11, pi / 2, 1.10)
    p.add(sell(q, (.058, .018, .044), .45, .45), "badge")
    # còi + dây đỏ
    a = surf_pt(at, BROAD, .88, pi / 2 + .5, 1.03)[0]
    b = surf_pt(at, BROAD, .60, pi / 2 + .28, 1.09)[0]
    p.add(tube([a, a.lerp(b, .5) + V((-.015, .022, -.020)), b], .0048, n=6, sub=5), "red")
    p.add(tube([b + V((-.018, .004, 0)), b + V((.014, .004, 0))], .0115, n=10, sub=1), "chrome")
    # cổ
    c, x, f, up = at(1.0)
    p.add(tube([c - up * .04, c + up * .105], .056, n=14, sub=1), "skin")
    p.add(tube([c - up * .012, c + up * .028], .066, n=16, sub=1, round_caps=False), "uniform2")
    for s in (-1, 1):
        p.add(box(c + x * (s * .040) + f * .060 + up * .004, (.032, .010, .022), rot("Z", -s * 28)), "red", bevel=.003)
    c, x, f, up = at(0)
    p.add(sell(c - up * .008, (.298, .220, .160), .75, .85), "uniform2")


def officer_head(face, lid, c):
    c = V(c)
    face.add(sell(c, (.242, .248, .268), .90, .94, nu=16, nv=26), "skin")
    face.add(sell(c + V((0, .026, -.064)), (.196, .180, .126), .70, .85), "skin")
    for s in (-1, 1):
        face.add(sell(c + V((s * .122, -.008, -.014)), (.034, .054, .072), .9, .9), "skin")
        face.add(sell(c + V((s * .046, .1175, .006)), (.044, .022, .028), 1, 1), "eye")
        face.add(sell(c + V((s * .043, .1278, .004)), (.018, .010, .019), 1, 1), "pupil")
        face.add(tube([c + V((s * .086, .112, .052)), c + V((s * .050, .128, .046)), c + V((s * .014, .129, .030))], [.008, .011, .008], n=6), "mustache")
        face.add(tube([c + V((s * .004, .134, -.050)), c + V((s * .030, .131, -.056)), c + V((s * .056, .112, -.070))], [.0135, .0115, .003], n=8), "mustache")
    face.add(sell(c + V((0, .128, -.024)), (.040, .048, .050), .85, .9), "skin2")
    face.add(tube([c + V((-.032, .114, -.086)), c + V((0, .1215, -.078)), c + V((.032, .114, -.086))], .0058, n=6), "lip")
    face.add(dome_geo(c + V((0, -.006, .002)), (.126, .132, .140), pw([(0, 60), (70, 30), (95, 4), (140, -22), (180, -30)]), .009), "hairdark")
    # mũ bảo hiểm đội đúng luật, có chữ CSGT
    hc, hr = c + V((0, -.004, .028)), (.152, .162, .156)
    low = pw([(0, 22), (45, 14), (75, -8), (110, -18), (180, -20)])
    geo = dome_geo(hc, hr, low, .016, na=28, ne=6)
    surf = Part("tmp", None)
    surf.add(geo, "helmet")
    lid.add(geo, "helmet")
    rim = [dome_pt(hc, hr, az, low(abs((az + 180) % 360 - 180))) for az in range(0, 361, 15)]
    lid.add(tube(rim, .0095, n=8, sub=1, round_caps=False), "frame")

    def on(az, el):
        q = dome_pt(hc, hr, az, el)
        d = q - hc
        return q, V((d.x / hr[0] ** 2, d.y / hr[1] ** 2, d.z / hr[2] ** 2)).normalized(), Z

    q, n, up = on(0, 46)
    stamp(lid, [surf], q, n, up, SHIELD, "badge", offset=.010)
    stamp(lid, [surf], q, n, up, [(a * .68, b * .68 + .004) for a, b in SHIELD], "red", offset=.013)
    stamp(lid, [surf], q, n, up, star(.014, at=(0, .002)), "badge", offset=.016, cuts=0)
    for az in (100, -100, 180):
        q, n, up = on(az, 20 if az != 180 else 16)
        stamp_text(lid, [surf], q, n, up, "CSGT", .050, "navy", width=.13, offset=.011, cuts=1)
    for az in (100, -100):
        q, n, up = on(az, -2)
        stamp(lid, [surf], q, n, up, [(-.075, .008), (.075, .008), (.075, -.006), (-.075, -.006)], "reflect", offset=.011, cuts=2)
    for s in (-1, 1):
        lid.add(tube([c + V((s * .136, .000, -.004)), c + V((s * .100, .062, -.104)), c + V((0, .092, -.138))], .0072, n=6), "frame")


def officer(M):
    M.node("Officer", "Bike")
    M.node("OfficerHead", "Officer", OFF["head"])
    torso = M.part("OfficerTorso", "Officer")
    officer_torso(torso)
    at = spine(OFF["H"], OFF["C"], OFF["N"], X)
    nc, x, f, up = at(1.0)
    arms, legs = M.part("OfficerArms", "Officer"), M.part("OfficerLegs", "Officer")
    for s in (-1, 1):
        S = nc + x * (s * .200) - up * .078
        H = V((s * .358, .398, 1.100))
        W = H + V((0, -.046, .030))
        E = ik(S, W, .290, .270, S + V((s * .32, -.14, -.22)))
        arms.add(sell(S, (.136, .130, .130), .9, .9), "uniform")
        limb(arms, [S, S.lerp(E, .5), E], [.067, .056, .048], "uniform")
        arms.add(sell(E, (.096, .096, .096), 1, 1), "uniform")
        limb(arms, [E, E.lerp(W, .5), W], [.047, .043, .033], "uniform")
        arms.add(tube([E.lerp(W, .76), W.lerp(E, -.04)], [.038, .042], n=14, sub=1, round_caps=False), "glove")
        grip_hand(arms, H, s, "glove")
        patch = S.lerp(E, .42) + V((s * .056, 0, .006))
        arms.add(sell(patch, (.014, .050, .060), .5, .6), "red")
        arms.add(sell(patch + V((s * .007, 0, 0)), (.008, .026, .026), 1, 1), "badge")
        Hp = V(OFF["H"]) + V((s * .100, 0, -.012))
        F = V((s * .250, .000, .472))
        A = F + V((0, -.035, .075))
        K = ik(Hp, A, .420, .405, Hp + V((s * .15, .8, .40)))
        limb(legs, [Hp, Hp.lerp(K, .5), K], [.090, .080, .067], "uniform2", 16)
        legs.add(sell(K, (.134, .134, .134), 1, 1), "uniform2")
        limb(legs, [K, K.lerp(A, .5), A], [.066, .060, .050], "uniform2", 16)
        limb(legs, [K.lerp(A, .42), K.lerp(A, .72), A], [.066, .062, .056], "boot", 16)
        legs.add(tube([K.lerp(A, .40), K.lerp(A, .46)], .070, n=16, sub=1, round_caps=False), "boot")
        legs.add(sell(F + V((0, .030, -.005)), (.122, .262, .100), .55, .7), "boot")
        legs.add(sell(F + V((0, .030, -.048)), (.130, .272, .032), .35, .5), "rubber")
    officer_head(M.part("OfficerFace", "OfficerHead"), M.part("Helmet", "OfficerHead"), OFF["head"])
