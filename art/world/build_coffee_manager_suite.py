"""Build the Coffee Shop manager suite and lift as a mobile glTF scene."""
from math import cos, sin, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "world" / "assets" / "coffee_manager_suite.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)


def surface(name, rgb, roughness, metal=0.0, light=0.0):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*rgb, 1.0)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Emission Strength"].default_value = light
    return material


walnut = surface("Smoked walnut veneer", (.215, .105, .056), .51)
oiled = surface("Open-pore oak", (.335, .216, .109), .54)
limestone = surface("Honed ivory limestone", (.78, .69, .54), .71)
linen = surface("Warm linen upholstery", (.66, .55, .40), .94)
leather = surface("Tanned green leather", (.068, .159, .12), .53)
plaster = surface("Limewash plaster", (.66, .62, .54), .87)
carpet = surface("Charcoal loop wool", (.074, .095, .10), .99)
dark = surface("Graphite satin lacquer", (.054, .066, .073), .62)
brass = surface("Brushed aged brass", (.58, .36, .126), .28, .76)
steel = surface("Brushed elevator stainless steel", (.46, .50, .51), .27, .82)
glass = surface("Smoked display glass", (.018, .040, .056), .16, .29)
light = surface("Warm diffused opal glass", (.99, .75, .46), .4, light=2.4)
paper = surface("Cream stationary", (.95, .88, .73), .92)
leaf = surface("Rubber plant foliage", (.08, .23, .076), .74)


def wood_grain(material, seed, contrast):
    size = 384
    rng = np.random.default_rng(seed)
    axis = np.linspace(0, 1, size, dtype=np.float32)
    length, width = np.meshgrid(axis, axis)
    drift = width + .012 * np.sin(11 * length + width * 14) + .008 * np.sin(16 * length)
    fibers = .52 * np.sin(160 * drift) + .24 * np.sin(381 * drift + length * 4)
    pores = rng.normal(0, .16, (size, size))
    strength = 1 + contrast * (fibers + pores)
    rgb = np.array(material.diffuse_color[:3])
    pixels = np.ones((size, size, 4), dtype=np.float32)
    pixels[:, :, :3] = np.clip(strength[:, :, None] * rgb, 0, 1)
    grain = bpy.data.images.new(material.name + " grain", width=size, height=size, alpha=False)
    grain.pixels.foreach_set(pixels.ravel())
    grain.pack()
    texture = material.node_tree.nodes.new("ShaderNodeTexImage")
    texture.image = grain
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    material.node_tree.links.new(texture.outputs["Color"], bsdf.inputs["Base Color"])


wood_grain(walnut, 1127, .35)
wood_grain(oiled, 233, .24)


def xyz(x, y, z):
    return (x, -z, y)


def cube(name, point, dimensions, material, rounding=.035, collision=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz(*point))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = xyz(dimensions[0], dimensions[1], -dimensions[2])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if material:
        obj.data.materials.append(material)
    if rounding > 0:
        bevel = obj.modifiers.new("Soft machined edge", "BEVEL")
        bevel.width = rounding
        bevel.segments = 3
        obj.modifiers.new("Weighted corners", "WEIGHTED_NORMAL")
    if collision:
        cube(name + "-colonly", point, dimensions, None, 0)
    return obj


def round_part(name, point, radius, height, material, bevel=.022):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=radius, depth=height, location=xyz(*point))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    edge = obj.modifiers.new("Finished rim", "BEVEL")
    edge.width = bevel
    edge.segments = 3
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def group(name, point):
    empty = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(empty)
    empty.location = xyz(*point)
    return empty


def parent_world(obj, root):
    matrix = obj.matrix_world.copy()
    obj.parent = root
    obj.matrix_world = matrix


