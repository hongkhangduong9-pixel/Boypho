import os, numpy as np
from PIL import Image, ImageDraw
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_models.py")).read()
a = src.index("        col, _, rough, em = M[m]"); b = src.index("    return Image.fromarray(img)")
src = src.replace("Q[k].mean(0), m)", "Q[k], m)")[:]
a = src.index("        col, _, rough, em = M[m]"); b = src.index("    return Image.fromarray(img)")
src = src[:a] + '''        col, _, rough, em = M[m]
        uu, ww = u[ok][:, None], w[ok][:, None]
        n = uu*nn[0] + ww*nn[1] + (1-uu-ww)*nn[2]
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        spec = np.clip(n @ ((L+eye)/np.linalg.norm(L+eye)), 0, 1)[:, None]**45*(1-rough)
        rim = (1-np.clip(np.abs(n @ eye), 0, 1))[:, None]**3*.35
        lit = 1.15 if em else .28+.78*np.clip(n @ L, 0, 1)[:, None]
        zb[y[ok], x[ok]] = z[ok]
        img[y[ok], x[ok]] = np.clip(np.array(col)*lit + spec*.8 + rim*np.array([.3, .6, 1]), 0, 1)*255
''' + src[b:]
exec(src.split('if __name__')[0])
M.update(carbon=((.07,.075,.09),.7,.3,0), gold=((1,.66,.18),1,.22,0), wood=((.27,.16,.09),0,.9,0),
         leaf=((.05,.3,.16),0,.8,0), leaf2=((.14,.46,.2),0,.8,0), wall=((.83,.55,.3),0,.85,0), teal=((.08,.42,.45),0,.7,0))


def spline(p, k=6):
    p = np.array(p, float); p = np.vstack([2*p[0]-p[1], p, 2*p[-1]-p[-2]]); o = []
    for i in range(1, len(p)-2):
        a, b, c, d = p[i-1:i+3]
        for t in np.arange(k)/k:
            o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.array(o+[p[-2]])


def loft(s, m, st, e=.7):  # hàng: z, y, nửa rộng, nửa cao
    q = spline(st); v = np.linspace(-np.pi, np.pi, 29)
    z, y, w, h = q.T[:, :, None]
    P = np.stack([w*S(np.cos(v), e), y+h*S(np.sin(v), e), z+0*v], -1)
    n = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))
    out = P - np.stack([0*z, y, z], -1)
    n *= np.sign((n*out).sum(-1, keepdims=True).sum(1, keepdims=True)+1e-9)
    s.grid(m, P, n)
    for i, d in ((0, -1), (-1, 1)):
        c = np.array([0, q[i, 1], q[i, 0]])
        s.grid(m, np.stack([P[i], np.tile(c, (29, 1))]), np.tile([0, 0, d], (2, 29, 1)).astype(float))


def tube(s, m, pts):  # hàng: x, y, z, bán kính
    q = spline(pts); P, R = q[:, :3], np.abs(q[:, 3:]); T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    X = np.cross(T, [.31, .2, .93]); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(T, X)
    v = np.linspace(0, 2*np.pi, 15)[None, :, None]
    n = np.cos(v)*X[:, None] + np.sin(v)*Y[:, None]
    s.grid(m, P[:, None] + n*R[:, None], n)
    for i in (0, -1): s.ell(m, [2*R[i, 0]]*3, P[i], 1, 1)


def wheel(s, at, R):
    at = np.array(at, float)
    s.torus("black", R-.085, .09, at); s.torus("gold", R-.17, .022, at); s.torus("neon", R-.135, .009, at+[.06, 0, 0]); s.torus("neon", R-.135, .009, at-[.06, 0, 0])
    s.torus("chrome", R*.3, .018, at); s.ell("chrome", (.2, .1, .1), at, 1, 1)
    for k in range(6):
        for d in (-.2, .2):
            a = k*np.pi/3
            s.rod("gold", at, at+np.array([0, np.cos(a+d), np.sin(a+d)])*(R-.17), .012)


