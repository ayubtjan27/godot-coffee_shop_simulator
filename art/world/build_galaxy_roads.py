"""Build road surfaces for the playable Taman Galaxy extract."""
from json import loads
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
DATA = loads((ROOT / "world/geo/galaxy_roads.json").read_text(encoding="utf-8"))
bpy.ops.wm.read_factory_settings(use_empty=True)
WIDTHS = {"bridge":8.2,"arterial":8.6,"avenue":6.6,"collector":6.1,"local":4.1,"alley":2.65}
LEVELS = {"bridge":5.72,"arterial":.055,"avenue":.044,"collector":.051,"local":.036,"alley":.031}
# Existing authored street surfaces in the central square, Melati, and at the cafe.
CORE = (-26.0, -53.0, 62.0, 43.8)


def surface(name, rgb, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb,1)
    shader.inputs["Roughness"].default_value = roughness
    return mat


asphalt = surface("Galaxy worn asphalt", (.111,.123,.119), .92)
heavy = surface("Galaxy arterial asphalt", (.103,.118,.118), .89)
concrete = surface("Galaxy viaduct concrete", (.316,.335,.315), .82)
paint = surface("Galaxy faded road markings", (.66,.65,.54), .84)
mesh_buckets = {name: ([], []) for name in WIDTHS}
striping = ([], [])
columns = ([], [])


def inside_core(p):
    return CORE[0] < p.x < CORE[2] and CORE[1] < p.y < CORE[3]


def in_playable_street(mid, road):
    if road["name"] == "Jalan Taman Galaksi Raya" and -90.49 < mid.y < -.8:
        return True
    if road["name"] == "Penghubung Cikunir":
        return False
    return inside_core(mid)


def add_quad(bucket, corners, height):
    verts, faces = bucket
    start = len(verts)
    verts.extend((v.x,-v.y,height) for v in corners)
    faces.append((start,start+3,start+2,start+1))


def strip(bucket, a, b, half_width, height):
    vector = b-a
    if vector.length < .02:
        return
    cross = Vector((-vector.y,vector.x)).normalized() * half_width
    add_quad(bucket, (a-cross,b-cross,b+cross,a+cross),height)


def post(point, width, height):
    verts, faces = columns
    i = len(verts)
    x,z = point
    verts.extend((x+sx*width,-(z+sz*width),y) for y in (.05,height)
                 for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)])
    faces.extend(tuple(i+j for j in face) for face in [(0,1,2,3),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)])


for road in DATA["roads"]:
    if road.get("authored"):
        continue
    kind = road["kind"]
    points = [Vector(point) for point in road["points"]]
    for a,b in zip(points,points[1:]):
        delta = b-a
        length = delta.length
        if length < .02:
            continue
        direction = delta/length
        # Split long segments so the existing courtyard and play areas remain clear.
        segments = max(1, int(length//6)+1)
        for n in range(segments):
            start, finish = a.lerp(b,n/segments), a.lerp(b,(n+1)/segments)
            if kind != "bridge" and in_playable_street((start+finish)*.5,road):
                continue
            strip(mesh_buckets[kind],start-direction*.04,finish+direction*.04,WIDTHS[kind]*.5,LEVELS[kind])
        if kind in ("arterial","avenue","bridge"):
            for offset in range(2,int(length)-2,7):
                start = a+direction*offset
                if kind != "bridge" and in_playable_street(start,road):
                    continue
                strip(striping,start,start+direction*2.2,.055,LEVELS[kind]+.006)
        if kind == "bridge":
            for offset in range(10,int(length)-8,24):
                point = a+direction*offset
                post(point,.64,LEVELS[kind]-.12)


def emit(name, data, materials):
    vertices, faces = data
    if not faces:
        return
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    if materials:
        mesh.materials.append(materials)
        uv = mesh.uv_layers.new(name="Road paving coordinates")
        for loop in mesh.loops:
            point = mesh.vertices[loop.vertex_index].co
            uv.uv[loop.index].vector = (point.x / 4, point.y / 4)


for kind,bucket in mesh_buckets.items():
    emit("Galaxy "+kind,bucket, heavy if kind in ("arterial","bridge") else asphalt)
emit("Galaxy lane paint",striping,paint)
emit("Galaxy viaduct piers",columns,concrete)
# Bridge collision allows the deck to be walked where a road approaches at grade.
emit("Galaxy viaduct deck-colonly",mesh_buckets["bridge"],None)
bpy.ops.export_scene.gltf(filepath=str(ROOT / "world/assets/galaxy_road_network.glb"),
                          export_format="GLB",export_animations=False)