def door(name, x, y, z, width, material):
    root = group(name, (x,y,z))
    bpy.context.view_layer.update()
    parent_world(cube(name+" Panel",(x,y+1.11,z),(.125,2.22,width),material,.024),root)
    parent_world(cube(name+" Reveal",(x-.068,y+1.10,z),(.018,1.85,width-.21),material,.023),root)
    for side in [-1,1]:
        parent_world(cube(name+" Handle",(x+side*.107,y+1.02,z+.49),(.078,.043,.21),brass,.019),root)
    return root


def frame(name,x,y,z,width):
    for side in [-1,1]:
        cube(name+" Jamb",(x,y+1.14,z+side*(width/2+.047)),(.26,2.29,.084),brass,.012)
    cube(name+" Header",(x,y+2.30,z),(.24,.12,width+.15),brass,.014)


lower, upper = 3.20, 9.72
suite_offset = -26.11
annex_offset = -4.0
front, rear = 1.28, -7.24
room_east, room_west = -9.03, -20.42
room_mid, room_depth = (front+rear)/2, front-rear
wall_height = 3.08
y_mid = upper+wall_height/2
floor_w = room_east-room_west
floor_x = (room_east+room_west)/2

cube("Manager marble foundation",(floor_x,upper-.10,room_mid),(floor_w,.20,room_depth),limestone,collision=True)
cube("Manager floating ceiling",(floor_x,upper+wall_height+.08,room_mid),(floor_w+.16,.18,room_depth+.17),plaster,collision=True)
cube("Suite front wall",(floor_x,y_mid,front),(floor_w,wall_height,.21),plaster,collision=True)
for a,b in [(room_west,-17.40),(-15.68,room_east)]:
    cube("Suite north wall",((a+b)/2,y_mid,rear),(b-a,wall_height,.21),plaster,collision=True)
cube("Suite west wall",(room_west,y_mid,room_mid),(.20,wall_height,room_depth),walnut,collision=True)
for z in (-6.67, -.91):
    cube("West wing cantilever beam",(-19.66,upper-.22,z),(1.68,.24,.22),dark,.024)
for begin,end in [(rear,-3.98),(-2.20,front)]:
    cube("Lift lobby east wall",(room_east,y_mid,(begin+end)/2),(.20,wall_height,end-begin),plaster,collision=True)
door("ManagerSuiteDoor",room_east,upper,-3.09,1.75,walnut)
frame("Residence bridge door",room_east,upper,-3.09,1.75)

door_positions = [-6.52,-3.09,.12]
partition_x = -12.72
edge = rear
for number,z in enumerate(door_positions):
    width = 1.42 if number==1 else 1.18
    opening = z-width/2
    cube("Fluted lobby partition",(partition_x,y_mid,(edge+opening)/2),(.17,wall_height,opening-edge),walnut,collision=True)
    cube("Door wall header",(partition_x,upper+(wall_height+2.29)/2,z),(.17,wall_height-2.29,width),walnut,collision=True)
    edge = z+width/2
cube("Fluted lobby partition",(partition_x,y_mid,(edge+front)/2),(.17,wall_height,front-edge),walnut,collision=True)
for name,z,width in zip(("PrivateDoor","MeetingDoor","OfficeDoor"),door_positions,(1.18,1.42,1.18)):
    door(name,partition_x,upper,z,width-.035,walnut)
    frame(name,partition_x,upper,z,width)
for z in [-5.82,-.62]:
    cube("Private wing divider",((room_west+partition_x)/2,y_mid,z),(partition_x-room_west,wall_height,.16),plaster,collision=True)
for number in range(22):
    z = rear + .12 + number*.29
    cube("Limestone base trim",(-9.20,upper+.10,z),(.032,.15,.235),brass,.007)

# Reception lounge, centred on a shallow statement rug and warm stone furniture.
cube("Lounge rug",(-11.37,upper+.010,-1.87),(3.29,.018,2.71),carpet,.010)
cube("Sofa shadow plinth",(-11.33,upper+.109,-.89),(2.68,.16,.83),walnut,.08)
cube("Sofa back",(-11.33,upper+.68,-.56),(2.75,.65,.25),linen,.12)
for x in [-12.17,-11.34,-10.51]:
    cube("Sofa feather cushion",(x,upper+.49,-.85),(.78,.21,.72),linen,.10)
