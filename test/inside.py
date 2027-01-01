"""Runs inside Blender during the emulator test: reports what arrives, then renders with EEVEE."""
import sys
import time

import bpy

start = time.monotonic()
last = {}


def report(*args):
    print("TEST %6.1f" % (time.monotonic() - start), *args, flush=True)


def view():
    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            if area.type == 'VIEW_3D':
                return window, area, area.spaces.active
    return None, None, None


def watch():
    window, area, space = view()
    if not area:
        return 0.5
    region = next(r for r in area.regions if r.type == 'WINDOW')
    ob = bpy.data.objects.get("Cube")
    state = {
        "viewport": (region.x, region.y, region.width, region.height),
        "rotation": tuple(round(x, 3) for x in space.region_3d.view_rotation),
        "distance": round(space.region_3d.view_distance, 2),
        "sidebar": space.show_region_ui,
        "shading": space.shading.type,
        "names": tuple(o.name for o in bpy.data.objects),
        "cube": tuple(round(x, 2) for x in ob.location) if ob else None,
        "modal": tuple(op.bl_idname for op in window.modal_operators if op.bl_idname != "TEST_OT_events"),
    }
    for key, value in state.items():
        if last.get(key) != value:
            report(key, value)
            last[key] = value
    return 0.5


class TEST_OT_events(bpy.types.Operator):
    """Report what Blender gets from the mouse and keyboard, without using any of it."""
    bl_idname = "test.events"
    bl_label = "Report Events"
    mouse = None

    def modal(self, context, event):
        position = (event.mouse_x, event.mouse_y)
        if event.type == 'TIMER':
            if position != TEST_OT_events.mouse:
                report("mouse at", position)
                TEST_OT_events.mouse = position
        elif event.type not in {'MOUSEMOVE', 'INBETWEEN_MOUSEMOVE', 'TIMER_REPORT', 'WINDOW_DEACTIVATE'} \
                and not event.type.startswith('TIMER'):
            report("event", event.type, event.value, "repeat" if event.is_repeat else "", repr(event.unicode), position)
        return {'PASS_THROUGH'}

    def invoke(self, context, event):
        context.window_manager.event_timer_add(0.5, window=context.window)
        context.window_manager.modal_handler_add(self)
        return {'RUNNING_MODAL'}


def events():
    window, area, _ = view()
    with bpy.context.temp_override(window=window, area=area):
        bpy.ops.test.events('INVOKE_DEFAULT')
    return None


def render():
    """EEVEE, small because the emulator draws in software."""
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.eevee.taa_render_samples = 4
    scene.render.resolution_x = 320
    scene.render.resolution_y = 180
    scene.render.filepath = "/tmp/eevee.png"
    report("render starts")
    try:
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(bpy.path.abspath("/storage/emulated/0/Download/Blender/eevee.png"))
        pixels = list(image.pixels)
        report("render done", tuple(image.size), "average %.3f" % (sum(pixels) / max(1, len(pixels))))
    except Exception as ex:
        report("render failed", ex)
    return None


def shading():
    _, _, space = view()
    space.shading.type = 'RENDERED'
    return None


import gpu
report("Blender", bpy.app.version_string, "GPU", gpu.platform.renderer_get(), gpu.platform.version_get())
bpy.context.preferences.view.show_splash = False
bpy.app.timers.register(watch, first_interval=1.0, persistent=True)
bpy.utils.register_class(TEST_OT_events)
if "--eevee" not in sys.argv:
    bpy.app.timers.register(events, first_interval=2.0)
if "--eevee" in sys.argv:
    bpy.app.timers.register(render, first_interval=20.0)
    bpy.app.timers.register(shading, first_interval=25.0)
