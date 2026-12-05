"""Puts an owner-supplied, already rigged character (Tripo / Mixamo-style
skeleton, one textured material) into the game without changing its look.

    python tools/blender/import_rigged.py --src <model.glb> --fighter ryuen \
        --moves /tmp/kairo_moves.json --out assets/characters

What happens to the model:

1. The pose the file displays is baked in as the rest shape. (Tripo stores
   some bind poses rotated; the shape you see in a viewer is the posed one.)
2. A display pedestal, if the export has one, is removed (cut away around
   the shoes; see remove_pedestal). Nothing else of the mesh is touched — no decimation,
   its UVs and its base-colour / roughness-metal / normal maps are kept
   (only re-encoded as plain JPEG/PNG so Godot can read them).
3. Scaled to the fighter's height, feet on the ground, centred on the hips,
   facing -Y like every other fighter.
4. Bound to the shared 18-bone fighter skeleton (the bone order and names the
   game, its animations and its hitbox tests rely on):
   - if the supplied rig is sound, its joints place the bones and its skin
     weights are kept, folded onto the game bones (fingers -> Hand,
     toes -> Foot, Spine1 -> Spine, Spine2/clavicles -> Chest);
   - if the supplied rig is broken (auto-rig fitted upside down or with the
     spine collapsed — checked below), joints are measured on the body and
     the mesh is re-skinned with import_hero.skin_weights instead.
   At most 4 bones per vertex, weights normalised.
5. Given every game animation from character_builder (timing from the real
   move data), named <FIGHTER>_<ACTION>.
"""
import argparse
import json
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import character_builder as cb  # noqa: E402
import import_hero as ih  # noqa: E402

GAME_BONES = list(cb.skeleton(cb.FIGHTERS["kairo"]).keys())


FINGERS = ("Thumb", "Index", "Middle", "Ring", "Pinky")


def game_bone(mixamo, fingers=()):
    """Game bone a Mixamo bone's skin weights fold onto (None: dropped).
    fingers: finger bones kept in the game skeleton (their weights stay)."""
    n = mixamo.split(":")[-1]
    if n in fingers:
        return n
    if n[:-1] + "3" in fingers:                 # fingertip (segment 4) -> last kept segment
        return n[:-1] + "3"
    for side in ("Left", "Right"):
        if n.startswith(side):
            rest = n[len(side):]
            if rest.startswith("Hand"):
                return f"{side}Hand"
            if rest in ("Foot", "ToeBase", "Toe_End"):
                return f"{side}Foot"
            if rest == "UpLeg":
                return f"{side}UpperLeg"
            if rest == "Leg":
                return f"{side}LowerLeg"
            if rest == "ForeArm":
                return f"{side}LowerArm"
            if rest == "Arm":
                return f"{side}UpperArm"
            if rest == "Shoulder":
                return "Chest"
            return None
    return {"Hips": "Hips", "Spine": "Spine", "Spine1": "Spine", "Spine2": "Chest",
            "Neck": "Neck", "Head": "Head", "HeadTop_End": "Head"}.get(n)


def rig_is_sound(P):
    """The supplied skeleton is usable only if it stands upright inside the body."""
    try:
        chain = [P["LeftFoot"].z, P["LeftLeg"].z, P["Hips"].z, P["Spine2"].z, P["Neck"].z, P["Head"].z]
    except KeyError:
        return False
    upright = all(a < b for a, b in zip(chain, chain[1:]))
    cx = P["Hips"].x
    sides = P["LeftArm"].x > cx > P["RightArm"].x and P["LeftUpLeg"].x > cx > P["RightUpLeg"].x
    return upright and sides


