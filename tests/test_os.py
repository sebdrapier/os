"""Tests de bin/os : python3 -m unittest discover -s tests"""
import importlib.machinery
import importlib.util
import io
import pathlib
import subprocess
import tempfile
import unittest
from contextlib import redirect_stdout, redirect_stderr

ROOT = pathlib.Path(__file__).resolve().parent.parent
loader = importlib.machinery.SourceFileLoader("osctl", str(ROOT / "bin" / "os"))
spec = importlib.util.spec_from_loader("osctl", loader)
osctl = importlib.util.module_from_spec(spec)
loader.exec_module(osctl)


class FakeRun:
    """Remplace osctl.run : répond selon le début de la commande, et garde l'historique."""

    def __init__(self, answers):
        self.answers = answers  # liste de (préfixe de commande, code, stdout)
        self.calls = []

    def __call__(self, cmd, input=None):
        self.calls.append(cmd)
        for prefix, code, out in self.answers:
            if cmd[: len(prefix)] == prefix:
                return subprocess.CompletedProcess(cmd, code, out, "erreur simulée" if code else "")
        return subprocess.CompletedProcess(cmd, 0, "", "")


def call(argv):
    out, err = io.StringIO(), io.StringIO()
    with redirect_stdout(out), redirect_stderr(err):
        code = osctl.main(argv)
    return code, out.getvalue() + err.getvalue()


class Liste(unittest.TestCase):
    def test_read_list_ignore_commentaires(self):
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write("a.b  # x\n\n# c\nd.e\n")
        self.assertEqual(osctl.read_list(f.name), ["a.b", "d.e"])

    def test_missing(self):
        self.assertEqual(osctl.missing(["a", "b", "c"], ["b"]), ["a", "c"])

    def test_extra(self):
        self.assertEqual(osctl.extra(["a"], ["z", "a", "m"]), ["m", "z"])

    def test_write_list_garde_entete(self):
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write("# en-tête 1\n# en-tête 2\nz.z\n")
        osctl.write_list(f.name, ["b.b", "a.a"])
        self.assertEqual(pathlib.Path(f.name).read_text(), "# en-tête 1\n# en-tête 2\na.a\nb.b\n")


