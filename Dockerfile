# Bakes the plugin into a Kong Gateway image (same approach as part 6 of
# Kong's "Get started with custom plugin development" guide).
#
#   docker build -t kong-gateway-cafezinho:0.1.0 .
#   docker build --build-arg KONG_VERSION=3.16 -t kong-gateway-cafezinho:0.1.0 .

ARG KONG_VERSION=3.16
FROM kong/kong-gateway:${KONG_VERSION}

USER root
COPY ./kong/plugins/cafezinho /usr/local/share/lua/5.1/kong/plugins/cafezinho
ENV KONG_PLUGINS=bundled,cafezinho
USER kong
