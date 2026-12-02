### Geändert

- Base: Code Insight-Manager und Serversitzung heißen `Atlas.IDE.Base.Core.Session.*`, die Dienste für die Module `Atlas.IDE.Base.Core.Host` (Host-Rolle Core); Adapter, die Teile anderer Bereiche verbinden, liegen in `Atlas.IDE.Base.Shell.Adapters.*`, die Texte der IDE-Grundlagen in `Atlas.Plugin.Localization.FoundationTexts`. Probleme und Code-Metriken der Sitzung legt die Kompositionswurzel an, Änderungen des Servers und Debugwerte holt der Manager über die Registry (#3093).
