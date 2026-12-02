### Geändert

- Modul KI-Assistenten nach Host-Rollen und Features aufgeteilt (`Atlas.IDE.Assistants.Access.*`, `.Ai.*`, `.Instructions.*`, `.Shell.*`, `.Adapters.Module`) und aus `layerPackages` gestrichen; Dienste von Base reicht die Shell als Records hinein, die Teile treibt ein Takt der Shell statt eigener Zeitgeber, Texte stehen je Rolle in `*.Texts` (#3093).
