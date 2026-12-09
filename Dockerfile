FROM registry.access.redhat.com/ubi10-minimal@sha256:aebb7daff686a9f738ef94f0727a933de3280ecece334b0c235bbeffe8824332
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

# Support multiple Go versions
ENV GOTOOLCHAIN=auto

# Temporary fix for uv's cache dir permissions
ENV UV_NO_CACHE=true

# Using OpenSSL store allows for external modifications of the store. It is needed for the internal Red Hat cert.
ENV NODE_OPTIONS="--use-openssl-ca --max-old-space-size=2816"

ENV LANG=C.UTF-8

ARG HERMETO_DIR=/cachi2/output/deps
# PYENV_ROOT is also set in ~/.profile, but the file isn't always read
ENV PYENV_ROOT="/home/renovate/.pyenv"

RUN -- network=none microdnf update -y && \
    microdnf install -y \
        subscription-manager-rhsm-certificates \
        git \
        openssl \
        python3.12 \
        python3.12-pip \
        python3-dnf \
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
        gcc-c++ \
        maven \
        nodejs \
        nodejs24 \
        nodejs24-npm \
        nodejs24-devel \
        python3.14 \
        rust-toolset \
        crun && \
    microdnf clean all


# Install helmv3
RUN tar xvzf ${HERMETO_DIR}/generic/helm.tar.gz -C /tmp; mv /tmp/linux-amd64/helm /usr/bin/helm && rm -f /tmp/helmv3.tar.gz && rm -rf /tmp/linux-amd64

# Install yq
RUN cp ${HERMETO_DIR}/generic/yq_linux_amd64 /usr/bin/yq && chmod +x /usr/bin/yq

# Install crane
RUN cp ${HERMETO_DIR}/generic/go-containerregistry.tar.gz /tmp/go-containerregistry.tar.gz && tar xzf /tmp/go-containerregistry.tar.gz -C /usr/bin crane && rm -f /tmp/go-containerregistry.tar.gz

# Install gradle
RUN mkdir /opt/gradle && unzip -d /opt/gradle ${HERMETO_DIR}/generic/gradle.zip && mv /opt/gradle/gradle-*/* /opt/gradle/ && rm -rf /opt/gradle/gradle-*/
RUN ln -s /opt/gradle/gradle/bin/gradle /usr/bin/gradle

# Install sbt
RUN mkdir /opt/sbt && tar xf ${HERMETO_DIR}/generic/sbt.tgz -C /opt/sbt && \
    ln -s /opt/sbt/sbt/bin/sbt /usr/bin/sbt

COPY --chown=1001:0 hermeto.env /tmp/hermeto.env

# Install jsonnet-bundler
COPY tools/jsonnet-bundler/go.mod tools/jsonnet-bundler/go.sum /tmp/jsonnet-bundler/
RUN \
    export GOBIN=/usr/local/bin && \
    go -C /tmp/jsonnet-bundler install -trimpath --mod=readonly github.com/jsonnet-bundler/jsonnet-bundler/cmd/jb && \
    rm -rf /tmp/jsonnet-bundler && \
    jb --version
# Add renovate user and switch to it
RUN useradd -lms /bin/bash -u 1001 -g 0 renovate
RUN mkdir -p /home/renovate/.cache /home/renovate/.local /home/renovate/.local/state/pdm /home/renovate/.rustup/tmp /home/renovate/.local/share/pnpm/.tools/pnpm /home/renovate/.cargo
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
RUN  mkdir -p /home/renovate/.local/bin && \
    npm-24 ci --offline --prefix /home/renovate/tools/pnpm && \
    npm-24 ci --offline --prefix /home/renovate/tools/yarn && \
    npm-24 ci --offline --prefix /home/renovate/tools/bun && \
    ln -s /home/renovate/tools/pnpm/node_modules/.bin/pnpm /home/renovate/.local/bin/pnpm && \
    ln -s /home/renovate/tools/pnpm/node_modules/.bin/pnpx /home/renovate/.local/bin/pnpx && \
    ln -s /home/renovate/tools/yarn/node_modules/.bin/yarn /home/renovate/.local/bin/yarn && \
    ln -s /home/renovate/tools/bun/node_modules/.bin/bun /home/renovate/.local/bin/bun && \
    npm cache clean --force

# Use virtualenv isolation to avoid dependency issues with other global packages
RUN  pip3.12 install --user pipx && pip3.12 cache purge
RUN  pipx install --python python3.12 poetry pdm pipenv \
    hashin uv hatch pip-tools \ 
    && pipx inject hashin certifi\
    && rm -fr ~/.cache/pipx && pip3.12 cache purge
    
