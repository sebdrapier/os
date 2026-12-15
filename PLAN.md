# OS perso — plan de construction

> **Pour les agents :** sous-skill requis : superpowers:subagent-driven-development (recommandé) ou
> superpowers:executing-plans, tâche par tâche. Cocher les cases (`- [ ]`) au fil de l'eau.

**But :** une image bootc signée, construite chaque jour par GitHub, qui installe sur le ThinkPad un GNOME façon Zorin
avec exactement les apps de `SPEC.md`, pilotable à la souris et par la commande `os`.

**Architecture :** `Containerfile` (FROM `fedora-bootc`) + `build.sh` qui installe `packages.list` et copie `files/`.
La logique machine (synchro Flatpak, dispositions, statut) vit dans une seule commande Python `bin/os`, que l'app
« Dispositions » et les unités systemd appellent. La CI construit, signe, publie sur GHCR et produit l'ISO.

**Stack :** Fedora bootc, podman, bootc-image-builder, GNOME + dconf, Flatpak, Python 3 stdlib (+ PyGObject
GTK4 / libadwaita pour l'app), GitHub Actions, cosign.

**Spec :** [`SPEC.md`](SPEC.md). Les numéros `§` renvoient à ses sections.

## Contraintes globales

- `install_weak_deps=False` pour tout `dnf install` (§2.1).
- Version Fedora figée dans `FROM quay.io/fedora/fedora-bootc:<N>`. `<N>` = dernière Fedora stable dont la version de
  GNOME est supportée par les 7 extensions de §5 (le vérifier sur extensions.gnome.org avant la tâche 1).
- `bootc container lint` est la dernière instruction du `Containerfile`.
- Aucune app graphique hors GTK4 / libadwaita, sauf OnlyOffice (§2.2).
- Aucun secret dans le dépôt. La clé cosign privée vit uniquement dans le secret GitHub `SIGNING_SECRET`.
- `bin/os` : Python 3 stdlib uniquement. Tests : `python3 -m unittest discover -s tests`.
- Docs et messages de commit en français.
- Rien n'est désinstallé automatiquement (§8).

## Points de vigilance (non couverts par les specs, à tester)

1. **Pas de réseau au premier démarrage** → la synchro Flatpak ne marque pas le travail comme fait et réessaie au
   démarrage suivant (test : tâche 5).
2. **Release Helium absente ou signature `.asc` invalide** → la construction de l'image échoue au lieu de livrer un
   binaire non vérifié (test : tâche 4).
3. **`os save` avec un clone sale ou un push refusé** → rien n'est perdu, message clair, code de sortie ≠ 0 (test : tâche 5).
4. **Une extension ne se charge pas** (version de GNOME incompatible) → `os layout` le signale au lieu d'appliquer une
   disposition à moitié (test : tâche 5).
5. **Une mise à jour arrive en pleine journée** → elle est préparée sans jamais redémarrer la machine. Seule une
   notification est envoyée (test : tâche 6).

---

### Tâche 1 : image minimale qui démarre en VM

**Fichiers :**
- Créer : `Containerfile`, `build.sh`, `packages.list`, `bin/try-vm`, `.gitignore`

**Interfaces :**
- Produit : `build.sh` lit `packages.list` (une entrée par ligne, `#` = commentaire), copie `files/` vers `/`, puis
  exécute chaque script `build.d/*.sh` dans l'ordre alphabétique. Les tâches suivantes ajoutent des lignes à
  `packages.list` et des scripts dans `build.d/`.
- Produit : `bin/try-vm` construit l'image (`podman build -t localhost/os:dev .`), la convertit en qcow2 avec
  bootc-image-builder, puis la lance avec qemu (4 Go de RAM, affichage virtio-gpu).

- [ ] **Étape 1 :** `git init`, puis `Containerfile` = `FROM quay.io/fedora/fedora-bootc:<N>` + `COPY` + `RUN /ctx/build.sh` + `RUN bootc container lint`.
- [ ] **Étape 2 :** `packages.list` avec le seul minimum graphique : `gdm gnome-shell gnome-control-center gnome-initial-setup xdg-desktop-portal-gnome`.
- [ ] **Étape 3 :** vérifier. Lancer `podman build -t localhost/os:dev .`. Attendu : la construction se termine et lint ne signale aucune erreur.
- [ ] **Étape 4 :** vérifier. Lancer `bin/try-vm`. Attendu : la VM démarre sur l'assistant GNOME, puis sur un bureau vide. `flatpak list` est vide et `rpm -qa | grep -c gnome-` est minimal (aucune app GNOME).
- [ ] **Étape 5 :** commit `build: image minimale fedora-bootc + GNOME`.

### Tâche 2 : socle système

**Fichiers :**
- Modifier : `packages.list`
- Créer : `build.d/10-rpmfusion.sh`, `files/etc/modules-load.d/ntsync.conf`, `files/etc/dconf/db/local.d/00-locale`,
  `files/etc/locale.conf`, `files/etc/vconsole.conf`, `files/etc/flatpak/remotes.d/flathub.flatpakrepo`

- [ ] **Étape 1 :** ajouter à `packages.list` tout le tableau §4 : NetworkManager et wifi, sans aucun paquet `NetworkManager-*vpn*` ; pipewire, wireplumber, bluez, power-profiles-daemon, fprintd, cups, sane-airscan, fwupd, nautilus, flatpak.
- [ ] **Étape 2 :** `10-rpmfusion.sh` active RPM Fusion free et nonfree, puis installe `mesa-va-drivers-freeworld` et `mesa-vdpau-drivers-freeworld`.
- [ ] **Étape 3 :** ntsync. Langue `fr_FR.UTF-8`. Sources d'entrée dconf `[('xkb','us+intl'),('xkb','fr')]`. Remote Flathub.
- [ ] **Étape 4 :** vérifier en VM. `lsmod | grep ntsync` doit donner une ligne. `rpm -qa | grep -i vpn` ne doit rien donner. Le Wi-Fi, le son, le Bluetooth et les imprimantes doivent apparaître dans les Réglages. `flatpak remotes` doit afficher `flathub`. Le clavier par défaut doit être us+intl.
- [ ] **Étape 5 :** commit `build: socle (réseau, son, impression, ntsync, rpmfusion)`.

### Tâche 3 : extensions et dispositions

**Fichiers :**
- Créer : `build.d/20-extensions.sh`, `layouts/sobre.dconf`, `layouts/windows.dconf`, `layouts/macos.dconf`,
  `files/etc/dconf/db/local.d/10-layout` (copie de `sobre`, chargée par défaut), `files/etc/dconf/db/local.d/05-extensions`

**Interfaces :**
- Produit : les fichiers `layouts/*.dconf` sont livrés dans `/usr/share/os/layouts/`, au format `dconf load /`. Ils
  contiennent `org/gnome/shell/enabled-extensions` et les réglages de chaque extension.
- Produit : les UUID des extensions sont listés dans `/usr/share/os/extensions.txt`, une par ligne (utilisé par la tâche 5).

- [ ] **Étape 1 :** `20-extensions.sh` installe les 7 extensions de §5. Il passe par le RPM Fedora `gnome-shell-extension-*` quand il existe, sinon il télécharge le zip d'extensions.gnome.org pour la version de GNOME de l'image (identifiants §5) dans `/usr/share/gnome-shell/extensions/`. Si une extension est introuvable pour cette version de GNOME, la construction échoue.
- [ ] **Étape 2 :** écrire les 3 dispositions de §5. La référence visuelle de `sobre` est la disposition par défaut de Zorin OS 18. Lancer `dconf update` au build.
- [ ] **Étape 3 :** vérifier en VM. Le premier démarrage arrive en `sobre`. Appliquer `windows`, puis `macos`, avec `dconf load / < /usr/share/os/layouts/<nom>.dconf` : chaque disposition s'applique sans redémarrer. Faire une capture de chaque disposition et la montrer à l'utilisateur pour validation.
- [ ] **Étape 4 :** commit `feat: extensions GNOME et dispositions sobre/windows/macos`.

### Tâche 4 : apps intégrées à l'image

**Fichiers :**
- Créer : `build.d/30-repos.sh` (COPR Ghostty, dépôt Microsoft VS Code, Docker CE, mise), `build.d/40-penguin-mail.sh`,
  `build.d/41-helium.sh`, `files/usr/share/applications/helium.desktop`, `files/usr/share/applications/exe-faugus.desktop`,
  `tests/test_helium_verify.sh`
- Modifier : `packages.list` (ghostty, code, docker-ce, distrobox, mise)

- [ ] **Étape 1 :** lever les **(à vérifier)** de §6 (nom du COPR Ghostty, dépôt RPM de mise), puis mettre `SPEC.md` à jour.
- [ ] **Étape 2 :** écrire le test `tests/test_helium_verify.sh`. Il lance `41-helium.sh` avec `HELIUM_URL` pointant vers une archive dont la signature `.asc` est fausse. Attendu : code de sortie ≠ 0 et `/opt/helium` absent.
- [ ] **Étape 3 :** `41-helium.sh` prend la dernière release `imputnet/helium-linux` (`x86_64_linux.tar.xz`) et vérifie le `.asc` avec la clé publique du projet, versionnée dans `files/usr/share/os/keys/helium.asc`. Il extrait l'archive dans `/opt/helium`. Il échoue à la moindre erreur (`set -euo pipefail`). `HELIUM_URL` sert uniquement pour le test.
- [ ] **Étape 4 :** lancer `bash tests/test_helium_verify.sh`. Attendu : PASS.
- [ ] **Étape 5 :** `40-penguin-mail.sh` installe le `.rpm` de la dernière release `c9dev/penguin-mail`.
- [ ] **Étape 6 :** `exe-faugus.desktop` associe `application/x-ms-dos-executable` à Faugus. Si Faugus en Flatpak déclare déjà cette association, supprimer ce fichier et le noter dans `SPEC.md`.
- [ ] **Étape 6b :** imposer l'extension Bitwarden dans Helium via une policy Chromium `ExtensionInstallForcelist` (chemin des policies de Helium **(à vérifier)** : `/etc/helium/policies/managed/` ou équivalent).
- [ ] **Étape 7 :** vérifier en VM. Ghostty, VS Code, Penguin Mail et Helium se lancent depuis la grille d'apps, et Bitwarden est présent dans Helium. `docker run --rm hello-world` fonctionne. `mise --version` répond.
- [ ] **Étape 8 :** commit `feat: apps intégrées (ghostty, vscode, penguin-mail, helium, dev)`.

### Tâche 5 : commande `os` et synchro Flatpak

**Fichiers :**
- Créer : `bin/os` (installé dans `/usr/bin/os`), `flatpaks.list` (copie exacte de §6), `tests/test_os.py`,
  `files/usr/lib/systemd/system/os-flatpak-sync.service`, `files/usr/lib/systemd/system/os-flatpak-sync.path`
  (ou un timer au démarrage)

**Interfaces :**
- Produit (Python, dans `bin/os`, importable par les tests via `importlib`) :
  - `read_list(path: str) -> list[str]` : les identifiants Flatpak, sans les commentaires ni les lignes vides.
  - `missing(wanted: list[str], installed: list[str]) -> list[str]` : les apps voulues mais pas installées, dans l'ordre de `wanted`.
  - `extra(wanted: list[str], installed: list[str]) -> list[str]` : les apps installées mais absentes de la liste, triées.
  - `write_list(path: str, ids: list[str]) -> None` : garde l'en-tête de commentaires existant et trie les identifiants.
- Produit (CLI) : `os status | save | layout <nom> | rollback | try | sync`. `sync` est interne (systemd).
  Codes de sortie : 0 = succès, 1 = erreur utilisateur, 2 = erreur système. L'app Dispositions (tâche 7) appelle
  `os layout <nom>`.

- [ ] **Étape 1 :** écrire les tests qui doivent échouer, dans `tests/test_os.py` :
  - `test_read_list_ignore_commentaires` : `"a.b  # x\n\n# c\nd.e\n"` → `["a.b", "d.e"]`
  - `test_missing` : `missing(["a","b","c"], ["b"]) == ["a","c"]`
  - `test_extra` : `extra(["a"], ["z","a","m"]) == ["m","z"]`
  - `test_write_list_garde_entete` : l'en-tête `# ...` est préservé et les identifiants sont triés.
  - `test_sync_sans_reseau_reessaie` : si `flatpak install` échoue, le fichier témoin `/var/lib/os/flatpak-synced-<image-digest>` n'est **pas** créé (commandes externes simulées par injection).
  - `test_save_clone_sale` : si `git status --porcelain` signale d'autres fichiers modifiés, ou si `git push` échoue, la sortie vaut ≠ 0 et `flatpaks.list` est quand même écrit.
  - `test_layout_extension_absente` : si une UUID de la disposition est absente de `gnome-extensions list --enabled` après application, la sortie vaut 2 et l'UUID est affichée.
  - `test_layout_inconnue` : `os layout foo` → sortie 1, et la liste des dispositions disponibles est affichée.
- [ ] **Étape 2 :** lancer `python3 -m unittest discover -s tests`. Attendu : FAIL.
- [ ] **Étape 3 :** implémenter `bin/os` (argparse). Les commandes externes (`flatpak`, `git`, `dconf`, `gnome-extensions`, `bootc`) passent par une seule fonction `run(cmd: list[str]) -> subprocess.CompletedProcess`, que les tests remplacent. `sync` installe uniquement ce qui manque et ne désinstalle jamais rien (§8). `save` agit dans le clone `~/dev/os`. `try` appelle `bin/try-vm`.
- [ ] **Étape 4 :** lancer `python3 -m unittest discover -s tests`. Attendu : PASS.
- [ ] **Étape 5 :** brancher l'unité `os-flatpak-sync` : elle tourne au démarrage, après `network-online.target`, et ne fait rien si le fichier témoin de l'image courante existe.
- [ ] **Étape 6 :** vérifier en VM. Premier démarrage avec réseau : toutes les apps de `flatpaks.list` sont présentes. Premier démarrage sans réseau, puis redémarrage avec : les apps arrivent au second démarrage. Installer une app via Bazaar, puis lancer `os status` : elle apparaît comme « hors liste ».
- [ ] **Étape 7 :** commit `feat: commande os et synchro Flatpak`.

### Tâche 6 : mises à jour automatiques sans redémarrage forcé

**Fichiers :**
- Créer : `files/usr/lib/systemd/system/os-update.service`, `os-update.timer` (quotidien, `Persistent=true`),
  `files/usr/lib/systemd/user/os-update-notify.service` (+ `.path` qui surveille `/run/os/update-staged`)

- [ ] **Étape 1 :** `os-update.service` lance `bootc upgrade`, qui prépare l'image **sans** `--apply`, puis crée `/run/os/update-staged`. Masquer `bootc-fetch-apply-updates.timer`, qui redémarre la machine.
- [ ] **Étape 2 :** l'unité utilisateur envoie une notification GNOME : « Mise à jour prête — redémarrer pour l'appliquer ».
- [ ] **Étape 3 :** vérifier en VM. Pousser une image `:dev` modifiée, puis lancer `systemctl start os-update`. Attendu : la notification apparaît, `bootc status` affiche l'image en attente, et la machine **ne redémarre pas**. Après un redémarrage manuel, la nouvelle image est active. Au menu de démarrage, l'entrée précédente fonctionne aussi.
- [ ] **Étape 4 :** commit `feat: mises à jour automatiques préparées + notification`.

### Tâche 7 : app « Dispositions »

**Fichiers :**
- Créer : `apps/dispositions/dispositions.py`, `apps/dispositions/org.os.Dispositions.desktop`,
  `apps/dispositions/previews/{sobre,windows,macos}.png` (captures de la tâche 3), `build.d/50-dispositions.sh`
- Modifier : `packages.list` (`python3-gobject`, `libadwaita`)

**Interfaces :**
- Consomme : `os layout <nom>` (tâche 5). Codes de sortie 0, 1 ou 2.

- [ ] **Étape 1 :** l'app est une fenêtre `Adw.ApplicationWindow` avec 3 vignettes cliquables (aperçu + nom). Un clic lance `os layout <nom>`. Si le code de sortie est ≠ 0, afficher un `Adw.Toast` avec la sortie d'erreur. La disposition active est entourée (lue dans `org.gnome.shell enabled-extensions`).
- [ ] **Étape 2 :** vérifier en VM. Lancer l'app depuis la grille. Chaque clic change la disposition en moins de 2 secondes. Simuler une extension retirée : le toast d'erreur s'affiche.
- [ ] **Étape 3 :** commit `feat: app Dispositions`.

### Tâche 8 : CI, signature, ISO

**Fichiers :**
- Créer : `.github/workflows/build.yml`, `.github/workflows/iso.yml`, `cosign.pub`,
  `files/etc/containers/policy.json`, `files/etc/containers/registries.d/ghcr.io-<owner>.yaml`, `iso/os.ks`, `iso/build-iso.sh`

- [ ] **Étape 1 :** `build.yml`, adapté de `ublue-os/image-template`. Déclencheurs : push sur `main` avec `paths-ignore: [flatpaks.list, '*.md']`, plus un cron quotidien. Étapes : construire, puis signer avec cosign via le secret `SIGNING_SECRET`, puis pousser `ghcr.io/<owner>/os:latest` et un tag daté.
- [ ] **Étape 2 :** `policy.json` exige la signature de `cosign.pub` pour `ghcr.io/<owner>/os`.
- [ ] **Étape 3 :** `iso.yml` est lancé à la main et produit, en artefact, la netinstall Fedora avec le kickstart `iso/os.ks` (`iso/build-iso.sh`, voir §9). Le kickstart demande le chiffrement LUKS au moment de l'installation.
- [ ] **Étape 4 :** vérifier. Le workflow est vert sur GitHub, et `cosign verify --key cosign.pub ghcr.io/<owner>/os:latest` réussit. Dans une VM installée depuis l'ISO, `bootc switch` vers une image non signée est refusé.
- [ ] **Étape 5 :** demander à l'utilisateur de créer le dépôt GitHub public et le secret `SIGNING_SECRET`. Ce sont ses identifiants : ne jamais les manipuler à sa place.
- [ ] **Étape 6 :** commit `ci: build quotidien signé + ISO`.

### Tâche 9 : installation sur le ThinkPad

Exécutée **avec l'utilisateur**, sur la vraie machine. C'est une checklist, pas du code.

- [ ] **Étape 1 :** démarrer l'ISO en mode live ou installation, puis vérifier `product_version` = « ThinkPad P14s Gen 1 ».
- [ ] **Étape 2 :** installer avec le chiffrement coché. La phrase de passe saisie devient la phrase de secours.
- [ ] **Étape 3 :** enrôler la puce TPM. Ajouter `os tpm-enroll` à `bin/os` (il appelle `systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7` sur la partition LUKS et demande la phrase de secours), avec un test qui vérifie les arguments. Après un redémarrage, aucune saisie ne doit être demandée.
- [ ] **Étape 4 :** vérifier le matériel. Micro interne (enregistrer 5 secondes et le réécouter) : en cas d'échec, appliquer le blacklist `snd_pci_acp3x` de §10 dans `files/`, reconstruire et réessayer. Lecteur d'empreintes (enrôler dans Réglages → Utilisateurs). Wi-Fi, Bluetooth, mise en veille et réveil, luminosité, `fwupdmgr get-updates`.
- [ ] **Étape 5 :** vérifier la connectivité. GSConnect avec le Xiaomi 13T (rappeler le réglage HyperOS de §10). Envoi de fichier avec LocalSend. Impression d'une page de test. Projection avec Network Displays. Partage d'écran dans une réunion Teams depuis la PWA Helium.
- [ ] **Étape 6 :** vérifier les `.exe`. Double-cliquer sur un `.exe` de jeu : Faugus doit s'ouvrir.
- [ ] **Étape 7 :** mettre `SPEC.md` à jour avec tout ce qui a été corrigé, puis commit `docs: validation sur le ThinkPad`.
