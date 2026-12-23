import json, struct, os
import numpy as np
from PIL import Image, ImageDraw

# name: (rgb, metallic, roughness, emissive)
M = dict(red=((.85,.04,.06),.6,.18,0), black=((.025,.025,.03),.1,.6,0), chrome=((.82,.85,.9),1,.16,0),
 glass=((.03,.1,.18),.9,.05,0), white=((.92,.93,.95),.1,.35,0), blue=((.02,.2,.8),.6,.18,0),
 yellow=((1,.68,.02),.3,.3,0), orange=((1,.3,.02),.1,.4,0), skin=((.85,.55,.38),0,.7,0),
 jean=((.06,.13,.3),0,.85,0), fur=((.72,.43,.15),0,.9,0), police=((.82,.7,.25),0,.8,0),
 lamp=((1,.92,.65),0,.2,4), tail=((1,.03,.03),0,.2,3), neon=((.05,.85,1),0,.2,3))
S = lambda x, e: np.sign(x) * np.abs(x) ** e


class N:
    def __init__(s, name, at=(0, 0, 0), up=None):
        s.name, s.at, s.kids, s.parts = name, np.array(at, float), [], {}
        if up: up.kids.append(s)
        s.up = up

    def grid(s, m, P, Nn):
        U, V = P.shape[:2]
        P, Nn = P.reshape(-1, 3) - s.at, Nn.reshape(-1, 3)
        Nn = Nn / (np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9)
        p, n, idx = s.parts.setdefault(m, [[], [], []])
        o = len(p)
        p.extend(P); n.extend(Nn)
        for i in range(U - 1):
            for j in range(V - 1):
                a, b, c, d = i*V+j, (i+1)*V+j, (i+1)*V+j+1, i*V+j+1
                for t in ((a, b, c), (a, c, d)):
                    g = np.cross(P[t[1]]-P[t[0]], P[t[2]]-P[t[0]])
                    if np.linalg.norm(g) < 1e-10: continue
                    if g @ Nn[list(t)].sum(0) < 0: t = (t[0], t[2], t[1])
                    idx.extend(o + k for k in t)

    # superellipsoid: e nhỏ = hộp bo góc, e = 1 = cầu
    def ell(s, m, size, at, e1=.3, e2=.3, R=np.eye(3)):
        u, v = np.meshgrid(np.linspace(-np.pi/2, np.pi/2, 11 if max(size) >= .2 else 7), np.linspace(-np.pi, np.pi, 19 if max(size) >= .2 else 11), indexing="ij")
        a = np.array(size) / 2
        cu, su, cv, sv = np.cos(u), np.sin(u), np.cos(v), np.sin(v)
        P = np.stack([S(cu, e1)*S(cv, e2), S(su, e1), S(cu, e1)*S(sv, e2)], -1) * a
        Q = np.stack([S(cu, 2-e1)*S(cv, 2-e2), S(su, 2-e1), S(cu, 2-e1)*S(sv, 2-e2)], -1) / a
        s.grid(m, P @ R.T + at, Q @ R.T)

    def rod(s, m, a, b, r):
        a, b = np.array(a, float), np.array(b, float)
        y = (b - a) / np.linalg.norm(b - a)
        x = np.cross(y, [0, 0, 1] if abs(y[2]) < .9 else [1, 0, 0]); x /= np.linalg.norm(x)
        s.ell(m, (2*r, np.linalg.norm(b-a) + r, 2*r), (a+b)/2, .2, 1, np.column_stack([x, y, np.cross(x, y)]))

    def torus(s, m, R, r, at):
        u, v = np.meshgrid(np.linspace(0, 2*np.pi, 29), np.linspace(0, 2*np.pi, 11), indexing="ij")
        n = np.stack([np.sin(v), np.cos(v)*np.cos(u), np.cos(v)*np.sin(u)], -1)
        c = np.stack([0*u, np.cos(u), np.sin(u)], -1) * R
        s.grid(m, c + n*r + at, n)

    def wheel(s, at, R):
        at = np.array(at, float)
        s.torus("black", R-.085, .085, at); s.torus("chrome", R-.17, .022, at); s.torus("neon", R-.13, .008, at)
        s.rod("chrome", at-[.09, 0, 0], at+[.09, 0, 0], .05)
        for k in range(6):
            a = k*np.pi/3
            s.rod("chrome", at, at + np.array([0, np.cos(a), np.sin(a)])*(R-.17), .016)


