# Paperclip on Railway — one-click deployment (v2)
# Clones and builds the latest Paperclip from GitHub.

# syntax=docker/dockerfile:1.20
FROM node:24-trixie-slim AS build
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl git python3 build-essential pkg-config libssl-dev \
  && rm -rf /var/lib/apt/lists/* \
  && corepack enable

# Rust toolchain: the server build compiles the Paperclip runner (cargo).
# rust-toolchain.toml in the repo selects the exact compiler version.
ENV RUSTUP_HOME=/usr/local/rustup CARGO_HOME=/usr/local/cargo PATH=/usr/local/cargo/bin:$PATH
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none

ARG PAPERCLIP_VERSION=master
WORKDIR /app
RUN git clone --depth 1 --branch ${PAPERCLIP_VERSION} https://github.com/paperclipai/paperclip.git .
RUN pnpm install --frozen-lockfile
RUN pnpm --filter @paperclipai/ui build \
  && pnpm --filter @paperclipai/plugin-sdk build \
  && pnpm --filter @paperclipai/server build \
  && test -f server/dist/index.js

FROM node:24-trixie-slim AS production
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates gosu openssh-client jq git \
  && rm -rf /var/lib/apt/lists/* \
  && corepack enable \
  && mkdir -p /paperclip \
  && chown node:node /paperclip

WORKDIR /app
COPY --chown=node:node --from=build /app /app
COPY entrypoint.sh /usr/local/bin/railway-entrypoint.sh
COPY bootstrap.mjs /app/bootstrap.mjs
RUN chmod +x /usr/local/bin/railway-entrypoint.sh

ENV NODE_ENV=production \
  HOME=/paperclip \
  HOST=0.0.0.0 \
  PORT=3100 \
  SERVE_UI=true \
  PAPERCLIP_HOME=/paperclip \
  PAPERCLIP_INSTANCE_ID=default \
  PAPERCLIP_DEPLOYMENT_MODE=authenticated \
  PAPERCLIP_DEPLOYMENT_EXPOSURE=private

EXPOSE 3100

CMD ["/usr/local/bin/railway-entrypoint.sh"]
