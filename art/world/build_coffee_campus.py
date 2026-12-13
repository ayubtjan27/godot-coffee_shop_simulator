"""Build the long Coffee Shop galleries, gardens, vehicle approach and skybridge."""
import math
from pathlib import Path
from random import Random

import bpy
import numpy as np


ROOT = Path(__file__).resolve().parents[2]
rng = Random(2210)
bpy.ops.wm.read_factory_settings(use_empty=True)
visuals = {}


def material(name, rgb, roughness=.72, metal=0, alpha=1, glow=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, alpha)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    for name, value in {
        "Base Color": (*rgb, 1), "Roughness": roughness, "Metallic": metal,
        "Alpha": alpha, "Emission Color": (*rgb, 1), "Emission Strength": glow,
    }.items():
        shader.inputs[name].default_value = value
    return mat


oak = material("Oiled teak louvers", (.37, .175, .080))
wood = material("Dark end-grain teak", (.20, .099, .043))
brick = material("Fired sienna terracotta", (.48, .195, .101), .81)
clay = material("Dark Bali terracotta", (.29, .116, .065), .88)
basalt = material("Brushed volcanic andesite", (.115, .129, .123), .82)
bed = material("Coffee root bed", (.12, .102, .058), .94)
paving = material("Warm split-face limestone", (.53, .48, .37), .71)
asphalt = material("Sealed driveway aggregate", (.095, .106, .105), .88)
ink = material("Black bronze frames", (.054, .067, .060), .46, .55)
glass = material("Smoked gallery glazing", (.53, .71, .64), .15, .16, .28)
forest = material("Olive woven upholstery", (.085, .22, .155), .81)
stripe = material("Ivory traffic paint", (.79, .74, .60), .76)
gold = material("Ochre drop-off line", (.76, .47, .091), .67)
lamp = material("Warm recessed opal", (.95, .79, .53), .34, glow=2.0)
reed = material("Split bamboo and rattan", (.41,.233,.103), .76)
water = material("Bali water garden", (.086,.274,.262), .19, .18)
linen = material("Natural linen lounge seats", (.49,.427,.32), .86)
leaves = [material("Coffee foliage %d" % n, rgb, .79) for n, rgb in enumerate(
    [(.089, .257, .077), (.155, .335, .096), (.055, .149, .065)])]


def stone_texture(mat):
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    size = 128
    noise = np.random.default_rng(84).random((size,size), dtype=np.float32)
    aggregate = (noise + .6*np.roll(noise,1,axis=0) + .4*np.roll(noise,2,axis=1))/2
    normal = np.stack((
        .5 + (aggregate-np.roll(aggregate,1,axis=1))*.18,
        .5 + (aggregate-np.roll(aggregate,1,axis=0))*.18,
        np.ones_like(aggregate),
    ), axis=2)
    albedo = np.array(mat.diffuse_color[:3])[None,None,:]**(1/2.2) * (.73+.43*aggregate[:,:,None])
    rough = np.repeat((.69+.25*aggregate)[:,:,None],3,axis=2)
    for label, data, space in [("Albedo",albedo,"sRGB"),("Roughness",rough,"Non-Color"),("Normal",normal,"Non-Color")]:
        image = bpy.data.images.new(f"{mat.name} {label}", width=size, height=size, alpha=True)
        image.colorspace_settings.name = space
        image.pixels.foreach_set(np.concatenate((data,np.ones((size,size,1))),axis=2).astype(np.float32).ravel())
        image.pack()
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        if label == "Normal":
            bump = nodes.new("ShaderNodeNormalMap")
            links.new(texture.outputs["Color"],bump.inputs["Color"])
            links.new(bump.outputs["Normal"],shader.inputs["Normal"])
        else:
            links.new(texture.outputs["Color"],shader.inputs["Base Color" if label == "Albedo" else label])


stone_texture(basalt)


def point(x, y, z):
    return x, -z, y


