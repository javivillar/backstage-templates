# ${{ values.title }} frontend. Build from the root of the repository:  podman build -f frontend/Dockerfile .
# The base images are build args, as in services/Dockerfile: Docker Hardened Images in CI (dhi.io, or framework-spring
# of Harbor), the upstream ones below anywhere else. Check an image with frontend/deploy/test-image.sh.
ARG NODE_IMAGE=docker.io/library/node:24-alpine
ARG NGINX_IMAGE=docker.io/nginxinc/nginx-unprivileged:1.30-alpine

FROM ${NODE_IMAGE} AS build
WORKDIR /src
COPY vendor/refresquito-angular-3.3.1.tgz ./vendor/
COPY frontend/package.json frontend/package-lock.json ./frontend/
RUN cd frontend && npm ci
COPY frontend ./frontend
# the API types are generated from it (npm run gen:api, which 'npm run build' runs first)
COPY services/${{ values.entities }}/openapi.json ./services/${{ values.entities }}/openapi.json
RUN cd frontend && npm run build && rm dist/frontend/browser/config.json

FROM ${NGINX_IMAGE}
COPY frontend/deploy/nginx.conf frontend/deploy/start.sh /opt/web/
COPY --from=build /src/frontend/dist/frontend/browser /usr/share/nginx/html
USER 65532
EXPOSE 8080
ENTRYPOINT ["/bin/sh", "/opt/web/start.sh"]
CMD []
