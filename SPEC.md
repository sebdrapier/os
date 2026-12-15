# SPEC — OS perso « à la Zorin »

Référence de toutes les décisions. Tout ce qui est écrit ici est **validé par l'utilisateur**. Un point marqué
**(à vérifier)** est un fait non confirmé : le vérifier avant de s'appuyer dessus.

## 1. Cible

- **Machine** : ThinkPad P14s Gen 1 AMD (Ryzen 7 PRO 4750U, Radeon Vega intégrée, 32 Go). PC vierge.
  Confirmer avec `cat /sys/class/dmi/id/product_version` sur la machine.
- **Téléphone** : Xiaomi 13T (Android / HyperOS).
- **Usage** : perso, un seul utilisateur, développeur (Go / React / Rust, Docker, beaucoup de visio Teams).

## 2. Principes (s'appliquent à chaque choix)

1. **Rien par défaut** : seuls les paquets listés entrent dans l'image (`install_weak_deps=False`). Aucune app GNOME
   par défaut (Cartes, Météo, Contacts, Jeux…), aucun jeu, aucun lanceur.
2. **Beau, ou rien** : toute app graphique est GTK4 / libadwaita. Seule exception acceptée : OnlyOffice.
3. **Graphique d'abord** : chaque action du quotidien a un chemin à la souris.
4. **Avancé si je veux** : chaque écran a un équivalent fichier dans le dépôt et une commande `os`.
5. **Le dépôt est l'OS** : ce qui n'est pas dans le dépôt n'est pas sur la machine.

## 3. Base

- Image **atomique bootc** : `FROM quay.io/fedora/fedora-bootc:<version>`. La version de Fedora est **figée** dans le
  `Containerfile`. On ne la monte qu'en modifiant cette ligne, après vérification que les extensions GNOME suivent.
- Méthode de référence pour un bureau sur fedora-bootc : Fedora Magazine, *Building your own Atomic (bootc) Desktop*
  (dépôt exemple `kde-bootc`, à transposer en GNOME).
- CI et signature : modèle `ublue-os/image-template` (GitHub Actions → GHCR, signature cosign).
- `bootc container lint` en dernière étape de construction.
- Ajouts système :
  - **RPM Fusion** : pilotes et accélération vidéo matérielle (Mesa freeworld).
  - **NTSYNC** : `/etc/modules-load.d/ntsync.conf` contenant `ntsync`.

## 4. Socle (dans l'image)

| Fonction | Composant |
|---|---|
| Connexion | GDM |
| Shell | `gnome-shell` + `gnome-control-center` + `xdg-desktop-portal-gnome` + `gnome-initial-setup` |
| Réseau | NetworkManager, Wi-Fi. **Pas de greffons VPN.** |
| Son, caméra | PipeWire, WirePlumber |
| Bluetooth | BlueZ |
| Énergie | power-profiles-daemon |
| Empreintes | fprintd (lecteur Synaptics `06cb:00bd`) |
| Impression, scan | CUPS + IPP Everywhere (driverless), sane-airscan |
| Firmware | fwupd |
| Fichiers | Nautilus (RPM : intégré au bureau, gère aussi les archives) |
| Apps | Flatpak + remote Flathub |
| Partage d'écran visio | PipeWire + portail GNOME (rien à ajouter) |
| Bureau à distance | RDP intégré à GNOME |

## 5. Shell : GNOME, « recette Zorin »

Extensions **installées dans l'image** (RPM Fedora si disponible, sinon depuis extensions.gnome.org au build),
activées par défaut via dconf système :

| Extension | Rôle |
|---|---|
| Dash to Panel (1160) | barre des tâches |
| Dash to Dock (307) | dock |
| ArcMenu (3628) | menu Démarrer |
| Tiling Shell (7065) | tiling avec grilles perso |
| AppIndicator (615) | zone de notification |
| GSConnect (1319) | téléphone |
| Clipboard Indicator (779) | historique du presse-papiers |

Les numéros sont les identifiants extensions.gnome.org.

