"""Blender 5.3 CLI asset pipeline for Coffee Shop Simulator.

Exports clean Y-up GLB meshes (scale 1.0, floor/counter-aligned origins, SeatAnchor nodes,
and manifest metadata) for POS 2026, complete coffee bar stations, pickup table, served cups,
lounge chair, and bar stool.
"""

import json
import math
import os
import bpy


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def gpos(x, y_up, z_fwd):
    return (float(x), float(-z_fwd), float(y_up))


def gdim(w_x, h_y, d_z):
    return (float(w_x), float(d_z), float(h_y))


def make_material(name, color, roughness=0.45, metallic=0.0, emission=None, emission_strength=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    mat.diffuse_color = (color[0], color[1], color[2], alpha)
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], alpha)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 0.999 and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = (emission[0], emission[1], emission[2], 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_box(name, godot_pos, godot_size, mat, bevel=0.012, rot_godot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=gpos(*godot_pos))
    obj = bpy.context.active_object
    obj.name = name
    obj.dimensions = gdim(*godot_size)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if any(abs(v) > 1e-5 for v in rot_godot):
        obj.rotation_euler = (rot_godot[0], -rot_godot[2], rot_godot[1])
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.data.materials.append(mat)
    if bevel > 0.0:
        mod = obj.modifiers.new("EdgeBevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def add_cyl(name, godot_pos, radius, height, mat, vertices=28, bevel=0.006, r_top=None):
    if r_top is not None and abs(r_top - radius) > 1e-5:
        bpy.ops.mesh.primitive_cone_add(
            vertices=vertices,
            radius1=radius,
            radius2=r_top,
            depth=height,
            location=gpos(*godot_pos),
        )
    else:
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=vertices,
            radius=radius,
            depth=height,
            location=gpos(*godot_pos),
        )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    if bevel > 0.0:
        mod = obj.modifiers.new("RimBevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def add_torus(name, godot_pos, major_r, minor_r, mat, rot_x=0.0, rot_y=0.0):
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r,
        minor_radius=minor_r,
        major_segments=28,
        minor_segments=12,
        location=gpos(*godot_pos),
    )
    obj = bpy.context.active_object
    obj.name = name
    if abs(rot_x) > 1e-5 or abs(rot_y) > 1e-5:
        obj.rotation_euler = (rot_x, rot_y, 0.0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def add_anchor(name, godot_pos):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = "ARROWS"
    empty.empty_display_size = 0.15
    empty.location = gpos(*godot_pos)
    bpy.context.collection.objects.link(empty)
    return empty


def export_glb(output_path, blend_path=None):
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    if blend_path:
        os.makedirs(os.path.dirname(blend_path), exist_ok=True)
        if hasattr(bpy.context.preferences.filepaths, "file_preview_type"):
            bpy.context.preferences.filepaths.file_preview_type = "NONE"
        if hasattr(bpy.context.preferences.filepaths, "save_version"):
            bpy.context.preferences.filepaths.save_version = 0
        for stale in (blend_path, blend_path + "1", blend_path + "@"):
            if os.path.exists(stale):
                try:
                    os.remove(stale)
                except OSError:
                    pass
        bpy.ops.wm.save_as_mainfile(filepath=blend_path, check_existing=False)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )


def build_pos_2026(models_dir, blend_dir):
    clear_scene()
    graphite = make_material("POSGraphite", (0.07, 0.08, 0.085), 0.26, 0.45)
    aluminum = make_material("POSAluminum", (0.58, 0.61, 0.62), 0.22, 0.85)
    screen_glow = make_material("POSScreenOLED", (0.05, 0.22, 0.16), 0.12, 0.10, (0.10, 0.45, 0.32), 1.2)
    qris_glow = make_material("POSQrisGlow", (0.08, 0.42, 0.28), 0.14, 0.05, (0.16, 0.78, 0.50), 1.5)
    paper = make_material("POSPaper", (0.96, 0.95, 0.92), 0.72, 0.0)
    gold = make_material("POSBrassAccent", (0.76, 0.58, 0.24), 0.26, 0.78)

    add_box("POSCashDrawer", (0.0, 0.055, 0.0), (0.54, 0.11, 0.42), graphite, 0.012)
    add_box("POSDrawerSlot", (0.0, 0.055, -0.214), (0.24, 0.022, 0.015), aluminum, 0.004)
    add_box("POSKeyLock", (0.19, 0.055, -0.214), (0.022, 0.022, 0.015), gold, 0.003)
    add_box("POSStandBase", (0.0, 0.125, 0.0), (0.30, 0.03, 0.24), aluminum, 0.008)
    add_box("POSStandPillar", (0.0, 0.255, 0.0), (0.085, 0.24, 0.085), aluminum, 0.010)
    add_box("POSDualMonitorFrame", (0.0, 0.44, 0.0), (0.68, 0.42, 0.048), graphite, 0.012)
    add_box("POSBaristaScreen", (0.0, 0.44, -0.026), (0.62, 0.36, 0.008), screen_glow, 0.002)
    add_box("POSCustomerScreen", (0.0, 0.44, 0.026), (0.56, 0.32, 0.008), screen_glow, 0.002)

    add_box("POSReceiptPrinter", (-0.39, 0.08, -0.02), (0.17, 0.16, 0.20), graphite, 0.012)
    add_box("POSPrinterPaper", (-0.39, 0.175, -0.04), (0.085, 0.055, 0.012), paper, 0.002)
    add_box("POSNfcTerminal", (0.39, 0.025, 0.12), (0.15, 0.05, 0.20), graphite, 0.010)
    add_box("POSNfcPad", (0.39, 0.052, 0.12), (0.11, 0.008, 0.12), qris_glow, 0.002)

    export_glb(
        os.path.join(models_dir, "pos_2026.glb"),
        os.path.join(blend_dir, "pos_2026.blend"),
    )


def build_coffee_maker(models_dir, blend_dir):
    clear_scene()
    steel = make_material("EspressoSteel", (0.56, 0.59, 0.58), 0.22, 0.86)
    dark = make_material("EspressoMatte", (0.06, 0.07, 0.07), 0.30, 0.35)
    brass = make_material("EspressoBrass", (0.72, 0.50, 0.20), 0.24, 0.80)
    glass = make_material("HopperGlass", (0.28, 0.22, 0.15), 0.12, 0.05, alpha=0.72)
    ceramic = make_material("CupPorcelain", (0.95, 0.94, 0.90), 0.20, 0.0)

    add_box("EspressoChassis", (-0.18, 0.34, -0.04), (1.16, 0.62, 0.58), dark, 0.024)
    add_box("EspressoSideTrim", (-0.18, 0.35, -0.04), (1.18, 0.54, 0.50), steel, 0.018)
    add_box("EspressoFrontHead", (-0.18, 0.42, 0.24), (1.04, 0.30, 0.10), steel, 0.012)
    add_box("EspressoDripTray", (-0.18, 0.045, 0.22), (1.02, 0.09, 0.32), steel, 0.008)

    for gx in (-0.46, 0.10):
        add_cyl("GroupHead", (gx, 0.31, 0.26), 0.075, 0.11, brass, 28, 0.005)
        add_cyl("PortafilterBasket", (gx, 0.24, 0.26), 0.062, 0.055, steel, 24, 0.004)
        add_box("PortafilterHandle", (gx, 0.24, 0.41), (0.036, 0.034, 0.22), dark, 0.008)
        add_cyl("PressureGauge", (gx, 0.46, 0.295), 0.042, 0.02, brass, 24, 0.002)

    for cx in (-0.52, -0.30, -0.08, 0.14):
        add_cyl("WarmerCup", (cx, 0.69, -0.04), 0.042, 0.075, ceramic, 20, 0.003, r_top=0.052)

    add_box("BurrGrinderBody", (0.58, 0.25, -0.02), (0.28, 0.50, 0.32), dark, 0.016)
    add_cyl("BurrGrinderCollar", (0.58, 0.53, -0.02), 0.10, 0.07, brass, 28, 0.003)
    add_cyl("BurrBeanHopper", (0.58, 0.69, -0.02), 0.11, 0.26, glass, 28, 0.004, r_top=0.145)
    add_box("GrinderFork", (0.58, 0.14, 0.18), (0.14, 0.03, 0.14), steel, 0.004)

    export_glb(
        os.path.join(models_dir, "coffee_maker.glb"),
        os.path.join(blend_dir, "coffee_bar_suite.blend"),
    )


def build_milk_steamer(models_dir):
    clear_scene()
    steel = make_material("SteamerSteel", (0.60, 0.63, 0.63), 0.20, 0.88)
    dark = make_material("SteamerDark", (0.08, 0.09, 0.09), 0.32, 0.35)
    led = make_material("SteamerTempLED", (0.08, 0.35, 0.24), 0.12, 0.05, (0.15, 0.82, 0.52), 1.3)

    add_box("SteamerBaseTray", (0.0, 0.03, 0.0), (0.52, 0.06, 0.42), dark, 0.008)
    add_box("PitcherRinserGrate", (0.13, 0.065, 0.04), (0.20, 0.015, 0.26), steel, 0.003)
    add_box("SteamerTower", (-0.12, 0.24, -0.05), (0.22, 0.42, 0.26), steel, 0.014)
    add_box("SteamerTempScreen", (-0.12, 0.36, 0.084), (0.13, 0.065, 0.01), led, 0.002)
    add_cyl("SteamWandPipe", (-0.12, 0.21, 0.12), 0.012, 0.24, steel, 16, 0.001)
    add_cyl("FrothingPitcherMain", (-0.12, 0.14, 0.13), 0.055, 0.16, steel, 24, 0.003, r_top=0.048)
    add_cyl("FrothingPitcherSpare", (0.14, 0.15, 0.04), 0.052, 0.15, steel, 24, 0.003, r_top=0.046)

    export_glb(os.path.join(models_dir, "milk_steamer.glb"))


def build_syrup_station(models_dir):
    clear_scene()
    oak = make_material("SyrupOak", (0.46, 0.29, 0.16), 0.52, 0.0)
    dark = make_material("SyrupPump", (0.08, 0.08, 0.09), 0.28, 0.25)
    gold = make_material("SyrupLabel", (0.82, 0.68, 0.36), 0.32, 0.45)
    flavors = [
        ("Vanilla", (0.72, 0.52, 0.20)),
        ("Caramel", (0.56, 0.28, 0.09)),
        ("GulaAren", (0.32, 0.16, 0.07)),
        ("Hazelnut", (0.44, 0.22, 0.11)),
    ]

    add_box("SyrupRackTierLow", (0.0, 0.03, 0.06), (0.64, 0.06, 0.20), oak, 0.008)
    add_box("SyrupRackTierHigh", (0.0, 0.065, -0.10), (0.64, 0.13, 0.18), oak, 0.008)

    for idx, (fname, col) in enumerate(flavors):
        mat = make_material("SyrupGlass_%s" % fname, col, 0.14, 0.04, alpha=0.88)
        bx = -0.21 + idx * 0.14
        bz = 0.06 if idx % 2 == 0 else -0.10
        by = 0.06 if idx % 2 == 0 else 0.13
        add_cyl("SyrupBottle_%s" % fname, (bx, by + 0.13, bz), 0.044, 0.26, mat, 22, 0.004)
        add_cyl("SyrupNeck_%s" % fname, (bx, by + 0.28, bz), 0.018, 0.06, mat, 18, 0.0)
        add_cyl("SyrupLabel_%s" % fname, (bx, by + 0.13, bz), 0.0455, 0.09, gold, 22, 0.0)
        add_cyl("SyrupPumpStem_%s" % fname, (bx, by + 0.34, bz), 0.010, 0.08, dark, 14, 0.0)
        add_box("SyrupNozzle_%s" % fname, (bx, by + 0.38, bz + 0.035), (0.018, 0.016, 0.085), dark, 0.003)

    export_glb(os.path.join(models_dir, "syrup_station.glb"))


def build_sugar_station(models_dir):
    clear_scene()
    oak = make_material("SugarTrayOak", (0.48, 0.31, 0.17), 0.50, 0.0)
    brass = make_material("SugarBrass", (0.76, 0.57, 0.24), 0.24, 0.80)
    white_sugar = make_material("WhiteSugarJar", (0.95, 0.94, 0.90), 0.22, 0.0)
    aren_sugar = make_material("ArenCarafe", (0.38, 0.19, 0.08), 0.18, 0.04)
    brown_sugar = make_material("BrownSugarJar", (0.62, 0.40, 0.20), 0.30, 0.0)

    add_box("SugarOrganizerTray", (0.0, 0.022, 0.0), (0.50, 0.044, 0.32), oak, 0.008)
    add_cyl("WhiteSugarCanister", (-0.15, 0.13, 0.0), 0.062, 0.18, white_sugar, 24, 0.004)
    add_cyl("WhiteSugarLid", (-0.15, 0.23, 0.0), 0.065, 0.022, brass, 24, 0.003)
    add_cyl("GulaArenCarafe", (0.02, 0.145, -0.02), 0.058, 0.21, aren_sugar, 24, 0.004, r_top=0.036)
    add_cyl("GulaArenSpout", (0.02, 0.265, -0.02), 0.018, 0.04, brass, 16, 0.002)
    add_box("BrownSugarCaddy", (0.17, 0.09, 0.02), (0.12, 0.10, 0.16), brown_sugar, 0.006)

    export_glb(os.path.join(models_dir, "sugar_station.glb"))


def build_ice_station(models_dir):
    clear_scene()
    steel = make_material("IceBinSteel", (0.62, 0.65, 0.67), 0.20, 0.88)
    dark = make_material("IceBinGasket", (0.09, 0.11, 0.12), 0.42, 0.25)
    acrylic = make_material("IceBinLid", (0.76, 0.90, 0.96), 0.08, 0.05, alpha=0.58)
    ice_crystal = make_material("IceCubes", (0.85, 0.95, 0.99), 0.06, 0.02, alpha=0.80)

    add_box("IceStorageBinOuter", (0.0, 0.12, 0.0), (0.46, 0.24, 0.38), steel, 0.012)
    add_box("IceStorageRim", (0.0, 0.245, 0.0), (0.48, 0.022, 0.40), dark, 0.006)
    add_box("IceSlidingLidBack", (0.0, 0.262, -0.08), (0.44, 0.014, 0.18), acrylic, 0.003)
    add_box("IceScoopHolder", (0.245, 0.16, 0.06), (0.05, 0.11, 0.09), steel, 0.005)
    add_box("IceScoopBowl", (0.245, 0.21, 0.06), (0.038, 0.045, 0.07), steel, 0.004)
    add_cyl("IceScoopHandle", (0.245, 0.265, 0.06), 0.009, 0.08, dark, 14, 0.002)

    cube_offsets = [
        (-0.12, 0.22, 0.05), (-0.04, 0.225, 0.08), (0.05, 0.22, 0.04),
        (0.12, 0.224, 0.09), (-0.08, 0.222, 0.12), (0.02, 0.226, 0.13),
    ]
    for idx, pos in enumerate(cube_offsets):
        add_box("IceCube_%d" % idx, pos, (0.042, 0.038, 0.042), ice_crystal, 0.005, rot_godot=(0.15 * idx, 0.35 * idx, 0.1))

    export_glb(os.path.join(models_dir, "ice_station.glb"))


def build_mixer_finishing(models_dir):
    clear_scene()
    steel = make_material("MixerSteel", (0.60, 0.63, 0.64), 0.20, 0.88)
    rubber = make_material("BarMatRubber", (0.09, 0.10, 0.10), 0.78, 0.05)
    copper = make_material("ShakerCopper", (0.72, 0.44, 0.24), 0.26, 0.82)
    cream = make_material("WhipSiphon", (0.90, 0.91, 0.92), 0.24, 0.40)

    add_box("FinishingBarMat", (0.0, 0.01, 0.04), (0.62, 0.02, 0.42), rubber, 0.004)
    add_box("SpindleMixerBase", (-0.18, 0.03, -0.08), (0.16, 0.04, 0.18), steel, 0.006)
    add_box("SpindleMixerColumn", (-0.18, 0.20, -0.12), (0.065, 0.32, 0.08), steel, 0.008)
    add_box("SpindleMixerHead", (-0.18, 0.36, -0.06), (0.11, 0.10, 0.18), steel, 0.012)
    add_cyl("SpindleRod", (-0.18, 0.22, -0.02), 0.006, 0.18, steel, 12, 0.0)

    add_cyl("CocoaPowderShaker", (0.06, 0.09, -0.05), 0.042, 0.14, copper, 22, 0.003)
    add_cyl("CinnamonShaker", (0.17, 0.085, -0.05), 0.038, 0.13, steel, 22, 0.003)
    add_cyl("CreamWhipper", (0.23, 0.14, 0.08), 0.046, 0.24, cream, 24, 0.004, r_top=0.032)

    export_glb(os.path.join(models_dir, "mixer_finishing.glb"))


def build_dinein_cups(models_dir):
    clear_scene()
    oak = make_material("CupRackOak", (0.48, 0.31, 0.17), 0.50, 0.0)
    brass = make_material("CupRackBrass", (0.75, 0.56, 0.24), 0.25, 0.80)
    ceramic = make_material("DineInPorcelain", (0.96, 0.95, 0.91), 0.18, 0.0)
    emerald = make_material("DineInEmeraldRim", (0.11, 0.36, 0.24), 0.24, 0.0)
    crystal = make_material("DineInGlass", (0.80, 0.92, 0.96), 0.08, 0.05, alpha=0.65)

    add_box("CupRackBottomShelf", (0.0, 0.02, 0.0), (0.48, 0.035, 0.34), oak, 0.006)
    add_box("CupRackTopShelf", (0.0, 0.22, -0.03), (0.46, 0.03, 0.26), oak, 0.006)
    for px in (-0.20, 0.20):
        for pz in (-0.12, 0.10):
            add_cyl("CupRackPost", (px, 0.12, pz), 0.012, 0.20, brass, 14, 0.0)

    for idx in range(3):
        cx = -0.14 + idx * 0.14
        add_cyl("DineInSaucer_%d" % idx, (cx, 0.048, 0.06), 0.062, 0.014, ceramic, 22, 0.002)
        add_cyl("DineInMug_%d" % idx, (cx, 0.10, 0.06), 0.038, 0.09, ceramic, 22, 0.003, r_top=0.048)
        add_cyl("DineInEmeraldBand_%d" % idx, (cx, 0.135, 0.06), 0.0485, 0.014, emerald, 22, 0.0)
        add_cyl("DineInGlass_%d" % idx, (cx, 0.305, -0.03), 0.036, 0.14, crystal, 22, 0.002, r_top=0.046)

    export_glb(os.path.join(models_dir, "dinein_cups.glb"))


def build_pickup_table_and_cups(models_dir, blend_dir):
    clear_scene()
    oak_light = make_material("PickupOakSlat", (0.52, 0.34, 0.19), 0.56, 0.0)
    dark_stone = make_material("PickupQuartzTop", (0.20, 0.22, 0.21), 0.24, 0.10)
    brass = make_material("PickupCoasterBrass", (0.78, 0.60, 0.25), 0.24, 0.82)
    iron = make_material("PickupIronKick", (0.08, 0.09, 0.09), 0.42, 0.55)

    add_box("PickupKickplate", (0.0, 0.05, 0.0), (1.84, 0.10, 0.92), iron, 0.006)
    add_box("PickupCabinetCore", (0.0, 0.50, 0.0), (1.82, 0.82, 0.90), oak_light, 0.012)
    for s_idx in range(13):
        sx = -0.84 + s_idx * 0.14
        add_box("PickupTimberSlat_%02d" % s_idx, (sx, 0.50, 0.462), (0.045, 0.80, 0.025), oak_light, 0.004)
    add_box("PickupQuartzSlab", (0.0, 0.955, 0.0), (1.95, 0.11, 1.04), dark_stone, 0.012)

    for slot_i in range(5):
        cx = -0.50 + slot_i * 0.25
        add_cyl("PickupSlotCoaster_%d" % slot_i, (cx, 1.014, 0.03), 0.068, 0.008, brass, 26, 0.002)

    export_glb(
        os.path.join(models_dir, "pickup_table.glb"),
        os.path.join(blend_dir, "pickup_table.blend"),
    )

    # Dine-in served coffee cup (ceramic mug on saucer + handle + crema & latte art)
    clear_scene()
    ceramic = make_material("ServedPorcelain", (0.96, 0.95, 0.91), 0.18, 0.0)
    crema = make_material("EspressoCrema", (0.42, 0.24, 0.11), 0.22, 0.0)
    foam = make_material("LatteArtFoam", (0.95, 0.92, 0.85), 0.30, 0.0)
    add_cyl("ServedSaucer", (0.0, 0.008, 0.0), 0.074, 0.014, ceramic, 26, 0.002, r_top=0.082)
    add_cyl("ServedCeramicCup", (0.0, 0.062, 0.0), 0.040, 0.10, ceramic, 26, 0.003, r_top=0.054)
    add_torus("ServedCupHandle", (0.056, 0.064, 0.0), 0.024, 0.006, ceramic, rot_x=math.pi * 0.5)
    add_cyl("ServedCoffeeCrema", (0.0, 0.104, 0.0), 0.049, 0.012, crema, 24, 0.0)
    add_cyl("ServedLatteHeart", (0.0, 0.1105, 0.0), 0.025, 0.003, foam, 20, 0.0)
    export_glb(os.path.join(models_dir, "pickup_cup_dinein.glb"))

    # Take-away served coffee cup (kraft sleeve + matte black sip lid)
    clear_scene()
    paper = make_material("TakeawayPaper", (0.94, 0.92, 0.87), 0.48, 0.0)
    kraft = make_material("TakeawaySleeve", (0.58, 0.39, 0.22), 0.68, 0.0)
    lid_mat = make_material("TakeawaySipLid", (0.08, 0.11, 0.10), 0.28, 0.10)
    add_cyl("TakeawayCupBody", (0.0, 0.075, 0.0), 0.036, 0.15, paper, 26, 0.002, r_top=0.049)
    add_cyl("TakeawayKraftSleeve", (0.0, 0.078, 0.0), 0.042, 0.062, kraft, 26, 0.001, r_top=0.0465)
    add_cyl("TakeawayLidRim", (0.0, 0.154, 0.0), 0.051, 0.016, lid_mat, 26, 0.003)
    add_cyl("TakeawayLidTop", (0.0, 0.165, 0.0), 0.047, 0.012, lid_mat, 26, 0.002)
    export_glb(os.path.join(models_dir, "pickup_cup_takeaway.glb"))

    # Proper brown coffee paper carrier bag for Takeaway orders on Meja Pick-Up
    clear_scene()
    kraft_bag = make_material("TakeawayBrownKraftBag", (0.55, 0.37, 0.20), 0.78, 0.0)
    kraft_dark = make_material("TakeawayKraftFold", (0.42, 0.27, 0.14), 0.82, 0.0)
    emerald_seal = make_material("TakeawayBrandSeal", (0.08, 0.34, 0.22), 0.38, 0.0)
    gold_foil = make_material("TakeawayGoldStamp", (0.82, 0.67, 0.24), 0.28, 0.65)
    add_box("BrownBagBody", (0.0, 0.105, 0.0), (0.145, 0.21, 0.105), kraft_bag, 0.006)
    add_box("BrownBagTopCrimp", (0.0, 0.215, 0.0), (0.148, 0.018, 0.098), kraft_dark, 0.003)
    add_box("BrownBagSealSticker", (0.0, 0.195, 0.053), (0.044, 0.052, 0.004), emerald_seal, 0.001)
    add_box("BrownBagBrandMedallion", (0.0, 0.115, 0.054), (0.048, 0.048, 0.004), gold_foil, 0.006)
    add_torus("BrownBagTwistedHandleFront", (0.0, 0.235, 0.032), 0.034, 0.0045, kraft_dark, rot_x=math.pi * 0.5)
    add_torus("BrownBagTwistedHandleBack", (0.0, 0.235, -0.032), 0.034, 0.0045, kraft_dark, rot_x=math.pi * 0.5)
    export_glb(os.path.join(models_dir, "pickup_bag_takeaway.glb"))


def build_seating_set(models_dir, blend_dir):
    # 1. Lounge Chair (Seat top at Y = 0.45m, Backrest inner face at Z = -0.21m, SeatAnchor at (0, 0.45, 0.05))
    clear_scene()
    oak = make_material("ChairSmokedOak", (0.48, 0.31, 0.17), 0.48, 0.0)
    emerald = make_material("ChairEmeraldFabric", (0.09, 0.34, 0.22), 0.78, 0.0)
    steel = make_material("ChairGraphiteLeg", (0.08, 0.09, 0.09), 0.34, 0.72)

    add_box("ChairSeatFrame", (0.0, 0.395, 0.0), (0.58, 0.04, 0.56), oak, 0.008)
    add_box("ChairSeatCushion", (0.0, 0.43, 0.01), (0.56, 0.045, 0.54), emerald, 0.014)
    add_box("ChairBackrestOak", (0.0, 0.69, -0.255), (0.58, 0.44, 0.055), oak, 0.012)
    add_box("ChairBackrestPad", (0.0, 0.69, -0.222), (0.50, 0.36, 0.032), emerald, 0.010)

    for lx in (-0.24, 0.24):
        for lz in (-0.23, 0.23):
            add_cyl("ChairSteelLeg", (lx, 0.195, lz), 0.022, 0.39, steel, 16, 0.002)
        add_box("ChairBackPost", (lx, 0.62, -0.255), (0.042, 0.48, 0.045), steel, 0.005)
    add_anchor("SeatAnchor", (0.0, 0.45, 0.05))

    export_glb(
        os.path.join(models_dir, "chair_lounge.glb"),
        os.path.join(blend_dir, "seating_set.blend"),
    )

    # 2. Bar Stool (Seat top at Y = 0.62m, Footrest ring at Y = 0.185m, SeatAnchor at (0, 0.62, 0.02))
    clear_scene()
    oak = make_material("StoolSmokedOak", (0.50, 0.32, 0.18), 0.46, 0.0)
    emerald = make_material("StoolEmeraldLeather", (0.10, 0.36, 0.23), 0.58, 0.05)
    steel = make_material("StoolGraphiteFrame", (0.08, 0.09, 0.095), 0.32, 0.76)
    brass = make_material("StoolBrassFootring", (0.76, 0.58, 0.25), 0.24, 0.84)

    add_cyl("StoolOakBase", (0.0, 0.57, 0.0), 0.20, 0.04, oak, 28, 0.006)
    add_cyl("StoolLeatherCushion", (0.0, 0.60, 0.0), 0.195, 0.042, emerald, 28, 0.010)
    add_box("StoolLumbarLip", (0.0, 0.68, -0.175), (0.30, 0.13, 0.045), oak, 0.010)
    for angle in (0.785, 2.356, 3.927, 5.498):
        lx = math.cos(angle) * 0.16
        lz = math.sin(angle) * 0.16
        add_cyl("StoolLeg", (lx, 0.285, lz), 0.019, 0.57, steel, 14, 0.002)
    add_torus("StoolFootrestRing", (0.0, 0.185, 0.0), 0.175, 0.012, brass)
    add_anchor("SeatAnchor", (0.0, 0.62, 0.02))

    export_glb(os.path.join(models_dir, "chair_stool.glb"))


def write_manifest_json(models_dir):
    manifest = {
        "blender_version": bpy.app.version_string,
        "assets": [
            {
                "asset_key": "blender_pos_2026",
                "category": "pos_machine",
                "exported_scene_path": "res://assets/models/pos_2026.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_coffee_maker",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/coffee_maker.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_syrup_rack",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/syrup_station.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_sugar_dispenser",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/sugar_station.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_ice_station",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/ice_station.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_pickup_bag_takeaway",
                "category": "pickup_desk",
                "exported_scene_path": "res://assets/models/pickup_bag_takeaway.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_milk_steamer",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/milk_steamer.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_mixer_finishing",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/mixer_finishing.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_dinein_cups",
                "category": "coffee_equipment",
                "exported_scene_path": "res://assets/models/dinein_cups.glb",
                "seat_anchor_offset": None,
                "collision_profile": "box_safe",
            },
            {
                "asset_key": "blender_pickup_table",
                "category": "pickup_desk",
                "exported_scene_path": "res://assets/models/pickup_table.glb",
                "seat_anchor_offset": None,
                "collision_profile": "trimesh_safe",
            },
            {
                "asset_key": "blender_chair_lounge",
                "category": "chair",
                "exported_scene_path": "res://assets/models/chair_lounge.glb",
                "seat_anchor_offset": {"x": 0.0, "y": 0.45, "z": 0.05, "pitch_deg": 0.0},
                "collision_profile": "convex_safe",
            },
            {
                "asset_key": "blender_chair_stool",
                "category": "chair",
                "exported_scene_path": "res://assets/models/chair_stool.glb",
                "seat_anchor_offset": {"x": 0.0, "y": 0.62, "z": 0.02, "pitch_deg": 0.0},
                "collision_profile": "convex_safe",
            },
        ],
    }
    manifest_path = os.path.join(models_dir, "blender_asset_manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, indent=2)


def main():
    project_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    models_dir = os.path.join(project_dir, "assets", "models")
    blend_dir = os.path.join(project_dir, "build", "blender53")
    os.makedirs(models_dir, exist_ok=True)
    os.makedirs(blend_dir, exist_ok=True)

    build_pos_2026(models_dir, blend_dir)
    build_coffee_maker(models_dir, blend_dir)
    build_milk_steamer(models_dir)
    build_syrup_station(models_dir)
    build_sugar_station(models_dir)
    build_ice_station(models_dir)
    build_mixer_finishing(models_dir)
    build_dinein_cups(models_dir)
    build_pickup_table_and_cups(models_dir, blend_dir)
    build_seating_set(models_dir, blend_dir)
    write_manifest_json(models_dir)
    print("Blender %s asset suite exported to %s" % (bpy.app.version_string, models_dir))


if __name__ == "__main__":
    main()