for x in [-12.77,-9.90]:
    cube("Sofa rolled arm",(x,upper+.61,-.86),(.24,.33,.83),linen,.11)
cube("Oval coffee table top",(-11.62,upper+.43,-1.91),(1.66,.09,.76),limestone,.043)
cube("Coffee table pedestal",(-11.62,upper+.22,-1.91),(.67,.34,.37),walnut,.065,collision=True)
cube("Hardcover magazine",(-11.88,upper+.496,-2.02),(.21,.035,.27),leather,.012)
round_part("Stone vase",(-11.29,upper+.61,-1.81),.112,.255,limestone)
cube("Reception credenza",(-11.35,upper+.43,-6.17),(2.54,.75,.54),walnut,.055)
cube("Brass credenza trim",(-11.35,upper+.83,-6.13),(2.56,.06,.58),brass,.023)
for x in [-12.8,-9.83]:
    round_part("Bronze planter",(x,upper+.29,-5.98),.245,.50,brass)
    for idx in range(7):
        angle=idx*tau/7
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,location=xyz(x+.15*cos(angle),upper+.75+.045*(idx%3),-5.98+.16*sin(angle)))
        obj=bpy.context.object
        obj.name="Decorative plant leaf"
        obj.scale=(.10,.22,.040)
        obj.rotation_euler=Euler((.36,.75,angle))
        obj.data.materials.append(leaf)
for z in [-5.85,-3.20,-1.10]:
    cube("Lobby wall sconce",(-9.20,upper+1.94,z),(.14,.37,.19),brass,.036)
    cube("Sconce opal diffuser",(-9.26,upper+2.00,z),(.11,.23,.14),light,.037)

# Meeting room. Leave the south aisle and the east doorway clear for the escort.
table_x,table_z=-16.94,-3.42
cube("Acoustic meeting carpet",(table_x,upper+.011,table_z),(5.04,.019,3.85),carpet,.012)
round_part("Circular conference table top",(table_x,upper+.755,table_z),.98,.105,oiled)
round_part("Conference pedestal",(table_x,upper+.37,table_z),.18,.67,dark)
round_part("Conference foot",(table_x,upper+.051,table_z),.53,.09,brass)
cube("Conference table collision-colonly",(table_x,upper+.42,table_z),(1.76,.82,1.76),None,0)
for n in range(7):
    angle=tau*n/7+.45
    cx,cz=table_x+1.43*cos(angle),table_z+1.43*sin(angle)
    def swivel(name, y, along, dims, mat):
        p=(cx+along*cos(angle),upper+y,cz+along*sin(angle))
        item=cube(name,p,dims,mat,.068)
        item.rotation_euler.z=-angle
    swivel("Executive leather seat",.47,0,(.59,.15,.58),leather)
    swivel("Executive curved back",.77,.23,(.15,.56,.58),leather)
    round_part("Chair gas lift",(cx,upper+.23,cz),.062,.40,steel)
    round_part("Chair weighted swivel",(cx,upper+.064,cz),.252,.047,dark)
    round_part("Meeting glass coaster",(table_x+.60*cos(angle),upper+.817,table_z+.60*sin(angle)),.052,.014,brass,.005)
cube("Meeting TV backing",(room_west+.17,upper+1.60,-3.48),(.15,1.23,2.24),walnut,.063)
cube("Meeting television",(room_west+.27,upper+1.64,-3.48),(.07,1.08,1.94),dark,.047)
cube("Antireflective TV panel",(room_west+.317,upper+1.64,-3.48),(.012,1.00,1.86),glass,.025)
cube("Meeting media sideboard",(room_west+.43,upper+.47,-3.46),(.40,.67,1.98),walnut,.043)
for z in (-4.74, -4.61, -4.48, -2.44, -2.31, -2.18):
    cube("Walnut media wall trim",(room_west+.13,upper+1.48,z),(.105,2.57,.045),oiled,.010)
