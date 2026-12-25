# ${{ values.title }} API. Build from the root of the repository:  podman build -f backend/Dockerfile .
# The base images are build args: Docker Hardened Images in CI (dhi.io, or framework-python of Harbor), the upstream one
# below anywhere else. Both of the same family: the virtualenv points to the python of the base, which is not in the
# same place in the two. The hardened final image has no shell. Check an image with backend/test-image.sh.
ARG BUILD_IMAGE=docker.io/library/python:3.15-alpine3.24
ARG RUNTIME_IMAGE=docker.io/library/python:3.15-alpine3.24

FROM ${BUILD_IMAGE} AS build
WORKDIR /src
RUN python -m venv /opt/venv
COPY vendor ./vendor
COPY backend/pyproject.toml backend/LICENSE ./backend/
COPY backend/src ./backend/src
# pip goes when it has finished: the service does not need it, and its vulnerabilities would be the ones of the image
RUN /opt/venv/bin/pip install --no-cache-dir --find-links vendor ./backend \
 && /opt/venv/bin/pip uninstall -q -y pip

FROM ${RUNTIME_IMAGE}
COPY --from=build /opt/venv /opt/venv
WORKDIR /app
COPY backend/alembic.ini ./
COPY backend/migrations ./migrations
# what the application brings to the platform (processes...): the stack takes it from this image
COPY platform ./platform
USER 10001
EXPOSE 8000
ENV PATH=/opt/venv/bin:/usr/local/bin:/usr/bin:/bin PYTHONDONTWRITEBYTECODE=1 RQ_APP_NAME=${{ values.name }}
# migrate, then serve: with one replica the migration needs no lock of its own
CMD ["python", "-m", "refresquito_fastapi.serve", "${{ values.name }}.main:app"]
