"""Export a city scooter and its optional helmeted NPC rider from Blender."""
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "assets/vehicle/motorcycles/city_scooter"
OUTPUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, roughness, metal=0, emission=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = mat.diffuse_color
    shader.inputs["Emission Strength"].default_value = emission
    return mat


def at(x, y, z):
    return Vector((x, -z, y))


def finish(obj, name, mat, smooth=True):
    obj.name = name
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = smooth
    return obj


def shell(name, point, dimensions, mat, radius):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at(*point))
    obj = bpy.context.object
    obj.dimensions = (dimensions[0], dimensions[2], dimensions[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel = obj.modifiers.new("Molded edge", "BEVEL")
    bevel.width, bevel.segments = radius, 4
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return finish(obj, name, mat, False)


def loft(name, sections, mat):
    count = 14
    vertices = [
        at(width * cos(tau * i / count), y + height * sin(tau * i / count), z)
        for z, y, width, height in sections for i in range(count)
    ]
    faces = [tuple(reversed(range(count)))]
    for row in range(len(sections) - 1):
        for i in range(count):
            a, b = row * count + i, row * count + (i + 1) % count
            faces.append((a, b, b + count, a + count))
    end = (len(sections) - 1) * count
    faces.append(tuple(range(end, end + count)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, name, mat)


def tube(name, start, end, radius, mat):
    a, b = at(*start), at(*end)
    axis = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=radius, depth=axis.length, location=(a + b) / 2)
    obj = bpy.context.object
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    return finish(obj, name, mat)


def preserve_world_parent(node, parent):
    node.parent = parent
    node.location -= parent.location


def wheel(name, z, tire, metal, hub_mat):
    axle = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(axle)
    axle.location = at(0, .253, z)
    bpy.ops.mesh.primitive_torus_add(major_segments=36, minor_segments=10, major_radius=.208,
                                    minor_radius=.043, rotation=(0, pi / 2, 0), location=axle.location)
    tire_obj = finish(bpy.context.object, "Road tire", tire)
    tire_obj.scale.z = 1.18
    preserve_world_parent(tire_obj, axle)
    for side in (-1, 1):
        x = side * .037
        bpy.ops.mesh.primitive_torus_add(major_segments=28, minor_segments=8, major_radius=.166,
                                        minor_radius=.012, rotation=(0, pi / 2, 0), location=at(x, .253, z))
        preserve_world_parent(finish(bpy.context.object, "Cast wheel rim", metal), axle)
        for i in range(5):
            angle = i * tau / 5 + .20
            spoke = tube("Cast wheel spoke", (x, .253, z),
                         (x, .253 + .159 * sin(angle), z + .159 * cos(angle)), .011, metal)
            preserve_world_parent(spoke, axle)
    preserve_world_parent(tube("Wheel hub", (-.055, .253, z), (.055, .253, z), .050, hub_mat), axle)


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / name), export_format="GLB",
                              export_apply=True, export_animations=False)


paint = material("Scooter body paint", (.30, .042, .034), .32, .32)
trim = material("Graphite polypropylene", (.027, .035, .035), .69)
rubber = material("Road rubber", (.019, .023, .025), .93)
seat = material("Matte saddle vinyl", (.039, .043, .044), .84)
alloy = material("Brushed cast aluminum", (.34, .37, .36), .37, .78)
steel = material("Darkened stainless steel", (.094, .123, .125), .42, .72)
clear = material("Neutral headlamp lens", (.78, .88, .81), .28, .22, .62)
tail = material("Ruby taillamp lens", (.69, .035, .025), .32, .05, .52)
mirror = material("Mirror glass", (.37, .50, .53), .19, .81)

wheel("WheelFront", .622, rubber, alloy, steel)
wheel("WheelRear", -.625, rubber, alloy, steel)
loft("Sculpted rear fairing", [(-.96,.53,.09,.057),(-.84,.55,.202,.114),(-.60,.555,.218,.152),
                                (-.30,.56,.202,.155),(-.10,.55,.125,.091)], paint)
loft("Apron and steering cover", [(.15,.59,.103,.216),(.28,.671,.185,.265),(.45,.718,.213,.255),
                                  (.61,.714,.162,.181),(.73,.718,.085,.091)], paint)
loft("Front fender", [(.40,.443,.054,.032),(.51,.484,.110,.045),(.68,.481,.097,.044),(.83,.431,.061,.024)], trim)
loft("Underbody and floorboards", [(-.60,.306,.125,.081),(-.37,.284,.187,.078),(-.09,.253,.227,.071),
                                    (.26,.279,.211,.072),(.39,.343,.126,.079)], trim)
loft("Frontward saddle", [(-.69,.707,.15,.066),(-.48,.714,.179,.069),(-.22,.714,.172,.060),
                            (.02,.686,.104,.042)], seat)
shell("Saddle stitching", (0,.745,-.625), (.285,.032,.29), seat, .028)
shell("Twin LED headlamp", (0,.803,.634), (.296,.100,.092), clear, .031)
shell("Rear running lamp", (0,.605,-.931), (.225,.082,.050), tail, .020)
shell("Instrument pod", (0,1.065,.472), (.281,.101,.211), trim, .041)
shell("Instrument glass", (0,1.117,.453), (.166,.019,.100), mirror, .016)
loft("Bar mount fairing", [(.32,.968,.067,.097),(.42,.983,.105,.111),(.54,.944,.067,.116)], trim)
shell("Rear plate holder", (0,.397,-.918), (.16,.105,.039), trim, .016)
for side in (-1, 1):
    tube("Telescopic fork", (side*.083,.272,.622), (side*.074,.817,.428), .022, alloy)
    tube("Rear suspension", (side*.10,.281,-.62), (side*.113,.555,-.377), .028, steel)
    tube("Handlebar", (0,1.118,.437), (side*.273,1.175,.332), .017, steel)
    tube("Rubber grip", (side*.245,1.175,.334), (side*.355,1.175,.330), .026, rubber)
    tube("Mirror stalk", (side*.212,1.135,.385), (side*.327,1.298,.367), .012, steel)
    shell("Mirror body", (side*.356,1.301,.372), (.143,.081,.054), trim, .019)
    shell("Mirror glass panel", (side*.355,1.302,.341), (.119,.057,.008), mirror, .009)