class Commandes(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        (self.tmp / "flatpaks.list").write_text("# apps\na.a\nb.b\n")
        layouts = self.tmp / "layouts"
        layouts.mkdir()
        (layouts / "sobre.dconf").write_text(
            "[org/gnome/shell]\nenabled-extensions=['x@y', 'z@w']\n"
        )
        osctl.LIST = str(self.tmp / "flatpaks.list")
        osctl.STATE_DIR = str(self.tmp / "state")
        osctl.LAYOUTS = str(layouts)
        osctl.REPO = str(self.tmp)
        osctl.sleep = lambda s: None
        osctl.USER_STATE = str(self.tmp / "user-state")

    def test_sync_sans_reseau_reessaie(self):
        osctl.run = FakeRun([
            (["bootc", "status"], 0, '{"status":{"booted":{"image":{"imageDigest":"sha256:abc"}}}}'),
            (["flatpak", "list"], 0, "b.b\n"),
            (["flatpak", "install"], 1, ""),
        ])
        code, _ = call(["sync"])
        self.assertNotEqual(code, 0)
        self.assertFalse((self.tmp / "state" / "flatpak-synced-sha256:abc").exists())

    def test_sync_installe_le_manquant_sans_rien_desinstaller(self):
        run = FakeRun([
            (["bootc", "status"], 0, '{"status":{"booted":{"image":{"imageDigest":"sha256:abc"}}}}'),
            (["flatpak", "list"], 0, "b.b\nperso.app\n"),
        ])
        osctl.run = run
        code, _ = call(["sync"])
        self.assertEqual(code, 0)
        installs = [c for c in run.calls if c[:2] == ["flatpak", "install"]]
        self.assertEqual(len(installs), 1)
        self.assertIn("a.a", installs[0])
        self.assertFalse(any(c[:2] == ["flatpak", "uninstall"] for c in run.calls))
        self.assertTrue((self.tmp / "state" / "flatpak-synced-sha256:abc").exists())

    def test_sync_deja_fait_pour_cette_image(self):
        (self.tmp / "state").mkdir()
        (self.tmp / "state" / "flatpak-synced-sha256:abc").touch()
        run = FakeRun([
            (["bootc", "status"], 0, '{"status":{"booted":{"image":{"imageDigest":"sha256:abc"}}}}'),
        ])
        osctl.run = run
        self.assertEqual(call(["sync"])[0], 0)
        self.assertFalse(any(c[0] == "flatpak" for c in run.calls))

    def test_save_clone_sale(self):
        osctl.run = FakeRun([
            (["flatpak", "list"], 0, "c.c\na.a\n"),
            (["git", "-C", str(self.tmp), "status"], 0, " M flatpaks.list\n M SPEC.md\n"),
        ])
        code, sortie = call(["save"])
        self.assertNotEqual(code, 0)
        self.assertIn("SPEC.md", sortie)
        self.assertEqual((self.tmp / "flatpaks.list").read_text(), "# apps\na.a\nc.c\n")

    def test_save_push_refuse(self):
        osctl.run = FakeRun([
            (["flatpak", "list"], 0, "a.a\n"),
            (["git", "-C", str(self.tmp), "status"], 0, " M flatpaks.list\n"),
            (["git", "-C", str(self.tmp), "push"], 1, ""),
        ])
        code, _ = call(["save"])
        self.assertNotEqual(code, 0)
        self.assertEqual((self.tmp / "flatpaks.list").read_text(), "# apps\na.a\n")

    def test_save_repousse_un_commit_en_attente(self):
        run = FakeRun([
            (["flatpak", "list"], 0, "a.a\nb.b\n"),
            (["git", "-C", str(self.tmp), "status"], 0, ""),
            (["git", "-C", str(self.tmp), "rev-list"], 0, "1\n"),
        ])
        osctl.run = run
        self.assertEqual(call(["save"])[0], 0)
        self.assertIn(["git", "-C", str(self.tmp), "push"], run.calls)

    def test_save_flatpak_en_panne_ne_vide_pas_la_liste(self):
        osctl.run = FakeRun([(["flatpak", "list"], 1, "")])
        self.assertEqual(call(["save"])[0], 2)
        self.assertEqual((self.tmp / "flatpaks.list").read_text(), "# apps\na.a\nb.b\n")

    def test_layout_extension_absente(self):
        osctl.run = FakeRun([(["gnome-extensions", "list"], 0, "x@y\n")])
        code, sortie = call(["layout", "sobre"])
        self.assertEqual(code, 2)
        self.assertIn("z@w", sortie)

    def test_layout_applique(self):
        run = FakeRun([(["gnome-extensions", "list"], 0, "x@y\nz@w\n")])
        osctl.run = run
        self.assertEqual(call(["layout", "sobre"])[0], 0)
        self.assertIn(["dconf", "load", "/"], run.calls)

    def test_layout_repart_de_zero(self):
        """Une disposition ne garde rien de la précédente : réglages des extensions remis à zéro avant."""
        run = FakeRun([(["gnome-extensions", "list"], 0, "x@y\nz@w\n")])
        osctl.run = run
        call(["layout", "sobre"])
        load = run.calls.index(["dconf", "load", "/"])
        resets = [c[3] for c in run.calls[:load] if c[:3] == ["dconf", "reset", "-f"]]
        for path in ("/org/gnome/shell/extensions/dash-to-panel/", "/org/gnome/shell/extensions/dash-to-dock/",
                     "/org/gnome/shell/extensions/arcmenu/"):
            self.assertIn(path, resets)

    def test_layout_garde_les_versions_des_extensions(self):
        """Sinon Dash to Panel croit avoir été mis à jour et le notifie à chaque changement."""
        key = "/org/gnome/shell/extensions/dash-to-panel/extension-version"
        run = FakeRun([(["gnome-extensions", "list"], 0, "x@y\nz@w\n"), (["dconf", "read", key], 0, "74\n")])
        osctl.run = run
        call(["layout", "sobre"])
        last_reset = max(i for i, c in enumerate(run.calls) if c[:2] == ["dconf", "reset"])
        self.assertIn(["dconf", "write", key, "74"], run.calls[last_reset:])

    def test_layout_garde_les_apps_epinglees(self):
        key = "/org/gnome/shell/extensions/arcmenu/pinned-apps"
        run = FakeRun([(["gnome-extensions", "list"], 0, "x@y\nz@w\n"), (["dconf", "read", key], 0, "[{'id': 'a.desktop'}]\n")])
        osctl.run = run
        call(["layout", "sobre"])
        self.assertIn(["dconf", "write", key, "[{'id': 'a.desktop'}]"], run.calls)

    def test_layout_inconnue(self):
        osctl.run = FakeRun([])
        code, sortie = call(["layout", "foo"])
        self.assertEqual(code, 1)
        self.assertIn("sobre", sortie)

    def test_layout_courante_par_defaut(self):
        osctl.run = FakeRun([])
        code, sortie = call(["layout", "--current"])
        self.assertEqual((code, sortie.strip()), (0, "sobre"))

    def test_layout_memorisee_apres_application(self):
        osctl.run = FakeRun([(["gnome-extensions", "list"], 0, "x@y\nz@w\n")])
        (pathlib.Path(osctl.LAYOUTS) / "macos.dconf").write_text("[org/gnome/shell]\nenabled-extensions=['x@y']\n")
        call(["layout", "macos"])
        self.assertEqual(call(["layout", "--current"])[1].strip(), "macos")


class MiseAJour(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        osctl.RUN_DIR = str(self.tmp / "run")
        self.flag = self.tmp / "run" / "update-staged"

    def test_update_prete_sans_redemarrer(self):
        run = FakeRun([(["bootc", "status"], 0, '{"status":{"staged":{"image":{}},"booted":{}}}')])
        osctl.run = run
        self.assertEqual(call(["update"])[0], 0)
        self.assertTrue(self.flag.exists())
        upgrades = [c for c in run.calls if c[:2] == ["bootc", "upgrade"]]
        self.assertEqual(len(upgrades), 1)
        self.assertNotIn("--apply", upgrades[0])

    def test_update_rien_de_neuf(self):
        osctl.run = FakeRun([(["bootc", "status"], 0, '{"status":{"staged":null,"booted":{}}}')])
        self.assertEqual(call(["update"])[0], 0)
        self.assertFalse(self.flag.exists())

    def test_status_sans_root_lit_l_origine(self):
        dep = self.tmp / "deploy" / "abc.0"
        dep.mkdir(parents=True)
        (self.tmp / "deploy" / "abc.0.origin").write_text(
            "[origin]\ncontainer-image-reference=ostree-image-signed:docker://ghcr.io/sebdrapier/os:latest\n")
        (self.tmp / "boot").symlink_to(dep)
        (self.tmp / "cmdline").write_text(f"root=UUID=x ostree={self.tmp / 'boot'} rw\n")
        osctl.CMDLINE = str(self.tmp / "cmdline")
        self.flag.parent.mkdir(parents=True)
        self.flag.touch()
        osctl.LIST = str(self.tmp / "vide.list")
        (self.tmp / "vide.list").write_text("")
        osctl.run = FakeRun([(["bootc", "status"], 1, "")])
        code, out = call(["status"])
        self.assertEqual(code, 0)
        self.assertIn("ghcr.io/sebdrapier/os:latest", out)
        self.assertIn("prête", out)

    def test_update_echec_reseau(self):
        osctl.run = FakeRun([(["bootc", "upgrade"], 1, "")])
        self.assertEqual(call(["update"])[0], 2)
        self.assertFalse(self.flag.exists())


if __name__ == "__main__":
    unittest.main()