def bike(police=False):
    paint = "white" if police else "red"
    root = N("MotorcycleVisual")
    ch = N("Chassis", up=root)
    fk = N("FrontForkAssembly", (0, 0, -.5), root)
    N("RearWheel", (0, .3, .66), ch).wheel((0, .3, .66), .30)
    N("FrontWheel", (0, .29, -.68), fk).wheel((0, .29, -.68), .29)
    part = lambda n: N(n, up=ch)
    part("BodyMain").ell(paint, (.38, .28, .6), (0, .76, -.14), .7, .6)
    part("BodyWing").ell(paint, (.44, .2, .44), (0, .56, -.24), .5, .5)
    part("TailFairing").ell(paint, (.28, .17, .56), (0, .78, .52), .7, .6)
    ch.ell("black", (.25, .11, .6), (0, .83, .25), .5, .5)
    ch.ell("black", (.32, .3, .4), (0, .44, .02))
    for k in range(4): ch.ell("chrome", (.37, .022, .3), (0, .36+k*.055, .02))
    for x in (-.14, .14):
        ch.rod("chrome", (x, .3, .66), (x*.8, .46, .08), .032)
        fk.rod("chrome", (x*.8, .29, -.68), (x*.8, 1.0, -.48), .034)
    ch.rod("chrome", (.2, .4, .05), (.22, .42, .8), .055)
    fk.ell(paint, (.2, .09, .46), (0, .62, -.68), .8, .8)
    fk.ell(paint, (.34, .28, .24), (0, .93, -.54), .7, .7)
    fk.ell("lamp", (.19, .13, .07), (0, .93, -.66), 1, .7)
    fk.rod("black", (-.4, 1.07, -.45), (.4, 1.07, -.45), .025)
    for x in (-.38, .38):
        fk.rod("chrome", (x*.7, 1.07, -.47), (x, 1.24, -.5), .01)
        fk.ell("chrome", (.14, .08, .04), (x, 1.25, -.5), .7, .7)
    part("Taillight").ell("tail", (.2, .07, .05), (0, .79, .81))
    ri = N("Rider", up=root)
    shirt = "police" if police else "black"
    ri.ell("jean", (.34, .2, .28), (0, .92, .24), .8, .8)
    ri.rod(shirt, (0, .98, .22), (0, 1.33, -.03), .16)
    for x in (-1, 1):
        ri.rod("jean", (x*.13, .9, .24), (x*.25, .72, -.2), .075)
        ri.rod("jean", (x*.25, .72, -.2), (x*.24, .34, -.02), .06)
        ri.ell("white", (.13, .11, .25), (x*.24, .3, -.07), .6, .6)
        ri.rod(shirt, (x*.19, 1.3, 0), (x*.3, 1.13, -.18), .055)
        ri.rod("skin", (x*.3, 1.13, -.18), (x*.32, 1.08, -.43), .042)
    hm = "blue" if police else "yellow"
    N("Helmet", up=ri).ell(hm, (.34, .33, .36), (0, 1.55, -.09), 1, 1)
    N("HelmetStripe", up=ri).ell("white", (.07, .336, .366), (0, 1.555, -.09), 1, 1)
    N("Visor", up=ri).ell("glass", (.29, .13, .14), (0, 1.54, -.23), .8, .8)
    if police:
        for x, m in ((-.12, "tail"), (.12, "neon")): ch.ell(m, (.14, .12, .12), (x, 1.02, .66), .6, .6)
        ch.rod("chrome", (0, .8, .66), (0, 1.0, .66), .025)
    return root


def car():
    r = N("Car")
    r.ell("blue", (1.82, .56, 3.7), (0, .62, 0), .35, .25)
    r.ell("glass", (1.6, .62, 2.0), (0, 1.08, -.25), .6, .4)
    r.ell("blue", (1.46, .12, 1.25), (0, 1.41, -.3), .7, .4)
    r.ell("black", (.9, .2, .1), (0, .6, 1.84))
    r.ell("chrome", (1.84, .14, .2), (0, .4, 1.8), .5, .3)
    r.ell("white", (.5, .15, .04), (0, .42, 1.91))
    for x in (-1, 1):
        r.ell("lamp", (.42, .14, .12), (x*.58, .71, 1.8), .7, .5)
        r.ell("tail", (.4, .12, .1), (x*.58, .73, -1.81), .5, .5)
        r.ell("blue", (.22, .14, .14), (x*.98, 1.0, .65), .7, .7)
        for z in (-1.15, 1.15):
            r.ell("black", (.14, .82, .9), (x*.87, .42, z), 1, 1)
            r.wheel((x*.9, .36, z), .36)
    return r