tube("Exhaust heat shield", (.185,.301,-.773), (.185,.326,-.432), .047, alloy)
export("scooter.glb")


# Fit an original NPC outfit to the project's existing CC0 human rig.
bpy.ops.wm.open_mainfile(filepath=str(ROOT / "art/avatar/barista_source.blend"))
rig = next(obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")
body = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
rig.animation_data_clear()
for bone in rig.pose.bones:
    bone.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()

scale = .36
offset = Vector((0, .178, .096))


def aim(name, target):
    bone = rig.pose.bones[name]
    pose = bone.matrix.copy()
    direction = target - pose.translation
    if direction.length < .0001:
        return
    travel_axis = pose.to_3x3() @ Vector((0, 1, 0))
    rotation = travel_axis.rotation_difference(direction)
    posed = rotation.to_matrix().to_4x4() @ pose
    posed.translation = pose.translation
    bone.matrix = posed
    bpy.context.view_layer.update()


def fit_chain(upper, middle, tip, goal, pole):
    points = [rig.pose.bones[name].head.copy() for name in (upper, middle, tip)]
    start, elbow, end = points
    length_a, length_b = (elbow - start).length, (end - elbow).length
    target = (goal - offset) / scale
    axis = (target - start).normalized()
    length = min((target - start).length, length_a + length_b - .004)
    along = (length_a * length_a + length * length - length_b * length_b) / (2 * length)
    half_plane = pole - axis * axis.dot(pole)
    bend = half_plane.normalized() * max(.0, length_a * length_a - along * along) ** .5
    aim(upper, start + axis * along + bend)
    aim(middle, start + axis * length)


aim("Torso", rig.pose.bones["Torso"].head + Vector((0, -.36, 1)))
for side, suffix in ((-1, "R"), (1, "L")):
    foot_name = f"Foot.{suffix}"
    shin_name = f"LowerLeg.{suffix}"
    hand_name = f"Palm.{suffix}"
    fit_chain(f"UpperLeg.{suffix}", shin_name, f"{shin_name}_end",
              at(side*.153, .406, .125), Vector((0, -1, .13)))
    # This source rig parents the feet separately from the leg chain.
    foot = rig.pose.bones[foot_name]
    foot_pose = foot.matrix.copy()
    foot_pose.translation = rig.pose.bones[shin_name].tail
    foot.matrix = foot_pose
    bpy.context.view_layer.update()
    aim(foot_name, rig.pose.bones[foot_name].head + Vector((0, -1, 0)))
    fit_chain(f"UpperArm.{suffix}", f"LowerArm.{suffix}", hand_name,
              at(side*.281, 1.181, .303), Vector((side*.26, .02, -1)))
    aim(hand_name, rig.pose.bones[hand_name].head + Vector((0, -1, -.14)))

for name, rgb in {
    "Shirt": (.061, .103, .137), "Pants": (.175, .150, .118), "Skin": (.42, .241, .149),
    "Socks": (.10, .12, .12), "Hair": (.03, .02, .016),
}.items():
    mat = body.data.materials.get(name)
    if mat:
        mat.diffuse_color = (*rgb, 1)
        mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = mat.diffuse_color
        mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = .73

for mat in body.data.materials:
    alpha = mat.node_tree.nodes.get("Principled BSDF").inputs["Alpha"]
    for link in list(alpha.links):
        mat.node_tree.links.remove(link)
    alpha.default_value = 1

shoes = material("Canvas commuter shoes", (.034, .044, .043), .72)
body.data.materials.append(shoes)
shoe_index = body.data.materials.find(shoes.name)
for face in body.data.polygons:
    if face.center.z < .174:
        face.material_index = shoe_index

surface = body.modifiers.new("Refined NPC silhouette", "SUBSURF")
surface.levels = surface.render_levels = 1
bpy.context.view_layer.update()
evaluated = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
rider_mesh = bpy.data.meshes.new_from_object(evaluated)
for vertex in rider_mesh.vertices:
    vertex.co = (body.matrix_world @ vertex.co) * scale + offset
for face in rider_mesh.polygons:
    face.use_smooth = True
rider = bpy.data.objects.new("Helmeted rider", rider_mesh)
head = rig.pose.bones["Head"].head * scale + offset
for obj in list(bpy.context.scene.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.context.collection.objects.link(rider)

helmet = material("Warm ivory helmet shell", (.72, .65, .50), .38, .12)
visor = material("Tinted visor", (.038, .077, .086), .24, .26)
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14,
                                    location=head + Vector((0, -.094, .115)))
helmet_obj = finish(bpy.context.object, "Helmet shell", helmet)
helmet_obj.scale = (.113, .135, .121)
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12,
                                    location=head + Vector((0, -.163, .091)))
visor_obj = finish(bpy.context.object, "Tinted visor", visor)
visor_obj.scale = (.107, .088, .058)
export("rider.glb")
