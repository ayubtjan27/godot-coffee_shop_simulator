"""Generate original low-poly cafe furniture for Godot using Blender's Python API."""

import os

import bpy


def material(name, color, roughness, metallic=0.0):
    value = bpy.data.materials.new(name)
    value.diffuse_color = (*color, 1.0)
    value.use_nodes = True
    shader = value.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return value


def cube(name, location, dimensions, surface, bevel=0.025):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(surface)
    if bevel:
        modifier = obj.modifiers.new("Furniture edge bevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
        obj.modifiers.new("Weighted furniture normals", "WEIGHTED_NORMAL")
    return obj


def build_chair(directory):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    oak = material("Natural oak", (0.50, 0.31, 0.16), 0.48)
    emerald = material("Emerald upholstered seat", (0.055, 0.23, 0.15), 0.83)
    steel = material("Matte graphite steel", (0.065, 0.075, 0.07), 0.34, 0.68)

    cube("Tailored emerald seat cushion", (0, 0.49, 0), (0.68, 0.13, 0.68), emerald, 0.07)
    cube("Oak chair back", (0, 0.87, -0.275), (0.66, 0.74, 0.095), oak, 0.065)
    cube("Emerald chair back upholstery", (0, 0.87, -0.215), (0.51, 0.55, 0.045), emerald, 0.055)
    for x in (-0.255, 0.255):
        for z in (-0.255, 0.255):
            cube("Tapered graphite chair leg", (x, 0.235, z), (0.045, 0.47, 0.045), steel, 0.016)
    for x in (-0.29, 0.29):
        cube("Chair back upright", (x, 0.82, -0.275), (0.045, 0.84, 0.045), oak, 0.016)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(directory, "cafe_chair.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
    )


def build_table(directory):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    oak = material("Light smoked oak tabletop", (0.58, 0.39, 0.22), 0.42)
    steel = material("Matte graphite table frame", (0.055, 0.065, 0.06), 0.33, 0.72)
    cube("Rounded oak cafe tabletop", (0, 0.94, 0), (1.3, 0.12, 0.82), oak, 0.075)
    cube("Under-table steel frame", (0, 0.86, 0), (0.94, 0.055, 0.56), steel, 0.025)
    for x in (-0.48, 0.48):
        for z in (-0.27, 0.27):
            cube("Slim graphite table leg", (x, 0.43, z), (0.055, 0.86, 0.055), steel, 0.02)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(directory, "cafe_table.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
    )


def main():
    project_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    output_dir = os.path.join(project_dir, "assets", "models")
    os.makedirs(output_dir, exist_ok=True)
    build_chair(output_dir)
    build_table(output_dir)
    print("Exported original Blender cafe furniture to %s" % output_dir)


if __name__ == "__main__":
    main()
