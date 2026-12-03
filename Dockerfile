FROM registry.access.redhat.com/ubi10-minimal@sha256:d63890a635f8f19177bce1775f74f587a47f4456844f1392456c4e3673a48753
LABEL description="Mintmaker - Renovate custom image" \
      summary="Mintmaker basic container image - a Renovate custom image" \
      maintainer="EXD Rebuilds Guild <exd-guild-rebuilds@redhat.com >" \
      io.k8s.description="Mintmaker - Renovate custom image" \
      com.redhat.component="mintmaker-renovate-image" \
      distribution-scope="public" \
      release="0.0.1" \
      url="https://github.com/konflux-ci/mintmaker-renovate-image/" \
      vendor="Red Hat, Inc."

# OpenShift preflight check requires licensing files under /licenses
COPY LICENSE /licenses/LICENSE

# The version number is from upstream Renovate, while the `-rpm` suffix
# is to differentiate the rpm lockfile enabled fork
ARG RENOVATE_VERSION=44.209.0-rpm

# Specific git commit hash from the redhat-exd-rebuilds/renovate fork
ARG RENOVATE_REVISION=ec477de4af06c09b9c673d840eeccb50975f45d3

# Version for the rpm-lockfile-prototype executable from
# https://github.com/konflux-ci/rpm-lockfile-prototype/tags
# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=konflux-ci/rpm-lockfile-prototype versioning=semver
ARG RPM_LOCKFILE_PROTOTYPE_VERSION=0.31.0

# Version for the refresh-rpm-lockfiles executable from
# https://github.com/konflux-ci/refresh-rpm-lockfiles/tags
# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=konflux-ci/refresh-rpm-lockfiles versioning=semver
ARG REFRESH_RPM_LOCKFILES_VERSION=0.1.4

# Version for the update-artifacts-lockfile executable from
# https://github.com/konflux-ci/update-artifacts-lockfile/tags
# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=konflux-ci/update-artifacts-lockfile versioning=semver
ARG UPDATE_ARTIFACTS_LOCKFILE_VERSION=0.2.0

# Version for the pipeline-migration-tool from
# https://github.com/konflux-ci/pipeline-migration-tool/tags
# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=konflux-ci/pipeline-migration-tool versioning=semver
ARG PIPELINE_MIGRATION_TOOL_VERSION=0.9.0

# Version for the yq from
# https://github.com/mikefarah/yq/tags
# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=mikefarah/yq versioning=semver
ARG YQ_VERSION=4.54.3

# NodeJS version used for Renovate, has to satisfy the version
# specified in Renovate's package.json
ARG NODEJS_VERSION=24.22.1

# pnpm is actually pinned in tools/pnpm/package.json (prefetched via Hermeto's
# npm backend). Pinned to the last release before pnpm's lockfile resolution-shape
# verifier (>= 11.28), which rejects Hermeto's inject-rewritten pnpm-lock.yaml.
ARG PNPM_VERSION=11.27.1

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=npm depName=yarn
ARG YARN_VERSION=1.22.22

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=npm depName=bun
ARG BUN_VERSION=1.3.14

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=pypi depName=pipx
ARG PIPX_VERSION=1.19.1

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=pypi depName=poetry
ARG POETRY_VERSION=2.5.2

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=pypi depName=pdm
ARG PDM_VERSION=2.29.7

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=pypi depName=pipenv
ARG PIPENV_VERSION=2026.12.1

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=pypi depName=hashin
ARG HASHIN_VERSION=1.0.5

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=pypi depName=pip-tools
ARG PIP_TOOLS_VERSION=7.7.0

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=helm/helm
ARG HELM_V3_VERSION=4.3.2

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=gradle/gradle
ARG GRADLE_VERSION=9.9.2

# Do not remove the following line, renovate uses it to propose version updates
# renovate: datasource=github-tags depName=sbt/sbt
ARG SBT_VERSION=1.13.1

ARG HERMETO_DIR="/cachi2/output/deps"
# RUN . /tmp/hermeto.env