### Dispositions
Une disposition = un fichier `layouts/<nom>.dconf` (extensions actives et leurs réglages). On reprend les
12 dispositions de Zorin OS 18 Pro. `os layout` remet à zéro les réglages des extensions avant d'en appliquer une :
rien ne reste de la précédente.

| Nom | Description |
|---|---|
| `sobre` (**par défaut**) | façon Zorin 18 : barre flottante arrondie en bas, menu à gauche, icônes au centre |
| `windows` | barre pleine largeur en bas, menu Démarrer, fenêtres listées avec leur titre |
| `windows11` | barre pleine largeur, menu et icônes centrés |
| `windows-classique` | barre fine, menu à colonnes (Windows 7), fenêtres avec titre |
| `macos` | barre fine en haut + dock flottant centré en bas |
| `chromeos` | étagère en bas, lanceur à gauche, icônes au centre |
| `compacte` | barre très fine pleine largeur |
| `ubuntu` | barre en haut + dock fixe sur toute la hauteur à gauche |
| `elementary` | barre en haut avec menu « Applications » + petit dock centré en bas |
| `cinnamon` | barre pleine largeur, menu à catégories façon Linux Mint |
| `gnome` | GNOME tel quel |
| `tactile` | barre en haut + grand dock fixe en bas, grosses icônes |

**App « Dispositions »** (`apps/dispositions/`) : GTK4 / libadwaita, une grille de 12 vignettes (captures réelles,
`previews/<nom>.png`), un clic applique la disposition via `os layout`. C'est l'équivalent de *Zorin Appearance*.
Elle est livrée dans l'image.

## 6. Apps

### Dans l'image (RPM ou binaire extrait au build)
| App | Source |
|---|---|
| Ghostty (terminal) | COPR `scottames/ghostty` (celui que cite la doc officielle) |
| VS Code | dépôt RPM Microsoft |
| Penguin Mail | RPM des releases GitHub `c9dev/penguin-mail` (pas de Flatpak) |
| Helium (navigateur) | COPR officiel `imput/helium` (paquet `helium-bin`, signé). Pas de Flatpak (refusé par le projet). Lit ses policies dans `/etc/chromium/policies/managed/`. |
| Docker, distrobox | `moby-engine` et `distrobox` des dépôts Fedora. Les membres de `wheel` sont ajoutés au groupe `docker` au démarrage. |
| mise | dépôt RPM officiel `https://mise.jdx.dev/rpm/mise.repo` |

Helium et Penguin Mail suivent leurs mises à jour à chaque construction quotidienne de l'image.

### Flatpak (`flatpaks.list`, depuis Flathub)
```
io.github.kolunmi.Bazaar            # store
org.onlyoffice.desktopeditors       # bureautique
org.gnome.TextEditor
org.gnome.Loupe                     # images
org.gnome.Papers                    # PDF
org.gnome.Showtime                  # vidéo
io.bassi.Amberol                    # musique
io.missioncenter.MissionCenter      # moniteur système
org.gnome.World.PikaBackup          # sauvegarde
org.localsend.localsend_app         # partage façon AirDrop
org.gnome.NetworkDisplays           # projection sans fil (Chromecast, Miracast)
page.tesk.Refine                    # réglages avancés GNOME
com.mattjakeman.ExtensionManager    # gestion des extensions
com.valvesoftware.Steam
io.github.Faugus.faugus-launcher    # jeux .exe hors Steam (umu + GE-Proton)
com.usebottles.bottles              # logiciels Windows
```

### Hors bureau
- Mots de passe : **extension Bitwarden imposée dans Helium** (policy `ExtensionInstallForcelist`) + app mobile. Pas d'app de bureau.
- Apps par défaut (`/etc/xdg/mimeapps.list`) : Helium (web), Penguin Mail (mailto), Faugus (`.exe`, `.msi`), Papers, Loupe, Showtime, Amberol, Éditeur de texte, Fichiers.
- Teams : PWA installée depuis Helium.