N.loft, N.tube, N.wheel = loft, tube, wheel


def bike(police=False):
    p, p2 = ("white", "blue") if police else ("red", "carbon")
    root = N("MotorcycleVisual"); ch = N("Chassis", up=root); fk = N("FrontForkAssembly", (0, 0, -.5), root)
    N("RearWheel", (0, .3, .66), ch).wheel((0, .3, .66), .31)
    N("FrontWheel", (0, .29, -.68), fk).wheel((0, .29, -.68), .3)
    part = lambda n: N(n, up=ch)
    part("BodyMain").loft(p, [(-.48,.83,.09,.09), (-.3,.87,.21,.17), (-.08,.86,.19,.15), (.1,.79,.11,.07), (.2,.77,.05,.03)])
    part("BodyWing").loft(p, [(-.54,.68,.04,.08), (-.38,.57,.2,.2), (-.08,.48,.21,.15), (.22,.46,.07,.06)], .5)
    part("TailFairing").loft(p, [(.2,.77,.09,.05), (.44,.83,.15,.09), (.68,.91,.11,.07), (.9,.99,.015,.015)], .6)
    ch.loft("black", [(0,.9,.09,.02), (.24,.86,.13,.045), (.52,.92,.09,.035)])
    ch.ell("carbon", (.3,.3,.42), (0,.43,.02), .4, .4)
    for k in range(5): ch.ell("chrome", (.36,.016,.28), (0,.33+k*.05,.02))
    for x in (-1, 1):
        ch.tube("chrome", [(x*.13,.3,.66,.035), (x*.13,.4,.35,.045), (x*.11,.52,.08,.04)])
        ch.tube("neon", [(x*.2,.6,-.42,.008), (x*.218,.5,-.1,.014), (x*.12,.45,.2,.006)])
        ch.tube(p2, [(x*.19,.91,-.34,.01), (x*.19,.92,-.1,.025), (x*.1,.84,.12,.006)])
        fk.tube("gold", [(x*.13,.29,-.68,.035), (x*.13,.68,-.57,.038), (x*.12,1.02,-.47,.028)])
        fk.tube("black", [(x*.1,1.08,-.45,.022), (x*.4,1.06,-.42,.028)])
        fk.tube("chrome", [(x*.24,1.09,-.47,.01), (x*.36,1.22,-.52,.01)])
        fk.ell(p, (.15,.08,.05), (x*.39,1.24,-.52), .6, .6)
        fk.ell("lamp", (.1,.04,.04), (x*.07,.93,-.75), .7, .7, )
    ch.tube("chrome", [(.17,.38,-.22,.03), (.21,.27,.15,.035), (.23,.34,.42,.05), (.24,.5,.88,.08)])
    ch.ell("black", (.1,.1,.04), (.24,.51,.95), 1, 1)
    fk.loft(p, [(-.77,.91,.025,.03), (-.68,.94,.16,.12), (-.54,.96,.17,.14), (-.44,.98,.08,.06)], .6)
    fk.loft("glass", [(-.66,1.07,.12,.015), (-.55,1.13,.11,.06), (-.45,1.17,.06,.02)])
    fk.loft(p, [(-.99,.52,.03,.012), (-.86,.63,.09,.025), (-.68,.67,.11,.025), (-.48,.6,.07,.015)])
    part("Taillight").ell("tail", (.16,.05,.05), (0,.96,.88))
    ri = N("Rider", up=root); shirt = "police" if police else "carbon"
    ri.tube(shirt, [(0,.95,.26,.13), (0,1.1,.17,.125), (0,1.27,.02,.17), (0,1.38,-.07,.09)])
    ri.tube("neon" if not police else "white", [(0,1.04,.33,.012), (0,1.2,.23,.02), (0,1.38,.1,.012)])
    for x in (-1, 1):
        ri.tube("jean", [(x*.1,.93,.25,.1), (x*.22,.8,-.04,.085), (x*.25,.73,-.2,.07), (x*.245,.54,-.11,.06), (x*.24,.34,0,.048)])
        ri.loft_at = None
        ri.ell("white", (.12,.1,.26), (x*.24,.3,-.06), .6, .6); ri.ell(p, (.125,.03,.27), (x*.24,.26,-.06), .4, .5)
        ri.tube(shirt, [(x*.14,1.32,-.02,.085), (x*.28,1.18,-.13,.062), (x*.31,1.1,-.28,.05), (x*.33,1.08,-.4,.036)])
        ri.ell("black", (.09,.08,.12), (x*.34,1.07,-.43), .8, .8)
    N("Helmet", up=ri).ell("blue" if police else "yellow", (.33,.33,.37), (0,1.56,-.09), 1, 1)
    hs = N("HelmetStripe", up=ri); hs.ell("white", (.06,.336,.376), (0,1.562,-.09), 1, 1)
    N("Visor", up=ri).ell("glass", (.3,.12,.16), (0,1.55,-.22), .8, .8)
    if police:
        for x, m in ((-.13,"tail"), (.13,"neon")): ch.ell(m, (.16,.11,.12), (x,1.14,.78), .5, .5)
        ch.tube("chrome", [(0,.9,.75,.025), (0,1.12,.78,.02)])
        for x in (-.22,.22): ch.ell("white", (.14,.24,.34), (x,.68,.6), .3, .3)
    return root


