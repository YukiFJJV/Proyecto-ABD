FROM postgres:17
# La imagen oficial ya trae el repositorio PGDG; mongo_fdw viene empaquetado ahi.
RUN apt-get update \
 && apt-get install -y --no-install-recommends postgresql-17-mongo-fdw \
 && rm -rf /var/lib/apt/lists/*
