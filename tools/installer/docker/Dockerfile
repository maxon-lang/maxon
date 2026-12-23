# The Maxon compiler as an image, built from a published release:
#
#   docker build --build-arg VERSION=0.1.1 --target debian tools/installer/docker
#
# Targets:
#   debian      debian:bookworm-slim, with a shell — for CI jobs and devcontainers. Runs as root.
#   distroless  gcr.io/distroless/static-debian12:nonroot — a few MB, no shell, runs as uid 65532.
#
# Both install the release as install.sh would, under /opt/maxon: the compiler in bin/, the standard
# library, the examples and the documents beside it. Neither sets an ENTRYPOINT, so `docker run <image> maxon …` reads the same in both.
#
# ⭐ THE IMAGE IS BUILT FROM THE RELEASE'S OWN ARCHIVE, CHECKED AGAINST ITS SHA256SUMS, so the compiler
# inside is byte-for-byte the one `install.sh` and Homebrew install.
#
# Both set TMPDIR because a container run with a numeric `--user` that has no passwd entry gets
# HOME=/, which nothing can be created under — leaving the compiler no directory to keep a build in,
# so `maxon execute` refuses every program.

ARG VERSION

FROM debian:bookworm-slim AS fetch
ARG VERSION
ARG TARGETARCH
# curl asks again after a 5xx answer or a cut connection, waiting 1 s, 2 s, 4 s ... between tries: the policy of lib/download.sh.
ARG DOWNLOAD_RETRIES=5
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
# ⛔ EVERY SOURCE TIER THE ARCHIVE CARRIES MUST LAND BESIDE THE COMPILER'S PREFIX. `maxon` resolves
# `stdlib/`, and `runtime/` as its sibling, by walking UP from its own executable — so
# /opt/maxon/bin/maxon reaches /opt/maxon/stdlib and /opt/maxon/runtime. A compiler whose tier is
# missing from the image cannot compile at all.
# ⚠ THE ARCHIVE DECIDES WHICH TIERS EXIST, so `runtime/` and `docs/` are placed only when the archive holds them.
# This image is built from a PUBLISHED RELEASE, and a release older than the runtime tier carries no
# `runtime/` — its compiler does not look for one either. Requiring it here refuses every such
# release, which is a build break rather than a safeguard.
RUN set -eu; \
    [ -n "$VERSION" ] || { echo "--build-arg VERSION=X.Y.Z is required" >&2; exit 1; }; \
    case "$TARGETARCH" in \
      amd64) cpu=x64 ;; \
      *) cpu="$TARGETARCH" ;; \
    esac; \
    target="$cpu-linux"; \
    asset="maxon-$VERSION-$target.tar.gz"; \
    base="https://github.com/maxon-lang/maxon/releases/download/v$VERSION"; \
    cd /tmp; \
    curl --proto '=https' --tlsv1.2 --retry "$DOWNLOAD_RETRIES" -fsSLO "$base/SHA256SUMS"; \
    awk -v f="$asset" '{ name = $2; sub(/^\*/, "", name) } name == f { print $1 "  " f }' SHA256SUMS > expected; \
    [ -s expected ] || { echo "Maxon v$VERSION has no build for $target" >&2; exit 1; }; \
    curl --proto '=https' --tlsv1.2 --retry "$DOWNLOAD_RETRIES" -fsSLO "$base/$asset"; \
    sha256sum -c expected; \
    tar -xzf "$asset"; \
    mkdir -p /opt/maxon/bin; \
    mv "maxon-$VERSION-$target/maxon" /opt/maxon/bin/maxon; \
    mv "maxon-$VERSION-$target/stdlib" "maxon-$VERSION-$target/examples" /opt/maxon/; \
    for entry in runtime docs; do \
      if [ -d "maxon-$VERSION-$target/$entry" ]; then mv "maxon-$VERSION-$target/$entry" /opt/maxon/; fi; \
    done
# One compile as root, here, leaves the standard library's build cache in /opt/maxon, so a compile by
# an unprivileged user in the final image reads it instead of needing to write it.
RUN set -eu; \
    /opt/maxon/bin/maxon version; \
    mkdir /tmp/warm; \
    cp /opt/maxon/examples/hello.maxon /tmp/warm/; \
    cd /tmp/warm; \
    /opt/maxon/bin/maxon build hello.maxon --output=hello; \
    ./hello

FROM debian:bookworm-slim AS debian
LABEL org.opencontainers.image.source="https://github.com/maxon-lang/maxon" \
      org.opencontainers.image.description="The Maxon compiler" \
      org.opencontainers.image.licenses="MIT OR Apache-2.0"
COPY --from=fetch /opt/maxon /opt/maxon
# MAXON_IMAGE tells `maxon upgrade` it is in an image, and names the newest image of this variant, which
# is what upgrades it.
ENV PATH=/opt/maxon/bin:$PATH \
    MAXON_IMAGE=ghcr.io/maxon-lang/maxon:latest \
    TMPDIR=/tmp
RUN useradd --create-home --uid 1000 maxon
WORKDIR /app
CMD ["maxon"]

FROM gcr.io/distroless/static-debian12:nonroot AS distroless
LABEL org.opencontainers.image.source="https://github.com/maxon-lang/maxon" \
      org.opencontainers.image.description="The Maxon compiler, distroless" \
      org.opencontainers.image.licenses="MIT OR Apache-2.0"
COPY --from=fetch /opt/maxon /opt/maxon
ENV PATH=/opt/maxon/bin:$PATH \
    MAXON_IMAGE=ghcr.io/maxon-lang/maxon:distroless \
    TMPDIR=/tmp
WORKDIR /app
CMD ["maxon"]
