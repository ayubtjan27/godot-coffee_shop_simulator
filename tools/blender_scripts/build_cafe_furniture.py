"""Generate original low-poly cafe furniture for Godot using Blender's Python API."""

import os
import math

import bpy


def material(name, color, roughness, metallic=0.0, texture_maps=None):
    value = bpy.data.materials.new(name)
    value.diffuse_color = (*color, 1.0)
    if value.node_tree is None:
        value.use_nodes = True
    nodes = value.node_tree.nodes
    links = value.node_tree.links
    nodes.clear()
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(shader.outputs["BSDF"], output.inputs["Surface"])
    if texture_maps:
        coordinates = nodes.new("ShaderNodeTexCoord")
        for map_name, input_name, color_space in [
            ("Color", "Base Color", "sRGB"),
            ("Roughness", "Roughness", "Non-Color"),
        ]:
            path = texture_maps.get(map_name)
            if not path or not os.path.isfile(path):
                continue
            image = bpy.data.images.load(path, check_existing=True)
            image.colorspace_settings.name = color_space
            image.pack()
            image_texture = nodes.new("ShaderNodeTexImage")
            image_texture.image = image
            links.new(coordinates.outputs["UV"], image_texture.inputs["Vector"])
            links.new(image_texture.outputs["Color"], shader.inputs[input_name])
        normal_path = texture_maps.get("NormalGL")
        if normal_path and os.path.isfile(normal_path):
            image = bpy.data.images.load(normal_path, check_existing=True)
            image.colorspace_settings.name = "Non-Color"
            image.pack()
            image_texture = nodes.new("ShaderNodeTexImage")
            image_texture.image = image
            links.new(coordinates.outputs["UV"], image_texture.inputs["Vector"])
            normal_map = nodes.new("ShaderNodeNormalMap")
            links.new(image_texture.outputs["Color"], normal_map.inputs["Color"])
            links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])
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


def cylinder(name, location, radius, depth, surface, bevel=0.02, vertices=32):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices,
        radius=radius,
        depth=depth,
        location=location,
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(surface)
    if bevel:
        modifier = obj.modifiers.new("Soft furniture edge", "BEVEL")
        modifier.width = bevel
        modifier.segments = 2
        obj.modifiers.new("Weighted furniture normals", "WEIGHTED_NORMAL")
    return obj


def _texture_maps(directory, prefix):
    return {
        map_name: os.path.join(directory, "%s_%s.jpg" % (prefix, map_name))
        for map_name in ("Color", "NormalGL", "Roughness")
    }


def build_chair(output_dir, texture_dir):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    oak = material(
        "Textured smoked oak",
        (0.50, 0.31, 0.16),
        0.48,
        texture_maps=_texture_maps(texture_dir, "WoodFloor051"),
    )
    emerald = material(
        "Textured emerald cafe upholstery",
        (0.055, 0.23, 0.15),
        0.83,
        texture_maps={
            "NormalGL": _texture_maps(texture_dir, "Fabric022")["NormalGL"],
            "Roughness": _texture_maps(texture_dir, "Fabric022")["Roughness"],
        },
    )
    steel = material("Matte graphite steel", (0.065, 0.075, 0.07), 0.34, 0.68)

    cube("Upholstered cafe seat", (0, 0.5, 0), (0.68, 0.14, 0.68), emerald, 0.075)
    cube("Solid oak chair back", (0, 0.9, -0.29), (0.68, 0.72, 0.1), oak, 0.065)
    cube("Upholstered chair back panel", (0, 0.9, -0.225), (0.52, 0.55, 0.055), emerald, 0.055)
    for x in (-0.27, 0.27):
        for z in (-0.27, 0.27):
            cube("Graphite steel chair leg", (x, 0.235, z), (0.052, 0.47, 0.052), steel, 0.018)
        cube("Oak chair back upright", (x, 0.9, -0.29), (0.055, 0.78, 0.07), oak, 0.018)
    for z in (-0.27, 0.27):
        cube("Chair frame side stretcher", (0, 0.28, z), (0.5, 0.045, 0.045), steel, 0.014)

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(output_dir, "cafe_chair.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
    )


def build_table(output_dir, texture_dir):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    oak = material(
        "Textured smoked oak tabletop",
        (0.58, 0.39, 0.22),
        0.42,
        texture_maps=_texture_maps(texture_dir, "WoodFloor051"),
    )
    steel = material("Matte graphite table frame", (0.055, 0.065, 0.06), 0.33, 0.72)
    cylinder("Round oak cafe tabletop", (0, 0.94, 0), 0.65, 0.12, oak, 0.045, 48)
    cylinder("Tabletop graphite edge band", (0, 0.875, 0), 0.63, 0.035, steel, 0.012, 48)
    cylinder("Cafe table pedestal", (0, 0.49, 0), 0.12, 0.78, steel, 0.025, 24)
    cylinder("Weighted cafe table foot", (0, 0.085, 0), 0.36, 0.12, steel, 0.025, 32)
    for angle in (0.0, 1.5708, 3.1416, 4.7124):
        x = 0.27 * math.cos(angle)
        z = 0.27 * math.sin(angle)
        cube("Four-way table base support", (x, 0.055, z), (0.22, 0.06, 0.11), steel, 0.025).rotation_euler[1] = angle
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(output_dir, "cafe_table.glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
    )


def main():
    project_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    output_dir = os.path.join(project_dir, "assets", "models")
    texture_dir = os.path.join(project_dir, "assets", "textures")
    os.makedirs(output_dir, exist_ok=True)
    build_chair(output_dir, texture_dir)
    build_table(output_dir, texture_dir)
    print("Exported original Blender cafe furniture to %s" % output_dir)


if __name__ == "__main__":
    main()
