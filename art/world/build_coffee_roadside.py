"""Model the tree-lined approach to Coffee Shop and the adjacent viaduct."""
from math import cos, pi, sin
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
rng = Random(373)
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness=.82):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = mat.diffuse_color
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


asphalt = material("Worn volcanic asphalt", (.072,.088,.09))
cement = material("Weathered gray structural concrete", (.36,.365,.324))
beam = material("Shaded concrete joists", (.239,.250,.239))
paving = material("Concrete paving", (.49,.464,.385))
cream = material("Weathered white curb", (.60,.57,.48))
charcoal = material("Black painted curb", (.051,.066,.065))
teal = material("Faded turquoise road-edge paint", (.059,.29,.27))
soil = material("Planted road verge", (.137,.179,.095))
trunk = material("Tropical street tree bark", (.147,.102,.061))
leaf = [material("Canopy foliage %d" % n, rgb) for n, rgb in enumerate([
    (.075,.177,.052), (.126,.242,.057), (.068,.153,.055), (.199,.269,.073),
])]


def at(x,y,z):
    return Vector((x,-z,y))


def block(name, x,y,z, sx,sy,sz, mat, bevel=.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at(x,y,z))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (sx,sz,sy)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Weathered corners", "BEVEL")
        mod.width, mod.segments = bevel, 2
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def limb(start, end, radius, ratio):
    a,b = at(*start),at(*end)
    axis = b-a
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=radius, radius2=radius*ratio, depth=axis.length, location=(a+b)/2)
    obj = bpy.context.object
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(trunk)
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4


def crown(point, width, height, depth, mat):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=at(*point))
    obj = bpy.context.object
    obj.scale = (width,depth,height)
    obj.data.materials.append(mat)
    for vert in obj.data.vertices:
        vert.co *= rng.uniform(.88,1.08)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True


def tree(x,z,h):
    lean = rng.uniform(-.18,.18)
    limb((x,.08,z),(x+lean,.81*h,z),.17,.42)
    for index in range(7):
        angle = index*2*pi/7 + rng.uniform(-.21,.21)
        spread = rng.uniform(1.20,2.12)
        end = (x+cos(angle)*spread,h*rng.uniform(.78,.98),z+sin(angle)*spread)
        limb((x+lean,h*.49,z),end,.068,.22)
        for sub in range(3):
            center = (end[0]+rng.uniform(-.55,.55),end[1]+rng.uniform(0,.55),end[2]+rng.uniform(-.55,.55))
            crown(center,rng.uniform(.74,1.28),rng.uniform(.48,.74),rng.uniform(.72,1.25),leaf[(index+sub)%4])


# Retain the original avenue's alignment through the Coffee Shop gate.
block("Avenue surface at Coffee Shop",17.30,.011,.90,8.0,.038,48.0,asphalt,.005)
for za, zb in [(-66.0,-23.0),(24.8,26.36)]:
    block("Avenue continuation",17.30,.012,(za+zb)/2,8.0,.043,zb-za,asphalt,.006)
    for x in (12.43,22.13):
        block("Sidewalk continuation",x,.019,(za+zb)/2,1.70,.084,zb-za,paving,.006)
for z in range(-64,25,3):
    block("Worn centre dash",17.30,.037,z,.12,.008,1.45,cream,.002)
for x in (13.36,21.24):
    for index in range(74):
        z = -64.4 + index*1.16
        if x < 14 and 12.15 < z < 17.45:
            continue
        block("Alternating painted edge curb",x,.074,z,.139,.127,1.14,cream if index%2 == 0 else charcoal,.012)
for section in range(12):
    z = -52.0 + section*5.2
    block("Turquoise shoulder line",13.62,.025,z,.10,.008,4.94,teal,.002)

for x, za, zb in [(23.79,-55,23),(10.88,-62,-49.2)]:
    block("Green verge",x,.046,(za+zb)/2,1.6,.115,zb-za,soil,.025)
    for z in range(int(za)+1,int(zb),4):
        if rng.random() > .22:
            crown((x,.38,z),.65,.37,.78,leaf[rng.randrange(len(leaf))])

# Concrete beams and piers stand beside the road, leaving both travel lanes clear.
for z in (-47.4,-32.4,-17.4,-2.4,12.6):
    block("Viaduct stem",26.2,3.06,z,1.38,6.0,1.28,cement,.07)
    block(f"Viaduct pier at {z}-colonly",26.2,3.06,z,1.35,6.0,1.25,None,0)
    block("Pier chamfered capital",26.2,5.94,z,4.63,.76,1.52,cement,.09)
    block("Weathered pier footing",26.2,.17,z,2.08,.38,2.42,beam,.06)
for n in range(5):
    z = -48.6 + n*15
    block("Elevated road deck",26.1,6.84,z,5.16,.57,15.0,cement,.035)
    for x in (24.15,25.43,26.70,27.98):
        block("Longitudinal box girder",x,6.43,z,.64,.56,15.0,beam,.03)
    for x in (23.58,28.63):
        block("Viaduct concrete parapet",x,7.40,z,.23,.88,15.0,cement,.035)

for x,z,h in [(11.1,-53.0,5.5),(12.25,-25.4,6.9),(12.25,-11.3,5.8),
              (22.83,-20,5.36),(22.84,-10.9,5.65),(22.9,.1,5.1),(22.87,10.2,5.63),(22.85,20.5,5.65),
              (30.7,-45,6.4),(31.2,-30,7.0),(31,-16,6.8),(31.4,.3,7.8),(31,13.2,6.0)]:
    tree(x,z,h)

# Batch by stretch for mobile, preserving material boundaries.
groups = {}
for obj in bpy.context.scene.objects:
    if obj.name.endswith("-colonly"):
        continue
    groups.setdefault(int(obj.location.y // 16), []).append(obj)
for key, objects in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    bpy.context.object.name = f"Coffee Shop roadside segment {key}"

bpy.ops.export_scene.gltf(filepath=str(ROOT / "world/assets/coffee_roadside.glb"), export_format="GLB", export_apply=True, export_animations=False)
