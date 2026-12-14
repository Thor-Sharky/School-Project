#!/usr/bin/env python3
"""Writes the scenes for the architectural props added in the dungeon
redesign (Scenes/Environment/*.tscn). Each prop is a StaticBody2D in the
"solid" group (so rooms mark it in their pathfinding grid) with a small
collision box at its base, so it blocks feet but never the space around it.

Usage: python3 tools/make_prop_scenes.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# name: (texture, sprite size, anchor, collision (w, h) or None, shadow scale or 0)
PROPS = {
    "Column": ("column", (16, 48), (8, 46), (12, 6), 1.0),
    "ColumnBroken": ("column_broken", (16, 32), (8, 30), (12, 6), 1.0),
    "FallenColumn": ("fallen_column", (32, 16), (16, 14), (28, 8), 0),
    "RubbleHeap": ("rubble_heap", (32, 24), (16, 22), (28, 10), 0),
    "WeaponRack": ("weapon_rack", (32, 32), (16, 30), (28, 6), 0),
    "ArmorStand": ("armor_stand", (16, 32), (8, 30), (10, 6), 0.8),
    "Table": ("table", (32, 24), (16, 22), (28, 10), 0),
    "Shelves": ("shelves", (32, 32), (16, 30), (28, 6), 0),
    "Sacks": ("sacks", (16, 16), (8, 14), (12, 6), 0),
    "Altar": ("altar", (32, 24), (16, 22), (28, 10), 0),
    "Sarcophagus": ("sarcophagus", (32, 24), (16, 22), (28, 10), 0),
    "Bars": ("bars", (16, 32), (8, 30), (16, 6), 0),
    "StatuePriest": ("statue_priest", (16, 32), (8, 30), (14, 8), 1.0),
    "Obelisk": ("obelisk", (16, 48), (8, 46), (12, 6), 1.0),
    "PierBroken": ("pier_broken", (32, 32), (16, 30), (28, 10), 0),
}

HEADER = "[gd_scene format=3]\n\n"


def sprite_offset(size, anchor):
    return (size[0] / 2 - anchor[0], size[1] / 2 - anchor[1])


def solid_prop(name, tex, size, anchor, col, shadow):
    ox, oy = sprite_offset(size, anchor)
    out = [HEADER.rstrip("\n") + "\n",
           f'[ext_resource type="Texture2D" path="res://Assets/Sprites/Environment/{tex}.png" id="1"]',
           '[ext_resource type="Texture2D" path="res://Assets/Sprites/Effects/shadow.png" id="2"]', "",
           '[sub_resource type="RectangleShape2D" id="body"]',
           f"size = Vector2({col[0]}, {col[1]})", "",
           f'[node name="{name}" type="StaticBody2D" groups=["solid"]]',
           "collision_layer = 1", "collision_mask = 0", ""]
    if shadow:
        out += ['[node name="Shadow" type="Sprite2D" parent="."]',
                "modulate = Color(1, 1, 1, 0.45)",
                f"scale = Vector2({shadow}, 1)",
                'texture = ExtResource("2")', "offset = Vector2(0, -1)", ""]
    out += ['[node name="Sprite" type="Sprite2D" parent="."]',
            'texture = ExtResource("1")',
            f"offset = Vector2({ox:g}, {oy:g})", "",
            '[node name="CollisionShape2D" type="CollisionShape2D" parent="."]',
            f"position = Vector2(0, {-col[1] / 2:g})",
            'shape = SubResource("body")', ""]
    return "\n".join(out)


CANDELABRA = """[gd_scene format=3]

[ext_resource type="SpriteFrames" path="res://Resources/SpriteFrames/environment_frames.tres" id="1"]
[ext_resource type="Script" path="res://Scripts/Environment/random_start_frame.gd" id="2"]
[ext_resource type="Texture2D" path="res://Assets/Sprites/Effects/light_medium.png" id="3"]
[ext_resource type="Script" path="res://Scripts/Environment/flicker_light.gd" id="4"]
[ext_resource type="Texture2D" path="res://Assets/Sprites/Effects/shadow.png" id="5"]

[sub_resource type="RectangleShape2D" id="body"]
size = Vector2(6, 4)

[node name="Candelabra" type="StaticBody2D" groups=["solid"]]
collision_layer = 1
collision_mask = 0

[node name="Shadow" type="Sprite2D" parent="."]
modulate = Color(1, 1, 1, 0.4)
scale = Vector2(0.7, 1)
texture = ExtResource("5")
offset = Vector2(0, -1)

[node name="Sprite" type="AnimatedSprite2D" parent="."]
sprite_frames = ExtResource("1")
animation = &"candelabra"
offset = Vector2(0, -14)
script = ExtResource("2")

[node name="CollisionShape2D" type="CollisionShape2D" parent="."]
position = Vector2(0, -2)
shape = SubResource("body")

[node name="Light" type="PointLight2D" parent="."]
position = Vector2(0, -24)
color = Color(1, 0.78, 0.5, 1)
energy = 0.9
texture = ExtResource("3")
script = ExtResource("4")
base_energy = 0.9
"""

BARS_BROKEN = """[gd_scene format=3]

[ext_resource type="Texture2D" path="res://Assets/Sprites/Environment/bars_broken.png" id="1"]

[node name="BarsBroken" type="Node2D"]

[node name="Sprite" type="Sprite2D" parent="."]
texture = ExtResource("1")
offset = Vector2(0, -14)
"""

LIGHT_SHAFT = """[gd_scene format=3]

[ext_resource type="Texture2D" path="res://Assets/Sprites/Environment/light_shaft.png" id="1"]
[ext_resource type="Texture2D" path="res://Assets/Sprites/Effects/light_large.png" id="2"]

[sub_resource type="CanvasItemMaterial" id="add"]
blend_mode = 1

[node name="LightShaft" type="Node2D"]

[node name="Beam" type="Sprite2D" parent="."]
z_index = 3
modulate = Color(1, 1, 1, 0.32)
material = SubResource("add")
texture = ExtResource("2")
offset = Vector2(0, -20)

[node name="Light" type="PointLight2D" parent="."]
position = Vector2(0, -8)
color = Color(1, 0.95, 0.82, 1)
energy = 0.8
texture = ExtResource("2")
"""


def main():
    out_dir = os.path.join(ROOT, "Scenes", "Environment")
    for name, (tex, size, anchor, col, shadow) in PROPS.items():
        with open(os.path.join(out_dir, f"{name}.tscn"), "w") as f:
            f.write(solid_prop(name, tex, size, anchor, col, shadow))
    with open(os.path.join(out_dir, "Candelabra.tscn"), "w") as f:
        f.write(CANDELABRA)
    with open(os.path.join(out_dir, "BarsBroken.tscn"), "w") as f:
        f.write(BARS_BROKEN)
    # the beam uses its own texture; the light uses the shared light mask
    with open(os.path.join(out_dir, "LightShaft.tscn"), "w") as f:
        f.write(LIGHT_SHAFT.replace('texture = ExtResource("2")\noffset', 'texture = ExtResource("1")\noffset', 1))
    print(f"wrote {len(PROPS) + 3} prop scenes")


if __name__ == "__main__":
    main()
