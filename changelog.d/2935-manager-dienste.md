### Geändert

- Plugin: Der CodeInsight-Manager bietet den Editor-Funktionen Probleme an einer Stelle (`IAtlasProblemsAt`, `Atlas.IDE.Base.Foundation.Problems`) und den Sprung zur Definition (`IAtlasDefinitionJump`) über die Registry an und fragt den mitlaufenden Kopf über `IAtlasStickyHeader`. Quellen und Aktionen der Vervollständigung legt die Komposition der Editor-Features an, nicht mehr der Manager (#2935).