def remove_pedestal(obj):
    """Deletes a display base under the feet. Tripo bases are fused to the
    soles, so the cut is geometric: the base's top is found from the wide,
    low geometry outside the body; everything at or below it is removed
    except under the shoes (the footprint of the geometry just above)."""
    me = obj.data
    n = len(me.vertices)
    co = np.zeros(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    zmin, zmax = co[:, 2].min(), co[:, 2].max()
    h = zmax - zmin
    upper = co[co[:, 2] > zmin + 0.5 * h]
    c = np.median(upper[:, :2], axis=0)
    r = np.linalg.norm(co[:, :2] - c, axis=1)
    wide_low = (r > 0.2 * h) & (co[:, 2] < zmin + 0.15 * h)
    if wide_low.sum() < 30:
        return 0
    # a base surrounds the feet: its wide low geometry covers most directions
    ang = np.arctan2(co[wide_low, 1] - c[1], co[wide_low, 0] - c[0])
    sectors = np.unique(((ang + np.pi) / (2 * np.pi) * 12).astype(int) % 12)
    if len(sectors) < 9:
        return 0
    top = np.percentile(co[wide_low, 2], 97) + 0.004 * h
    # shoe footprint: occupied 1.5 cm cells (in a 1.8 m figure) just above the base, grown by one cell
    cell = 0.0085 * h
    band = co[(co[:, 2] > top + 0.01 * h) & (co[:, 2] < top + 0.07 * h) & (r < 0.2 * h)]
    occ = set()
    for x, y in np.floor(band[:, :2] / cell).astype(int):
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                occ.add((x + dx, y + dy))
    cells = np.floor(co[:, :2] / cell).astype(int)
    under_shoe = np.array([(int(a), int(b)) in occ for a, b in cells])
    drop = (co[:, 2] <= top) & ~under_shoe
    # base parts deeper than the soles (thick plinths) go even under the shoes
    drop |= co[:, 2] < top - 0.02 * h
    if not drop.any():
        return 0
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(drop)[0]], context="VERTS")
    # crumbs: small loose islands left low down
    bm.verts.ensure_lookup_table()
    seen, crumbs = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, island = [v], []
        seen.add(v.index)
        while stack:
            u = stack.pop()
            island.append(u)
            for e in u.link_edges:
                w = e.other_vert(u)
                if w.index not in seen:
                    seen.add(w.index)
                    stack.append(w)
        if len(island) < 200 and max(u.co.z for u in island) < top + 0.05 * h:
            crumbs.extend(island)
    if crumbs:
        bmesh.ops.delete(bm, geom=crumbs, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.update()
    return int(drop.sum()) + len(crumbs)


def ground_actions(rig, body, actions, airborne=None):
    """Puts the lowest point of the actual mesh on the floor (z = 0) in every
    frame of every action, by moving the hips. Bone-based grounding ignores
    boot soles and garments (fighters floated or sank 2-25 cm)."""
    sc = bpy.context.scene
    hb = rig.data.bones["Hips"]
    to_local = np.array(hb.matrix_local.to_3x3()).T      # world delta -> hips bone space
    worst = 0.0
    idle_dz = 0.0
    order = sorted(actions, key=lambda n: not n.endswith("_IDLE_A"))     # the stance first
    for name in order:
        act = bpy.data.actions[name]
        rig.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        dz = {}
        for f in range(f0, f1 + 1):
            sc.frame_set(f)
            ev = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
            co = np.zeros(len(ev.data.vertices) * 3)
            ev.data.vertices.foreach_get("co", co)
            dz[f] = -float(co.reshape(-1, 3)[:, 2].min())
            worst = max(worst, abs(dz[f]))
        if name.endswith("_IDLE_A"):
            idle_dz = dz[f0]
        spans = airborne.get(name) if airborne else None
        if spans and isinstance(spans[0], (list, tuple)):
            # several short hops inside a grounded move (D-133: a skip on the
            # standing foot): each keeps its keyed height, the correction carried
            # across it from the grounded frames on either side
            for s0, s1 in spans:
                a0 = max(f0 + 1, s0)
                a1 = min(f1 - 1, s1)
                for f in range(a0, a1 + 1):
                    u = (f - (a0 - 1)) / float(a1 + 1 - (a0 - 1))
                    dz[f] = dz[a0 - 1] * (1 - u) + dz[a1 + 1] * u
        elif airborne and name in airborne and airborne[name][0] <= f0 and airborne[name][1] >= f1:
            # In the air from the first frame to the last (a jumping attack):
            # there is no grounded frame to measure, so the whole clip takes
            # the correction of the stance instead.
            dz = {f: idle_dz for f in dz}
        elif airborne and name in airborne:
            # A jump: keep the keyed height. The correction is carried across
            # the airborne frames from the grounded frames on either side.
            a0 = max(f0 + 1, airborne[name][0])
            a1 = min(f1 - 1, airborne[name][1])
            for f in range(a0, a1 + 1):
                u = (f - (a0 - 1)) / float(a1 + 1 - (a0 - 1))
                dz[f] = dz[a0 - 1] * (1 - u) + dz[a1 + 1] * u
        d = {f: to_local @ np.array([0.0, 0.0, v]) for f, v in dz.items()}
        if hasattr(act, "fcurves"):
            all_fc = list(act.fcurves)
        else:                                   # Blender 4.4+/5: layered actions
            all_fc = [fc for layer in act.layers for strip in layer.strips
                      for bag in strip.channelbags for fc in bag.fcurves]
        fcs = [fc for fc in all_fc if fc.data_path == 'pose.bones["Hips"].location']
        for fc in fcs:
            for kp in fc.keyframe_points:
                f = int(round(kp.co[0]))
                if f in d:
                    kp.co[1] += d[f][fc.array_index]
                    kp.handle_left[1] += d[f][fc.array_index]
                    kp.handle_right[1] += d[f][fc.array_index]
            fc.update()
    print(f"[rigged] grounded on the mesh: largest correction {worst * 100:.1f} cm")


# D-174p (owner: "a material pass on the fighters so the suit, leather and metal read differently" and "ambient
# occlusion ... faked"): the supplied maps make him one material - metallic ~0.02 and roughness 0.32-0.52 all
# over - and there is no occlusion. In the build (the source files and the mesh are not touched):
# - an ambient-occlusion map is baked from his own mesh (Cycles, `ao_size` px, `ao_samples` samples, rays
#   `ao_distance` m) and exported as the glTF occlusion map (the R channel of the metal/rough texture), so
#   creases, the undersides of the armour and between the fingers are darker on every phone at no runtime cost;
# - metallic and roughness are set by what the base colour shows, in texture space (his UV atlas is generated,
#   so it cannot be painted by hand): saturated red = lacquered armour plates (glossy, a little metallic),
#   neutral grey = buckles/hardware (metal), skin tones = skin, near-white = cloth wraps (matte), the dark rest
#   = suit and leather (satin; the supplied roughness map's fine detail is kept on top).
MATERIAL_PASS = {"kairo": {"ao_size": 2048, "ao_samples": 48, "ao_distance": 0.12,
                           "armour": (0.32, 0.26), "metal": (0.85, 0.3), "skin": (0.0, 0.58), "cloth": (0.0, 0.82),
                           "dark": (0.0, 0.46), "detail": 0.6}}


def material_pass(body, mat, spec):
    """Baked AO (glTF occlusion) + metallic/roughness by material class (MATERIAL_PASS)."""
    from PIL import Image
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def src_image(socket_name):
        stack = [l for l in bsdf.inputs[socket_name].links]
        while stack:
            l = stack.pop()
            if l.from_node.type == "TEX_IMAGE":
                return l.from_node
            stack.extend(l2 for i in l.from_node.inputs for l2 in i.links)
        return None
    base_n, rough_n, metal_n = src_image("Base Color"), src_image("Roughness"), src_image("Metallic")
    if base_n is None or rough_n is None:
        print("[rigged] material pass: no base colour / roughness image, skipped")
        return
    size = spec["ao_size"]
    # 1. AO bake on the mesh as built (rest pose)
    scn = bpy.context.scene
    scn.render.engine = "CYCLES"
    scn.cycles.device = "CPU"
    scn.cycles.samples = spec["ao_samples"]
    scn.world = scn.world or bpy.data.worlds.new("World")
    scn.world.light_settings.distance = spec["ao_distance"]
    ao_img = bpy.data.images.new("ao_bake", size, size, alpha=False, float_buffer=False)
    ao_node = nt.nodes.new("ShaderNodeTexImage")
    ao_node.image = ao_img
    for n in nt.nodes:
        n.select = False
    ao_node.select = True
    nt.nodes.active = ao_node
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    import time
    t0 = time.time()
    bpy.ops.object.bake(type="AO", margin=8, use_clear=True)
    ao = np.array(ao_img.pixels[:], dtype=np.float32).reshape(size, size, 4)[::-1, :, 0]   # image rows top-down
    print(f"[rigged] material pass: AO baked {size}px in {time.time() - t0:.0f} s, mean {ao.mean():.2f}, p5 {np.percentile(ao, 5):.2f}")
    # 2. material classes from the base colour (texture space)
    def load(node, mode):
        path = bpy.path.abspath(node.image.filepath)
        return path, Image.open(path).convert(mode).resize((size, size), Image.LANCZOS)
    _bp, bc = load(base_n, "RGB")
    rgb = np.asarray(bc).astype(np.float32) / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1e-4)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    red = (sat > 0.55) & (r > 0.28) & (r > g * 1.8) & (r > b * 1.8)
    skin = (r > 0.35) & (r > g) & (g > b) & (sat > 0.22) & (sat < 0.62) & ~red
    cloth = (mn > 0.62) & (sat < 0.18)
    metal = (sat < 0.14) & (mx > 0.32) & (mx < 0.72) & ~cloth
    rough_path, rgr = load(rough_n, "L")
    src_r = np.asarray(rgr).astype(np.float32) / 255.0
    detail = (src_r - float(np.median(src_r))) * spec["detail"]
    met = np.zeros((size, size), np.float32)
    rou = np.full((size, size), spec["dark"][1], np.float32)
    for mask, key in ((red, "armour"), (metal, "metal"), (skin, "skin"), (cloth, "cloth")):
        met[mask], rou[mask] = spec[key]
    from PIL import ImageFilter
    def soft(a):       # 1-2 px soft edges between classes (no hard seams in the shading)
        return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
    rou = np.clip(soft(rou) + detail, 0.05, 1.0)
    met = soft(met)
    print(f"[rigged] material pass: texels armour {red.mean():.1%}, metal {metal.mean():.1%}, skin {skin.mean():.1%}, "
          f"cloth {cloth.mean():.1%}, dark {1 - (red | metal | skin | cloth).mean():.1%}")
    Image.fromarray((rou * 255).astype(np.uint8)).save(rough_path)
    rough_n.image.reload()
    if metal_n is not None:
        mp = bpy.path.abspath(metal_n.image.filepath)
        Image.fromarray((met * 255).astype(np.uint8)).save(mp)
        metal_n.image.reload()
    # 3. the AO as the glTF occlusion map (exported into the R channel of the metal/rough texture)
    ao_path = os.path.join(os.path.dirname(rough_path), os.path.basename(rough_path).replace("roughness", "occlusion"))
    if ao_path == rough_path:
        ao_path = rough_path[:-4] + "_occlusion.png"
    Image.fromarray((np.clip(ao, 0, 1) * 255).astype(np.uint8)).save(ao_path)
    nt.nodes.remove(ao_node)
    bpy.data.images.remove(ao_img)
    occ_n = nt.nodes.new("ShaderNodeTexImage")
    occ_n.image = bpy.data.images.load(ao_path, check_existing=False)
    occ_n.image.colorspace_settings.name = "Non-Color"
    grp = bpy.data.node_groups.get("glTF Material Output")
    if grp is None:
        grp = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        grp.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    gn = nt.nodes.new("ShaderNodeGroup")
    gn.node_tree = grp
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(occ_n.outputs["Color"], sep.inputs[0])
    nt.links.new(sep.outputs[0], gn.inputs["Occlusion"])