def block(name, x, y, z, width, height, depth, mat, edge=.018, hit=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=point(x, y, z))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = width, depth, height
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
        visuals.setdefault(int(z // 12), []).append(obj)
    if edge:
        bevel = obj.modifiers.new("Rounded edge", "BEVEL")
        bevel.width, bevel.segments = edge, 2
        obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    if hit:
        block(name + "-colonly", x, y, z, width, height, depth, None, 0)
    return obj


def slab(name, x1, x2, z1, z2, top, mat=paving):
    block(name, (x1+x2)/2, top-.09, (z1+z2)/2, x2-x1, .18, z2-z1, mat, .007, True)


def wall(name, x, base, z, width, height, depth, mat=basalt):
    return block(name, x, base+height/2, z, width, height, depth, mat, .023, True)


def plant(x, base, z, height):
    bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=height*.042, radius2=height*.014,
                                    depth=height*.82, location=point(x, base+height*.40, z))
    stem = bpy.context.object
    stem.data.materials.append(wood)
    visuals.setdefault(int(z // 12), []).append(stem)
    for i in range(5):
        angle = i*math.tau/5
        sway = height*.22
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=point(
            x+math.cos(angle)*sway, base+height*(.72+.07*(i%3)), z+math.sin(angle)*sway))
        crown = bpy.context.object
        crown.scale = (height*.25, height*.31, height*.20)
        crown.rotation_euler.z = -angle
        crown.data.materials.append(leaves[i % len(leaves)])
        for polygon in crown.data.polygons:
            polygon.use_smooth = True
        visuals.setdefault(int(z // 12), []).append(crown)


def seat(x, height, z):
    wall("Andesite bench plinth", x, height, z, 1.78, .36, .49)
    block("Teak bench seat", x, height+.41, z, 2.14, .105, .59, oak, .038)
    block("Woven upholstery", x, height+.52, z, 1.92, .15, .48, forest, .064)


def rope(name, coordinates, thickness, mat):
    strand = bpy.data.curves.new(name,"CURVE")
    strand.dimensions = "3D"
    strand.resolution_u = 1
    strand.bevel_depth = thickness
    strand.bevel_resolution = 1
    spline = strand.splines.new("POLY")
    spline.points.add(len(coordinates)-1)
    for vertex, coord in zip(spline.points, coordinates):
        vertex.co = (*point(*coord),1)
    obj = bpy.data.objects.new(name,strand)
    bpy.context.collection.objects.link(obj)
    strand.materials.append(mat)
    zs = [coord[2] for coord in coordinates]
    visuals.setdefault(int(sum(zs)/len(zs) // 12), []).append(obj)


def woven_pendant(x, y, z, radius):
    for twist in (-1,1):
        for index in range(13):
            line = []
            for step in range(27):
                t = step/26
                azimuth = index*math.tau/13 + twist*t*3.8
                belly = (.13+.87*math.sin(math.pi*t)**.73)*radius
                line.append((x+belly*math.cos(azimuth),y-t*1.41,z+belly*.76*math.sin(azimuth)))
            rope("Woven rattan diagonal",line,.013,reed)
    rope("Pendant suspension",[(x,y,z),(x,6.28,z)],.012,ink)
    block("Warm pendant core",x,y-.38,z,.31,.12,.31,lamp,.074)


def pottery(name, x,y,z, radius,height, mat):
    bpy.ops.mesh.primitive_cone_add(vertices=18, radius1=radius*.79, radius2=radius,
                                    depth=height, location=point(x,y+height/2,z))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices)==4
    visuals.setdefault(int(z//12),[]).append(obj)
    return obj


# The core keeps its 14 x 12 m footprint. The 14 x 24 m galleries extend from the rear.
slab("Lobby extension", -7.0, 7.0, -31.0, -7.0, .027)
for xa, xb, za, zb in [(-7,-3.4,-17,-10),(3.4,7,-17,-10),
                       (-7,7,-31,-17),(-7,7,-10,-7)]:
    slab("Mezzanine gallery", xa, xb, za, zb, 3.20, oak)
for x in (-3.4, 3.4):
    wall("Atrium balustrade", x, 3.20, -13.5, .063, 1.07, 7, glass)
    block("Teak balustrade cap", x, 4.27, -13.5, .091, .07, 7, oak)
for z in (-17,-10):
    wall("Glass across atrium ends", 0, 3.20, z, 6.84, 1.07, .065, glass)
    block("Teak across atrium ends", 0, 4.27, z, 6.84, .07, .094, oak)
slab("Gallery planted flat roof", -7, 7, -31, -7, 6.42, basalt)

for x in (-6.94, 6.94):
    for index in range(8):
        z = -8.5 - index*3
        for level in (.027,3.20):
            if x > 0 and level < 1 and index < 3:
                continue
            wall("Gallery brick pier", x, level, z-1.39, .24, 3.18, .34, brick)
            wall("Glass to garden", x, level+.45, z, .052, 2.44, 2.62, glass)
            wall("Basalt window base", x, level, z, .25, .45, 2.62)
            block("Louver head joinery", x, level+2.92, z, .30, .24, 2.76, wood)
            for i in range(6):
                block("Fired clay vertical screen", x+(.21 if x>0 else -.21), level+1.97,
                      z-.99+i*.39, .081, 2.28, .113, brick if i%3 else clay)
for x in (-4.45, 4.45):
    wall("Rear garden glazing", x, .027, -30.96, 4.95, 3.13, .091, glass)
    wall("Upper garden glazing", x, 3.20, -30.96, 4.95, 2.91, .091, glass)
wall("Upper rear gallery center", 0, 3.20, -30.96, 4.04, 2.91, .091, glass)
wall("Garden gantry header", 0, 6.05, -30.96, 14, .37, .30, wood)
for x in (-6.75,-2.03,2.03,6.75):
    wall("Timber garden portal jamb", x, .027, -30.95, .17, 6.15, .25, oak)

for z in (-9.15,-19.65,-24.55,-28.55):
    for x in (-5.18,5.18):
        for y in (.027,3.20):
            if y < 1 and (z < -19.6 or x > 0):
                continue
            seat(x, y, z)
            block("Smoked glass pendant", x, y+2.55, z, .55, .086, .36, lamp, .034)
for x, z in [(-2.8,-15.5),(2.8,-15.5),(-2.8,-11.6),(2.8,-11.6)]:
    wall("Atrium planter", x, .027, z, .92, .42, .94)
    plant(x, .45, z, 2.84)
for x in (-5.15,5.15):
    wall("Coffee nursery bed", x, 3.20, -26.6, 1.6, .81, 1.03, wood)
    for z in (-26.9,-26.34):
        plant(x, 4.01, z, .72)

# Retail and lounge after the staffed bar. The central passage stays clear.
for z in (-8.6,-10.95,-13.3):
    wall("Tumbler cabinet teak backing",-6.63,.027,z,.22,2.49,2.15,wood)
    for height in (.54,1.04,1.54,2.04):
        block("Tumbler display shelf",-6.35,height,z,.56,.075,2.10,oak)
        block("Tumbler shelf warm light",-6.10,height-.072,z,.023,.019,1.93,lamp)
        for i, offset in enumerate((-.76,-.49,-.22,.13,.43,.72)):
            color = (forest,clay,linen,ink,brick,basalt)[i]
            pottery("Reusable coffee tumbler",-6.30,height+.04,z+offset,.065,.18+(i%3)*.037,color)
            pottery("Tumbler lid",-6.30,height+.22+(i%3)*.037,z+offset,.068,.025,ink)
    wall("Tumbler cabinet plinth",-6.43,.027,z,.66,.39,2.19,basalt)
for z in (-16.9,-19.2):
    for x in (-4.93,4.93):
        seat(x,.027,z-.77)
        pottery("Lounge stone table pedestal",x,.027,z+.36,.16,.57,basalt)
        pottery("Circular teak lounge table",x,.59,z+.36,.57,.082,oak)
        pottery("Cup on lounge table",x+.21,.67,z+.25,.043,.10,linen)
for x,y,z,radius in [(0,5.66,-11.5,1.32),(-.81,5.27,-14.1,1.02),(.56,5.50,-16.3,.81)]:
    woven_pendant(x,y,z,radius)
for z in (-10.4,-12.2,-14.0,-15.8):
    block("Atrium dark timber cross beam",0,6.16,z,13.77,.22,.23,wood)

# Academy and self-service occupy opposite rooms beyond the lounge.
for side in (-1,1):
    x = side*1.69
    for za,zb in [(-30.18,-25.46),(-22.40,-20.52)]:
        wall("Academy passage partition",x,.027,(za+zb)/2,.118,2.77,zb-za,glass)
        for offset in range(round((zb-za)/.48)+1):
            block("Academy wood screen mullions",x,1.40,za+.11+offset*.46,.11,2.77,.069,oak)
    wall("Academy portal header",x,2.43,-23.93,.19,.36,3.06,wood)
    for z in (-30.15,-20.59):
        wall("Academy back wall",side*4.31,.027,z,5.13,2.77,.12,basalt if z < -29 else glass)
    for z in (-27.35,-23.03):
        block("Academy warm ceiling light",side*4.67,2.97,z,1.52,.075,.27,lamp,.035)

for z in (-26.39,-28.34):
    wall("Academy training table base",-4.52,.027,z,2.93,.78,.68,oak)
    block("Classroom honed worktop",-4.52,.85,z,3.15,.10,.83,basalt,.033)
    for i,x in enumerate((-5.42,-4.55,-3.66)):
        pottery("Porcelain cupping bowl",x,.9,z,.12,.088,linen)
        pottery("Class sample tin",x+.27,.90,z-.17,.062,.165,(clay,forest,reed)[i])
        pottery("Coffee Academy stool",x,.027,z+.79,.19,.44,wood)
for x in (-5.37,-4.34,-3.32):
    block("Academy origin story framed panel",x,1.66,-30.04,.82,1.22,.08,wood,.022)
    block("Academy origin story paper",x,1.66,-29.994,.71,1.12,.015,linen,.008)
wall("Self-service stone counter",5.68,.027,-26.23,1.23,.95,6.32,oak)
block("Self-service stone top",5.66,1.01,-26.23,1.42,.10,6.48,basalt,.034)
for z in (-24.35,-25.62,-26.89):
    block("Self-service brewer housing",5.74,1.40,z,.77,.69,.70,ink,.064)
    block("Self-service brew control",5.343,1.59,z,.03,.13,.35,lamp,.022)
    block("Self-service brushed tray",5.37,1.115,z,.36,.066,.55,basalt,.017)
    for offset in (-.2,0,.2):
        pottery("Self-service ceramic cups",5.21,1.14,z+offset,.068,.10,linen)
seat(4.13,.027,-29.12)

# Vehicle drop-off occupies a recess beneath the mezzanine.
slab("Recessed lobby lay-by",4.48,7.04,-16.06,-7.06,.061,basalt)
for a,b in [(-16.02,-13.24),(-10.16,-7.06)]:
    wall("Drop-off lobby glass flank",4.46,.027,(a+b)/2,.084,2.72,b-a,glass)
wall("Drop-off rear wall",5.70,.027,-16.06,2.50,2.77,.16,brick)
wall("Drop-off front wall",5.70,.027,-7.1,2.50,2.77,.16,brick)
wall("Drop-off lobby door head",4.46,2.58,-11.70,.20,.21,3.08,ink)
for z in (-13.23,-10.17):
    wall("Drop-off glazed frame post",4.46,.027,z,.15,2.74,.14,ink)
block("Drop-off soffit light",5.93,2.93,-11.41,.12,.054,4.90,lamp)
for z in (-13.5,-10.2,-8.7):
    block("Drop-off painted curb",4.63,.076,z,.08,.017,1.09,gold,.004)

# The inspection gallery crosses the west side of the extension to the Annex.
for level in (9.72,13.05):
    slab("Staff gallery slab", -6.96, -.68, -30.86, -7.0, level, basalt if level == 13.05 else oak)
for level, height in [(6.42,3.30),(9.72,3.33)]:
    for x in (-6.94,-.67):
        if x < 0 and level == 9.72 and x < -6:
            for a,b in [(-30.86,-30.29),(-28.09,-7.10)]:
                wall("Staff west enclosure beside bridge", x, level, (a+b)/2, .17, height, b-a, brick)
        else:
            wall("Inspection gallery weather glazing", x, level, -18.99, .13, height, 23.73, glass)
    wall("Gallery rear enclosure", -3.81, level, -30.85, 6.33, height, .16, basalt)
    for x in (-3.78,):
        for z in (-9.40,-15.3,-21.1,-26.95):
            block("Inspection strip", x, level+height-.22, z, .10, .043, 1.7, lamp)
for level in (6.42,9.72):
    wall("North backstop beside gallery", 3.09, level, -7.0, 7.53, 3.20, .17, brick)

# Floor-five rooftop has no connection to the staff stair flights.
for z in (-5.28,.85):
    wall("Rooftop raised garden", -3.50, 13.05, z, 1.4, .44, 1.4, wood)
    plant(-3.5, 13.5, z, 2.65)
for x in (-4.5,.0,4.1):
    seat(x, 13.05, -3.83)
for x in (-5.35, 2.1):
    for z in (-5.5,-1.7):
        wall("Rooftop pergola forged column", x, 13.05, z, .14, 2.90, .14, ink)
for index in range(14):
    block("Pergola teak batten", -5.35+index*.575, 15.96, -3.6, .147, .20, 4.11, oak)

# Two-person skybridge separated from the driveway below, with views across the gardens.
slab("Skybridge floor", -13.06,-6.83,-30.28,-28.11,9.72, oak)
slab("Skybridge rain roof", -13.10,-6.84,-30.35,-28.04,13.01, basalt)
for z in (-30.24,-28.15):
    wall("Skybridge safety glazing", -9.97, 9.72, z, 6.22, 3.08, .074, glass)
    for x in (-13.0,-11.78,-10.56,-9.33,-8.11,-6.89):
        block("Skybridge mullion", x, 11.28, z, .091, 3.15, .093, ink)
    block("Skybridge structural spandrel",-9.97,9.91,z,6.22,.25,.09,ink)
    block("Skybridge handrail",-9.97,10.80,z,6.22,.05,.08,oak)
    for x in (-12.46,-10.94,-9.42,-7.9):
        rope("Skybridge bronze diagonal",[(x-.48,10.05,z),(x+.47,12.79,z)],.029,ink)
block("Skybridge ceiling light", -9.96, 12.73, -29.2, 5.36, .043, .12, lamp)

# Filter daylight into the original lobby with a terracotta screen and teak entry canopy.
for a,b in [(-6.77,-1.77),(1.77,6.77)]:
    block("Lobby screening bronze head", (a+b)/2, 5.47, 5.10, b-a, .13, .31, ink)
    block("Lobby screening bronze sill", (a+b)/2, 3.22, 5.10, b-a, .11, .31, ink)
    for index in range(17):
        x = a+.15+index*.284
        block("Lobby hand-fired terracotta fin", x, 4.345, 5.16, .105, 2.26, .243, brick if index%4 else clay)
block("Lobby sandstone canopy", 0, 3.12, 5.44, 4.76, .20, 1.28, basalt, .045)
for index in range(12):
    block("Lobby canopy teak underside", -2.30+index*.42, 2.99, 5.48, .047, .086, 1.17, oak)
block("Lobby entry warm strip",0,2.95,5.74,2.64,.027,.083,lamp)
for x in [-5.2,-3.34,3.34,5.2]:
    block("Terracotta fascia trough", x, 5.69, 5.27, 1.64, .15, .35, clay)
    for i in range(5):
        plant(x-.58+i*.29,5.74,5.33,.44+rng.uniform(-.13,.11))

# Connected driveway and lobby drop-off, with a kerb between them and the garden.
slab("East through driveway", 7.02,12.10,-41.1,16.34,.060,asphalt)
slab("Street driveway crossover", 11.9,15.15,12.66,16.95,.061,asphalt)
slab("Avenue sidewalk south of crossing", 12.16,13.24,17.12,25.55,.074)
slab("Avenue sidewalk north of crossing", 12.16,13.24,-23.0,12.60,.074)
slab("Tapered lobby dropoff apron", 5.76,8.06,5.22,11.79,.061,basalt)
for start,end in [(-30.83,-16.14),(-7.02,4.78),(11.80,14.27)]:
    block("Walkway separation kerb", 7.04,.13,(start+end)/2,.19,.15,end-start,paving)
for z in range(-39,12,3):
    block("Driveway center dashes", 9.57,.066,z,.067,.010,1.04,stripe,0)
for x in (6.97,12.17):
    wall("Vehicle gateway stone pier", x, .05, 11.57, .40, 3.99, .85)
    for i in range(4):
        block("Vehicle gateway wooden jamb inset", x-.20+i*.128, 2.10, 12.02, .061, 3.74, .108, oak)
block("Vehicle gateway bronze header", 9.57,4.07,11.57,5.59,.29,.59,ink,.046)
block("Vehicle gateway LED strip", 9.57,3.90,11.61,4.40,.058,.14,lamp)
for x in (-.91,.91):
    wall("Pedestrian garden entry bollard", x, .035, 15.3, .16, .82, .16, basalt)
slab("Pedestrian only stone walk", -.78,.78,12.48,18.65,.054)
slab("Pedestrian entry link", -2.10,.21,11.35,12.55,.045)
slab("East footpath to the garden", .77,13.12,17.39,18.54,.045)
for x in (-3.54,3.70):
    for index in range(3):
        plant(x + rng.uniform(-.35,.35), .03, 13.80 + index*1.38, 1.28+rng.uniform(-.2,.22))
for x in (-1.76,1.76):
    wall("Pedestrian basalt low garden wall",x,.035,16.49,.22,.46,3.24)
    for z in (15.18,17.83):
        pottery("Front coffee seedling pot",x,.48,z,.25,.23,clay)
        plant(x,.72,z,.62)

# Back garden is accessible from the main hall. Parking starts beyond its planted edge.
slab("Rear garden walk", -1.27,1.27,-37.0,-30.89,.027)
slab("Parking garden footpath", -7.03,7.12,-36.50,-35.18,.027)
for x in (-4.43,4.43):
    slab("Garden Bali stone terrace",x-2.23,x+2.23,-35.19,-31.10,.076,basalt)
    wall("Water court retaining stone",x,.076,-34.86,4.26,.34,.30)
    wall("Water court narrow edge",x+(-1.95 if x>0 else 1.95),.076,-33.49,.25,.36,2.75)
    wall("Water court outer edge",x+(-1.95 if x<0 else 1.95),.076,-33.49,.25,.36,2.75)
    wall("Water court front edge",x,.076,-32.14,4.16,.33,.24)
    still = block("CourtyardWater",x,.284,-33.50,3.75,.024,2.48,water,.009)
    visuals[int(-33.50//12)].remove(still)
    for i in range(9):
        rx = x-1.84+i*.46+rng.uniform(-.08,.13)
        rz = -34.52+rng.uniform(-.09,.17)
        rock=pottery("Split volcanic landscape stone",rx,.284,rz,.19+rng.uniform(.03,.17),.32+rng.uniform(.04,.38),basalt)
        rock.rotation_euler.z = rng.uniform(0,math.pi)
    wall("Waterfall back basalt courses",x,.076,-34.70,1.56,1.48,.38)
    for i in range(7):
        block("Balinese dry-stack ripple ledge",x,.21+i*.18,-34.48,1.55,.105,.23,basalt,.018)
    falls = block("CourtyardFalls",x,.881,-34.351,1.15,1.1,.018,water,.003)
    visuals[int(-34.351//12)].remove(falls)
    for dx in (-1.69,1.69):
        plant(x+dx,.33,-34.34,1.78+rng.uniform(.03,.38))
    for offset in (-.74,0,.74):
        pottery("Garden stone stool",x+offset,.10,-31.64,.25,.32,wood)

# Two ramp lanes in the retained west cut, continuing under the building into B1.
ramp_start, ramp_end = -41.05, -16.04
b1 = -3.18
ramp_mid, stretch = (ramp_start+ramp_end)/2, ramp_end-ramp_start
angle = math.atan2(b1-.060, stretch)
incline = block("Basement asphalt ramp",-9.80,(b1+.060)/2-.115,ramp_mid,
                5.44,.23,math.hypot(stretch,b1-.060),asphalt,.009,True)
incline.rotation_euler.x = -angle
bpy.data.objects.get("Basement asphalt ramp-colonly").rotation_euler.x = -angle
for x in (-12.49,-7.10):
    wall("Ramp retaining andesite flank",x,-3.33,ramp_mid,.16,3.93,stretch+.18,basalt)
    block("Ramp safety cap",x,.631,ramp_mid,.21,.079,stretch+.21,ink,.024)
for i in range(8):
    z = -39.38+i*2.85
    height = .060+(b1-.060)*(z-ramp_start)/stretch
    line = block("Ramp center divider",-9.80,height+.014,z,.082,.011,1.08,stripe,0)
    line.rotation_euler.x = -angle
slab("Ramp mouth connection", -12.53,-8.77,-43.54,-41.05,.062,asphalt)
slab("B1 drive tunnel", -12.53,-6.64,-16.18,4.75,b1,basalt)
slab("Basement tunnel roof", -12.60,-6.53,-15.61,4.79,-.31,basalt)
wall("B1 west tunnel flank",-12.50,b1,-5.54,.19,2.75,20.60,basalt)
wall("B1 southern turning wall",-9.61,b1,4.70,5.99,2.75,.17,basalt)
wall("B1 eastern tunnel flank",-6.74,b1,-10.63,.16,2.75,10.60,basalt)
for z in (-12.77,-8.73,-4.71,-.68,3.46):
    block("B1 tunnel opal ceiling strip",-9.69,-.55,z,1.16,.06,.15,lamp)

slab("Rear parking outer asphalt", -8.88,12.13,-48.7,-41.05,.062,asphalt)
slab("Rear parking inner asphalt", -7.05,12.13,-41.05,-36.52,.062,asphalt)
for x in (-7.7,-4.82,-1.94,.94,3.82,6.70):
    block("Parking car stall stripe", x,.074,-45.63,.10,.01,4.72,stripe,0)
for x in (-7.16,-6.2,-5.24,-4.28,-3.32):
    block("Motorcycle bay stripe",x,.074,-38.10,.064,.01,2.54,gold,0)
wall("Rear boundary west of the stalls",-8.73,.05,-46.14,.16,1.06,5.04)
wall("Rear boundary beside the avenue",12.08,.05,-42.98,.16,1.06,11.2)
wall("Northern parking boundary",1.66,.05,-48.68,20.9,1.06,.16)
for x in (-6.86,11.92):
    for z in (-38.66,-46.55):
        wall("Parking light post", x, .06, z, .10, 4.1, .10, ink)
        block("Parking luminaire",x,4.13,z,.52,.09,.41,lamp)
for i in range(8):
    block("Raised pedestrian crossing paint",7.31+i*.62,.073,-35.88,.31,.012,1.28,stripe,0)

# Batch spectral materials by area, keeping the collision meshes independent.
for segment, objects in visuals.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    bpy.context.object.name = f"Coffee Campus segment {segment}"

bpy.ops.export_scene.gltf(filepath=str(ROOT / "world/assets/coffee_campus.glb"),
                          export_format="GLB", export_apply=True, export_animations=False)