def car():
    r = N("Car")
    r.loft("blue", [(-1.88,.66,.66,.18), (-1.65,.68,.89,.29), (-1,.7,.93,.3), (0,.64,.89,.26), (.95,.65,.94,.27), (1.6,.58,.88,.2), (1.92,.5,.62,.11)], .45)
    r.loft("glass", [(-1.25,.93,.68,.03), (-.75,1.13,.72,.24), (-.1,1.17,.73,.27), (.4,1.08,.71,.2), (.95,.88,.68,.03)], .6)
    r.loft("carbon", [(-.78,1.35,.45,.02), (-.25,1.44,.58,.035), (.22,1.35,.48,.02)])
    r.ell("black", (1.0,.2,.1), (0,.48,1.88), .4, .3); r.ell("carbon", (1.7,.09,.3), (0,.3,1.75), .3, .3)
    r.ell("blue", (1.7,.06,.3), (0,1.12,-1.82), .4, .3)
    for x in (-1, 1):
        r.tube("lamp", [(x*.3,.63,1.9,.02), (x*.58,.66,1.84,.045), (x*.76,.69,1.68,.015)])
        r.tube("tail", [(x*.12,.82,-1.88,.03), (x*.7,.82,-1.82,.035)])
        r.tube("chrome", [(x*.7,.95,.9,.014), (x*.68,1.25,.3,.016), (x*.62,1.38,-.3,.016), (x*.68,1.1,-1.05,.014)])
        r.tube("neon", [(x*.9,.34,-.75,.02), (x*.9,.34,.75,.02)])
        r.ell("blue", (.24,.13,.14), (x*.98,.98,.72), .7, .7)
        r.ell("carbon", (.08,.34,.08), (x*.55,.98,-1.8), .3, .3)
        for z in (-1.15, 1.15):
            r.tube("black", [(x*.9,.36+.45*np.sin(t),z+.45*np.cos(t),.055) for t in np.linspace(0, np.pi, 7)])
            r.wheel((x*.91,.36,z), .37)
    return r


def truck():  # khớp Marker3D: sàn y=1.2, dốc sau z 5.5..10.5
    r = N("Truck")
    r.ell("carbon", (2.2,.3,13), (0,.82,-1.2), .08, .08); r.ell("chrome", (2.4,.12,9.2), (0,1.14,.9), .08, .08)
    r.loft("teal", [(-8.4,1.4,.95,.55), (-8.1,1.65,1.15,.9), (-7.1,1.7,1.18,.95), (-5.7,1.7,1.15,.95)], .3)
    r.ell("glass", (2.0,.72,.1), (0,2.1,-8.28), .2, .3)
    r.loft("yellow", [(5.5,1.14,1.1,.06), (8,.6,1.1,.06), (10.5,.05,1.1,.04)], .2)
    r.loft("yellow", [(-4.7,1.49,1.1,.06), (-4.1,1.3,1.1,.05), (-3.5,1.16,1.1,.04)], .2)
    for x in (-1, 1):
        r.tube("neon", [(x*1.22,1.2,-3.5,.035), (x*1.22,1.2,5.5,.035)])
        r.ell("lamp", (.35,.18,.1), (x*.7,1.05,-8.45)); r.ell("tail", (.3,.14,.08), (x*.85,.85,5.35))
        for z in (-7, 2.8, 4.2): r.wheel((x*1.12,.5,z), .52)
    return r


