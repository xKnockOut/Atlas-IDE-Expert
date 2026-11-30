### Neu

- Unit aufteilen, Stufe 1 (#2154): Das MCP-Werkzeug `split_unit` schlägt für eine zu große Unit neue Units vor, aus Gruppen eng verbundener Deklarationen. Je neue Unit stehen Name, Zeilen, Mitglieder und die nötigen uses da, dazu Mitglieder, die sichtbarer werden müssten, und Hinweise; Zyklen im interface entstehen nicht, viel Gebrauchtes landet in `<Unit>.Internals`. Die Grenze kommt aus `unitLength` der Metriken oder aus `maxLines`. Der Vorschlag ändert nichts, die Schritte gehen über `refactor`.
