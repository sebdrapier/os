# Contexte de construction : rien de tout ça n'atterrit dans l'image finale.
FROM scratch AS ctx
COPY build.sh packages.list flatpaks.list /
COPY build.d /build.d
COPY files /files
COPY layouts /layouts
COPY bin /bin
COPY apps /apps

# Version Fedora figée : ne la monter qu'après avoir vérifié les extensions GNOME (SPEC §3).
FROM quay.io/fedora/fedora-bootc:45

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache/libdnf5 \
    /ctx/build.sh

RUN bootc container lint