### Exclus (décision de l'utilisateur)
VPN, synchro de dossiers, notes, streaming avec DRM (Helium n'a pas Widevine : accepté), second navigateur,
apps KDE / Qt (jugées pas assez belles), Zen.

### `.exe` et `.dmg`
- `.exe` : Steam (Proton) pour les jeux Steam. Faugus (umu + GE-Proton) pour les autres jeux. Bottles pour les logiciels.
  Le double-clic sur un `.exe` ouvre Faugus (il déclare le type MIME, rendu prioritaire par `mimeapps.list`).
- `.dmg` : pas d'exécution. Nautilus l'ouvre comme une archive.

## 7. Dépôt

```
os/
├── AGENTS.md / CLAUDE.md
├── SPEC.md · PLAN.md
├── Containerfile          # FROM fedora-bootc:<version> + socle + GNOME + extensions + apps image
├── packages.list          # paquets RPM, un par ligne
├── flatpaks.list          # apps Flatpak (section 6)
├── layouts/               # les 12 dispositions (<nom>.dconf)
├── files/                 # copié tel quel dans l'image (/etc, /usr…)
├── apps/dispositions/     # l'app de choix de disposition
├── bin/os                 # la commande
└── .github/workflows/     # build quotidien + sur push, signature, publication GHCR, ISO
```

- **Public** sur GitHub, image publique sur GHCR. **Aucun secret dans le dépôt.**
- La machine refuse une image non signée (policy de vérification cosign).
- Un push qui ne touche **que** `flatpaks.list` ne déclenche pas la construction de l'image.

## 8. Fonctionnement

### À la souris
| Action | Chemin |
|---|---|
| Installer / retirer une app | Bazaar |
| Mise à jour système | automatique en arrière-plan + notification « redémarrer pour appliquer » |
| Retour arrière | entrée précédente au menu de démarrage |
| Changer de disposition | app Dispositions |
| Téléphone | réglages rapides → GSConnect |
| Permissions d'une app | Réglages → Applications |
| Réglages avancés | Refine |

### Commande `os`
| Commande | Effet |
|---|---|
| `os status` | image courante, mise à jour en attente, apps installées absentes de `flatpaks.list` |
| `os save` | réécrit `flatpaks.list` depuis les Flatpak installés, commit et push dans le clone `~/dev/os` (compte git de l'utilisateur) |
| `os layout <nom>` | applique `layouts/<nom>.dconf` |
| `os rollback` | `bootc rollback` |
| `os try` | construit l'image en local (podman) et la lance en VM |
| `os tpm-enroll` | enrôle la TPM2 sur la partition LUKS (demande la phrase de secours), une fois après l'installation |

### Synchro des Flatpak
Au premier démarrage, puis après chaque mise à jour d'image : installer les apps de `flatpaks.list` **manquantes**.
**Rien n'est jamais désinstallé automatiquement.**

## 9. Installation

- **ISO** construite dans la CI : netinstall Fedora officielle (signature vérifiée) + kickstart `iso/os.ks`
  intégré par `mkksiso` (`iso/build-iso.sh`). Anaconda installe l'image publiée (`ostreecontainer`), qui doit donc
  être **publique** sur GHCR. bootc-image-builder est abandonné : son `rpm` (CentOS) ne lit pas les paquets Fedora 45.
- **Disque chiffré LUKS**, déverrouillé automatiquement par la **TPM2** (systemd-cryptenroll), avec une phrase de passe
  de secours.
- Compte utilisateur créé au premier démarrage (gnome-initial-setup). Aucun mot de passe dans le dépôt.
- Langue `fr_FR`. Claviers : `us+intl` en premier, puis `fr` (azerty).

## 10. Points connus

- **Micro interne** : peut ne pas fonctionner sur cette plateforme AMD Gen 1 (`snd_pci_acp3x`, signalé sur les T14 /
  T14s Gen 1). À tester sur clé live. Correctif candidat : blacklist du module dans `files/`.
- **Xiaomi / HyperOS** coupe KDE Connect en arrière-plan. À faire côté téléphone : démarrage automatique autorisé,
  batterie « Aucune restriction ». À rappeler à l'utilisateur, rien à coder.
- **Extensions GNOME** : elles cassent aux montées de version majeure de GNOME. D'où la version Fedora figée (section 3).
- **Apps jeunes** : Penguin Mail et Helium. Replis si l'une devient inutilisable : Thunderbird, Chromium.
