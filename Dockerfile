# ---- Build image ----
FROM hmctsprod.azurecr.io/base/node:24-alpine AS build
COPY --chown=hmcts:hmcts . .

ARG GIT_COMMIT=unknown
ENV GIT_COMMIT=$GIT_COMMIT

RUN yarn install --immutable && yarn build:prod

# ---- Runtime image ----
FROM hmctsprod.azurecr.io/base/node:24-alpine AS runtime
COPY --chown=hmcts:hmcts package.json yarn.lock .yarnrc.yml tsconfig.json ./
COPY --chown=hmcts:hmcts .yarn/ ./.yarn/
RUN yarn workspaces focus --production && yarn cache clean

COPY --chown=hmcts:hmcts config/ ./config/
COPY --from=build --chown=hmcts:hmcts $WORKDIR/src/main ./src/main
COPY --from=build --chown=hmcts:hmcts $WORKDIR/version .
USER hmcts
EXPOSE 3100
