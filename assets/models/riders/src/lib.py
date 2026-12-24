# Thư viện dựng hình: vật liệu, khối cơ bản, decal chữ, xuất GLB.
import bpy, bmesh, math, os
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bold.ttf")
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))


def lin(c):
    c = c.lstrip("#")
    r = [int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in r]


# name: (màu, metallic, roughness, emission, alpha)
PALETTE = {
    "black": ("#17181e", .25, .50, .02, 1), "gloss": ("#15171f", .35, .20, .02, 1),
    "plastic": ("#262932", .05, .60, .03, 1), "rubber": ("#111215", 0, .92, 0, 1),
    "seat": ("#1d1d23", 0, .72, .02, 1), "gold": ("#e0a92e", .55, .30, .22, 1),
    "silver": ("#c3cad5", .55, .32, .08, 1), "chrome": ("#e6ebf2", .80, .18, .06, 1),
    "engine": ("#3a3e47", .55, .42, .03, 1), "blue": ("#1552e0", .35, .24, .24, 1),
    "grey": ("#7d8595", .35, .35, .10, 1), "red": ("#d9222a", .20, .30, .20, 1),
    "white": ("#eef0f4", .08, .28, .14, 1), "navy": ("#14327a", .20, .35, .16, 1),
    "tail": ("#ff1a1a", 0, .25, 2.2, 1), "amber": ("#ff9d00", 0, .25, 1.1, 1),
    "lamp": ("#fff2cc", 0, .15, 2.0, 1), "screen": ("#35d6ff", 0, .2, 1.4, 1),
    "mirror": ("#a9c2da", .85, .08, .10, 1), "smoke": ("#2a3a55", .2, .08, .05, .55),
    "clear": ("#bfdcff", .1, .05, .10, .30), "plate": ("#f4f4ee", 0, .5, .30, 1),
    "ink": ("#14141a", 0, .6, 0, 1),
    "skin": ("#f2b48a", 0, .62, .20, 1), "skin2": ("#dd946c", 0, .62, .18, 1),
    "lip": ("#9c3b36", 0, .5, .10, 1), "teeth": ("#fbfbf5", 0, .35, .25, 1),
    "eye": ("#fdfdfd", 0, .2, .30, 1), "pupil": ("#1a100c", 0, .15, 0, 1),
    "hair": ("#ffcf2e", 0, .45, .28, 1), "hairdark": ("#2b1b14", 0, .55, .04, 1),
    "shirt": ("#ea2f2c", 0, .70, .26, 1), "flower": ("#ffd83d", 0, .65, .35, 1),
    "flower2": ("#ff8a1f", 0, .65, .30, 1), "tank": ("#f1f1ec", 0, .75, .20, 1),
    "jeans": ("#3568c2", 0, .82, .20, 1), "jeans2": ("#24498f", 0, .82, .14, 1),
    "sole": ("#f3e2a8", 0, .6, .22, 1), "strap": ("#f7d774", 0, .55, .25, 1),
    "hex": ("#8a6a2c", 0, .6, .08, 1), "chain": ("#ffc933", .7, .22, .25, 1),
    "frame": ("#101014", .3, .25, 0, 1), "lens": ("#0d1119", .55, .06, .02, 1),
    "uniform": ("#d2a63f", 0, .72, .18, 1), "uniform2": ("#b58c32", 0, .72, .14, 1),
    "vest": ("#c8f52c", 0, .6, .45, 1), "reflect": ("#e9f1f7", .3, .25, .55, 1),
    "glove": ("#f5f5f2", 0, .6, .18, 1), "boot": ("#141419", .15, .22, 0, 1),
    "badge": ("#f4c23c", .6, .25, .35, 1), "mustache": ("#22140f", 0, .7, .02, 1),
    "beaconR": ("#ff1420", 0, .2, 3.0, 1), "beaconB": ("#1470ff", 0, .2, 3.0, 1),
    "haloR": ("#ff2030", 0, 1, 1.6, .16), "haloB": ("#2080ff", 0, 1, 1.6, .16),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    color, metal, rough, glow, alpha = PALETTE[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    rgb = lin(color)
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = glow
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    m.use_backface_culling = alpha >= 1
    return m


class Part:
    def __init__(s, name, parent=None, origin=(0, 0, 0)):
        s.name, s.parent, s.origin = name, parent, V(origin)
        s.verts, s.faces, s.fmat, s.mats = [], [], [], []

    def mi(s, m):
        if m not in s.mats:
            s.mats.append(m)
        return s.mats.index(m)

    def raw(s, verts, faces, m):
        base, i = len(s.verts), s.mi(m)
        s.verts += [V(v) for v in verts]
        for f in faces:
            s.faces.append([base + k for k in f])
            s.fmat.append(i)

    def add(s, geo, m, bevel=0.0, seg=2):
        verts, faces = geo
        bm = bmesh.new()
        bv = [bm.verts.new(v) for v in verts]
        for f in faces:
            try:
                bm.faces.new([bv[i] for i in f])
            except ValueError:
                pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
        bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0:
            edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(30)]
            if edges:
                bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=seg, profile=0.5,
                                affect="EDGES", clamp_overlap=True)
        bm.verts.index_update()
        s.raw([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], m)
        bm.free()
        return s

    def mirror(s, geo, m, bevel=0.0):
        s.add(geo, m, bevel)
        verts, faces = geo
        s.add(([V((-v[0], v[1], v[2])) for v in verts], [list(reversed(f)) for f in faces]), m, bevel)
        return s

    def bvh(s):
        return BVHTree.FromPolygons(s.verts, s.faces)

    def build(s):
        me = bpy.data.meshes.new(s.name)
        me.from_pydata([v - s.origin for v in s.verts], [], s.faces)
        for m in s.mats:
            me.materials.append(mat(m))
        me.polygons.foreach_set("material_index", s.fmat)
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.set_sharp_from_angle(angle=math.radians(40))
        ob = bpy.data.objects.new(s.name, me)
        bpy.context.scene.collection.objects.link(ob)
        w = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        w.keep_sharp = True
        return ob


