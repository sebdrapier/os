# os

Ce dépôt **est** l'OS perso de l'utilisateur : une image bootc dérivée de `fedora-bootc`, avec GNOME façon Zorin,
construite par GitHub Actions et installée sur un ThinkPad P14s Gen 1 AMD.

- **`SPEC.md`** : toutes les décisions (base, socle, extensions, apps, `os`, installation). À lire avant toute modification.
- **`PLAN.md`** : l'ordre de construction et l'étape en cours.

## Règles

- Les décisions de `SPEC.md` sont **figées**. Pour en changer une, la proposer à l'utilisateur avec la raison, puis
  mettre `SPEC.md` à jour une fois qu'il a accepté.
- Chaque paquet entre par `packages.list` ou `flatpaks.list`, jamais implicitement (`install_weak_deps=False`).
- Toute app graphique ajoutée est GTK4 / libadwaita (« beau, ou rien »).
- Dépôt public : les secrets restent hors du dépôt (mots de passe, jetons, clés privées de signature).
- Une étape est finie quand l'image se construit, passe `bootc container lint` et démarre en VM avec le
  comportement attendu. Le ThinkPad ne reçoit qu'une image validée en VM.
- Un fait marqué **(à vérifier)** dans `SPEC.md` se vérifie à la source, puis on retire la mention.
- L'utilisateur écrit en français. Les docs et messages de commit sont en français.