for x in (-19.03, -18.66, -18.29, -17.92, -17.55, -17.18, -16.81, -16.44):
    cube("Conference acoustic slat",(x,upper+1.62,-5.71),(.077,1.97,.052),oiled,.012)
cube("Warm wall washer",(-17.73,upper+2.68,-5.66),(3.06,.059,.101),light,.012)
cube("Meeting pendant brass canopy",(table_x,upper+2.76,table_z),(1.87,.13,.30),brass,.043)
cube("Meeting pendant opal light",(table_x,upper+2.65,table_z),(1.73,.112,.24),light,.049)
cube("Contract portfolio",(-15.68,upper+.82,-3.74),(.34,.033,.225),dark,.018)
cube("Contract page",(-15.68,upper+.84,-3.74),(.292,.006,.189),paper,.004)

# Extend the private anteroom into a hotel-style residence beside the meeting suite.
residence_end = -13.80
residence_mid = (rear+residence_end)/2
cube("Residence honed limestone floor",(floor_x,upper-.10,residence_mid),(floor_w,.20,rear-residence_end),limestone,collision=True)
cube("Residence ceiling raft",(floor_x,upper+wall_height+.08,residence_mid),(floor_w,.18,rear-residence_end),plaster,collision=True)
for x in (room_east,room_west):
    cube("Residence long wall",(x,y_mid,residence_mid),(.20,wall_height,rear-residence_end),plaster,collision=True)
cube("Residence north wall",(floor_x,y_mid,residence_end),(floor_w,wall_height,.18),plaster,collision=True)
cube("Residence wool rug",(-15.65,upper+.014,-10.39),(6.3,.028,4.56),carpet,.018)
cube("King bed upholstered plinth",(-18.16,upper+.25,-11.88),(2.27,.50,2.42),walnut,.080,collision=True)
cube("King bed mattress",(-18.16,upper+.55,-11.91),(2.18,.28,2.27),linen,.14)
cube("Panelled headboard",(-18.16,upper+.95,-13.16),(2.75,1.31,.20),walnut,.065,collision=True)
cube("Turned-down woven coverlet",(-18.16,upper+.696,-11.50),(2.14,.055,1.30),carpet,.045)
for x in (-18.72,-17.59):
    cube("Feather pillow",(x,upper+.75,-12.67),(.90,.18,.51),linen,.11)
for x in (-19.67,-16.64):
    cube("Residence bedside table",(x,upper+.35,-12.59),(.59,.70,.51),walnut,.052,collision=True)
    round_part("Brass reading lamp",(x,upper+.88,-12.59),.14,.34,light)
cube("Daybed",(-11.01,upper+.38,-11.17),(1.02,.76,2.61),linen,.14,collision=True)
cube("Daybed walnut spine",(-10.57,upper+.64,-11.17),(.23,.57,2.63),walnut,.061)
for z in (-11.98,-10.55):
    cube("Down daybed cushion",(-10.77,upper+.82,z),(.29,.41,.43),carpet,.08)
cube("Residence writing console",(-12.33,upper+.45,-13.10),(2.47,.90,.60),walnut,.055,collision=True)
cube("Residence wardrobe",(-9.58,upper+1.09,-9.61),(.91,2.18,2.16),walnut,.042,collision=True)
cube("Residence pendant",(-15.79,upper+2.71,-10.12),(1.59,.094,.58),light,.045)
for index in range(19):
    cube("Residence headboard backdrop",(-20.06+index*.216,upper+1.51,-13.64),
         (.093,2.72,.115),oiled,.014)
