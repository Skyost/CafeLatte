FROM node:26-bookworm-slim AS build
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN npm install --global "$(node -p 'require("./package.json").packageManager')"
COPY carnet/package.json ./carnet/
COPY packages/pawnote/package.json ./packages/pawnote/
COPY packages/shared/package.json ./packages/shared/
COPY packages/web/package.json ./packages/web/
RUN pnpm --filter @cafe-latte/carnet... install --frozen-lockfile
COPY packages/pawnote ./packages/pawnote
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
# The server bundles the Pawnote fork. The GPL requires its sources and licence to ship with the image.
COPY --from=build /app/packages/pawnote/LICENSE.md /app/packages/pawnote/README.md /app/packages/pawnote/package.json ./packages/pawnote/
COPY --from=build /app/packages/pawnote/src ./packages/pawnote/src
RUN mkdir -p /app/data && chown node:node /app/data
USER node
EXPOSE 3000
CMD ["node", ".output/server/index.mjs"]