class Model:
    def __init__(s):
        s.nodes, s.parts = {}, {}

    def node(s, name, parent=None, origin=(0, 0, 0)):
        s.nodes[name] = (parent, V(origin))
        return name

    def part(s, name, parent, origin=None):
        if name not in s.parts:
            s.parts[name] = Part(name, parent, s.nodes[parent][1] if origin is None else origin)
        return s.parts[name]

    def export(s, path):
        wipe()
        objs = {}
        for name, (parent, origin) in s.nodes.items():
            e = bpy.data.objects.new(name, None)
            bpy.context.scene.collection.objects.link(e)
            if parent:
                e.parent = objs[parent]
            e.location = origin - (s.nodes[parent][1] if parent else V())
            objs[name] = e
        tris = 0
        for p in s.parts.values():
            ob = p.build()
            ob.parent = objs[p.parent]
            ob.location = p.origin - s.nodes[p.parent][1]
            tris += sum(len(f) - 2 for f in p.faces)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True)
        print("%-22s %6d tris  %d kB" % (os.path.basename(path), tris, os.path.getsize(path) // 1024))


def wipe():
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.curves, bpy.data.materials):
        bpy.data.batch_remove(list(coll))


# ---------- khối cơ bản: mỗi hàm trả (verts, faces) ----------
def sp(x, e):
    return math.copysign(abs(x) ** e, x)


def loft(rings, cap=True, close=True):
    n = len(rings[0])
    verts = [p for r in rings for p in r]
    faces = []
    for i in range(len(rings) - 1):
        for j in range(n if close else n - 1):
            a, b = i * n + j, i * n + (j + 1) % n
            faces.append([a, b, b + n, a + n])
    if cap:
        faces.append(list(range(n))[::-1])
        faces.append(list(range((len(rings) - 1) * n, len(rings) * n)))
    return verts, faces


def sell(c, size, e1=.6, e2=.6, rot=None, nu=None, nv=None):
    """Siêu ellipsoid: e nhỏ -> hộp bo góc, e = 1 -> cầu."""
    m = max(size)
    if nu is None:
        nu, nv = (10, 18) if m > .18 else (8, 14) if m > .08 else (6, 10)
    c, h = V(c), [a / 2 for a in size]
    R = rot or Matrix.Identity(3)
    rings = []
    for i in range(nu + 1):
        u = -math.pi / 2 + math.pi * i / nu
        cu, su = math.cos(u), math.sin(u)
        if i in (0, nu):
            cu = 0.0
        rings.append([c + R @ V((h[0] * sp(cu, e1) * sp(math.cos(v), e2), h[1] * sp(cu, e1) * sp(math.sin(v), e2), h[2] * sp(su, e1)))
                      for v in (2 * math.pi * j / nv for j in range(nv))])
    return loft(rings, cap=False)


def box(c, size, rot=None):
    c = V(c)
    R = rot or Matrix.Identity(3)
    sx, sy, sz = [a / 2 for a in size]
    v = [c + R @ V((x, y, z)) for z in (-sz, sz) for y in (-sy, sy) for x in (-sx, sx)]
    return v, [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]


def rot(axis, deg):
    return Matrix.Rotation(math.radians(deg), 3, axis)


def smooth_path(pts, sub):
    pts = [V(p) for p in pts]
    if len(pts) < 3 or sub < 2:
        return pts, [i / (len(pts) - 1) for i in range(len(pts))]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out, ts = [], []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1:i + 3]
        for k in range(sub):
            t = k / sub
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            ts.append((i - 1 + t) / (len(pts) - 1))
    out.append(pts[-1])
    ts.append(1.0)
    return out, ts


