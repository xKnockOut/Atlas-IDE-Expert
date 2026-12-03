### Behoben

- Tools › Optionen öffnet ohne Hänger (#3502): Die IDE legt beim Öffnen die Seite jedes Atlas-Knotens an, und jeder Knoten unter „Module“ baute dabei die ganze Atlas-Seite. Mit Base und allen Modulen stand die IDE so über 5 s. Jetzt entsteht die Seite eines Knotens erst, wenn er zum ersten Mal gezeigt wird. Der Aufbau jeder Atlas-Optionsseite steht im Diagnosemodus als Funktion „Einstellungen“ mit der Aktion „Options page: <Knoten>“ in den Plugin-Zeiten.
