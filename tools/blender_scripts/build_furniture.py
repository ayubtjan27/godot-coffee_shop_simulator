"""Generate a small PBR espresso station GLB using Blender's bundled Python API."""

import os
import sys

import bpy


def material(name, color, roughness, metallic=0.0):
    value = bpy.data.materials.new(name)
    value.diffuse_color = (*color, 1.0)
    if value.node_tree is None:
        value.use_nodes = True
    shader = value.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return value


def cube(name, location, dimensions, surface, bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(surface)
    if bevel:
        modifier = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj


def cylinder(name, location, radius, depth, surface, vertices=32):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=vertices,
        radius=radius,
        depth=depth,
        location=location,
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(surface)
    for polygon in obj.data.polygons:
        if len(polygon.vertices) > 4:
            polygon.use_smooth = True
    return obj


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    steel = material("Brushed stainless steel", (0.32, 0.37, 0.36), 0.24, 0.78)
    dark = material("Graphite enamel", (0.045, 0.06, 0.055), 0.28, 0.32)
    brass = material("Warm brass", (0.56, 0.37, 0.15), 0.25, 0.72)
    glass = material("Tinted glass", (0.09, 0.19, 0.17), 0.13, 0.18)
    cube("Espresso machine chassis", (-0.75, 1.61, -0.02), (1.72, 0.99, 0.76), steel, 0.085)
    cube("Machine face panel", (-0.75, 1.56, 0.39), (1.5, 0.61, 0.06), dark, 0.025)
    cube("Lower drip tray", (-0.75, 1.18, 0.37), (1.23, 0.075, 0.46), steel, 0.018)
    cube("Group head", (-0.77, 1.31, 0.4), (0.24, 0.27, 0.25), brass, 0.025)
    for x_position in (-1.25, -0.98, -0.52, -0.25):
        cylinder("Brass control dial", (x_position, 1.79, 0.39), 0.065, 0.045, brass)
    cylinder("Steam wand", (-0.06, 1.42, 0.34), 0.024, 0.56, steel, 16)
    cube("Portafilter handle", (-0.79, 1.26, 0.67), (0.09, 0.075, 0.43), dark, 0.025)

    cube("Coffee grinder housing", (0.85, 1.46, 0.0), (0.48, 0.69, 0.49), dark, 0.06)
    cylinder("Bean hopper", (0.85, 1.96, 0.0), 0.19, 0.35, glass, 48)
    cylinder("Grinder collar", (0.85, 1.77, 0.0), 0.2, 0.09, brass, 48)
    cube("Grinder dosing tray", (0.85, 1.1, 0.28), (0.36, 0.07, 0.32), steel, 0.02)

    cube("Milk pitcher", (1.48, 1.19, 0.12), (0.32, 0.37, 0.3), steel, 0.045)
    cylinder("Pitcher handle", (1.69, 1.21, 0.12), 0.1, 0.08, steel, 24)

    for index, syrup_color in enumerate(
        (
            (0.31, 0.1, 0.045),
            (0.46, 0.24, 0.08),
            (0.22, 0.17, 0.12),
        )
    ):
        syrup = material("Syrup glass %d" % index, syrup_color, 0.18, 0.08)
        x_position = 2.0 + index * 0.43
        cube("Syrup bottle %d" % index, (x_position, 1.28, 0.03), (0.25, 0.46, 0.23), syrup, 0.055)
        cylinder("Pump head %d" % index, (x_position, 1.55, 0.03), 0.045, 0.16, dark, 20)
        cube("Pump nozzle %d" % index, (x_position + 0.08, 1.61, 0.03), (0.18, 0.035, 0.035), dark, 0.008)

    cube("Milk pitcher", (1.48, 1.19, 0.12), (0.32, 0.37, 0.3), steel, 0.045)
    cylinder("Pitcher handle", (1.69, 1.21, 0.12), 0.1, 0.08, steel, 24)

    output = os.path.abspath(
        os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "espresso_equipment.glb")
    )
    os.makedirs(os.path.dirname(output), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=output,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print("Exported Blender espresso station: %s" % output)


if __name__ == "__main__":
    build()
