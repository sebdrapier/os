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
LAYOUTS = [  # les 12 dispositions de Zorin OS Pro
    ("sobre", "Zorin", "Barre flottante, icônes au centre"),
    ("windows", "Windows", "Barre pleine largeur, fenêtres listées"),
    ("windows11", "Windows 11", "Menu et icônes au centre"),
    ("windows-classique", "Windows classique", "Menu à colonnes, barre fine"),
    ("macos", "macOS", "Barre en haut, dock en bas"),
    ("chromeos", "ChromeOS", "Étagère, lanceur à gauche"),
    ("compacte", "Compacte", "Barre très fine"),
    ("ubuntu", "Ubuntu", "Dock sur la hauteur à gauche"),
    ("elementary", "elementary OS", "Menu Applications, petit dock"),
    ("cinnamon", "Cinnamon", "Menu à catégories, façon Mint"),
    ("gnome", "GNOME", "GNOME tel quel"),
    ("tactile", "Tactile", "Grosses icônes pour le doigt"),
]


class Window(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Dispositions", default_width=960, default_height=640)
        self.toasts = Adw.ToastOverlay()
        view = Adw.ToolbarView()
        view.add_top_bar(Adw.HeaderBar())

        cards = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, homogeneous=True, max_children_per_line=3,
                            min_children_per_line=3, column_spacing=12, row_spacing=12, valign=Gtk.Align.START,
                            margin_top=18, margin_bottom=24, margin_start=18, margin_end=18)
        self.buttons = {}
        group = None
        for name, title, subtitle in LAYOUTS:
            btn = Gtk.ToggleButton(group=group)
            group = group or btn
            btn.add_css_class("flat")
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            pic = Gtk.Picture.new_for_filename(os.path.join(PREVIEWS, f"{name}.png"))
            pic.set_size_request(280, 175)
            pic.set_content_fit(Gtk.ContentFit.CONTAIN)
            pic.add_css_class("card")
            box.append(pic)
            box.append(Gtk.Label(label=title, css_classes=["heading"]))
            box.append(Gtk.Label(label=subtitle, css_classes=["dim-label", "caption"]))
            btn.set_child(box)
            btn.connect("toggled", self.on_toggled, name)
            cards.append(btn)
            self.buttons[name] = btn

        view.set_content(Gtk.ScrolledWindow(child=Adw.Clamp(maximum_size=960, child=cards),
                                            hscrollbar_policy=Gtk.PolicyType.NEVER))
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
