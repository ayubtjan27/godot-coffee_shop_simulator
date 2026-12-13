"""Model and export the original compact hatchback and crossover in Blender."""

from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import bpy
from mathutils import Vector


OUTPUT = Path(__file__).resolve().parents[2] / "assets/vehicle/cars"
AXLES = (-1.24, 1.26)
COLS = (-1, -.96, -.90, -.75, -.48, 0, .48, .75, .90, .96, 1)

# Each body section stores its longitudinal position, half-width, shoulder and crown.
BODY = [(-2.04, .71, .70, .76), (-1.99, .79, .79, .86), (-1.86, .855, .855, .92),
        (-1.64, .884, .88, .927), (-1.30, .901, .886, .929), (-.92, .890, .87, .915),
        (-.52, .875, .85, .894), (0, .870, .84, .888), (.52, .875, .827, .897),
        (.95, .889, .809, .882), (1.26, .904, .787, .859), (1.63, .885, .745, .818),
        (1.88, .845, .712, .779), (2.00, .797, .677, .749), (2.043, .755, .636, .703)]

# Glasshouse sections store position, belt width/height and roof width/height.
HATCH = [(-1.76, .74, .899, .715, .940), (-1.59, .755, .904, .642, 1.10),
         (-1.29, .774, .899, .591, 1.299), (-1.03, .781, .891, .580, 1.375),
         (-.69, .781, .877, .592, 1.430), (-.23, .764, .863, .605, 1.454),
         (.16, .753, .850, .611, 1.438), (.38, .752, .845, .613, 1.409),
         (.57, .756, .839, .647, 1.302), (.80, .759, .822, .690, 1.116),
         (1.015, .750, .817, .732, .881)]
CUV = [(-1.82, .75, .929, .714, .977), (-1.69, .770, .940, .671, 1.18),
       (-1.48, .780, .938, .633, 1.402), (-1.27, .785, .930, .616, 1.495),
       (-.91, .787, .918, .622, 1.531), (-.42, .781, .903, .628, 1.550),
       (.10, .773, .890, .632, 1.548), (.40, .765, .881, .627, 1.509),
       (.63, .767, .871, .649, 1.350), (.89, .769, .860, .704, 1.130),
       (1.085, .766, .852, .739, .923)]


def at(x, y, z):
    return Vector((x, -z, y))


def mix(a, b, t):
    return a + (b - a) * t


def row_lerp(profile, z):
    for a, b in zip(profile, profile[1:]):
        if z <= b[0]:
            t = max(0.0, (z - a[0]) / (b[0] - a[0]))
            return tuple(mix(v, w, t) for v, w in zip(a[1:], b[1:]))
    return profile[-1][1:]


