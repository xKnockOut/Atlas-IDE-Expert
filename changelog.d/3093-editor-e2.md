### Geändert

- Plugin: Hover-Tooltip, Parameter-Hint und Inlay-Hints liegen im Modul Atlas.IDE.Editor unter `Source/Hover`, `Source/Signature` und `Source/InlayHints` in der Rollenstruktur (`Atlas.IDE.Editor.<Feature>.<Rolle>.<Sache>`). Fenster und Editor-Anbindung (`Hosting`) kennen die Logik nur über Verträge (`IAtlasHoverRules`, `IAtlasSignatureRules`, `IAtlasInlayRules`); die Komposition des Moduls legt die Umsetzungen (`Providers.Rules`) und die Features an. Die Hover-Texte stehen in `Atlas.IDE.Editor.Hover.Hosting.Texts` (#3093).
