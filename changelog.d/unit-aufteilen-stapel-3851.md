### Neu

- Unit aufteilen: Das MCP-Werkzeug `split_units` teilt alle Units über der Grenze nacheinander (größte zuerst, ohne `apply` nur der Plan, scheiternde Units bleiben unberührt) und berichtet je Unit (#3851).

### Behoben

- `refactor` bot über MCP „Unit aufteilen“ nie an, weil die Zielgröße aus der Längenmetrik fehlte (#3851).
