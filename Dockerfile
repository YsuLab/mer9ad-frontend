# syntax=docker/dockerfile:1

# ── Stage 1: build the static SPA ─────────────────────────────────────────────
FROM node:22-alpine AS build
WORKDIR /app

# Install deps against the lockfile for reproducible builds.
COPY package.json package-lock.json ./
RUN npm ci

# Build. VITE_API_BASE is left empty on purpose: the app then calls relative
# /api/... paths, which nginx proxies server-side to the backend (see below).
# This keeps the browser same-origin, so the backend's CORS rules never apply.
COPY . .
ENV VITE_API_BASE=""
RUN npm run build

# ── Stage 2: serve with nginx + /api reverse proxy ───────────────────────────
FROM nginx:1.27-alpine AS runtime

# The backend the /api proxy forwards to. Override at run time, e.g.
#   docker run -e BACKEND_URL=http://my-backend:8080 ...
# Default targets the host machine (works with Docker Desktop / --add-host).
ENV BACKEND_URL=http://host.docker.internal:8080

COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.conf.template /etc/nginx/templates/default.conf.template

# nginx:alpine's entrypoint runs envsubst over /etc/nginx/templates/*.template
# into /etc/nginx/conf.d at startup, so $BACKEND_URL is injected live.
EXPOSE 80