# Support multiple Go versions
ENV GOTOOLCHAIN=auto

# Temporary fix for uv's cache dir permissions
ENV UV_NO_CACHE=true

# Using OpenSSL store allows for external modifications of the store. It is needed for the internal Red Hat cert.
ENV NODE_OPTIONS="--use-openssl-ca --max-old-space-size=2816"

ENV LANG=C.UTF-8

# PYENV_ROOT is also set in ~/.profile, but the file isn't always read
ENV PYENV_ROOT="/home/renovate/.pyenv"

RUN microdnf install -y \
        --setopt=reposdir=${HERMETO_DIR}/rpm/x86_64/repos.d \
        --setopt=install_weak_deps=0 \
        subscription-manager-rhsm-certificates \
        git \
        openssl \
        python3.12 \
        python3.12-pip \
        python3-dnf \
        rust-toolset \
        maven \
        ruby \
        golang \
        skopeo \
        jq \
        xz \
        tar \
        zip unzip \
        java-21-openjdk-devel \
        which \
        libpq-devel \
        krb5-devel \
        crun && \
    microdnf clean all


# Install helmv3
RUN tar xvzf ${HERMETO_DIR}/generic/helm.tar.gz -C /tmp; mv /tmp/linux-amd64/helm /usr/bin/helm && rm -f /tmp/helmv3.tar.gz && rm -rf /tmp/linux-amd64

# Install yq
RUN cp ${HERMETO_DIR}/generic/yq_linux_amd64 /usr/bin/yq && chmod +x /usr/bin/yq

# Install nodejs 
RUN mkdir /opt/nodejs && tar xf ${HERMETO_DIR}/generic/node.tar.gz -C /opt/nodejs && \
    mv /opt/nodejs/node-*/* /opt/nodejs/ && rm -rf /opt/nodejs/node-* && \
    mv /opt/nodejs/bin/* /bin/ && \
    mv /opt/nodejs/include/* /include/ && \
    mv /opt/nodejs/lib/* /lib/ && \
    rm -fr /opt/nodejs/nodejs

# Install gradle
RUN mkdir /opt/gradle && unzip -d /opt/gradle ${HERMETO_DIR}/generic/gradle.zip && mv /opt/gradle/gradle-*/* /opt/gradle/ && rm -rf /opt/gradle/gradle-*/
RUN ln -s /opt/gradle/gradle/bin/gradle /usr/bin/gradle


# Install sbt
RUN mkdir /opt/sbt && tar xf ${HERMETO_DIR}/generic/sbt.tgz -C /opt/sbt && \
    ln -s /opt/sbt/sbt/bin/sbt /usr/bin/sbt

# Install uv (offline, standalone binary; avoids the Rust/uv_build sdist build)
RUN tar xf ${HERMETO_DIR}/generic/uv.tar.gz -C /tmp && \
    mv /tmp/uv-x86_64-unknown-linux-gnu/uv /tmp/uv-x86_64-unknown-linux-gnu/uvx /usr/bin/ && \
    rm -rf /tmp/uv-x86_64-unknown-linux-gnu && uv --version

