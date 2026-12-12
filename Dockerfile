FROM node:26-bookworm-slim AS build
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN npm install --global "$(node -p 'require("./package.json").packageManager')"
COPY carnet/package.json ./carnet/
COPY packages/shared/package.json ./packages/shared/
COPY packages/web/package.json ./packages/web/
COPY patches ./patches
RUN pnpm --filter @cafe-latte/carnet... install --frozen-lockfile
COPY packages/shared ./packages/shared
COPY packages/web ./packages/web
COPY carnet ./carnet
ARG CAFELATTE_PUBLIC_ORIGIN
ARG CAFELATTE_SITE_ORIGIN
RUN pnpm run build:carnet

FROM node:26-bookworm-slim
ENV NODE_ENV=production HOST=0.0.0.0 PORT=3000 CAFELATTE_SQLITE_PATH=/app/data/cafe-latte.sqlite
WORKDIR /app
COPY --from=build --chown=node:node /app/carnet/.output ./.output
RUN mkdir -p /app/data && chown node:node /app/data
USER node
EXPOSE 3000
CMD ["node", ".output/server/index.mjs"]
