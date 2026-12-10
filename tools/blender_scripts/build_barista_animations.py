import math
import os
import sys
import bpy
from mathutils import Vector, Quaternion, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
FBX_PATH = os.path.join(PROJECT_DIR, "assets", "models", "characters", "Male_Casual.fbx")
OUT_GLB = os.path.join(PROJECT_DIR, "assets", "models", "characters", "Barista_Animated.glb")
OUT_BLEND = r"C:\Data\Project\Game\blender\barista_rig_53.blend"


def aim_bone_world(arm_obj, pbone, target_world_dir):
    bpy.context.view_layer.update()
    bone_mat = arm_obj.matrix_world @ pbone.matrix
    cur_dir = (bone_mat.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
    tgt_dir = target_world_dir.normalized()
    rot_diff_world = cur_dir.rotation_difference(tgt_dir)
    rot_world_3x3 = rot_diff_world.to_matrix()
    bone_rot_3x3 = bone_mat.to_3x3()
    delta_local = (bone_rot_3x3.inverted() @ rot_world_3x3 @ bone_rot_3x3).to_quaternion()
    if pbone.rotation_mode != "QUATERNION":
        pbone.rotation_mode = "QUATERNION"
    pbone.rotation_quaternion = (pbone.rotation_quaternion @ delta_local).normalized()
    bpy.context.view_layer.update()


def keyframe_arm_bones(arm_obj, frame):
    arm_names = [
        "Shoulder.L", "UpperArm.L", "LowerArm.L", "Palm.L", "Fingers.L",
        "Shoulder.R", "UpperArm.R", "LowerArm.R", "Palm.R", "Fingers.R",
    ]
    for bname in arm_names:
        pb = arm_obj.pose.bones.get(bname)
        if pb is None:
            continue
        if pb.rotation_mode != "QUATERNION":
            pb.rotation_mode = "QUATERNION"
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def detect_character_forward(arm_obj):
    return Vector((0.0, -1.0, 0.0))


def apply_front_pose(arm_obj, fwd, right_vec, up_vec, l_upper, l_lower, r_upper, r_lower):
    ul = arm_obj.pose.bones.get("UpperArm.L")
    ll = arm_obj.pose.bones.get("LowerArm.L")
    ur = arm_obj.pose.bones.get("UpperArm.R")
    lr = arm_obj.pose.bones.get("LowerArm.R")
    if ul:
        aim_bone_world(arm_obj, ul, fwd * l_upper[0] + right_vec * l_upper[1] + up_vec * l_upper[2])
    if ll:
        aim_bone_world(arm_obj, ll, fwd * l_lower[0] + right_vec * l_lower[1] + up_vec * l_lower[2])
    if ur:
        aim_bone_world(arm_obj, ur, fwd * r_upper[0] + right_vec * r_upper[1] + up_vec * r_upper[2])
    if lr:
        aim_bone_world(arm_obj, lr, fwd * r_lower[0] + right_vec * r_lower[1] + up_vec * r_lower[2])


ARM_BONE_NAMES = {
    "Shoulder.L", "UpperArm.L", "LowerArm.L", "Palm.L", "Fingers.L",
    "Shoulder.R", "UpperArm.R", "LowerArm.R", "Palm.R", "Fingers.R",
}


def clear_arm_fcurves(act):
    if hasattr(act, "layers") and hasattr(act, "slots"):
        for layer in act.layers:
            for strip in layer.strips:
                for slot in act.slots:
                    cbag = strip.channelbag(slot) if hasattr(strip, "channelbag") else None
                    if cbag is None:
                        continue
                    for fc in list(cbag.fcurves):
                        if any(f'pose.bones["{b}"]' in fc.data_path for b in ARM_BONE_NAMES):
                            cbag.fcurves.remove(fc)
    elif hasattr(act, "fcurves"):
        for fc in list(act.fcurves):
            if any(f'pose.bones["{b}"]' in fc.data_path for b in ARM_BONE_NAMES):
                act.fcurves.remove(fc)


def create_barista_action(arm_obj, base_action, new_name, frames_spec, fwd, right_vec, up_vec):
    act = base_action.copy()
    act.name = new_name
    clear_arm_fcurves(act)
    arm_obj.animation_data.action = act
    if hasattr(arm_obj.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
        arm_obj.animation_data.action_slot = act.slots[0]
    for frame, l_u, l_l, r_u, r_l in frames_spec:
        bpy.context.scene.frame_set(frame)
        apply_front_pose(arm_obj, fwd, right_vec, up_vec, l_u, l_l, r_u, r_l)
        keyframe_arm_bones(arm_obj, frame)
    return act


def push_all_actions_to_nla(arm_obj, actions_list):
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    for track in list(arm_obj.animation_data.nla_tracks):
        arm_obj.animation_data.nla_tracks.remove(track)
    for act in actions_list:
        track = arm_obj.animation_data.nla_tracks.new()
        track.name = act.name
        start_f = int(act.frame_range[0]) if act.frame_range[1] > act.frame_range[0] else 1
        strip = track.strips.new(act.name, start_f, act)
        strip.name = act.name


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=FBX_PATH)
    arm_obj = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm_obj is None:
        raise RuntimeError("HumanArmature not found in Male_Casual.fbx")

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")

    idle_action = next((a for a in bpy.data.actions if "Man_Idle" in a.name), None)
    walk_action = next((a for a in bpy.data.actions if "Man_Walk" in a.name), None)
    if idle_action is None or walk_action is None:
        raise RuntimeError("Man_Idle or Man_Walk action missing from Male_Casual.fbx")

    arm_obj.animation_data.action = idle_action
    bpy.context.scene.frame_set(1)
    fwd = detect_character_forward(arm_obj)
    up_vec = Vector((0.0, 0.0, 1.0))
    right_vec = fwd.cross(up_vec).normalized()
    print(f"Detected character forward={fwd}, right={right_vec}")

    existing_actions = list(bpy.data.actions)
    for act in existing_actions:
        if act.name.startswith("HumanArmature|HumanArmature|"):
            act.name = act.name.replace("HumanArmature|HumanArmature|", "HumanArmature|", 1)
    new_actions = []

    # 1. Both hands cleanly in front holding cup (Idle)
    hold_idle_frames = [
        (1,  (0.55, -0.15, -0.82), (0.95,  0.22,  0.10), (0.58, 0.15, -0.80), (0.96, -0.18,  0.14)),
        (15, (0.57, -0.14, -0.80), (0.95,  0.22,  0.14), (0.60, 0.14, -0.78), (0.96, -0.18,  0.18)),
        (30, (0.55, -0.15, -0.82), (0.95,  0.22,  0.10), (0.58, 0.15, -0.80), (0.96, -0.18,  0.14)),
    ]
    new_actions.append(create_barista_action(arm_obj, idle_action, "HumanArmature|Man_HoldCup_Idle", hold_idle_frames, fwd, right_vec, up_vec))

    # 2. Both hands cleanly in front holding cup while walking
    w_end = max(20, int(walk_action.frame_range[1]))
    w_mid = max(2, w_end // 2)
    hold_walk_frames = [
        (1,     (0.55, -0.15, -0.82), (0.95, 0.22, 0.12), (0.60, 0.14, -0.78), (0.97, -0.16, 0.16)),
        (w_mid, (0.58, -0.14, -0.80), (0.96, 0.20, 0.16), (0.62, 0.14, -0.76), (0.97, -0.16, 0.18)),
        (w_end, (0.55, -0.15, -0.82), (0.95, 0.22, 0.12), (0.60, 0.14, -0.78), (0.97, -0.16, 0.16)),
    ]
    new_actions.append(create_barista_action(arm_obj, walk_action, "HumanArmature|Man_HoldCup_Walk", hold_walk_frames, fwd, right_vec, up_vec))

    # 3. Cashier POS Accept (Right hand reaches forward & up to tap Windows 11 screen, left hand ready in front)
    cashier_frames = [
        (1,  (0.52, -0.16, -0.84), (0.92, 0.18, 0.08), (0.58, 0.14, -0.80), (0.94, -0.14, 0.12)),
        (12, (0.55, -0.16, -0.82), (0.92, 0.18, 0.12), (0.92, 0.04, -0.22), (0.96, -0.10, 0.36)),
        (24, (0.52, -0.16, -0.84), (0.92, 0.18, 0.08), (0.58, 0.14, -0.80), (0.94, -0.14, 0.12)),
    ]
    new_actions.append(create_barista_action(arm_obj, idle_action, "HumanArmature|Man_Cashier_Action", cashier_frames, fwd, right_vec, up_vec))

    # 4. Brew / Espresso Machine (Both hands reach forward to operate portafilter & press espresso buttons)
    brew_frames = [
        (1,  (0.58, -0.12, -0.78), (0.95, 0.18, 0.12), (0.58, 0.12, -0.78), (0.95, -0.18, 0.12)),
        (10, (0.86, -0.06, -0.34), (0.96, 0.16, 0.32), (0.86, 0.06, -0.34), (0.96, -0.16, 0.32)),
        (20, (0.72, -0.10, -0.56), (0.94, 0.20, 0.22), (0.72, 0.10, -0.56), (0.94, -0.20, 0.22)),
        (30, (0.58, -0.12, -0.78), (0.95, 0.18, 0.12), (0.58, 0.12, -0.78), (0.95, -0.18, 0.12)),
    ]
    new_actions.append(create_barista_action(arm_obj, idle_action, "HumanArmature|Man_Brew_Action", brew_frames, fwd, right_vec, up_vec))

    # 5. Pour Ingredient (Sugar / Syrup / Milk / Ice: right hand holds cup forward, left hand lifts & pours into cup)
    pour_frames = [
        (1,  (0.56, -0.14, -0.80), (0.94, 0.20, 0.12), (0.68, 0.10, -0.68), (0.98, -0.18, 0.18)),
        (12, (0.82,  0.08, -0.32), (0.88, 0.42, 0.36), (0.72, 0.08, -0.62), (0.98, -0.20, 0.20)),
        (24, (0.56, -0.14, -0.80), (0.94, 0.20, 0.12), (0.68, 0.10, -0.68), (0.98, -0.18, 0.18)),
    ]
    new_actions.append(create_barista_action(arm_obj, idle_action, "HumanArmature|Man_Pour_Action", pour_frames, fwd, right_vec, up_vec))

    # 6. Mixing / Finishing (Right hand holds cup steady, left hand stirs above cup in front)
    mix_frames = [
        (1,  (0.68, 0.02, -0.58), (0.92, 0.36, 0.24), (0.68, 0.10, -0.66), (0.98, -0.18, 0.18)),
        (8,  (0.74, 0.12, -0.52), (0.90, 0.44, 0.28), (0.68, 0.10, -0.66), (0.98, -0.18, 0.18)),
        (16, (0.66, 0.04, -0.60), (0.94, 0.30, 0.20), (0.68, 0.10, -0.66), (0.98, -0.18, 0.18)),
        (24, (0.68, 0.02, -0.58), (0.92, 0.36, 0.24), (0.68, 0.10, -0.66), (0.98, -0.18, 0.18)),
    ]
    new_actions.append(create_barista_action(arm_obj, idle_action, "HumanArmature|Man_Mix_Action", mix_frames, fwd, right_vec, up_vec))

    bpy.ops.object.mode_set(mode="OBJECT")
    push_all_actions_to_nla(arm_obj, existing_actions + new_actions)
    arm_obj.animation_data.action = idle_action

    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    for stale in [OUT_BLEND, OUT_BLEND + "1", OUT_BLEND + "@"]:
        if os.path.exists(stale):
            os.remove(stale)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND, check_existing=False)

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name == "BaseHuman":
            obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_all_influences=False,
        export_draco_mesh_compression_enable=False,
        export_yup=True,
    )
    print(f"Exported Barista_Animated.glb with {len(existing_actions) + len(new_actions)} actions.")


if __name__ == "__main__":
    main()
