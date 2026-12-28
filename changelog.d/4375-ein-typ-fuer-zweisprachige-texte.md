### Geändert
- Ein Typ für zweisprachige Texte (#4375): `TBilingualText` in `Atlas.Text.Bilingual` hält den deutschen und den englischen Text und prüft beide auf Lücken und abweichende Platzhalter. Server (`TAtlasText`), Plugin (`TAtlasUiText`) und `Atlas.Text` verwenden ihn; vier lokale Nachbauten und 67 gleich gebaute Funktionen `UiText` entfallen. Die Texte selbst sind unverändert.