# Install hatch (offline, standalone binary; avoids pulling uv/maturin via pip)
RUN mkdir -p /opt/hatch && \
    tar xf ${HERMETO_DIR}/generic/hatch.tar.gz -C /opt/hatch && \
    cp -r /opt/hatch/python/bin/* /usr/bin/ && \
    cp -r /opt/hatch/python/include/* /include/ && \
    cp -r /opt/hatch/python/lib/* /lib/ && \
    rm -rf /opt/hatch

# Install jsonnet-bundler (offline, from gomod prefetch)
COPY --chown=1001:0 tools/jsonnet-bundler /tmp/jsonnet-bundler
RUN \
    export GOBIN=/usr/local/bin && \
    cp -r ${HERMETO_DIR}/gomod/pkg/mod /tmp/gomodcache && \
    chmod -R u+w /tmp/gomodcache && \
    GOTOOLCHAIN=local GOFIPS140=off GOPROXY=off GOFLAGS=-mod=mod GOMODCACHE=/tmp/gomodcache \
    go -C /tmp/jsonnet-bundler install -trimpath --mod=readonly github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb && \
    rm -rf /tmp/jsonnet-bundler /tmp/gomodcache && \
    go clean -cache && \
    jb --version


# Add renovate user and switch to it
RUN useradd -lms /bin/bash -u 1001 -g 0 renovate
RUN mkdir -p /home/renovate/.cache /home/renovate/.local /home/renovate/.local/state/pdm /home/renovate/.local/share/pnpm/.tools/pnpm
RUN chown -R 1001:0 /home/renovate && chmod -R 2775 /home/renovate

WORKDIR /home/renovate
USER 1001

# Enable renovate user's bin dirs,
#   ~/.local/bin for Python executables
#   ~/node_modules/.bin for renovate
ENV PATH="/home/renovate/.local/bin:/home/renovate/node_modules/.bin:/home/renovate/go/bin:/home/renovate/.pyenv/bin:/home/renovate/.cargo/bin:/tmp/renovate/cache/others/go/bin:${PATH}"

# Install package managers (offline, from Hermeto npm prefetch)
COPY --chown=1001:0 tools/pnpm /home/renovate/tools/pnpm
COPY --chown=1001:0 tools/yarn /home/renovate/tools/yarn
COPY --chown=1001:0 tools/bun /home/renovate/tools/bun
RUN mkdir -p /home/renovate/.local/bin && \
    npm ci --offline --prefix /home/renovate/tools/pnpm && \
    npm ci --offline --prefix /home/renovate/tools/yarn && \
    npm ci --offline --prefix /home/renovate/tools/bun && \
    ln -s /home/renovate/tools/pnpm/node_modules/.bin/pnpm /home/renovate/.local/bin/pnpm && \
    ln -s /home/renovate/tools/pnpm/node_modules/.bin/pnpx /home/renovate/.local/bin/pnpx && \
    ln -s /home/renovate/tools/yarn/node_modules/.bin/yarn /home/renovate/.local/bin/yarn && \
    ln -s /home/renovate/tools/bun/node_modules/.bin/bun /home/renovate/.local/bin/bun && \
    npm cache clean --force

# Use virtualenv isolation to avoid dependency issues with other global packages
RUN pip3.12 install --user --no-index --find-links ${HERMETO_DIR}/pip pipx && pip3.12 cache purge
RUN PIP_NO_INDEX=1 PIP_FIND_LINKS=${HERMETO_DIR}/pip UV_OFFLINE=1 UV_NO_INDEX=1 UV_FIND_LINKS=${HERMETO_DIR}/pip \
      pipx install --python python3.12 poetry pdm pipenv hashin pip-tools && \
    PIP_NO_INDEX=1 PIP_FIND_LINKS=${HERMETO_DIR}/pip UV_OFFLINE=1 UV_NO_INDEX=1 UV_FIND_LINKS=${HERMETO_DIR}/pip pipx inject hashin certifi && \
    rm -fr ~/.cache/pipx && pip3.12 cache purge

# Install pyenv
RUN mkdir -p ~/.pyenv && \
    tar -xf ${HERMETO_DIR}/generic/pyenv.tar.gz -C ~/.pyenv --strip-components=1
RUN echo 'export PYENV_ROOT="$HOME/.pyenv"' >> ~/.profile && \
    echo 'command -v pyenv >/dev/null || export PATH="$PYENV_ROOT/bin:$PATH"' >> ~/.profile && \
    echo 'eval "$(pyenv init -)"' >> ~/.profile

# Install additional Python versions
COPY install-python.sh /home/renovate/install-python.sh

# Download prebuilt CPython
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.11
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.13
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.14
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.15

# Ensure Python requests library uses system root certificates
# Particularly important for Python virtual environments
ENV REQUESTS_CA_BUNDLE=/etc/pki/tls/certs/ca-bundle.crt

# Set paths for openssl/urllib
ENV SSL_CERT_FILE=/etc/pki/tls/certs/ca-bundle.crt
ENV SSL_CERT_DIR=/etc/pki/tls/certs

# Update paths
ENV PATH="${PATH}:/home/renovate/python3.11/bin:/home/renovate/python3.13/bin:/home/renovate/python3.14/bin:/home/renovate/python3.15/bin"

WORKDIR /home/renovate/renovate

COPY --chown=1001:0 tools/renovate/ ./

# Prepare Renovate's source for a hermetic (offline) pnpm install. Under
# --network=none pnpm cannot verify/download its pacquet engine, so it uses its
# JS install engine, which runs the lockfile resolution-shape verifier
# (GHSA-hhhq-m9j2-4mxc). Settings must be written where pnpm reads them at
# startup (.npmrc / manifest), because it resolves/verifies before honoring late
# `--config` flags:
#   1. Stamp the build version (0.0.0-semantic-release -> ${RENOVATE_VERSION}).
#   2. Re-pin "packageManager" to the pnpm we prefetched (${PNPM_VERSION}).
#      Renovate pins pnpm@11.28.8; a mismatch makes pnpm self-download that exact
#      version from the hardcoded registry.npmjs.org at startup (onFail=download),
#      which is impossible offline. Matching the installed version is what
#      prevents the switch. (manage-package-manager-versions is not a recognized
#      key in this pnpm build - it is only forward-compat belt-and-suspenders.)
#   3. trust-lockfile=true -> skips the resolution-shape verifier. It otherwise
#      throws because Hermeto's inject rewrites every registry package's
#      resolution to a relative cache tarball (non-http -> flagged as a
#      "non-registry resolution"). This is pnpm's official opt-out for running
#      "against an already-verified lockfile" (its own help text).
RUN sed -i "s/0.0.0-semantic-release/${RENOVATE_VERSION}/g" package.json 
# Install project dependencies, build and install Renovate.
ENV npm_config_manage_package_manager_versions=false
ENV PNPM_CONFIG_TRUST_LOCKFILE=true
RUN cat .npmrc
RUN pnpm install \
    && pnpm build \
    && PNPM_HOME=/home/renovate/.local pnpm add -g . \
    && pnpm prune --prod --ignore-scripts \
    && pnpm store prune


# Install the konflux lockfile tools (offline, from prefetched source tarballs).
# rpm-lockfile-prototype uses --system-site-packages for the system python3-dnf.
RUN PIP_NO_INDEX=1 PIP_FIND_LINKS=${HERMETO_DIR}/pip UV_OFFLINE=1 UV_NO_INDEX=1 UV_FIND_LINKS=${HERMETO_DIR}/pip \
    pipx install --python python3.12 --system-site-packages ${HERMETO_DIR}/pip/rpm-lockfile-prototype-*.tar.gz && \
    rm -fr ~/.cache/pipx && pip3.12 cache purge

RUN PIP_NO_INDEX=1 PIP_FIND_LINKS=${HERMETO_DIR}/pip UV_OFFLINE=1 UV_NO_INDEX=1 UV_FIND_LINKS=${HERMETO_DIR}/pip \
    pipx install --python python3.12 ${HERMETO_DIR}/pip/refresh-rpm-lockfiles-*.tar.gz && \
    rm -fr ~/.cache/pipx && pip3.12 cache purge

RUN PIP_NO_INDEX=1 PIP_FIND_LINKS=${HERMETO_DIR}/pip UV_OFFLINE=1 UV_NO_INDEX=1 UV_FIND_LINKS=${HERMETO_DIR}/pip \
    pipx install --python python3.12 ${HERMETO_DIR}/pip/update-artifacts-lockfile-*.tar.gz && \
    rm -fr ~/.cache/pipx && pip3.12 cache purge

WORKDIR /workspace