def clean_image(img, path, max_size=2048):
    """Writes a packed texture as a plain file Godot's decoders accept."""
    from PIL import Image
    tmp = path + ".src"
    if img.packed_file is not None:
        open(tmp, "wb").write(img.packed_file.data)
    else:
        img.filepath_raw = tmp
        img.save()
    im = Image.open(tmp)
    im = im.convert("RGB")
    if max(im.size) > max_size:
        im = im.resize((max_size, max_size), Image.LANCZOS)
    if path.endswith(".jpg"):
        im.save(path, quality=92)
    else:
        im.save(path, optimize=True)
    os.remove(tmp)
    return bpy.data.images.load(path, check_existing=False)


# D-158 (owner, 29 Nov: "the hip pinches like a candy wrapper ... fix the skin weights at the
# hip, glute and knee"): the supplied weights hand the hip from the pelvis to the thigh over a
# few centimetres, so a thigh lifted far behind the pelvis (the spinning back kick) folds the
# glute into one hard crease. Per fighter: (parent, child bone suffix, joint bone, radius m,
# smoothing passes, belt_z): around the joint the child's SHARE of the pair's weight is
# smoothed over the mesh (Laplacian, the outer shell of the region held), so the bend spreads
# over the glute and the back of the knee; nothing outside the region changes and each
# vertex keeps its total for the pair. belt_z: above the hip joint by this much (the belt and
# its armour) the thigh share is faded out so the belt stays rigid on the pelvis.
JOINT_BLEND = {
    "kairo": [("Hips", "UpperLeg", "UpperLeg", 0.24, 20, None),
              ("UpperLeg", "LowerLeg", "LowerLeg", 0.10, 6, None)],
}


# D-159 (owner: "during the retraction the sole of the kicking boot renders white/grey"):
# the cause is the material, not the normals (the sole faces point outward, winding is
# consistent) nor the texture (the tread is near-black in the colour map): the supplied
# roughness map gives the sole 0.31-0.39, a glossy surface, so the flat sole turned to a
# light acts as one big specular highlight (white under the review sun, pale blue under the
# arena's key/edge lights). Rubber is matte: on the sole's UV area the roughness map is set to
# `roughness` and metallic to 0. The sole = faces whose normal points down (z < -0.5) with
# their centre within `max_z` m of the floor in the rest pose (the welt and upper untouched).
MATTE_SOLES = {"kairo": {"roughness": 0.92, "max_z": 0.03}}


def matte_soles(body, mat, spec):
    """Rubber soles: roughness up, metallic 0 on the sole faces' UV area (MATTE_SOLES)."""
    from PIL import Image, ImageDraw, ImageFilter
    me = body.data
    uv = me.uv_layers.active.data if me.uv_layers.active else None
    if uv is None:
        return
    polys = [[(uv[li].uv.x, uv[li].uv.y) for li in p.loop_indices] for p in me.polygons
             if p.normal.z < -0.5 and p.center.z < spec["max_z"]]
    # which image channel feeds roughness / metallic (directly or through a Separate Color node)
    targets = {}                                            # image -> {channel index: value}
    for node in mat.node_tree.nodes:
        if node.type != "TEX_IMAGE" or node.image is None:
            continue
        for out in node.outputs:
            for l in out.links:
                t = l.to_node
                if t.type == "BSDF_PRINCIPLED" and l.to_socket.name in ("Roughness", "Metallic"):
                    v = spec["roughness"] if l.to_socket.name == "Roughness" else 0.0
                    targets.setdefault(node.image, {}).update({0: v, 1: v, 2: v})
                elif t.type in ("SEPARATE_COLOR", "SEPRGB", "SEPARATE_RGB"):
                    for ci, o2 in enumerate(t.outputs[:3]):
                        for l2 in o2.links:
                            if l2.to_node.type == "BSDF_PRINCIPLED" and l2.to_socket.name in ("Roughness", "Metallic"):
                                targets.setdefault(node.image, {})[ci] = spec["roughness"] if l2.to_socket.name == "Roughness" else 0.0
    for img, chans in targets.items():
        path = bpy.path.abspath(img.filepath)
        im = Image.open(path).convert("RGB")
        w, h = im.size
        mask = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(mask)
        for pl in polys:
            d.polygon([(u * w, (1.0 - v) * h) for u, v in pl], fill=255)
        mask = mask.filter(ImageFilter.MaxFilter(5))         # 2 px over the island edge: no glossy seam
        a_ = np.array(im)
        m_ = np.array(mask) > 0
        for ci, val in chans.items():
            a_[..., ci][m_] = int(round(val * 255))
        n = int(m_.sum())
        im = Image.fromarray(a_)
        im.save(path, optimize=True)
        img.reload()
        print(f"[rigged] matte soles: {len(polys)} sole faces, {n} texels of {os.path.basename(path)} set (channels {chans})")


# D-160 (owner: "the round red kneepad stretches into a long smear when the knee bends"): the pad's
# vertices were split ~50/50 between thigh and shin. The pad (red texels within `radius` of the knee
# joint, on the front of the leg) and its rim (`rim` m round it, same leg) now follow the shin bone
# alone, like a hard pad strapped below the knee: it keeps its shape at every bend.
RIGID_KNEEPADS = {"kairo": {"radius": 0.115, "rim": 0.015, "face_yaw": 31.5}}


