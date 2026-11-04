# Parte 5 - Ivan: Fluentd con el plugin de Elasticsearch
FROM fluent/fluentd:v1.20.1-debian-1.0

# Las gemas se instalan como root; después Fluentd vuelve a ejecutarse con su usuario
USER root
# La gema elasticsearch tiene que ser de la misma versión mayor que el servidor (8): la 9 no
# funciona con Elasticsearch 8. Por eso va primero y fijada
RUN ["gem", "install", "elasticsearch", "--no-document", "--version", "8.19.3"]
# --conservative: no instala otra elasticsearch si ya hay una que cumple lo que pide el plugin
RUN ["gem", "install", "fluent-plugin-elasticsearch", "--no-document", "--conservative", "--version", "5.4.3"]
COPY --chmod=644 fluent.conf /fluentd/etc/fluent.conf
USER fluent
