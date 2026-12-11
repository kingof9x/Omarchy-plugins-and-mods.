"""Files: the Pixelbook Go's 2nd top-row key (refresh icon) = Forward.

The top row sends media keys (XF86Reload etc.), not F1-F10, so F2 is matched
too in case an external keyboard is used. Triggers Nautilus' "slot.forward".
"""

from gi import require_version

require_version("Nautilus", "4.1")
require_version("Gtk", "4.0")
require_version("Gdk", "4.0")

from gi.repository import Gdk, GObject, Gtk, Nautilus

_KEYS = {Gdk.KEY_F2, Gdk.KEY_Reload, Gdk.KEY_Refresh}
_MODS = (
    Gdk.ModifierType.SHIFT_MASK
    | Gdk.ModifierType.CONTROL_MASK
    | Gdk.ModifierType.ALT_MASK
    | Gdk.ModifierType.SUPER_MASK
)


def _on_key(controller, keyval, keycode, state):
    if keyval not in _KEYS or state & _MODS:
        return False
    window = controller.get_widget()
    target = window.get_focus() or window
    target.activate_action("slot.forward", None)
    return True


def _hook(window):
    if getattr(window, "_forward_key_hooked", False):
        return
    window._forward_key_hooked = True
    controller = Gtk.EventControllerKey()
    controller.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
    controller.connect("key-pressed", _on_key)
    window.add_controller(controller)


class ForwardKey(GObject.GObject, Nautilus.MenuProvider):
    def __init__(self):
        super().__init__()
        app = Gtk.Application.get_default()
        if app is None:
            return
        for window in app.get_windows():
            _hook(window)
        app.connect("window-added", lambda _app, window: _hook(window))
