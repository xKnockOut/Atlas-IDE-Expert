### Neu
- Prüfläufe auf mehreren Threads (#2952): Die neue Einstellung `checkThreads` (global, Standard 1, 0 = automatisch: Kerne minus 1, höchstens 64; Tools › Optionen › Atlas › Index) und der Parameter `--threads <N>` verteilen die Dateien eines Laufs auf Arbeitsthreads. Die Ausgabe bleibt von der Zahl unabhängig: Befunde, Metriken, Todos, Unterdrückungsstatistik und Baseline kommen in der Reihenfolge der Dateien, nur die Regeln je Datei rechnen parallel. Gemessen auf vier Kernen (Package `Atlas.IDE.Tests`): 72 s mit einem, 40 s mit vier Threads. Die Prüfseite im AtlasMonitor hat dafür die Auswahl „Threads“.
- Die Projektprüfung der IDE prüft mit `checkThreads` mehrere Dateien zugleich. Tippen, Pausen und Vordergrundprüfungen halten alle Threads an bzw. brechen deren Dateien ab; eine Datei, die während ihrer Prüfung neu eingestellt wird, wartet auf deren Ende. Die Zahl lässt sich auch während eines Laufs ändern.

### Geändert
- Die Projektprüfung hält den Unterbrechungsstand je Datei: Eine Unterbrechung (Tippen, Pause, erzwungener Neustart) betrifft jede Datei, die schon lief, auch wenn inzwischen eine andere begonnen hat.
