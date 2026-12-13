"""Author full-body Roleplay clips and export the equipment props with Blender."""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

OUT = Path(__file__).resolve().parents[2] / "avatar/assets"
ACTION_PREFIX = "HumanArmature|Man_"


def aim(bone, target):
    heading = target - bone.head
    if heading.length_squared > 0.0001:
        matrix = bone.matrix.copy()
        turn = (bone.tail - bone.head).rotation_difference(heading).to_matrix()
        matrix = (turn @ matrix.to_3x3()).to_4x4()
        matrix.translation = bone.head
        bone.matrix = matrix
        bpy.context.view_layer.update()


def pose_at(bone, target, x_angle=0):
    matrix = (Matrix.Rotation(x_angle, 3, 'X') @ bone.matrix.to_3x3()).to_4x4()
    matrix.translation = target
    bone.matrix = matrix
    bpy.context.view_layer.update()


def reach(chain, wrist, elbow_hint, palm_tip=None):
    upper, lower, palm = chain
    origin = upper.head.copy()
    reach_dir = wrist - origin
    a = (upper.tail - upper.head).length
    b = (lower.tail - lower.head).length
    dist = min(max(reach_dir.length, abs(a - b) + .025), a + b - .015)
    direction = reach_dir.normalized()
    perpendicular = elbow_hint - origin
    perpendicular -= direction * perpendicular.dot(direction)
    if perpendicular.length < .001:
        perpendicular = Vector((1, 0, 0))
    projection = (a * a + dist * dist - b * b) / (2 * dist)
    offset = math.sqrt(max(0, a * a - projection * projection))
    aim(upper, origin + direction * projection + perpendicular.normalized() * offset)
    aim(lower, origin + direction * dist)
    if palm_tip is not None:
        aim(palm, palm.head + palm_tip)


def ground_leg(bones, side, ankle, knee_hint):
    upper, lower = (bones[name + side] for name in ("UpperLeg", "LowerLeg"))
    # The terminal bone is used only for the two-link solve.
    reach((upper, lower, bones["LowerLeg" + side + "_end"]), ankle, knee_hint)


def stance(bones, name, phase, moving):
    step = math.sin(phase) if moving else 0
    stride = math.cos(phase) if moving else 0
    body = bones["Body"]
    prone = name == "Prone"
    height = (.71 + .04 * abs(stride)) if prone else (1.54 + .07 * abs(stride))
    position = Vector((.04 * step, .18 if prone else .02, height))
    pose_at(body, position, 1.40 if prone else .33)
    if prone:
        head = bones["Head"]
        pose_at(head, head.head.copy(), -1.10)
    for side, x, sign in ((".R", -.42, 1), (".L", .42, -1)):
        cycle = step * sign
        lift = max(0., stride * sign)
        ankle = Vector((x, 2.03 - .28 * cycle, .13 + .19 * lift)) if prone else Vector(
            (x, .07 + .40 * cycle, .072 + .22 * lift))
        knee = Vector((x * 1.10, 1.08, -.31)) if prone else Vector((x, -1.28, .68))
        ground_leg(bones, side, ankle, knee)
        pose_at(bones["Foot" + side], ankle, .56 if prone else -.27 * lift)
        chain = tuple(bones[n + side] for n in ("UpperArm", "LowerArm", "Palm"))
        if prone:
            wrist = Vector((x * 1.55, -2.10 + .39 * cycle, .17 + .17 * lift))
            reach(chain, wrist, Vector((x * 2.8, -1.33, .20)), Vector((0, -1, -.12)))
        else:
            wrist = Vector((x * 1.50, -.43 + .27 * cycle, 1.52 + .08 * lift))
            reach(chain, wrist, Vector((x * 1.75, .26, 1.28)), Vector((0, -.85, -.5)))


def grip(bones, target, palm_tip=Vector((0, -.85, -.3)), elbow=None):
    reach(tuple(bones[n + ".R"] for n in ("UpperArm", "LowerArm", "Palm")), target,
          elbow or Vector((-.94, .17, 2.65)), palm_tip)
    for name, amount in (("MiddleHand.R", .43), ("Fingers.R", .57), ("Thumb2.R", .27)):
        finger = bones[name]
        finger.rotation_quaternion = finger.rotation_quaternion @ Matrix.Rotation(
            amount, 3, 'X').to_quaternion()