def cart():
    r = N("Cart")
    r.ell("chrome", (1.5, .75, 1.7), (0, .68, 0), .15, .15)
    r.ell("red", (1.54, .2, 1.74), (0, .62, 0), .15, .15)
    r.ell("glass", (1.3, .42, .6), (0, 1.27, .45), .2, .2)
    for x in (-.68, .68):
        r.wheel((x*1.18, .3, .35), .3); r.wheel((x*1.1, .2, -.6), .2)
        for z in (-.75, .75): r.rod("chrome", (x, 1.0, z), (x, 2.1, z), .03)
        r.ell("tail", (.26, .34, .26), (x, 1.76, .92), .9, 1)
        r.ell("chrome", (.42, .36, .42), (x*.5, 1.22, -.35), .2, 1)
    for i in range(7):
        r.ell("white" if i % 2 else "red", (.27, .2, 2.0), (-.78+i*.26, 2.18, 0), .8, .2)
    r.ell("yellow", (1.2, .3, .06), (0, 2.14, 1.04), .2, .2)
    return r


def dog():
    r = N("Dog")
    r.ell("fur", (.74, .4, .34), (-.05, .55, 0), .8, .8)
    r.ell("fur", (.36, .44, .4), (.22, .57, 0), 1, 1)
    r.rod("fur", (.3, .65, 0), (.5, .86, 0), .11)
    r.ell("fur", (.36, .31, .3), (.55, .9, 0), 1, 1)
    r.ell("white", (.24, .15, .18), (.73, .85, 0), .8, .8)
    r.ell("black", (.07, .07, .09), (.85, .88, 0), 1, 1)
    r.torus("red", .12, .03, (.4, .74, 0))
    r.rod("fur", (-.4, .62, 0), (-.62, .95, 0), .05)
    for z in (-.11, .11):
        r.ell("black", (.05, .06, .05), (.69, .95, z*.8), 1, 1)
        r.ell("fur", (.1, .22, .07), (.48, 1.08, z*1.1), 1, .6)
        for x in (-.3, .25):
            r.rod("fur", (x, .48, z), (x+.04, .08, z), .055)
            r.ell("white", (.16, .1, .12), (x+.07, .05, z), .8, .8)
    return r


def barrier():
    r = N("Barrier")
    for y in (.5, .84):
        for i in range(8):
            r.ell("orange" if (i + (y > .6)) % 2 else "white", (.24, .24, .1), (-.84+i*.24, y, 0), .2, .2)
    for x in (-.96, .96):
        r.rod("chrome", (x, 0, 0), (x, 1.0, 0), .05)
        r.ell("black", (.2, .1, .6), (x, .05, 0))
        r.ell("lamp", (.2, .2, .2), (x, 1.12, 0), 1, 1)
    return r


