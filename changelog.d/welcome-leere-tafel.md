### Behoben
- Willkommensseite: Die Atlas-Tafel blieb leer und „Atlas-Start“ meldete „Element 'TAtlasTrackerSprintView' hat kein übergeordnetes Fenster“. Die Sprint-Kachel maß ihre Breite über das Fenster, das sie ohne Parent noch nicht hat; jetzt misst sie ohne Fenster. Wirft die Kachel eines anderen Moduls, bleibt nur ihr Rahmen leer, die übrigen Bereiche stehen.