# Install pipeline-migration-tool offline from its vendored submodule source.
# Build and runtime dependencies are prefetched by Hermeto (tools/konflux-tools).
COPY --chown=1001:0 tools/pipeline-migration-tool /tmp/pipeline-migration-tool
# pipx uses uv as its backend; uv ignores PIP_* vars, so point it at the Hermeto
# prefetch with its own UV_* vars for offline build isolation + install.
RUN \
    export UV_OFFLINE=1 UV_FIND_LINKS="${HERMETO_DIR}/pip" UV_LINK_MODE=copy && \
    pipx install --python python3.12 /tmp/pipeline-migration-tool && \
    rm -rf /tmp/pipeline-migration-tool ~/.cache/pipx && pip3.12 cache purge

# Install pyenv
RUN mkdir -p ~/.pyenv && \
    tar -xf ${HERMETO_DIR}/generic/pyenv.tar.gz -C ~/.pyenv --strip-components=1
RUN echo 'export PYENV_ROOT="$HOME/.pyenv"' >> ~/.profile && \
    echo 'command -v pyenv >/dev/null || export PATH="$PYENV_ROOT/bin:$PATH"' >> ~/.profile && \
    echo 'eval "$(pyenv init -)"' >> ~/.profile

# Install additional Python versions
COPY install-python.sh /home/renovate/install-python.sh

# Download prebuilt CPython
# Download prebuilt CPython
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.11
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.13
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.14
RUN HERMETO_DIR=${HERMETO_DIR} ./install-python.sh 3.15

ENV PATH="${PATH}:/home/renovate/python3.11/bin:/home/renovate/python3.13/bin:/home/renovate/python3.14/bin:/home/renovate/python3.15/bin"
# Ensure Python requests library uses system root certificates
# Particularly important for Python virtual environments
ENV REQUESTS_CA_BUNDLE=/etc/pki/tls/certs/ca-bundle.crt

# Set paths for openssl/urllib
ENV SSL_CERT_FILE=/etc/pki/tls/certs/ca-bundle.crt
ENV SSL_CERT_DIR=/etc/pki/tls/certs

# Make sure renovate user has access to nodejs24 and npm24
RUN mkdir -p /home/renovate/.local/node && \
    ln -sf /usr/bin/node-24 /home/renovate/.local/bin/node && \
    ln -sf /usr/bin/npm-24 /home/renovate/.local/bin/npm

WORKDIR /home/renovate/renovate

COPY --chown=1001:0 tools/renovate ./

# Replace package.json version for this build
RUN sed -i "s/0.0.0-semantic-release/${RENOVATE_VERSION}/g" package.json
# Install project dependencies, build and install Renovate
RUN pnpm_config_pm_on_fail=ignore npm_config_manage_package_manager_versions=false pnpm install --offline \
    && pnpm build \
    && PNPM_HOME=/home/renovate/.local pnpm add -g . \
    && pnpm prune --prod --ignore-scripts \
    && pnpm store prune \
    && npm cache clean --force

# Install the remaining konflux-ci tools offline from their vendored submodule
# sources. Build and runtime dependencies are prefetched by Hermeto
# (tools/konflux-tools). rpm-lockfile-prototype uses --system-site-packages so it
# can import the system's python3-dnf package at runtime.
COPY --chown=1001:0 tools/rpm-lockfile-prototype /tmp/rpm-lockfile-prototype
RUN \
    export UV_OFFLINE=1 UV_FIND_LINKS="${HERMETO_DIR}/pip" UV_LINK_MODE=copy && \
    pipx install --python python3.12 --system-site-packages /tmp/rpm-lockfile-prototype && \
    rm -rf /tmp/rpm-lockfile-prototype ~/.cache/pipx && pip3.12 cache purge

COPY --chown=1001:0 tools/refresh-rpm-lockfiles /tmp/refresh-rpm-lockfiles
RUN \
    export UV_OFFLINE=1 UV_FIND_LINKS="${HERMETO_DIR}/pip" UV_LINK_MODE=copy && \
    pipx install --python python3.12 /tmp/refresh-rpm-lockfiles && \
    rm -rf /tmp/refresh-rpm-lockfiles ~/.cache/pipx && pip3.12 cache purge

COPY --chown=1001:0 tools/update-artifacts-lockfile /tmp/update-artifacts-lockfile
RUN \
    export UV_OFFLINE=1 UV_FIND_LINKS="${HERMETO_DIR}/pip" UV_LINK_MODE=copy && \
    pipx install --python python3.12 /tmp/update-artifacts-lockfile && \
    rm -rf /tmp/update-artifacts-lockfile ~/.cache/pipx && pip3.12 cache purge

WORKDIR /workspace
