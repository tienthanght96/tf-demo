"""Blender: the star of the last picture. Round, matt, coloured as if by hand.
blender -b --factory-startup -P things.py -- <out dir> <pixels> <samples> <threads> <name...>     writes linear RGBA arrays; pack.py finishes them."""
import bpy, bmesh, sys, os, math, numpy as np
from mathutils import Vector
out, size, samples, threads, *names = sys.argv[sys.argv.index('--') + 1:]; size = int(size)
sc = bpy.context.scene
def fresh():
    for o in list(sc.objects):
        if o.name[:4] != 'keep': bpy.data.objects.remove(o)
lin = lambda h: tuple((c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))) + (1.,)

def paint(name, *stops, axis=2, lo=-1., hi=1., rough=.62, wet=0., skin=.25, brush=.16, scale=2.4, grain=.12):
    """Colour runs along one axis of the thing; a wide noise pushes it about the way a brush does."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; L = t.links.new; b = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'); N = t.nodes.new
    c = N('ShaderNodeTexCoord'); s = N('ShaderNodeSeparateXYZ'); L(c.outputs['Object'], s.inputs[0]); n = N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 3; L(c.outputs['Object'], n.inputs['Vector'])
    k = N('ShaderNodeMapRange'); L(s.outputs[axis], k.inputs[0]); k.inputs[1].default_value = lo; k.inputs[2].default_value = hi; a = N('ShaderNodeMath'); a.operation = 'MULTIPLY_ADD'; L(n.outputs[0], a.inputs[0]); a.inputs[1].default_value = brush * 2; off = N('ShaderNodeMath'); off.operation = 'SUBTRACT'; L(k.outputs[0], off.inputs[0]); off.inputs[1].default_value = brush; L(off.outputs[0], a.inputs[2])
    r = N('ShaderNodeValToRGB'); e = r.color_ramp.elements
    while len(e) < len(stops): e.new(.5)
    for i, (x, col) in enumerate(zip(e, stops)): x.position = i / max(1, len(stops) - 1); x.color = lin(col)
    L(a.outputs[0], r.inputs[0]); L(r.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough; b.inputs['Coat Weight'].default_value = wet; b.inputs['Coat Roughness'].default_value = .22
    b.inputs['Subsurface Weight'].default_value = skin; b.inputs['Subsurface Radius'].default_value = (.5, .3, .2); b.inputs['Subsurface Scale'].default_value = .25
    if grain: g = N('ShaderNodeTexNoise'); g.inputs['Scale'].default_value = 14; g.inputs['Detail'].default_value = 3; L(c.outputs['Object'], g.inputs['Vector']); u = N('ShaderNodeBump'); u.inputs['Strength'].default_value = grain; u.inputs['Distance'].default_value = .05; L(g.outputs[0], u.inputs['Height']); L(u.outputs[0], b.inputs['Normal'])
    return m
def put(me, mat, smooth=2):
    o = bpy.data.objects.new('o', me); sc.collection.objects.link(o); me.materials.append(mat); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    if smooth: q = o.modifiers.new('s', 'SUBSURF'); q.levels = q.render_levels = smooth
    return o
def star():
    b = bmesh.new(); gold = paint('gold', '#d8922f', '#f2c14e', '#ffe59a', lo=-.8, hi=.7, rough=.42, wet=.25, skin=.35, brush=.10, grain=.05); n = 120; rings = 14; vs = []
    def edge(a): u = abs(((a / (2 * math.pi) * 5 + .5) % 1) - .5) * 2; k = .5 + .5 * math.cos(math.pi * u); return .55 + .37 * k ** 1.25
    for s in (-1, 1):
        for i in range(rings + 1):
            q = i / rings; r = math.sin(q * math.pi / 2); y = s * .30 * math.cos(q * math.pi / 2) ** .9
            for j in range(n): a = 2 * math.pi * j / n; e = edge(a); m = e * (r ** 1.) ; vs.append(b.verts.new((math.sin(a) * m, y * (1. - .25 * (e - .55) / .37 * r), math.cos(a) * m - .03)))
    for h in range(2):
        for i in range(rings):
            for j in range(n): o = h * (rings + 1) * n; f = [vs[o + i * n + j], vs[o + i * n + (j + 1) % n], vs[o + (i + 1) * n + (j + 1) % n], vs[o + (i + 1) * n + j]]; b.faces.new(f if h else f[::-1])
    bmesh.ops.remove_doubles(b, verts=b.verts, dist=.002); bmesh.ops.recalc_face_normals(b, faces=b.faces); me = bpy.data.meshes.new('s'); b.to_mesh(me); b.free(); return put(me, gold, 1)

# ---- light: a wide soft window up on the left, a little sky from the right, warm ground
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = lin('#cfd6dc'); bg.inputs[1].default_value = .55
def lamp(at, power, col, big): l = bpy.data.lights.new('l', 'AREA'); l.shape = 'DISK'; l.energy = power; l.color = lin(col)[:3]; l.size = big; o = bpy.data.objects.new('keep', l); o.location = at; sc.collection.objects.link(o); o.rotation_euler = (-Vector(at)).to_track_quat('-Z', 'Y').to_euler()
cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 2.12; co = bpy.data.objects.new('keep', cam); co.location = (0, -8, 0); co.rotation_euler = (math.pi / 2, 0, 0); sc.collection.objects.link(co); sc.camera = co
lamp((-2.8, -3.6, 3.6), 250, '#fff0d8', 3.4); lamp((3.6, -2.0, .6), 60, '#b9d2ff', 2.6); lamp((0, 2.6, 3.2), 120, '#fff6e6', 1.6)
r = sc.render; r.engine = 'CYCLES'; r.film_transparent = True; r.threads_mode = 'FIXED'; r.threads = int(threads); cy = sc.cycles; cy.device = 'CPU'; cy.samples = int(samples); cy.max_bounces = 5; cy.use_denoising = False
r.image_settings.file_format = 'OPEN_EXR'; r.image_settings.color_mode = 'RGBA'; r.image_settings.color_depth = '32'; r.resolution_x = r.resolution_y = size
def shoot(to):
    r.filepath = to + '.exr'; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(to + '.exr'); a = np.empty(len(im.pixels), 'f'); im.pixels.foreach_get(a); np.save(to + '.npy', a.reshape(im.size[1], im.size[0], 4)[::-1]); bpy.data.images.remove(im); os.remove(to + '.exr')
for name in names:
    fresh(); name, _, part = name.partition(':'); o = globals()[name]()
    if part:      # a star turning: half a round brings it back to itself
        a, b, n = map(int, part.split('-'))
        for k in range(a, b): o.rotation_euler = (0, 0, math.pi * k / n); shoot(f'{out}/{name}-{k:02d}')
    else: shoot(f'{out}/{name}')
