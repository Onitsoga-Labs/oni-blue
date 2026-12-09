# Blender's own monkey (Suzanne), smooth, inside a thin ring, in the matcap viewport:
# the scene the `blender` picture opens (scenes.sh). Run in the background:
#   blender -b --python blender-scene.py -- OUT.blend
# It also saves preferences with the splash off, so Blender opens straight to the scene
# (a first start shows its Quick Setup screen until preferences exist).
import math
import sys

import bpy
from mathutils import Euler

out = sys.argv[sys.argv.index("--") + 1]

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

bpy.ops.mesh.primitive_monkey_add(size=2.2, location=(0, 0, 1.3), rotation=(math.radians(-8), 0, math.radians(22)))
monkey = bpy.context.active_object
monkey.modifiers.new("Subdivision", "SUBSURF").levels = 2
bpy.ops.object.shade_smooth()

bpy.ops.mesh.primitive_torus_add(major_radius=2.05, minor_radius=0.06, location=(0, 0, 1.3),
                                 rotation=(math.radians(72), 0, math.radians(18)))
bpy.ops.object.shade_smooth()

for o in bpy.context.view_layer.objects:
    o.select_set(False)
monkey.select_set(True)
bpy.context.view_layer.objects.active = monkey

for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type != "VIEW_3D":
            continue
        space = area.spaces.active
        space.shading.type = "SOLID"
        space.shading.light = "MATCAP"
        space.shading.show_cavity = True
        view = space.region_3d
        view.view_location = (0, 0, 1.2)
        view.view_distance = 8.5
        view.view_rotation = Euler((math.radians(74), 0, math.radians(32))).to_quaternion()

bpy.context.preferences.view.show_splash = False
bpy.ops.wm.save_userpref()
bpy.ops.wm.save_as_mainfile(filepath=out)
