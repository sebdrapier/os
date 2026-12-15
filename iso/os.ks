# Installateur (SPEC §9), intégré à la netinstall Fedora par iso/build-iso.sh : Anaconda installe l'image bootc.
# Disque chiffré LUKS2, langue et claviers. Le disque (rien n'est effacé sans le choisir) et la phrase de passe
# sont demandés à l'installation ; le compte est créé au premier démarrage par l'assistant GNOME.
lang fr_FR.UTF-8
keyboard --vckeymap=us-intl --xlayouts='us (intl)','fr'
timezone Europe/Paris --utc
rootpw --lock
# Anaconda règle multi-user.target s'il installe en mode texte : on garde le bureau.
xconfig --startxonboot
autopart --type=btrfs --encrypted --luks-version=luks2

# Anaconda ne lit pas les signatures sigstore : l'installation tire l'image sans vérifier…
ostreecontainer --url=ghcr.io/sebdrapier/os:latest --transport=registry --no-signature-verification

%post
# / est monté par l'initramfs (composefs, root= et rootflags= sur la ligne du noyau) : la ligne / du fstab écrite
# par Anaconda fait échouer systemd-remount-fs. bootc install n'en écrit pas non plus.
sed -i -E '/^[^#[:space:]]+[[:space:]]+\/[[:space:]]/d' /etc/fstab
# … puis les mises à jour n'acceptent que des images signées (policy.json) : origine « signée ».
bootc switch --mutate-in-place --enforce-container-sigpolicy --transport registry ghcr.io/sebdrapier/os:latest
%end
