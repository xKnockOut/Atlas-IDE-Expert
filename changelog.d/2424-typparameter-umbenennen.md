### Neu

- Typparameter umbenennen: `T` in `TListe<T>` (samt Methodenköpfen und Rümpfen `TListe<T>.Add`) und `U` in `Suche<U>` (Kopf und Rumpf) lassen sich umbenennen; `<typeparam>` und `<typeparamref>` ziehen mit, ein gleichnamiger innerer Typparameter bleibt unberührt. Kommt der neue Name im Geltungsbereich schon vor, lehnt Atlas ab (#2424).