def timeline(bones, clip, t):
    if clip in ("CrouchIdle", "CrouchWalk", "ProneIdle", "ProneWalk"):
        stance(bones, clip.removesuffix("Walk").removesuffix("Idle"), t * math.tau,
               clip.endswith("Walk"))
        return
    if clip in ("HoldIdle", "HoldWalk"):
        stride = math.sin(t * math.tau) if clip.endswith("Walk") else 0
        grip(bones, Vector((-.64, -.77 + .24 * stride, 2.54 + .13 * stride)))
        return
    knots = {
        "Drop": [(0., (-.65, -.13, 2.27)), (.39, (-.69, .59, 3.37)),
                 (.55, (-.88, .45, 3.23)), (.76, (-.75, -1.25, 2.60)),
                 (1., (-.65, -.13, 2.27))],
        "Use": [(0., (-.64, -.77, 2.54)), (.48, (-.29, -.65, 3.91)),
                (.72, (-.29, -.65, 3.91)), (1., (-.64, -.77, 2.54))],
        "Put": [(0., (-.64, -.77, 2.54)), (.63, (-.61, -.98, 2.10)),
                (1., (-.65, -.13, 2.27))],
        "Throw": [(0., (-.64, -.77, 2.54)), (.30, (-.95, .28, 3.84)),
                  (.57, (-.61, -1.46, 3.43)), (1., (-.65, -.13, 2.27))],
    }[clip]
    for (start, first), (end, second) in zip(knots, knots[1:]):
        if t <= end:
            weight = (t - start) / (end - start)
            weight = weight * weight * (3 - 2 * weight)
            elbow = Vector((-1.32, .30, 2.65)) if clip == "Drop" else None
            grip(bones, Vector(first).lerp(Vector(second), weight), elbow=elbow)
            return


def add_actions(rig):
    scene = bpy.context.scene
    data = rig.animation_data
    for track in data.nla_tracks:
        track.mute = True
    bones = rig.pose.bones
    scene.frame_set(1)
    neutral = {bone.name: bone.matrix_basis.copy() for bone in bones}
    clips = {
        "HoldIdle": ("Idle", 48), "HoldWalk": ("Walk", 25),
        "CrouchIdle": ("Idle", 48), "CrouchWalk": ("Idle", 31),
        "ProneIdle": ("Idle", 48), "ProneWalk": ("Idle", 39),
        "Use": ("Idle", 20), "Put": ("Idle", 22), "Throw": ("Idle", 18), "Drop": ("Idle", 36),
    }
    for clip, (template, duration) in clips.items():
        sample = bpy.data.actions[ACTION_PREFIX + template]
        action = bpy.data.actions.new(ACTION_PREFIX + "Rpg" + clip)
        action.use_fake_user = True
        action.slots.new('OBJECT', rig.name)
        last_rotations = {}
        for frame in range(1, duration + 2):
            t = (frame - 1) / duration
            data.action = None
            for bone in bones:
                bone.matrix_basis = neutral[bone.name]
            data.action = sample
            data.action_slot = sample.slots[0]
            scene.frame_set(round(1 + t * (25 if template == "Walk" else 48)))
            bpy.context.view_layer.update()
            timeline(bones, clip, t)
            poses = {bone.name: bone.matrix_basis.copy() for bone in bones}
            data.action = action
            data.action_slot = action.slots[0]
            for bone in bones:
                loc, rot, scale = poses[bone.name].decompose()
                previous_rotation = last_rotations.get(bone.name)
                if previous_rotation is not None:
                    rot.make_compatible(previous_rotation)
                last_rotations[bone.name] = rot.copy()
                bone.rotation_mode = 'QUATERNION'
                bone.location, bone.rotation_quaternion, bone.scale = loc, rot, scale
                for attr in ("location", "rotation_quaternion", "scale"):
                    bone.keyframe_insert(data_path=attr, frame=frame, group=bone.name)
    data.action = bpy.data.actions[ACTION_PREFIX + "Idle"]
    for track in data.nla_tracks:
        track.mute = False
    scene.frame_set(1)