cube("Residence timber screen",(-14.38,upper+.50,-12.75),(.16,1.0,1.71),walnut,.034,collision=True)
for index in range(7):
    cube("Residence screen vertical battens",(-14.38,upper+1.75,-13.47+index*.24),
         (.13,1.57,.072),oiled,.016)
round_part("Residence lounge side table",(-11.81,upper+.425,-10.13),.385,.09,limestone)
round_part("Residence lounge side table stem",(-11.81,upper+.21,-10.13),.117,.37,brass)
cube("Residence low lounge table",(-12.63,upper+.34,-11.23),(.74,.098,1.46),limestone,.05,collision=True)
cube("Residence television",(-13.23,upper+1.50,-13.62),(1.84,1.03,.10),dark,.050)
cube("Residence television glass",(-13.23,upper+1.51,-13.55),(1.73,.93,.040),glass,.032)
for level in (0.0,3.24,6.48):
    center = (front+residence_end)/2
    cube("Annex floor slab",(floor_x,level+.03,center),(floor_w,.22,front-residence_end),limestone,collision=True)
    for x in (room_east,room_west):
        cube("Annex volcanic stone facade",(x,level+1.65,center),(.23,3.24,front-residence_end),plaster,collision=True)
    for z in (front,residence_end):
        cube("Annex end facade",(floor_x,level+1.65,z),(floor_w,3.24,.23),plaster,collision=True)
    for index in range(31):
        z = residence_end+.24+index*.475
        cube("Annex ventilated teak screen",(room_east+.23,level+1.76,z),(.19,2.59,.102),oiled,.032)

for obj in bpy.context.scene.objects:
    if obj.parent is None:
        obj.location.x += annex_offset
        obj.location.y -= suite_offset

# Lift cabin. Its floor and rails move together as the Cabin node.
shaft_x,shaft_z=-8.05,-3.09
cabin=group("Cabin",(shaft_x,lower,shaft_z))
bpy.context.view_layer.update()
for tag,dy,dx,dz,dims,mat in [
    ("Cabin stone floor",-.067,0,0,(1.87,.13,1.78),limestone),
    ("Cabin glass roof",2.32,0,0,(1.87,.10,1.82),dark),
    ("Cabin left steel wall",1.15,0,-.91,(1.92,2.30,.082),steel),
    ("Cabin right steel wall",1.15,0,.91,(1.92,2.30,.082),steel),
    ("Cabin handrail",.95,0,-.85,(1.50,.058,.068),brass),
    ("Cabin ceiling panel",2.22,0,0,(.98,.055,1.21),light),
    ("Cabin button controls",1.21,.50,.85,(.21,.42,.075),dark),
]:
    parent_world(cube(tag,(shaft_x+dx,lower+dy,shaft_z+dz),dims,mat,.022),cabin)
for y,z in [(lower,-4.11),(lower,-2.07)]:
    cube("Elevator shaft wall",(shaft_x,(lower+upper+2.4)/2,z),(2.00,upper+2.4-lower,.14),dark,collision=True)
door("ManagerLowerDoor",-7.04,lower,shaft_z,1.64,walnut)
door("LiftUpperDoor",-7.04,upper,shaft_z,1.64,steel)
frame("Manager entrance",-7.04,lower,shaft_z,1.64)
frame("Upper lift opening",-7.04,upper,shaft_z,1.64)
cube("Shaft back enclosure",(-9.02,(lower+upper+2.40)/2,shaft_z),(.13,upper+2.40-lower,1.94),dark,collision=True)
cube("Sealed shaft at floor three",(-7.04,(lower+2.36+upper)/2,shaft_z),(.13,upper-lower-2.36,1.94),dark,collision=True)
cube("Manager shaft roof",(-8.04,upper+2.65,shaft_z),(2.09,.20,2.05),dark,collision=True)
cube("Ground level lift supports",(-8.10,1.57,-4.09),(1.99,3.14,.14),plaster,collision=True)

bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_apply=True, export_animations=False)