def interp(vals, t):
    if not isinstance(vals, (list, tuple)):
        return vals
    x = t * (len(vals) - 1)
    i = min(int(x), len(vals) - 2)
    return vals[i] + (vals[i + 1] - vals[i]) * (x - i)


def tube(pts, radius, n=10, sub=3, round_caps=True, flat=(1.0, 1.0)):
    r_max = max(radius) if isinstance(radius, (list, tuple)) else radius
    if r_max < .012:
        n = min(n, 6)
    elif r_max < .03:
        n = min(n, 10)
    path, ts = smooth_path(pts, sub)
    rings, nrm, prev = [], None, None
    frames = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if nrm is None:
            nrm = t.orthogonal().normalized()
        else:
            nrm = prev.rotation_difference(t) @ nrm
        prev = t
        frames.append((p, t, nrm.copy(), interp(radius, ts[i])))

    def ring(p, t, nm, r):
        bn = t.cross(nm)
        return [p + nm * (math.cos(a) * r * flat[0]) + bn * (math.sin(a) * r * flat[1]) for a in (2 * math.pi * j / n for j in range(n))]

    if round_caps:
        p, t, nm, r = frames[0]
        rings += [ring(p - t * r * d, t, nm, r * s) for d, s in ((.75, .35), (.45, .8))]
    rings += [ring(*f) for f in frames]
    if round_caps:
        p, t, nm, r = frames[-1]
        rings += [ring(p + t * r * d, t, nm, r * s) for d, s in ((.45, .8), (.75, .35))]
    return loft(rings)


def lathe(c, profile, n=40, axis="x"):
    """Xoay biên dạng kín [(dọc trục, bán kính)] quanh trục đi qua c."""
    c = V(c)
    r_max = max(r for _, r in profile)
    n = min(n, 10 if r_max < .02 else 16 if r_max < .07 else 28)
    rings = []
    for i in range(n):
        a = 2 * math.pi * i / n
        ca, sa = math.cos(a), math.sin(a)
        if axis == "x":
            rings.append([c + V((h, r * ca, r * sa)) for h, r in profile])
        elif axis == "y":
            rings.append([c + V((r * ca, h, r * sa)) for h, r in profile])
        else:
            rings.append([c + V((r * ca, r * sa, h)) for h, r in profile])
    rings.append(rings[0])
    return loft(rings, cap=False)


def panel(pts, x0=None):
    """Tấm thân xe từ biên dạng hông [(y, z, nửa_rộng)]. x0 = mép trong nếu chỉ làm một bên."""
    n = len(pts)
    tris = tessellate_polygon([[V((y, z, 0)) for y, z, _ in pts]])
    outer = [V((w, y, z)) for y, z, w in pts]
    inner = [V((-w if x0 is None else x0, y, z)) for y, z, w in pts]
    faces = [[a, b, c] for a, b, c in tris] + [[c + n, b + n, a + n] for a, b, c in tris]
    faces += [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)]
    return outer + inner, faces