def save(root, path):
    g = dict(asset={"version": "2.0"}, scene=0, scenes=[{"nodes": [0]}], nodes=[], meshes=[], materials=[],
             accessors=[], bufferViews=[], extensionsUsed=["KHR_materials_emissive_strength"])
    for name, (c, met, rough, em) in M.items():
        m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*c, 1], "metallicFactor": met, "roughnessFactor": rough}}
        if em:
            m["emissiveFactor"] = list(c)
            m["extensions"] = {"KHR_materials_emissive_strength": {"emissiveStrength": em}}
        g["materials"].append(m)
    blob = bytearray()

    def acc(a, kind, ctype, target):
        g["bufferViews"].append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target))
        blob.extend(a.tobytes())
        d = dict(bufferView=len(g["bufferViews"])-1, componentType=ctype, count=len(a), type=kind)
        if kind == "VEC3": d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        g["accessors"].append(d)
        return len(g["accessors"]) - 1

    def walk(n):
        i = len(g["nodes"])
        d = {"name": n.name, "translation": (n.at - (n.up.at if n.up else 0)).tolist() if n.up else n.at.tolist()}
        g["nodes"].append(d)
        if n.parts:
            prims = [{"attributes": {"POSITION": acc(np.array(p, "<f4"), "VEC3", 5126, 34962),
                                     "NORMAL": acc(np.array(q, "<f4"), "VEC3", 5126, 34962)},
                      "indices": acc(np.array(t, "<u4"), "SCALAR", 5125, 34963), "material": list(M).index(m)}
                     for m, (p, q, t) in n.parts.items()]
            d["mesh"] = len(g["meshes"])
            g["meshes"].append({"name": n.name, "primitives": prims})
        if n.kids: d["children"] = [walk(k) for k in n.kids]
        return i

    walk(root)
    g["buffers"] = [{"byteLength": len(blob)}]
    j = json.dumps(g).encode(); j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def render(root, front, W=600, H=480):
    tris = []
    def walk(n):
        for m, (p, q, t) in n.parts.items():
            P, Q = np.array(p) + n.at, np.array(q)
            for k in np.array(t).reshape(-1, 3): tris.append((P[k], Q[k].mean(0), m))
        for k in n.kids: walk(k)
    walk(root)
    eye = np.array([1, .5, front], float); eye /= np.linalg.norm(eye)
    rt = np.cross([0, 1, 0], eye); rt /= np.linalg.norm(rt)
    B = np.stack([rt, np.cross(eye, rt), eye])
    V = np.concatenate([t[0] for t in tris]) @ B.T
    lo, hi = V.min(0), V.max(0)
    sc = .88 * min(W/(hi[0]-lo[0]), H/(hi[1]-lo[1])); mid = (lo+hi)/2
    img = np.full((H, W, 3), (18, 22, 40), np.uint8); zb = np.full((H, W), -1e9)
    L = np.array([.5, .8, .35]); L /= np.linalg.norm(L)
    for P, nn, m in tris:
        v = (P @ B.T - mid) * [sc, -sc, 1] + [W/2, H/2, 0]
        x0, y0 = np.maximum(np.floor(v[:, :2].min(0)), 0).astype(int)
        x1, y1 = np.minimum(np.ceil(v[:, :2].max(0)), [W-1, H-1]).astype(int)
        a, b, c = v
        den = (b[1]-c[1])*(a[0]-c[0]) + (c[0]-b[0])*(a[1]-c[1])
        if x1 < x0 or y1 < y0 or abs(den) < 1e-9: continue
        x, y = np.meshgrid(np.arange(x0, x1+1), np.arange(y0, y1+1))
        u = ((b[1]-c[1])*(x-c[0]) + (c[0]-b[0])*(y-c[1])) / den
        w = ((c[1]-a[1])*(x-c[0]) + (a[0]-c[0])*(y-c[1])) / den
        z = u*a[2] + w*b[2] + (1-u-w)*c[2]
        ok = (u >= -.001) & (w >= -.001) & (u+w <= 1.001) & (z > zb[y, x])
        col, _, rough, em = M[m]
        nn = nn / (np.linalg.norm(nn)+1e-9)
        spec = max(0, nn @ ((L+eye)/np.linalg.norm(L+eye))) ** 40 * (1-rough)
        sh = np.array(col) * (1.2 if em else .3 + .8*max(0, nn @ L)) + spec*.7
        zb[y[ok], x[ok]] = z[ok]; img[y[ok], x[ok]] = np.clip(sh, 0, 1)*255
    return Image.fromarray(img)


if __name__ == "__main__":
    out = os.path.dirname(os.path.abspath(__file__))
    sheet = Image.new("RGB", (1800, 960))
    models = [("bike", bike(), -.8), ("police_bike", bike(True), -.8), ("car", car(), .9),
              ("noodle_cart", cart(), 1.1), ("dog", dog(), 1.0), ("barrier", barrier(), 1.3)]
    for i, (name, root, front) in enumerate(models):
        save(root, f"{out}/{name}.glb")
        im = render(root, front)
        ImageDraw.Draw(im).text((12, 10), name, fill="white")
        sheet.paste(im, (i % 3 * 600, i // 3 * 480))
    sheet.save(f"{out}/preview.png")