def rigid_kneepads(body, co_, W, idx, B, spec):
    me = body.data
    img = None
    for n in me.materials[0].node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image is not None:
            for l in n.outputs[0].links:
                if l.to_socket.name == "Base Color":
                    img = n.image
    if img is None or me.uv_layers.active is None:
        print("[rigged] kneepads: no colour map, skipped")
        return W
    w_, h_ = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h_, w_, img.channels)
    col = np.zeros((len(co_), 3))
    cnt = np.zeros(len(co_))
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        for li in poly.loop_indices:
            u, v = uv[li].uv
            vi = me.loops[li].vertex_index
            col[vi] += px[min(h_ - 1, int((v % 1.0) * h_)), min(w_ - 1, int((u % 1.0) * w_)), :3]
            cnt[vi] += 1
    col /= np.maximum(cnt, 1)[:, None]
    import math
    a = math.radians(spec["face_yaw"])
    face = np.array([math.sin(a), -math.cos(a), 0.0])          # the rest shape's front (model faces -Y, turned)
    for sd in ("Left", "Right"):
        ul, ll = idx.get(sd + "UpperLeg"), idx.get(sd + "LowerLeg")
        if ul is None or ll is None:
            continue
        kn = np.array(B[sd + "LowerLeg"][0], float)
        d = np.linalg.norm(co_ - kn, axis=1)
        leg = (W[:, ul] + W[:, ll]) > 0.6
        red = (col[:, 0] > 0.22) & (col[:, 0] > 1.6 * col[:, 1])
        front = (co_ - kn) @ face > 0.02
        pad = (d < spec["radius"]) & red & front & leg
        if not pad.any():
            continue
        pc = co_[pad]
        cand = np.where(leg & (d < spec["radius"] + spec["rim"]) & front & ~pad)[0]
        near = np.zeros(len(co_), dtype=bool)
        for c0 in range(0, len(cand), 256):
            cc = cand[c0:c0 + 256]
            near[cc] = np.min(np.linalg.norm(co_[cc, None, :] - pc[None, :, :], axis=2), axis=1) < spec["rim"]
        sel = pad | near
        tot = W[sel, ul] + W[sel, ll]
        W[sel, ul] = 0.0
        W[sel, ll] = tot
        print(f"[rigged] kneepad {sd}: {int(pad.sum())} pad + {int((sel & ~pad).sum())} rim vertices onto the shin")
    return W


# D-160 (owner: "pinching at the hip during the spinning back kick"): at the impact the thigh is
# ~53 deg behind the pelvis and the glute, split ~50/50 between pelvis and thigh, folded into the
# hip line (its skin kept 72 % of its distance from the thigh, measured with kick_body.gd). Behind
# the hip joint and below the belt, the pelvis's share hands `k` of itself to the thigh (faded out
# toward `radius`): the glute rides with the leg, as a real buttock does when the hip extends.
GLUTE_RIDE = {"kairo": {"radius": 0.30, "k": 0.9, "face_yaw": 31.5, "top": 0.10, "mid": 0.025}}


def glute_ride(co_, W, idx, B, spec):
    import math
    a = math.radians(spec["face_yaw"])
    back = -np.array([math.sin(a), -math.cos(a), 0.0])
    hp = idx.get("Hips")
    for sd in ("Left", "Right"):
        ul = idx.get(sd + "UpperLeg")
        if ul is None or hp is None:
            continue
        j = np.array(B[sd + "UpperLeg"][0], float)
        rel = co_ - j
        d = np.linalg.norm(rel, axis=1)
        tot = W[:, hp] + W[:, ul]
        # the vertex's own side: nearer this hip joint than the other one
        oj = np.array(B[("Right" if sd == "Left" else "Left") + "UpperLeg"][0], float)
        own = d < np.linalg.norm(co_ - oj, axis=1)
        behind = rel @ back
        fade = np.clip(1.0 - d / spec["radius"], 0.0, 1.0) * np.clip(behind / 0.04, 0.0, 1.0) \
            * np.clip((j[2] + spec["top"] - co_[:, 2]) / 0.04, 0.0, 1.0)
        sel = own & (tot > 0.6) & (fade > 0) & (W[:, ul] > 0.02)
        mv = W[sel, hp] * spec["k"] * fade[sel]
        W[sel, hp] -= mv
        W[sel, ul] += mv
        print(f"[rigged] glute ride {sd}: {int(sel.sum())} vertices, mean pelvis share moved {float(mv.mean()) if sel.any() else 0.0:.2f}")
    # the OTHER thigh's weight on this leg's glute and inner thigh (up to 0.21 on the right buttock):
    # when the legs split for the kick those vertices were dragged toward the standing leg, the
    # deepest part of the fold (ratio 0.60). Away from the crotch line (`mid` m off the middle of the
    # two hip joints, sideways) it goes to this leg's thigh; nearer, it fades in.
    mid_x = (np.array(B["LeftUpperLeg"][0], float) + np.array(B["RightUpperLeg"][0], float)) * 0.5
    lat = np.array(B["LeftUpperLeg"][0], float) - np.array(B["RightUpperLeg"][0], float)
    lat[2] = 0.0
    lat /= np.linalg.norm(lat)
    for sd, sgn in (("Left", 1.0), ("Right", -1.0)):
        ul = idx.get(sd + "UpperLeg")
        ot = idx.get(("Right" if sd == "Left" else "Left") + "UpperLeg")
        if ul is None or ot is None:
            continue
        off = ((co_ - mid_x) @ lat) * sgn
        f_ = np.clip((off - 0.01) / spec["mid"], 0.0, 1.0)
        sel = (f_ > 0) & (W[:, ot] > 0.0) & (W[:, ul] > 0.05)
        mv = W[sel, ot] * f_[sel]
        W[sel, ot] -= mv
        W[sel, ul] += mv
        print(f"[rigged] cross-leg weight off {sd}: {int(sel.sum())} vertices, mean moved {float(mv.mean()) if sel.any() else 0.0:.2f}")
    return W


COLLAR_TO_CHEST = {"kairo": {"radius": 0.11, "low": 0.6, "high": 0.25}}

# D-163 (owner: "why is his head deformed now"): the chin and jaw skin carried Neck and (after the
# collar fix) up to 56 % Chest weight; with the head turned ~95 deg on the chest at the spin kick's
# impact the lower face stayed with the chest and smeared sideways into the collar. Skin-coloured
# vertices of the face down to `chin` m under the head joint follow the head alone; a `fade` m band
# under that blends back to the existing weights (the visible neck still bends).
HEAD_RIGID = {"kairo": {"radius": 0.17, "chin": 0.085, "fade": 0.03}}


def vertex_base_colour(body, n):
    """Mean base-colour texel per vertex (None if no colour map)."""
    me = body.data
    img = None
    for nd in me.materials[0].node_tree.nodes:
        if nd.type == "TEX_IMAGE" and nd.image is not None:
            for l in nd.outputs[0].links:
                if l.to_socket.name == "Base Color":
                    img = nd.image
    if img is None or me.uv_layers.active is None:
        return None
    w_, h_ = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h_, w_, img.channels)
    col = np.zeros((n, 3))
    cnt = np.zeros(n)
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        for li in poly.loop_indices:
            u, v = uv[li].uv
            vi = me.loops[li].vertex_index
            col[vi] += px[min(h_ - 1, int((v % 1.0) * h_)), min(w_ - 1, int((u % 1.0) * w_)), :3]
            cnt[vi] += 1
    return col / np.maximum(cnt, 1)[:, None]