def ramp(name, L, H):
    r = N(name)
    st = [(L/2 - t*L, H*t**1.6/2+.02, 1.25, H*t**1.6/2+.02) for t in np.linspace(0, 1, 7)]
    r.loft("carbon", st, .15)
    for x in (-1, 1): r.tube("neon", [(x*1.27, 2*s[1]+.03, s[0], .045) for s in st])
    for t in (.3, .55, .8):
        for x in (-1, 1): r.tube("yellow", [(0, H*t**1.6+.09, L/2-t*L-.12, .04), (x*.75, H*(t-.1)**1.6+.09, L/2-(t-.1)*L, .04)])
    return r


def dog():
    r = N("Dog")
    r.tube("fur", [(-.45,.6,0,.09), (-.28,.58,0,.19), (-.02,.55,0,.15), (.22,.57,0,.22), (.36,.67,0,.13), (.5,.86,0,.1)])
    r.ell("fur", (.34,.3,.3), (.54,.91,0), 1, 1)
    r.tube("white", [(.62,.87,0,.1), (.82,.83,0,.055)]); r.ell("black", (.07,.07,.09), (.87,.85,0), 1, 1)
    r.tube("white", [(.2,.44,0,.09), (.4,.6,0,.08)]); r.torus("red", .12, .025, (.43,.76,0))
    r.tube("fur", [(-.44,.64,0,.06), (-.62,.82,0,.055), (-.62,1.02,0,.035), (-.5,1.08,0,.012)])
    for z in (-1, 1):
        r.ell("black", (.045,.055,.045), (.68,.96,z*.085), 1, 1)
        r.tube("fur", [(.5,1.0,z*.09,.065), (.45,1.13,z*.13,.04), (.43,1.22,z*.15,.006)])
        r.tube("fur", [(-.3,.55,z*.12,.1), (-.2,.34,z*.14,.055), (-.36,.2,z*.14,.042), (-.28,.05,z*.14,.04)])
        r.tube("fur", [(.24,.5,z*.12,.085), (.28,.28,z*.13,.048), (.31,.06,z*.13,.042)])
        for x in (-.25, .35): r.ell("white", (.14,.09,.12), (x,.045,z*.135), .8, .8)
    return r


def lamp():
    r = N("StreetLamp")
    r.tube("carbon", [(0,0,0,.14), (0,.4,0,.08), (0,3.6,0,.06), (.15,4.35,0,.05), (.7,4.65,0,.045), (1.2,4.55,0,.04)])
    r.ell("chrome", (.6,.16,.3), (1.25,4.52,0), .7, .7); r.ell("lamp", (.46,.07,.22), (1.25,4.43,0), .5, .5)
    r.torus("neon", .1, .02, (0,.5,0)); return r


def foliage(r, c, rad, seed):
    g = np.random.default_rng(seed)
    for i in range(16):
        p = np.array(c) + g.normal(0, rad*.45, 3)*[1, .6, 1]
        r.ell("leaf2" if p[1] > c[1] else "leaf", [rad*g.uniform(.6, 1)]*3, p, 1, 1)


def tree():
    r = N("Tree")
    r.tube("wood", [(0,0,0,.34), (.05,.5,0,.2), (-.08,1.6,0,.16), (0,2.5,0,.12)])
    for i, (x, z) in enumerate([(-.9,.2), (.9,-.2), (0,.5)]):
        r.tube("wood", [(0,1.9,0,.1), (x*.6,2.6,z*.6,.07), (x,3.1,z,.04)]); foliage(r, (x,3.3,z), .95, i)
    return r