def sheet(grid, thick):
    """Vỏ mỏng có bề dày từ lưới điểm grid[u][v]."""
    nu, nv = len(grid), len(grid[0])
    norms = []
    for i in range(nu):
        for j in range(nv):
            a = grid[min(i + 1, nu - 1)][j] - grid[max(i - 1, 0)][j]
            b = grid[i][min(j + 1, nv - 1)] - grid[i][max(j - 1, 0)]
            norms.append(a.cross(b).normalized())
    top = [grid[i][j] + norms[i * nv + j] * thick / 2 for i in range(nu) for j in range(nv)]
    bot = [grid[i][j] - norms[i * nv + j] * thick / 2 for i in range(nu) for j in range(nv)]
    N = nu * nv
    faces = []
    for i in range(nu - 1):
        for j in range(nv - 1):
            a, b, c, d = i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1
            faces += [[a, b, c, d], [d + N, c + N, b + N, a + N]]
    edge = [(i * nv) for i in range(nu)] + [(nu - 1) * nv + j for j in range(1, nv)] + \
           [(i * nv + nv - 1) for i in range(nu - 2, -1, -1)] + [j for j in range(nv - 2, 0, -1)]
    for k in range(len(edge)):
        a, b = edge[k], edge[(k + 1) % len(edge)]
        faces.append([a, a + N, b + N, b])
    return top + bot, faces


# ---------- decal & chữ chiếu lên bề mặt ----------
def side(sign):
    return (lambda u, v: V((2.0 * sign, u, v))), V((-sign, 0, 0))


BACK = V((0, 1, 0))


def _project(part, trees, verts2d, faces, place, d, m, offset):
    pts = []
    for u, v in verts2d:
        o = place(u, v)
        best = None
        for t in trees:
            loc, _, _, dist = t.ray_cast(o, d)
            if loc is not None and (best is None or dist < best[1]):
                best = (loc, dist)
        pts.append(None if best is None else best[0] - d * offset)
    out_v, out_f, index = [], [], {}
    for f in faces:
        if any(pts[i] is None for i in f):
            continue
        a, b, c = (pts[i] for i in f[:3])
        if (b - a).cross(c - a).dot(d) > 0:
            f = f[::-1]
        face = []
        for i in f:
            if i not in index:
                index[i] = len(out_v)
                out_v.append(pts[i])
            face.append(index[i])
        out_f.append(face)
    part.raw(out_v, out_f, m)


def _subdivided(verts2d, faces, cuts):
    bm = bmesh.new()
    bv = [bm.verts.new((u, v, 0)) for u, v in verts2d]
    for f in faces:
        try:
            bm.faces.new([bv[i] for i in f])
        except ValueError:
            pass
    bmesh.ops.triangulate(bm, faces=bm.faces)
    if cuts:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=cuts, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    out = ([(v.co.x, v.co.y) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


def decal(part, surfaces, poly, place, d, m, offset=.004, cuts=3):
    trees = [s.bvh() for s in surfaces]
    tris = tessellate_polygon([[V((u, v, 0)) for u, v in poly]])
    v2, f = _subdivided(poly, [list(t) for t in tris], cuts)
    _project(part, trees, v2, f, place, d, m, offset)


def text(part, surfaces, body, height, place, d, m, offset=.004, width=None, cuts=1):
    trees = [s.bvh() for s in surfaces]
    cu = bpy.data.curves.new("t", type="FONT")
    cu.body, cu.align_x, cu.align_y, cu.size = body, "CENTER", "CENTER", 1.0
    if os.path.exists(FONT):
        cu.font = bpy.data.fonts.load(FONT, check_existing=True)
    cu.resolution_u = 2
    ob = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(ob)
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    co = [(v.co.x, v.co.y) for v in me.vertices]
    faces = [list(p.vertices) for p in me.polygons]
    xs, ys = [c[0] for c in co], [c[1] for c in co]
    s = height / 0.72
    sx = s if width is None else min(s, width / (max(xs) - min(xs)))
    cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    v2 = [((x - cx) * sx, (y - cy) * s) for x, y in co]
    v2, faces = _subdivided(v2, faces, cuts)
    bpy.data.objects.remove(ob)
    _project(part, trees, v2, faces, place, d, m, offset)


def star(r, r2=None, n=5, at=(0, 0), turn=math.pi / 2):
    r2 = r2 or r * .42
    return [(at[0] + math.cos(turn + i * math.pi / n) * (r if i % 2 == 0 else r2),
             at[1] + math.sin(turn + i * math.pi / n) * (r if i % 2 == 0 else r2)) for i in range(2 * n)]


def ik(a, c, l1, l2, pole):
    a, c, pole = V(a), V(c), V(pole)
    d = min((c - a).length, l1 + l2 - 1e-4)
    u = (c - a).normalized()
    p = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    h = math.sqrt(max(l1 * l1 - p * p, 0))
    q = pole - a
    q = (q - u * q.dot(u)).normalized()
    return a + u * p + q * h
