FROM node:25-alpine@sha256:bdf2cca6fe3dabd014ea60163eca3f0f7015fbd5c7ee1b0e9ccb4ced6eb02ef4 AS dependencies

WORKDIR /app

COPY package.json package-lock.json ./

RUN npm ci --omit=dev \
    && npm cache clean --force


FROM node:25-alpine@sha256:bdf2cca6fe3dabd014ea60163eca3f0f7015fbd5c7ee1b0e9ccb4ced6eb02ef4 AS runtime

ENV NODE_ENV=production \
    PORT=3000

WORKDIR /app

ARG APP_VERSION=1.0.0

ENV APP_VERSION=${APP_VERSION}

COPY --from=dependencies --chown=root:root \
    /app/node_modules ./node_modules

COPY --chown=root:root package.json ./
COPY --chown=root:root src/ ./src/

RUN rm -rf /usr/local/lib/node_modules/npm \
           /usr/local/lib/node_modules/corepack \
           /opt/yarn-* \
    && rm -f /usr/local/bin/npm \
             /usr/local/bin/npx \
             /usr/local/bin/corepack \
             /usr/local/bin/yarn \
             /usr/local/bin/yarnpkg
      
USER 1000:1000

EXPOSE 3000

STOPSIGNAL SIGTERM

CMD ["node", "src/app.js"]