def branch():
    r = N("FallenBranch")
    r.tube("wood", [(-1.15,.18,.1,.17), (-.4,.3,-.05,.14), (.4,.22,.08,.11), (1.15,.3,-.1,.05)])
    for i, x in enumerate((-.65, .15, .8)):
        r.tube("wood", [(x,.25,0,.07), (x+.15,.55,.25,.04), (x+.3,.75,.3,.012)]); foliage(r, (x+.28,.68,.25), .32, i+5)
    return r


def pothole():
    r = N("Pothole"); g = np.random.default_rng(2)
    r.ell("black", (1.9,.05,1.6), (0,.02,0), 1, 1)
    for i in range(14):
        a = i*np.pi/7
        r.ell("carbon", g.uniform(.12,.34,3)*[1,.5,1], (np.cos(a)*.95, .06, np.sin(a)*.8), .5, .6)
    for x in (-.95, .95):
        r.ell("black", (.42,.07,.42), (x,.04,.55), .3, .3)
        r.tube("orange", [(x,.08,.55,.15), (x,.4,.55,.09), (x,.68,.55,.025)])
        r.torus_y = None; r.tube("white", [(x,.32,.55,.115), (x,.43,.55,.092)])
    return r


def house():
    r = N("Shophouse")
    r.ell("wall", (4,6.4,3.6), (0,3.2,0), .06, .06); r.ell("teal", (4.3,.25,3.9), (0,6.5,0), .2, .2)
    for y in (2.6, 4.6):
        r.ell("carbon", (3.9,.12,.6), (0,y-.55,1.95), .2, .2)
        r.tube("chrome", [(-1.9,y-.05,2.2,.03), (1.9,y-.05,2.2,.03)])
        for x in np.linspace(-1.8, 1.8, 9): r.rod("chrome", (x,y-.55,2.2), (x,y-.05,2.2), .018)
        for x in (-1, 1):
            r.ell("lamp" if (x > 0) == (y > 3) else "glass", (1.1,1.1,.08), (x,y,1.81), .15, .15)
            r.ell("wood", (.07,1.14,.12), (x,y,1.83), .2, .2)
    r.ell("black", (2.8,1.5,.1), (0,.75,1.8), .1, .1)
    for i in range(9): r.ell("red" if i % 2 else "white", (.45,.1,1.0), (-1.8+i*.45,1.75,2.2), .4, .3)
    r.ell("carbon", (2.6,.5,.12), (0,2.0+3.7,1.85), .2, .2)
    r.tube("neon", [(-1.1,5.7,1.95,.04), (1.1,5.7,1.95,.04)])
    return r


if __name__ == "__main__":
    out = os.path.dirname(os.path.abspath(__file__))
    models = [("bike", bike(), -.75), ("police_bike", bike(True), .9), ("car", car(), .9), ("truck", truck(), -1.2),
              ("noodle_cart", cart(), 1.1), ("dog", dog(), 1.0), ("barrier", barrier(), 1.3), ("pothole", pothole(), 1.0),
              ("fallen_branch", branch(), 1.2), ("ramp_small", ramp("RampSmall", 3.6, .85), .7), ("ramp_big", ramp("RampBig", 6, 1.9), .7),
              ("street_lamp", lamp(), 1.4), ("tree", tree(), 1.2), ("shophouse", house(), 1.6)]
    sheet = Image.new("RGB", (1500, 2000), (18, 22, 40))
    for i, (name, root, front) in enumerate(models):
        save(root, f"{out}/{name}.glb")
        im = render(root, front, 1000, 800).resize((500, 400), Image.LANCZOS)
        ImageDraw.Draw(im).text((12, 10), name, fill="white")
        sheet.paste(im, (i % 3 * 500, i // 3 * 400))
    sheet.save(f"{out}/preview.png")