def head_rigid(body, co_, W, idx, B, spec):
    col = vertex_base_colour(body, len(co_))
    hd = idx.get("Head")
    if col is None or hd is None:
        print("[rigged] head rigid: skipped")
        return W
    hj = np.array(B["Head"][0], float)
    skin = (col[:, 0] > 0.35) & (col[:, 0] > col[:, 2] + 0.10) & (col[:, 1] > col[:, 2]) & (col[:, 0] > col[:, 1])
    d = np.linalg.norm(co_ - hj, axis=1)
    below = hj[2] - co_[:, 2]                                 # + = under the head joint
    t = np.clip((spec["chin"] + spec["fade"] - below) / spec["fade"], 0.0, 1.0)   # 1 down to the chin, 0 past the fade
    sel = skin & (d < spec["radius"]) & (t > 0.0) & (W[:, hd] < 0.999)
    for i in np.where(sel)[0]:
        W[i, :] *= (1.0 - t[i])
        W[i, hd] += t[i]
    print(f"[rigged] head rigid: {int(sel.sum())} face/jaw skin vertices onto the head")
    return W


def joint_blend(body, co_, W, idx, B, spec):
    """Spread the hand-over between two bones round a joint (JOINT_BLEND)."""
    n = len(co_)
    # weld by position: the mesh is split along UV seams, so smoothing over its edges alone
    # would stop at every seam (a ridge in the weights is a crease in the skin)
    key = np.round(co_ / 0.0015).astype(np.int64)
    _u, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    ev = np.zeros(len(body.data.edges) * 2, dtype=np.int64)
    body.data.edges.foreach_get("vertices", ev)
    ev = weld[ev.reshape(-1, 2)]
    ev = ev[ev[:, 0] != ev[:, 1]]
    nw = int(weld.max()) + 1
    for sd in ("Left", "Right"):
        for par_, ch_, jb_, rad, passes, belt_z in spec:
            p = idx.get(par_ if par_ == "Hips" else sd + par_)
            c = idx.get(sd + ch_)
            if p is None or c is None:
                continue
            j = np.array(B[sd + jb_][0], float)
            d = np.linalg.norm(co_ - j, axis=1)
            tot = W[:, p] + W[:, c]
            share = W[:, c] / np.maximum(tot, 1e-9)
            inside = (d < rad) & (tot > 0.6)
            # per welded point: mean share, region if any copy is inside, held if any is on the shell
            cnt = np.bincount(weld, minlength=nw).astype(float)
            s_w = np.bincount(weld, weights=share, minlength=nw) / np.maximum(cnt, 1)
            reg = np.bincount(weld, weights=inside.astype(float), minlength=nw) > 0
            held = np.bincount(weld, weights=((d > 0.8 * rad) | ~inside).astype(float), minlength=nw) > 0
            free = reg & ~held
            before = s_w.copy()
            for _ in range(passes):
                acc = np.bincount(ev[:, 0], weights=s_w[ev[:, 1]], minlength=nw) + np.bincount(ev[:, 1], weights=s_w[ev[:, 0]], minlength=nw)
                deg = np.bincount(ev[:, 0], minlength=nw) + np.bincount(ev[:, 1], minlength=nw)
                avg = np.where(deg > 0, acc / np.maximum(deg, 1), s_w)
                s_w = np.where(free, 0.5 * s_w + 0.5 * avg, s_w)
            new = s_w[weld]
            if belt_z is not None:
                # the belt rides the pelvis: thigh share faded to 0 over 4 cm above belt_z
                fade = np.clip((co_[:, 2] - (j[2] + belt_z)) / 0.04, 0.0, 1.0)
                new = new * (1.0 - fade * inside)
            sel = inside & (np.abs(new - share) > 1e-4)
            W[sel, p] = tot[sel] * (1.0 - new[sel])
            W[sel, c] = tot[sel] * new[sel]
            print(f"[rigged] joint blend {sd}{jb_}: {int(sel.sum())} vertices, mean share change "
                  f"{float(np.abs(new - share)[inside].mean()) if inside.any() else 0.0:.3f}, "
                  f"max {float(np.abs(s_w - before)[free].max()) if free.any() else 0.0:.2f}")
    return W


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--fighter", required=True)
    ap.add_argument("--moves", required=True)
    ap.add_argument("--out", default="assets/characters")
    ap.add_argument("--force-reskin", action="store_true")
    ap.add_argument("--rebuild-joints", action="store_true",
                    help="ignore the supplied joint positions (offset/lopsided rig) but keep its weights")
    ap.add_argument("--joint", action="append", default=[],
                    help="override a measured left-side joint, metres on the final model: elbow=0.30,0,1.02 "
                         "(the middle value, depth, is taken from the mesh) "
                         "(shoulder, elbow, wrist, hand_tip, hip, knee, ankle, toe)")
    ap.add_argument("--no-fingers", action="store_true", help="fold finger weights onto the hand (18-bone skeleton)")
    ap.add_argument("--mocap-dir", default="",
                    help="folder with the CMU BVH clips (tools/mocap/fetch_clips.sh); empty = old key poses")
    ap.add_argument("--sleeve-reach", type=float, default=0.24,
                    help="metres (1.8 m figure): cloth this close to the middle of an arm follows it (wide sleeves); "
                         "lower it for bare/fitted arms with loose cloth hanging beside them")
    ap.add_argument("--by-island", action="store_true",
                    help="re-skin: decide arm membership per texture piece (UV island) instead of per vertex")
    ap.add_argument("--cloth-fix", action="store_true",
                    help="kept weights only: below the belt, points nearer a leg than the arm lose arm weight")
    ap.add_argument("--hand-reach", type=float, default=0.12,
                    help="metres (for a 1.8 m figure): cloth this close to a hand follows it; raise for long sleeves")
    a = ap.parse_args(argv)
    fid = a.fighter
    F = fid.upper()
    H = cb.FIGHTERS[fid]["height"]
    out_dir = os.path.join(a.out, fid)
    os.makedirs(out_dir, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = cb.FPS
    if a.src.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=a.src)      # textures from the .fbm folder beside it
    else:
        bpy.ops.import_scene.gltf(filepath=a.src)
    sc.render.fps = cb.FPS          # FBX import resets the scene to the file's frame rate (e.g. 24)
    sc.render.fps_base = 1.0
    bpy.context.view_layer.update()
    src_arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    body = [o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups][0]

    # Posed joint positions (what the viewer shows), world space.
    P = {pb.name.split(":")[-1]: src_arm.matrix_world @ pb.head for pb in src_arm.pose.bones}
    sound = rig_is_sound(P) and not a.rebuild_joints     # supplied joint positions usable
    keep_weights = rig_is_sound(P) and not a.force_reskin

    # 1. bake the displayed pose into the mesh, then drop the source rig
    bpy.context.view_layer.objects.active = body
    for o in bpy.data.objects:
        o.select_set(o == body)
    for m in list(body.modifiers):
        if m.type == "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=m.name)
    wm = body.matrix_world.copy()
    body.parent = None
    body.matrix_world = wm
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in [o for o in bpy.data.objects if o != body]:
        bpy.data.objects.remove(o)

    # 2. pedestal, then inspection + minimal repair (mesh_check: merges only
    # exact duplicates along texture seams, fixes winding; nothing moves)
    dropped = remove_pedestal(body)
    import mesh_check
    pre = mesh_check.inspect(body)
    fixed = mesh_check.repair(body)
    post = mesh_check.inspect(body)
    keys = ("verts", "parts", "duplicate_verts", "overlapping_faces", "degenerate_faces", "loose_verts",
            "nonmanifold_edges", "boundary_edges", "inconsistent_winding_edges", "long_edges_gt_20x_median")
    print("[check] before " + " ".join(f"{k}={pre[k]}" for k in keys))
    print("[check] fixed  " + " ".join(f"{k}={v}" for k, v in fixed.items()))
    print("[check] after  " + " ".join(f"{k}={post[k]}" for k in keys))
    print(f"[check] transform={pre['transform']} materials={pre['materials']} uv={pre['uv_layers']} "
          f"uv_range={pre.get('uv_range')} textures={[(t['image'], t['size'], t['colorspace']) for t in pre['textures']]}")

    # 3. height, ground, centre
    co = np.zeros(len(body.data.vertices) * 3)
    body.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    zmin, zmax = co[:, 2].min(), co[:, 2].max()
    s = H / (zmax - zmin)
    if sound:
        cx, cy = P["Hips"].x, P["Hips"].y
    else:                                       # centre on the torso (legs/arms may be asymmetric)
        zr = co[:, 2] - co[:, 2].min()
        band = (zr > 0.55 * (zr.max())) & (zr < 0.72 * zr.max())
        cx, cy = np.median(co[band, 0]), np.median(co[band, 1])
    T = Matrix.Scale(s, 4) @ Matrix.Translation((-cx, -cy, -zmin))
    body.data.transform(T)
    body.data.update()
    P = {k: T @ v for k, v in P.items()}
    co = np.zeros(len(body.data.vertices) * 3)
    body.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    print(f"[rigged] {fid}: joints={'rig' if sound else 'measured'} weights={'kept' if keep_weights else 'reskinned'} pedestal_verts={dropped} "
          f"scale={s:.3f} tris={tris}")

    # 4. game skeleton
    k = H / 1.8
    if sound:
        def sym(name):
            l, r = P["Left" + name], P["Right" + name]
            return Vector(((l.x - r.x) / 2, (l.y + r.y) / 2, (l.z + r.z) / 2))
        J = {"shoulder": sym("Arm"), "elbow": sym("ForeArm"), "wrist": sym("Hand"),
             "hip": sym("UpLeg"), "knee": sym("Leg"), "ankle": sym("Foot")}
        J["hand_tip"] = J["wrist"] + (J["wrist"] - J["elbow"]).normalized() * 0.1 * k
        toe = sym("ToeBase") if "LeftToeBase" in P and "RightToeBase" in P else J["ankle"] + Vector((0, -0.14 * k, -0.06 * k))
        J["toe"] = Vector((toe.x, min(toe.y, J["ankle"].y - 0.08 * k), max(0.02 * k, toe.z)))
        spine = [Vector(P[n]) for n in ("Hips", "Spine", "Spine2", "Neck", "Head")]
        top = Vector((spine[-1].x, spine[-1].y, co[:, 2].max()))
    else:
        J = ih.joints_from_mesh(co, H)
        hips = Vector((0, -0.02, J["hip"].z + 0.02 * k))
        spine = [hips, Vector((0, -0.02, 1.12 * k)), Vector((0, -0.02, 1.28 * k)),
                 Vector((0, -0.03, 1.45 * k)), Vector((0, -0.04, 1.56 * k))]
        top = Vector((0, -0.04, co[:, 2].max()))

    for spec in a.joint:
        name, xyz = spec.split("=")
        J[name] = Vector(tuple(float(c) for c in xyz.split(",")))
        # depth from the mesh: centre of the geometry around that point (front view gives x, z only)
        near = (np.abs(co[:, 0] - J[name].x) < 0.05 * k) & (np.abs(co[:, 2] - J[name].z) < 0.03 * k)
        if near.sum() > 20:
            J[name].y = float(np.median(co[near, 1]))
        print(f"[rigged] joint override {name}={tuple(J[name])}")

    B = {
        "Root": ((0, 0, 0), (0, 0, 0.15 * k), None, False),
        "Hips": (tuple(spine[0]), tuple(spine[1]), "Root", False),
        "Spine": (tuple(spine[1]), tuple(spine[2]), "Hips", True),
        "Chest": (tuple(spine[2]), tuple(spine[3]), "Spine", True),
        "Neck": (tuple(spine[3]), tuple(spine[4]), "Chest", True),
        "Head": (tuple(spine[4]), tuple(top), "Neck", True),
    }
    # Per-side joints: generated characters are rarely perfect mirror images
    # (Kairo's left shoulder sits ~20 cm behind his right), so each side uses
    # its own joints from the supplied rig; mirrored only when joints were
    # measured or overridden by hand.
    overridden = {spec.split("=")[0] for spec in a.joint}
    RIGJ = {"shoulder": "Arm", "elbow": "ForeArm", "wrist": "Hand", "hip": "UpLeg", "knee": "Leg", "ankle": "Foot"}
    for side, sg in (("Left", 1), ("Right", -1)):
        def m(v):
            return (v.x * sg, v.y, v.z)
        Js = {jn: m(v) for jn, v in J.items()}
        if sound:
            for jn, bn in RIGJ.items():
                if jn not in overridden:
                    Js[jn] = tuple(P[side + bn])
            if "hand_tip" not in overridden:
                w_, e_ = Vector(Js["wrist"]), Vector(Js["elbow"])
                Js["hand_tip"] = tuple(w_ + (w_ - e_).normalized() * 0.1 * k)
            if "toe" not in overridden:
                an = Vector(Js["ankle"])
                tb = P.get(side + "ToeBase")
                toe = Vector(tb) if tb is not None else an + Vector((0, -0.14 * k, -0.06 * k))
                Js["toe"] = (toe.x, min(toe.y, an.y - 0.08 * k), max(0.02 * k, toe.z))
        B[f"{side}UpperArm"] = (Js["shoulder"], Js["elbow"], "Chest", False)
        B[f"{side}LowerArm"] = (Js["elbow"], Js["wrist"], f"{side}UpperArm", True)
        B[f"{side}Hand"] = (Js["wrist"], Js["hand_tip"], f"{side}LowerArm", True)
        B[f"{side}UpperLeg"] = (Js["hip"], Js["knee"], "Hips", False)
        B[f"{side}LowerLeg"] = (Js["knee"], Js["ankle"], f"{side}UpperLeg", True)
        B[f"{side}Foot"] = (Js["ankle"], Js["toe"], f"{side}LowerLeg", True)
    B = {n: B[n] for n in GAME_BONES}
    # Finger bones (D-060): kept from the supplied rig, exactly where it has
    # them, so fists can close. Three segments per finger, parented to the hand.
    finger_bones = []
    if sound and keep_weights and not a.no_fingers:
        for side in ("Left", "Right"):
            for fg in FINGERS:
                seg = [f"{side}Hand{fg}{i}" for i in (1, 2, 3, 4)]
                if not all(nm in P for nm in seg[:3]):
                    continue
                for i in range(3):
                    head = Vector(P[seg[i]])
                    if i < 2 or seg[3] in P:
                        tail = Vector(P[seg[i + 1]])
                    else:
                        tail = head + (head - Vector(P[seg[i - 1]])) * 0.8
                    if (tail - head).length < 1e-4:
                        tail = head + (head - Vector(B[f"{side}Hand"][0])).normalized() * 0.01 * k
                    B[seg[i]] = (tuple(head), tuple(tail), seg[i - 1] if i else f"{side}Hand", False)
                    finger_bones.append(seg[i])
    BONES = GAME_BONES + finger_bones
    print(f"[rigged] finger bones kept: {len(finger_bones)}")

    arm_data = bpy.data.armatures.new(f"{F}_Skeleton")
    rig = bpy.data.objects.new(f"{F}_Rig", arm_data)
    sc.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent, connect) in B.items():
        eb = arm_data.edit_bones.new(name)
        eb.head, eb.tail, eb.roll = head, tail, 0.0
        if parent:
            eb.parent = arm_data.edit_bones[parent]
            eb.use_connect = connect
    bpy.ops.object.mode_set(mode="OBJECT")

    body.name = f"{F}_Body"
    if keep_weights:
        # fold the supplied weights onto the game bones
        n = len(body.data.vertices)
        idx = {nm: i for i, nm in enumerate(BONES)}
        W = np.zeros((n, len(BONES)))
        gmap = {g.index: game_bone(g.name, finger_bones) for g in body.vertex_groups}
        for v in body.data.vertices:
            for ge in v.groups:
                tgt = gmap.get(ge.group)
                if tgt is not None:
                    W[v.index, idx[tgt]] += ge.weight
        for g in list(body.vertex_groups):
            body.vertex_groups.remove(g)
        # Cloth fix on the supplied weights: below the belt, anything closer to
        # a leg than to the arm (a sash hanging beside the hand at rest) must
        # not follow the arm — it hangs from the hips instead.
        co_ = np.array([v.co[:] for v in body.data.vertices])
        def seg_d(h, t):
            h, t = np.array(h, float), np.array(t, float)
            sg = t - h
            u = np.clip(((co_ - h) @ sg) / max(1e-9, sg @ sg), 0, 1)
            return np.linalg.norm(co_ - (h + u[:, None] * sg), axis=1)
        arm_d = np.min([seg_d(B[nm][0], B[nm][1]) for nm in BONES if "Arm" in nm or "Hand" in nm], 0)
        leg_d = np.min([seg_d(B[nm][0], B[nm][1]) for nm in BONES if "UpperLeg" in nm or "LowerLeg" in nm], 0)
        below_belt = co_[:, 2] < B["Spine"][0][2]
        cloth = below_belt & (leg_d < arm_d) & a.cloth_fix
        arm_cols = [idx[nm] for nm in BONES if "Arm" in nm or "Hand" in nm]
        moved = W[np.ix_(cloth, arm_cols)].sum(1)
        W[np.ix_(cloth, arm_cols)] = 0.0
        W[cloth, idx["Hips"]] += moved
        if a.cloth_fix:
            print(f"[rigged] cloth off the arms: {int((moved > 0.01).sum())} vertices")
        # Head fix (D-107; owner: "his face looks slightly deformed sideways"):
        # the supplied weights let the neck pull on the jaw and lower face, so
        # when the head turns toward the opponent from his side-on stance the
        # face shears. Everything of the head above the base of the skull
        # (just under the head joint) and near the head follows the Head bone
        # alone; the neck takes the twist below it, under the collar.
        if "Head" in idx and "Neck" in idx:
            hj = np.array(B["Head"][0], float)
            ht = np.array(B["Head"][1], float)
            head_len = float(np.linalg.norm(ht - hj))
            near = np.linalg.norm(co_[:, :2] - hj[:2], axis=1) < 0.75 * head_len + 0.05
            above = co_[:, 2] > hj[2] - 0.25 * head_len
            fix = near & above & (W[:, idx["Head"]] + W[:, idx["Neck"]] > 0.5)
            neck_before = float(W[fix, idx["Neck"]].mean()) if fix.any() else 0.0
            # a short blend just under the skull so the jawline does not crease
            z = co_[:, 2]
            blend = np.clip((z - (hj[2] - 0.25 * head_len)) / (0.2 * head_len), 0.0, 1.0)
            tot = W[fix].sum(1)
            W[fix] = W[fix] * (1.0 - blend[fix])[:, None]
            W[fix, idx["Head"]] += tot * blend[fix]
            print(f"[rigged] head fix: {int(fix.sum())} vertices onto the head bone (mean neck weight before {neck_before:.2f})")
        # Sole fix (D-139; owner: "the back foot still shifts a few pixels per
        # cycle" in the stance): the soles carried shin weight, so as the knee
        # bent with the breathing the bottom of the boot slid up to 0.8 cm on a
        # planted foot (measured on the skinned mesh). Below the ankle joint the
        # boot follows the foot (and toe) bones only; a short blend above it.
        for sd in ("Left", "Right"):
            fk_, sk_ = sd + "Foot", sd + "LowerLeg"
            if fk_ not in idx or sk_ not in idx:
                continue
            aj = np.array(B[fk_][0], float)
            near_f = np.linalg.norm(co_[:, :2] - aj[:2], axis=1) < 0.20
            lowz = aj[2] * 0.85
            wfoot = np.clip((lowz + 0.03 - co_[:, 2]) / 0.03, 0.0, 1.0)
            sel_ = near_f & (wfoot > 0) & (W[:, idx[fk_]] + W[:, idx[sk_]] > 0.3)
            leg_cols = [idx[nm] for nm in (sk_, sd + "UpperLeg") if nm in idx]
            moved_ = W[np.ix_(sel_, leg_cols)].sum(1) * wfoot[sel_]
            for c_ in leg_cols:
                W[sel_, c_] *= (1.0 - wfoot[sel_])
            W[sel_, idx[fk_]] += moved_
            print(f"[rigged] sole fix {sd}: {int(sel_.sum())} vertices onto the foot")
        if fid in JOINT_BLEND:
            W = joint_blend(body, co_, W, idx, B, JOINT_BLEND[fid])
        if fid in GLUTE_RIDE:
            W = glute_ride(co_, W, idx, B, GLUTE_RIDE[fid])
        if fid in RIGID_KNEEPADS:
            W = rigid_kneepads(body, co_, W, idx, B, RIGID_KNEEPADS[fid])
        if fid in COLLAR_TO_CHEST and "Neck" in idx and "Chest" in idx:
            # D-160 (owner: "the head sinks into the shoulders, the armour pushes up into the jaw"): the
            # high collar carried 54-60 % neck weight, so when the head turned ~100 deg over the
            # shoulder the collar turned and rode up round the jaw. Below the head joint, within the
            # neck's radius, part of the neck weight goes to the chest (more lower down): the collar
            # stays with the shoulders and the neck skin above it takes the turn.
            nj = np.array(B["Neck"][0], float)
            hj_ = np.array(B["Head"][0], float)
            cfg = COLLAR_TO_CHEST[fid]
            rr = np.linalg.norm(co_[:, :2] - nj[:2], axis=1)
            z = co_[:, 2]
            u_ = np.clip((z - (nj[2] - 0.05)) / max(1e-6, (hj_[2] - 0.02) - (nj[2] - 0.05)), 0.0, 1.0)   # 0 at the collar foot, 1 just under the head joint
            share = cfg["low"] + (cfg["high"] - cfg["low"]) * u_
            sel = (rr < cfg["radius"]) & (z > nj[2] - 0.05) & (z < hj_[2] - 0.02)
            mv_ = W[sel, idx["Neck"]] * share[sel]
            W[sel, idx["Neck"]] -= mv_
            W[sel, idx["Chest"]] += mv_
            print(f"[rigged] collar: {int(sel.sum())} vertices, {float(mv_.mean()) if sel.any() else 0.0:.2f} mean neck weight moved to the chest")
        if fid in HEAD_RIGID:
            W = head_rigid(body, co_, W, idx, B, HEAD_RIGID[fid])
        orphan = W.sum(1) <= 1e-6
        W[orphan, idx["Hips"]] = 1.0
        # top 4, drop dust, normalise
        order = np.argsort(-W, axis=1)
        keep = np.zeros_like(W, bool)
        np.put_along_axis(keep, order[:, :4], True, axis=1)
        W = np.where(keep & (W > 0.01), W, 0.0)
        W /= W.sum(1, keepdims=True)
        groups = [body.vertex_groups.new(name=nm) for nm in BONES]
        for j, g in enumerate(groups):
            nz = np.nonzero(W[:, j])[0]
            for vi in nz:
                g.add([int(vi)], float(W[vi, j]), "REPLACE")
        body.parent = rig
        body.modifiers.new("Armature", "ARMATURE").object = rig
        print(f"[rigged] weights folded: orphans={int(orphan.sum())}")
    else:
        for g in list(body.vertex_groups):
            body.vertex_groups.remove(g)
        for o in bpy.data.objects:
            o.select_set(o in (body, rig))
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.parent_set(type="ARMATURE_NAME")
        un = ih.skin_weights(body, B, H, a.hand_reach, a.sleeve_reach, a.by_island)
        sep = ih.separate_fused(body)
        print(f"[rigged] fused hand/coat faces separated: {sep}")
        print(f"[rigged] re-skinned: unweighted={un}")

    # textures: plain files, one material named <F>_Body
    mat = body.data.materials[0]
    def feeds(node):
        """What a texture drives, following links through normal-map/separate nodes."""
        out = set()
        stack = [l for o in node.outputs for l in o.links]
        while stack:
            l = stack.pop()
            t = l.to_node
            if t.type == "NORMAL_MAP":
                out.add("normal")
            elif t.type == "BSDF_PRINCIPLED":
                out.add(l.to_socket.name.lower())
            else:
                stack.extend(l2 for o in t.outputs for l2 in o.links)
        return out
    for node in mat.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image is not None:
            nm = node.image.name.lower()
            f = feeds(node)
            if "normal" in f or "normal" in nm:
                kind = "normal"
            elif "base color" in f:
                kind = "basecolor"
            elif f & {"roughness", "metallic"} and not ({"roughness", "metallic"} <= f) and "_rm" not in nm:
                kind = "roughness" if "roughness" in f else "metallic"
            elif "_rm" in nm or "rough" in nm or "metal" in nm or f & {"roughness", "metallic"}:
                kind = "rm"
            else:
                kind = "basecolor"
            cs = node.image.colorspace_settings.name
            ext = ".png" if kind in ("rm", "roughness", "metallic") else ".jpg"
            # the colour map keeps its full 4K detail; roughness/metal and normal stay at their 2K
            node.image = clean_image(node.image, os.path.abspath(os.path.join(out_dir, f"{fid}_{kind}{ext}")),
                                     4096 if kind == "basecolor" else 2048)
            node.image.colorspace_settings.name = cs
    mat.name = f"{F}_Body"
    for p in body.data.polygons:
        p.use_smooth = True
    if fid in MATERIAL_PASS:
        material_pass(body, mat, MATERIAL_PASS[fid])
    if fid in MATTE_SOLES:
        matte_soles(body, mat, MATTE_SOLES[fid])

    # 5. animations
    moves = json.loads(open(a.moves).read())
    rig.animation_data_create()
    if a.mocap_dir:
        # real motion capture (D-057)
        import mocap_actions
        actions = mocap_actions.build(rig, moves, fid, H, a.mocap_dir)
        # pose quality control on the real rig (D-075): stance blueprint and
        # every action at its first, middle and last frame
        import pose_check
        rep = pose_check.report(mocap_actions, mocap_actions.LAST_BUILD["rig"], mocap_actions.LAST_BUILD["poses"], fid,
                                moving=("KNOCKDOWN", "GETUP", "DEFEAT", "LAUNCH", "JUMP", "HIT_", "THROWN", "WAKE", "FALL"))
        with open(os.path.join(out_dir, "pose_report.json"), "w") as fh:
            json.dump(rep, fh, indent=1)
        pose_check.show(rep)
    else:
        targets = cb.setup_ik(rig)
        actions = cb.build_actions(moves, H / cb.REF_HEIGHT, fid)
        for name, keys in actions.items():
            cb.key_action(rig, targets, name, keys)
        for pb in rig.pose.bones:
            for c in list(pb.constraints):
                pb.constraints.remove(c)
        for empty, _c in targets.values():
            bpy.data.objects.remove(empty)
    airborne = sys.modules["mocap_actions"].AIRBORNE if "mocap_actions" in sys.modules else None
    ground_actions(rig, body, actions, airborne)
    rig.animation_data.action = bpy.data.actions[f"{F}_IDLE_A"]
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    out_path = os.path.join(out_dir, f"{fid}.glb")
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_animations=True,
                              export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_step=1,
                              export_skins=True, export_def_bones=False, export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_image_format="AUTO")
    # only this script's own texture copies (now embedded in the GLB); Godot's
    # extracted textures next to the model (<fid>_<fid>_*.jpg) must stay
    for kind in ("basecolor.jpg", "rm.png", "normal.jpg", "roughness.png", "metallic.png"):
        f = os.path.join(out_dir, f"{fid}_{kind}")
        if os.path.exists(f):
            os.remove(f)
    print(f"[rigged] {fid}: tris={tris} actions={len(actions)} -> {out_path}")


if __name__ == "__main__":
    main()
