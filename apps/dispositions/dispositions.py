#!/usr/bin/python3
"""Dispositions — choisir l'apparence du bureau en un clic (équivalent de Zorin Appearance).

Toute la logique est dans la commande `os` : l'app affiche et appelle `os layout <nom>`.
"""
import os
import subprocess
import sys

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, GLib, Gtk  # noqa: E402

APP_ID = "org.os.Dispositions"
OS_BIN = os.environ.get("OS_BIN", "/usr/bin/os")
PREVIEWS = os.environ.get("OS_PREVIEWS", "/usr/share/os/previews")
LAYOUTS = [
    ("sobre", "Sobre", "Barre flottante, icônes au centre"),
    ("windows", "Windows", "Barre pleine largeur, menu Démarrer"),
    ("macos", "macOS", "Barre en haut, dock en bas"),
]


class Window(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Dispositions", default_width=760, default_height=380)
        self.toasts = Adw.ToastOverlay()
        view = Adw.ToolbarView()
        view.add_top_bar(Adw.HeaderBar())

        cards = Gtk.Box(spacing=18, halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER,
                        margin_top=24, margin_bottom=24, margin_start=24, margin_end=24)
        self.buttons = {}
        group = None
        for name, title, subtitle in LAYOUTS:
            btn = Gtk.ToggleButton(group=group)
            group = group or btn
            btn.add_css_class("flat")
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            pic = Gtk.Picture.new_for_filename(os.path.join(PREVIEWS, f"{name}.svg"))
            pic.set_size_request(210, 131)
            pic.add_css_class("card")
            box.append(pic)
            box.append(Gtk.Label(label=title, css_classes=["heading"]))
            box.append(Gtk.Label(label=subtitle, css_classes=["dim-label", "caption"]))
            btn.set_child(box)
            btn.connect("toggled", self.on_toggled, name)
            cards.append(btn)
            self.buttons[name] = btn

        clamp = Adw.Clamp(maximum_size=760, child=cards)
        view.set_content(clamp)
        self.toasts.set_child(view)
        self.set_content(self.toasts)

        self.applying = True
        current = self.os(["layout", "--current"]).stdout.strip()
        if current in self.buttons:
            self.buttons[current].set_active(True)
        self.applying = False

    def os(self, args):
        return subprocess.run([OS_BIN, *args], capture_output=True, text=True)

    def on_toggled(self, button, name):
        if self.applying or not button.get_active():
            return
        res = self.os(["layout", name])
        if res.returncode != 0:
            msg = (res.stderr or res.stdout).strip().splitlines()
            self.toasts.add_toast(Adw.Toast(title=GLib.markup_escape_text(msg[-1] if msg else "Erreur"),
                                            timeout=6))


class App(Adw.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID)

    def do_activate(self):
        (self.props.active_window or Window(self)).present()


if __name__ == "__main__":
    sys.exit(App().run(sys.argv))
