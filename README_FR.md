# Centreon Stream Connectors

Les stream connectors Centreon sont des scripts Lua qui envoient les données de supervision de Centreon vers vos outils préférés.

_English version: [README.md](README.md)_

## Stream connectors

Chaque connecteur est livré dans un paquet `centreon-stream-connector-<nom>` et installé dans `/usr/share/centreon-broker/lua`.

### Scripts maintenus par Centreon

| Logiciel        | Connecteurs                                                              | Documentation                                                                                                                                                                                                                            |
| --------------- | ------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| BSM             | [Stream connector BSM](centreon-certified/bsm)                           | [Documentation](https://docs.centreon.com/current/en/integrations/event-management/sc-hp-bsm.html)                                                                                                                                       |
| Canopsis        | [Stream connector Canopsis](centreon-certified/canopsis)                 | -                                                                                                                                                                                                                                        |
| ClickHouse      | [Stream connector ClickHouse](centreon-certified/clickhouse)             | -                                                                                                                                                                                                                                        |
| Datadog         | [Stream connectors Datadog](centreon-certified/datadog)                  | -                                                                                                                                                                                                                                        |
| ElasticSearch   | [Stream connectors ElasticSearch](centreon-certified/elasticsearch)      | [Documentation événements](https://docs.centreon.com/current/en/integrations/data-analytics/sc-elastic-events.html), [Documentation métriques](https://docs.centreon.com/current/en/integrations/data-analytics/sc-elastic-metrics.html) |
| Google BigQuery | [Stream connector BigQuery](centreon-certified/google)                   | -                                                                                                                                                                                                                                        |
| Graphite        | [Stream connector Graphite](centreon-certified/graphite)                 | -                                                                                                                                                                                                                                        |
| InfluxDB        | [Stream connectors InfluxDB](centreon-certified/influxdb)                | -                                                                                                                                                                                                                                        |
| Kafka           | [Stream connector Kafka](centreon-certified/kafka)                       | [Documentation](https://docs.centreon.com/docs/integrations/data-analytics/sc-kafka-events/)                                                                                                                                             |
| Keep            | [Stream connector Keep](centreon-certified/keep)                         | -                                                                                                                                                                                                                                        |
| Logstash        | [Stream connector Logstash](centreon-certified/logstash)                 | -                                                                                                                                                                                                                                        |
| NDO             | [Stream connector NDO](centreon-certified/ndo)                           | [Documentation](https://docs.centreon.com/current/en/integrations/stream-connectors/ndo.html)                                                                                                                                            |
| OMI             | [Stream connectors OMI](centreon-certified/omi)                          | [Documentation](https://docs.centreon.com/current/en/integrations/event-management/sc-hp-omi.html)                                                                                                                                       |
| Opsgenie        | [Stream connectors Opsgenie](centreon-certified/opsgenie)                | [Documentation](https://docs.centreon.com/current/en/integrations/event-management/sc-opsgenie.html)                                                                                                                                     |
| PagerDuty       | [Stream connectors PagerDuty](centreon-certified/pagerduty)              | [Documentation](https://docs.centreon.com/current/en/integrations/event-management/sc-pagerduty-events.html)                                                                                                                             |
| Prometheus      | [Stream connector Prometheus Pushgateway](centreon-certified/prometheus) | -                                                                                                                                                                                                                                        |
| ServiceNow      | [Stream connectors ServiceNow](centreon-certified/servicenow)            | [Documentation](https://docs.centreon.com/current/en/integrations/event-management/sc-service-now-events.html)                                                                                                                           |
| Signl4          | [Stream connector Signl4](centreon-certified/signl4)                     | [Documentation événements](https://docs.centreon.com/current/en/integrations/event-management/sc-signl4-events.html)                                                                                                                     |
| Splunk          | [Stream connectors Splunk](centreon-certified/splunk)                    | [Documentation événements](https://docs.centreon.com/current/en/integrations/data-analytics/sc-splunk-events.html), [Documentation métriques](https://docs.centreon.com/current/en/integrations/data-analytics/sc-splunk-metrics.html)   |
| Warp10          | [Stream connector Warp10](centreon-certified/warp10)                     | [Documentation](https://docs.centreon.com/current/en/integrations/data-analytics/sc-warp10.html)                                                                                                                                         |

### Scripts maintenus par la communauté

| Logiciel      | Connecteurs                                                       | Documentation                                         | Contributeurs                                             | Organisations                           |
| ------------- | ----------------------------------------------------------------- | ----------------------------------------------------- | --------------------------------------------------------- | --------------------------------------- |
| Canopsis      | [Stream connector Canopsis](community-powered/canopsis)           | [Documentation](community-powered/canopsis/README.md) | [ppremont-capensis](https://github.com/ppremont-capensis) | [Capensis](https://www.capensis.fr/en/) |
| OpenTelemetry | [Stream connector OpenTelemetry](community-powered/opentelemetry) | -                                                     | -                                                         | -                                       |

## Bibliothèque des stream connectors

Les connecteurs `apiv2` s'appuient sur la bibliothèque Lua `centreon-stream-connectors-lib` (paramètres, filtrage des événements, macros, files d'attente, logs, etc.). Son code source se trouve dans [modules/centreon-stream-connectors-lib](modules/centreon-stream-connectors-lib) et sa documentation (en anglais) dans [modules/docs](modules/docs/README.md).

Les dépendances Lua packagées par ce dépôt (`lua-base64`, `lua-cffi`, `lua-lsqlite3`, `lua-openssl`, `lua-sql-mysql`, `lua-tz`) se trouvent dans [dependencies](dependencies).

## Packaging

Les paquets sont construits avec [nFPM](https://nfpm.goreleaser.com/) pour les distributions RPM et DEB supportées :

- [packaging/connectors-lib](packaging/connectors-lib) : le paquet `centreon-stream-connectors-lib` ;
- [packaging/connectors](packaging/connectors) : un template commun, `centreon-stream-connectors.yaml`, et un manifeste JSON par connecteur (`<nom>.json`) qui donne le résumé, la description et les dépendances système du paquet.

Pour packager un nouveau connecteur, ajoutez son dossier dans `centreon-certified/` et son manifeste `packaging/connectors/<nom>.json` :

```json
{
  "summary": "Centreon stream connector for Keep",
  "description": "Sends Centreon host and service status events and acknowledgements to Keep.",
  "depends": {
    "rpm": ["libcurl"],
    "deb": ["libcurl4"]
  }
}
```

## Tests

Une fois les paquets construits, la CI installe chaque paquet sur chaque distribution supportée, lance un test d'utilisation, puis le désinstalle. Les tests se trouvent dans [tests/packaging](tests/packaging) :

| Type de paquet   | Test                                                                                                                                                                      |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Dépendance Lua   | `tests/packaging/dependencies/<paquet>.lua`, lancé quand le nom du fichier correspond au nom du paquet                                                                    |
| Bibliothèque     | tous les scripts de `tests/packaging/library/`                                                                                                                            |
| Stream connector | chaque connecteur installé dans `/usr/share/centreon-broker/lua` est chargé avec `lua`, sauf les connecteurs `apiv1` et ceux qui ont besoin du broker à l'exécution (NDO) |

[tests/packaging/mocks.lua](tests/packaging/mocks.lua) simule les variables globales `broker`, `broker_log` et `broker_cache` que Centreon Broker fournit à l'exécution, pour que les scripts puissent tourner hors du broker.

## Contribuer

Pour nous aider à améliorer ce projet, consultez le fichier [CONTRIBUTE.md](CONTRIBUTE.md) (en anglais).
