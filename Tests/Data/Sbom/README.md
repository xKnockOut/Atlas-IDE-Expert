# Schemas für die Tests der Stückliste (#3613)

Diese Dateien sind unveränderte Kopien der JSON-Schemas des CycloneDX-Projekts (Spezifikation 1.6,
<https://github.com/CycloneDX/specification>, Ordner `schema`). Sie stehen unter der Apache License 2.0 (siehe
`$comment` am Anfang jeder Datei) und werden nur von den Tests gelesen, nicht ausgeliefert.

| Datei | Inhalt |
|---|---|
| `bom-1.6.schema.json` | Schema einer CycloneDX-1.6-Stückliste |
| `spdx.schema.json` | Aufzählung der SPDX-Lizenzkennungen, auf die `bom-1.6` verweist |
| `jsf-0.82.schema.json` | JSON Signature Format, auf das `bom-1.6` für Signaturen verweist |

`Atlas.Common.Sbom.Format.Tests` prüft jede erzeugte CycloneDX-Stückliste mit `Atlas.Tests.JsonSchema` (ein kleiner
Prüfer für Draft 7) gegen diese Schemas. SPDX 3.0.1 wird dagegen nur auf Aufbau und Pflichtfelder geprüft: das
offizielle JSON-Schema (`spdx-json-schema.json` im Repository `spdx/spdx-3-model`) ließ sich beim Schreiben nicht
beziehen.
