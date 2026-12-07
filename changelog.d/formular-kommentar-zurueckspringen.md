### Behoben
- Korrekturen, die .dproj und .dpr zusammen ändern (etwa „Formular-Kommentar umbenennen (auch in .dproj)“): Der geänderte Kommentar sprang im Editor nach einem Augenblick zurück. Atlas lud nach dem Schreiben der .dproj das Projekt neu, und das las die .dpr wieder von der Platte. Jetzt schreibt Atlas zuerst die Projektdatei, lädt neu und ändert erst danach die .dpr im Editor.
