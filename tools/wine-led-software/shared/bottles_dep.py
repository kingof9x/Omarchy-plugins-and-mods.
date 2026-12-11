"""Install a Bottles catalog dependency into a bottle, the way the GUI does.
Usage: bottles_dep.py <bottle name> <dependency>"""
import os, sys, warnings
os.environ.setdefault("CPAK_CONTAINER_ID", "1")
warnings.filterwarnings("ignore")
import gi
gi.require_version("Gtk", "4.0")
sys.path.insert(1, "/usr/share/bottles")
from gi.repository import Gio
from bottles.backend.managers.manager import Manager
from bottles.frontend.params import APP_ID
from bottles.backend.models.result import Result
from bottles.backend.wine import winecfg as _winecfg

# Wine 11 runners print `winecfg -v` to stderr, which Bottles 67.6 does not
# read, so it fails with "Cannot determine the current Windows version".
# Answer from the bottle's own config instead.
def _get_windows_version(self):
    return Result(True, data=self.config.Windows)
_winecfg.WineCfg.get_windows_version = _get_windows_version

bottle_name, dep = sys.argv[1], sys.argv[2]
mng = Manager(g_settings=Gio.Settings.new(APP_ID), is_cli=True)
mng.check_bottles()
catalog = mng.dependency_manager.fetch_catalog()
if dep not in catalog:
    sys.exit(f"dependency {dep!r} not in catalog ({len(catalog)} known)")


def install(name, done):
    """Install name's own dependencies first, as the Bottles GUI does."""
    if name in done:
        return True
    manifest = mng.dependency_manager.get_dependency(name)
    for sub in manifest.get("Dependencies", []):
        if not install(sub, done):
            return False
    config = mng.local_bottles[bottle_name]
    if name in config.Installed_Dependencies:
        print("already installed:", name, flush=True)
        done.add(name)
        return True
    print("installing", name, "-", catalog.get(name, {}).get("Description"), flush=True)
    res = mng.dependency_manager.install(
        config, [name, catalog.get(name, manifest)],
        progress_cb=lambda m: print(f"  [{name}] step:", m, flush=True),
    )
    print(f"  [{name}] result ok:", res.ok, "message:", getattr(res, "message", None), flush=True)
    mng.check_bottles()
    done.add(name)
    return res.ok


sys.exit(0 if install(dep, set()) else 1)
