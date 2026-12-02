### Geändert

- Modul Editor nach Rollen (#2929, #3093): Die Units des Moduls `Atlas.IDE.Editor` heißen nach Host-Rolle bzw. Feature (`Shell.Composition.*`, `Shell.Commands.*`, `Adapters.*`, `<Feature>.<Rolle>.*`); das Package steht nicht mehr in `layerPackages`. Die Features bekommen Sitzung, Meldungsansicht und die Dienste von Base über die Shell; ihre Befehle setzt die Shell. Für Anwender ändert sich nichts.