def material(name, rgb, roughness, metal=0.0, light=0.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Coat Weight"].default_value = coat
    shader.inputs["Coat Roughness"].default_value = .22
    shader.inputs["Emission Color"].default_value = mat.diffuse_color
    shader.inputs["Emission Strength"].default_value = light
    return mat


def mesh(name, points, faces, mat, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata([at(*p) for p in points], [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for poly in data.polygons:
        poly.use_smooth = smooth
    return obj


def grid(name, rows, mat, flip=False, smooth=True):
    count = len(rows[0])
    faces = []
    for row in range(len(rows) - 1):
        for col in range(count - 1):
            a = row * count + col
            quad = (a, a + count, a + count + 1, a + 1)
            faces.append(quad[::-1] if flip else quad)
    return mesh(name, [point for row in rows for point in row], faces, mat, smooth)


def line(name, coords, radius, mat, rounding=1):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = rounding
    curve.use_fill_caps = True
    spline = curve.splines.new("POLY")
    spline.points.add(len(coords) - 1)
    for point, value in zip(spline.points, coords):
        point.co = (*at(*value), 1.0)
    curve.materials.append(mat)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return obj


def capsule(name, position, dimensions, mat, angle=0.0, segments=16, rings=8):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=at(*position))
    obj = bpy.context.object
    obj.name = name
    obj.scale = (dimensions[0] / 2, dimensions[2] / 2, dimensions[1] / 2)
    obj.rotation_euler.z = angle
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def merge(name, objects, origin=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    bpy.context.scene.cursor.location = at(*origin)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.material_slot_remove_unused()
    return obj


def arch_floor(z, crossover):
    rocker = .226 if crossover else .197
    wheel_z = min(AXLES, key=lambda v: abs(z - v))
    u = (z - wheel_z) / (.407 if crossover else .382)
    return rocker + (.531 if crossover else .505) * sqrt(max(0.0, 1 - u * u))


def side_skin(z, t, side, crossover):
    width, shoulder, _ = row_lerp(BODY, z)
    shoulder += .036 if crossover else 0
    bottom = arch_floor(z, crossover)
    # A crisper belt line above the wheel arch and a rounded rocker below it.
    x = width - .064 * (1 - t) ** 4 - .010 * sin(pi * t)
    return side * x, mix(bottom, shoulder, t), z


def rounded_bumper(point):
    x, y, z = point
    blend = max(0.0, (abs(z) - 1.60) / .45) ** 2
    corner = .092 * (abs(x) / .81) ** 2
    undercut = .072 * max(0.0, (.40 - y) / .20) ** 2
    return x, y, z - (1 if z > 0 else -1) * blend * (corner + undercut)


def body_shell(paint, undercoat, crossover):
    low, high = BODY[0][0], BODY[-1][0]
    arches = sorted({low, high, *[p[0] for p in BODY],
                     *[axis + (.407 if crossover else .382) * cos(i * pi / 24)
                       for axis in AXLES for i in range(25)]})
    sections = sorted({*arches, *[mix(low, high, i / 76) for i in range(77)]})
    rows = []
    for z in sections:
        width, shoulder, crown = row_lerp(BODY, z)
        rise = .036 if crossover else 0
        left = [side_skin(z, t, -1, crossover) for t in (0, .14, .44, .75, 1)]
        upper = [(x * width, crown + rise - (crown - shoulder) * abs(x) ** 2.7, z)
                 for x in COLS[1:-1]]
        right = [side_skin(z, t, 1, crossover) for t in (1, .75, .44, .14, 0)]
        rows.append([rounded_bumper(point) for point in left + upper + right])
    grid("Curved panels and wheel arch cuts", rows, paint)
    for row, end in ((rows[0], -1), (rows[-1], 1)):
        face = tuple(range(len(row)))
        mesh("Rounded bumper cap", row, [face[::-1] if end == 1 else face], paint)
    for side in (-1, 1):
        sill = []
        for z in sections:
            x, y, _ = side_skin(z, 0, side, crossover)
            sill.append([rounded_bumper(point) for point in
                         [(x, y, z), (x - side * .077, y - .027, z), (side * .627, y - .037, z)]])
        grid("Wheel arch liner and underside roll", sill, undercoat, flip=side == 1)
        if crossover:
            for axle in AXLES:
                trim_rows = []
                for i in range(27):
                    z = axle + .407 * cos(i * pi / 26)
                    row = []
                    for t in (.013, .16):
                        x, y, _ = side_skin(z, t, side, crossover)
                        row.append(rounded_bumper((x + .0045 * side, y, z)))
                    trim_rows.append(row)
                grid("Graphite crossover arch molding", trim_rows, undercoat, flip=side == -1)
    capsule("Underbody enclosure", (0, .246, -.025), (1.27, .18, 3.84), undercoat)


def cabin_side(profile, z, t, side, inset=0):
    base, belt, top, roof = row_lerp(profile, z)
    return side * (mix(base, top, t) + .024 * sin(t * pi) + inset), mix(belt, roof - .026, t), z


def roof_point(profile, z, x, lift=0):
    _, _, width, roof = row_lerp(profile, z)
    return x * width, roof - .026 * x * x + lift, z


def glasshouse(profile, paint, trim, glass, metal, crossover):
    ends = profile[0][0], profile[-1][0]
    steps = sorted({*[row[0] for row in profile], *[mix(*ends, i / 52) for i in range(53)]})
    grid("Formed roof and pillars", [[
        *[cabin_side(profile, z, t, -1) for t in (0, .25, .50, .75)],
        *[roof_point(profile, z, x) for x in COLS],
        *[cabin_side(profile, z, t, 1) for t in (.75, .50, .25, 0)]] for z in steps], paint)

    front = (.421, 1.001) if not crossover else (.448, 1.069)
    rear = (-1.729, -.944) if not crossover else (-1.797, -1.263)
    for name, limit in (("Windshield", front), ("Rear screen", rear)):
        for suffix, mat, inset, width in ((" gasket", trim, .008, .968), (" glass", glass, .014, .931)):
            start, finish = limit[0] + inset, limit[1] - inset
            grid(name + suffix, [[roof_point(profile, mix(start, finish, i / 14), width * x, inset)
                                  for x in COLS] for i in range(15)], mat)
        z = front[1] - .125 if name == "Windshield" else rear[0] + .10
        for left, right in ((-.63, -.01), (.05, .73)) if name == "Windshield" else ((-.36, .37),):
            line("Screen wiper", [roof_point(profile, z + .07 * abs(x), x, .025) for x in (left, (left + right) / 2, right)], .007, trim)

    windows = [(-1.57, -1.13, .20, .25, .73, .91), (-1.07, -.235, .18, .14, .91, .92),
               (-.172, .812, .135, .20, .91, .48)] if not crossover else [
               (-1.67, -1.185, .20, .18, .64, .91), (-1.12, -.205, .17, .14, .91, .92),
               (-.138, .867, .135, .20, .91, .48)]
    for side in (-1, 1):
        for z0, z1, t0, t1, h0, h1 in windows:
            for inset, mat in ((0.0, trim), (.020, glass)):
                rows = []
                for i in range(13):
                    u = i / 12
                    z = mix(z0 + inset, z1 - inset, u)
                    low = mix(t0, t1, u) + inset
                    high = mix(h0, h1, u) - inset
                    rows.append([cabin_side(profile, z, mix(low, high, v), side, .006 + inset * .22)
                                 for v in (0, .22, .55, .80, 1)])
                grid("Bonded side window", rows, mat, flip=side == 1)
        line("Satin window belt molding", [cabin_side(profile, mix(windows[0][0], windows[-1][1], i / 25), .113, side, .010)
                                           for i in range(26)], .007, metal)
        for z in (-1.045, -.15, .80):
            seam = []
            for step in range(11):
                t = step / 11
                x, y, zz = side_skin(z + .09 * (1 - t) ** 2, .11 + .88 * t, side, crossover)
                seam.append((x + side * .0035, y, zz))
            line("Door shut line", seam, .0036, trim)
        for z in (-.94, -.043):
            x, y, _ = side_skin(z, .85, side, crossover)
            capsule("Recessed door handle", (x + side * .010, y, z), (.044, .034, .162), paint)
            line("Door pull", [(x + side * .026, y+.005, z-.053), (x + side * .027, y+.008, z+.053)], .007, metal)
        x, y, z = cabin_side(profile, .735, .17, side)
        line("Sculpted mirror stalk", [(x, y, z), (side * .904, y+.027, z+.006)], .027, trim)
        capsule("Color-keyed mirror housing", (side * .936, y+.065, z+.018), (.196, .114, .186), paint, side * .15)
        capsule("Mirror face", (side * .945, y+.066, z-.062), (.151, .077, .028), metal, side * .15)
        if crossover:
            line("Satin roof rail", [(side * .48, 1.54, z) for z in (-1.04, -.89, -.48, .00, .23)], .023, metal)


def fascia_patch(name, outline, end, mat, lift=0.0):
    direction = 1 if end > 0 else -1
    points = [(x, y, end + direction * (lift - .077 * (abs(x) / .81) ** 2)) for x, y in outline]
    obj = mesh(name, points, [tuple(range(len(points)))], mat)
    # Lamps and grille sit flush to the curved fascia and have a small molded return.
    solidify = obj.modifiers.new("Lens thickness", "SOLIDIFY")
    solidify.thickness = .012 if lift < .025 else .006
    solidify.offset = 0
    bevel = obj.modifiers.new("Molded edge", "BEVEL")
    bevel.width, bevel.segments = .008, 2
    return obj


def details(trim, metal, smoke, white, red, amber, plate, crossover):
    nose, rear = 2.056, -2.055
    height = .025 if crossover else 0.0
    fascia_patch("Upper radiator grille", [(-.44,.627+height), (.44,.627+height), (.374,.451), (-.374,.451)], nose, trim, .010)
    fascia_patch("Wide lower intake", [(-.576,.393), (.576,.393), (.482,.269), (-.482,.269)], nose, trim, .009)
    for y in (.486, .521, .556, .591):
        line("Satin grille blade", [(x, y+height*.65, nose+.024-.077*(abs(x)/.81)**2)
                                  for x in (-.366,-.24,-.12,0,.12,.24,.366)], .006, metal)
    for y in (.293, .322, .351):
        line("Lower grille slat", [(x, y, nose+.021-.077*(abs(x)/.81)**2) for x in (-.45,-.24,0,.24,.45)], .006, smoke)
    capsule("Grille emblem", (0,.65+height,nose+.018), (.095,.043,.037), metal)
    for side in (-1, 1):
        for name, outline, mat, depth in (
            ("Swept headlamp lens", [(.413,.634),(.58,.711),(.764,.727),(.803,.680),(.721,.607),(.455,.592)], smoke, .016),
            ("White running lamp", [(.453,.638),(.591,.697),(.755,.710),(.770,.687),(.585,.666),(.468,.624)], white, .028),
            ("Projector optic", [(.561,.650),(.671,.663),(.667,.622),(.560,.611)], white, .025),
            ("Amber indicator", [(.705,.662),(.762,.674),(.769,.652),(.717,.634)], amber, .028),
            ("Fog lamp surround", [(.608,.395),(.742,.432),(.754,.348),(.628,.332)], trim, .017),
        ):
            fascia_patch(name, [(side*x, y+height) for x,y in outline], nose, mat, depth)
        for name, outline, mat, depth in (
            ("Tail lens", [(.368,.712),(.585,.750),(.772,.779),(.795,.735),(.745,.660),(.488,.665)], smoke, .019),
            ("Tail light signature", [(.395,.711),(.592,.731),(.770,.758),(.766,.729),(.690,.700),(.454,.688)], red, .029),
            ("Reverse strip", [(.512,.685),(.729,.698),(.721,.672),(.540,.666)], white, .026),
            ("Rear bumper reflector", [(.606,.410),(.742,.438),(.744,.407),(.612,.382)], red, .023),
        ):
            fascia_patch(name, [(side*x, y+height) for x,y in outline], rear, mat, depth)
    for end, y in ((nose,.435), (rear,.559)):
        direction = 1 if end > 0 else -1
        fascia_patch("Plate surround", [(-.247,y-.056),(.247,y-.056),(.247,y+.056),(-.247,y+.056)], end, trim, .022)
        fascia_patch("White number plate", [(-.218,y-.041),(.218,y-.041),(.218,y+.041),(-.218,y+.041)], end, plate, .034)
        text_data = bpy.data.curves.new("Registration", "FONT")
        text_data.body = "B 4137 RPL" if crossover else "B 6208 RPL"
        text_data.size = .055
        text_data.align_x = "CENTER"
        text_data.align_y = "CENTER"
        text_data.materials.append(trim)
        obj = bpy.data.objects.new("Registration", text_data)
        bpy.context.collection.objects.link(obj)
        obj.location = at(0, y, end + direction * .040)
        obj.rotation_euler = (pi/2, 0, 0 if direction == 1 else pi)


def wheel(position, name, radius, rubber, alloy, iron):
    x, y, z = position
    side = 1 if x > 0 else -1
    before = set(bpy.context.scene.objects)
    section = [(-.112, radius-.067), (-.108, radius-.016), (-.088, radius-.004),
               (-.065, radius), (-.029, radius), (-.024, radius-.004), (-.019, radius),
               (.019, radius), (.024, radius-.004), (.029, radius), (.065, radius), (.090, radius-.005),
               (.105, radius-.018), (.111, radius-.064), (.104, .203),
               (-.101, .203), (-.112, radius-.067)]
    rows = [[(x + axial, y + r * sin(tau*i/32), z + r*cos(tau*i/32))
             for axial, r in section] for i in range(33)]
    grid("Rounded tire carcass", rows, rubber, flip=True)
    rim_x = x + side * .101
    line("Turned outer wheel rim", [(rim_x, y+.207*sin(tau*i/32), z+.207*cos(tau*i/32)) for i in range(33)], .010, alloy, rounding=0)
    capsule("Brake disc", (x + side*.061, y, z), (.032,.343,.343), iron, segments=12, rings=6)
    capsule("Center cap", (x + side*.109, y, z), (.026,.113,.113), alloy, segments=12, rings=6)
    for i in range(5):
        a = i*tau/5
        for swing in (-.085, .085):
            line("Split wheel spoke", [(x + side*.110, y+.043*sin(a), z+.043*cos(a)),
                (x + side*.102, y+.113*sin(a+swing), z+.113*cos(a+swing)),
                (x + side*.103, y+.204*sin(a+swing*2), z+.204*cos(a+swing*2))], .013, alloy, rounding=0)
        capsule("Recessed wheel bolt", (x+side*.125, y+.039*sin(a+.3), z+.039*cos(a+.3)), (.011,.017,.017), iron,
                segments=8, rings=4)
    return merge(name, sorted(set(bpy.context.scene.objects) - before, key=lambda obj: obj.name), position)


def build(name, crossover):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    paint = material("Car body paint", (.115, .214, .271) if crossover else (.36, .089, .058), .26, .15, coat=.32)
    trim = material("Satin exterior trim", (.023, .027, .028), .62)
    smoke = material("Dark lamp housing", (.048, .058, .060), .31, .15)
    glass = material("Tinted automotive glass", (.047, .082, .110), .23, .19, coat=.36)
    metal = material("Brushed aluminum", (.60, .64, .66), .34, .65)
    iron = material("Machined brake disc", (.125,.143,.153), .46, .61)
    rubber = material("Tire rubber", (.026,.029,.031), .92)
    white = material("White automotive optic", (.64,.75,.80), .22, .16, .35)
    red = material("Ruby automotive optic", (.56,.026,.035), .24, .13, .31)
    amber = material("Amber automotive optic", (.73,.27,.038), .32, .08, .22)
    plate = material("Reflective license plate", (.71,.72,.695), .64)

    body_shell(paint, trim, crossover)
    glasshouse(CUV if crossover else HATCH, paint, trim, glass, metal, crossover)
    details(trim, metal, smoke, white, red, amber, plate, crossover)
    merge("Body", sorted(scene.objects, key=lambda obj: obj.name))
    for axle, z in zip(("Rear", "Front"), AXLES):
        for side, sign in (("Left", 1), ("Right", -1)):
            r = .335 if crossover else .317
            wheel((sign * .748, r, z), f"Wheel{axle}{side}", r, rubber, metal, iron)
    bpy.ops.object.select_all(action="DESELECT")
    for workspace in bpy.data.workspaces:
        for screen in workspace.screens:
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    area.spaces.active.region_3d.view_distance = 6.8
                    area.spaces.active.region_3d.view_location = at(0, .54, 0)
                    area.spaces.active.shading.color_type = "MATERIAL"
    folder = OUTPUT / name
    source = folder / "source"
    source.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(source / f"{name}.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(folder / f"{name}.glb"), export_format="GLB",
                              export_apply=True, export_animations=False)


if __name__ == "__main__":
    build("urban_hatch", False)
    build("city_crossover", True)
