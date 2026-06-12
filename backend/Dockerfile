FROM docker.io/node:20-alpine AS base
RUN apk add --no-cache python3 make g++ libc6-compat
WORKDIR /app

FROM base AS deps
COPY package.json package-lock.json* ./
COPY apps/backend/package.json apps/backend/package.json
RUN npm ci

FROM base AS build
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build --workspace=apps/backend

FROM base AS runner
ENV NODE_ENV=production
RUN addgroup -g 1001 -S medusa && adduser -S medusa -u 1001
COPY --from=build /app/apps/backend/.medusa/server ./
RUN npm install --no-audit --no-fund
RUN chown -R medusa:medusa /app
USER medusa
EXPOSE 9000
CMD ["npx", "medusa", "start"]
