ARG NODE_VERSION=20
FROM node:${NODE_VERSION}-alpine

ENV TZ=America/Lima \
    NODE_ENV=production

WORKDIR /app

COPY package*.json ./
RUN npm install --omit=dev

COPY . .

RUN mkdir -p /app/logs

EXPOSE 39600

HEALTHCHECK --interval=15s --timeout=5s --retries=10 --start-period=10s \
  CMD wget -q -O /dev/null http://127.0.0.1:39600/health || exit 1

CMD ["node", "src/server.js"]
