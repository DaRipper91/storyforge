"""Showcase renders of a .blend: turntable frames + head close-up. blender -b file.blend -P render_show.py -- <out_prefix> [frames]"""
import bpy, sys, math, os
pre = sys.argv[-2] if sys.argv[-1].isdigit() else sys.argv[-1]
frames = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 16
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE'
sc.render.resolution_x, sc.render.resolution_y = 600, 900
w = bpy.data.worlds.new("W"); w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.115, 0.11, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
sc.world = w
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'
def sun(name, energy, rot, color=(1, 1, 1)):
    l = bpy.data.objects.new(name, bpy.data.lights.new(name, 'SUN')); l.data.energy = energy; l.data.color = color
    l.rotation_euler = rot; sc.collection.objects.link(l)
sun("key", 4.0, (math.radians(55), 0, math.radians(35)), (1.0, 0.92, 0.82))
sun("fill", 1.2, (math.radians(70), 0, math.radians(-130)), (0.7, 0.8, 1.0))
sun("rim", 2.5, (math.radians(100), 0, math.radians(180)), (1.0, 0.5, 0.5))
def shot(path, ang, z, scale, d=6):
    a = math.radians(ang)
    cam.data.ortho_scale = scale
    cam.location = (d * math.sin(a), -d * math.cos(a), z)
    cam.rotation_euler = (math.radians(90), 0, a)
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)
for i in range(frames):
    shot(f"{pre}_turn{i:02d}.png", i * 360 / frames, 0.9, 2.1)
sc.render.resolution_x, sc.render.resolution_y = 900, 900
shot(f"{pre}_face.png", 0, 1.62, 0.42)
shot(f"{pre}_torso.png", 0, 1.3, 0.95)