def material(name, color, roughness, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    bsdf = mat.node_tree.nodes.get("Principled BSDF").inputs
    bsdf["Base Color"].default_value = mat.diffuse_color
    bsdf["Roughness"].default_value = roughness
    bsdf["Metallic"].default_value = metallic
    return mat


def finish(obj, name, mat):
    obj.name = name
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def soft_shell(name, location, dimensions, radius, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel = obj.modifiers.new("Rounded sewn edges", 'BEVEL')
    bevel.width = radius
    bevel.segments = 5
    normals = obj.modifiers.new("Weighted normals", 'WEIGHTED_NORMAL')
    normals.keep_sharp = True
    return finish(obj, name, mat)


def piping(name, points, radius, mat):
    curve = bpy.data.curves.new(name, 'CURVE')
    curve.dimensions = '3D'
    curve.resolution_u = 10
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    path = curve.splines.new('BEZIER')
    path.bezier_points.add(len(points) - 1)
    for point, co in zip(path.bezier_points, points):
        point.co = co
        point.handle_left_type = point.handle_right_type = 'AUTO'
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)


def cylinder(name, radius, depth, z, mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=depth, location=(0, 0, z))
    obj = bpy.context.object
    bevel = obj.modifiers.new("Machined rims", 'BEVEL')
    bevel.width = .0024
    bevel.segments = 3
    obj.modifiers.new("Weighted normals", 'WEIGHTED_NORMAL')
    finish(obj, name, mat)


def props(keys=("backpack", "water_bottle", "flashlight", "notebook")):
    for key in keys:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        textile = material("Charcoal technical canvas", (.055, .073, .059), .89)
        panel = material("Waxed olive canvas", (.10, .132, .082), .76)
        trim = material("Graphite nylon webbing", (.025, .031, .025), .96)
        metal = material("Anodized hardware", (.13, .16, .15), .32, .63)
        if key == "backpack":
            textile = material("Natural oatmeal woven canvas", (.45, .338, .202), .91)
            panel = material("Saddle brown trim leather", (.245, .129, .063), .63)
            trim = material("Warm grey canvas edge binding", (.166, .134, .096), .88)
            metal = material("Antique brass zip hardware", (.42, .267, .115), .42, .65)
            # +Y faces away from the back in Blender, and becomes -Z in glTF.
            soft_shell("Padded back", (0, .024, 0), (.283, .060, .389), .029, trim)
            soft_shell("Curved daypack shell", (0, .083, .005), (.296, .143, .410), .070, textile)
            soft_shell("Reinforced leather base", (0, .082, -.164), (.285, .139, .064), .026, panel)
            soft_shell("Single front pouch", (0, .159, -.075), (.226, .055, .172), .027, textile)
            soft_shell("Blank stitched leather patch", (0, .159, .077), (.059, .008, .026), .004, panel)
            piping("Main compartment zipper", [(-.126,.126,-.066),(-.126,.127,.099),
                   (-.080,.131,.181),(0,.136,.198),(.080,.131,.181),(.126,.127,.099),
                   (.126,.126,-.066)], .0029, trim)
            piping("Front pocket zipper", [(-.099,.177,-.023),(0,.189,-.020),(.095,.177,-.023)], .0025, trim)
            soft_shell("Leather zipper pull", (.118, .145, -.078), (.019, .009, .033), .003, panel)
            for side in (-1, 1):
                x = side * .105
                piping("Casual shoulder strap", [(x,.050,.175),(x,-.006,.195),
                       (x,-.055,.146),(x,-.068,.033),(x,-.040,-.126),(x,.023,-.162)], .012, trim)
                soft_shell("Strap adjuster", (x, -.047, -.106), (.031, .010, .034), .003, metal)
            piping("Leather carry handle", [(-.040,.054,.185),(-.026,.040,.225),
                   (.026,.040,.225),(.040,.054,.185)], .006, panel)
        elif key == "water_bottle":
            blue = material("Powder-coated slate blue", (.055, .16, .209), .48, .30)
            cylinder("Insulated bottle", .033, .174, -.008, blue)
            cylinder("Shoulder and neck", .027, .018, .083, blue)
            cylinder("Threaded cap", .026, .035, .105, trim)
            cylinder("Cap rim", .027, .004, .093, metal)
        elif key == "flashlight":
            lens = material("Optical glass", (.63, .78, .71), .10, .50)
            cylinder("Aluminium housing", .023, .131, -.010, metal)
            cylinder("Rubber grip", .025, .067, -.013, trim)
            for z in (-.043, -.033, -.023, -.013, -.003, .007, .017):
                cylinder("Knurled grip ring", .026, .003, z, metal)
            cylinder("Bezel", .031, .032, .066, trim)
            cylinder("Lens", .027, .004, .083, lens)
        else:
            paper = material("Uncoated cream pages", (.76, .67, .48), .94)
            soft_shell("Bound pages", (0, 0, 0), (.105, .013, .152), .004, paper)
            for y in (-.008, .008):
                soft_shell("Cloth cover", (0, y, 0), (.110, .004, .158), .0015, panel)
            soft_shell("Spine fabric", (-.052, 0, 0), (.010, .018, .158), .004, trim)
            soft_shell("Elastic clasp", (.038, 0, 0), (.006, .021, .161), .001, trim)
        bpy.ops.export_scene.gltf(filepath=str(OUT / (key + ".glb")), export_format="GLB",
                                  export_apply=True, export_animations=False)
