### Behoben
- Stückliste: Laufzeit-Packages stammen von der verwendeten Delphi-Version, wenn mehrere Fassungen bereitliegen, und eine beschädigte EXE oder DLL verhindert sie nicht mehr
- Stückliste: Kennungen sind immer eindeutig, auch bei Namen wie „Foo 2“ und bei Herstellern wie „Acme“ und „ACME“
- Stückliste: Umbenannte mitgelieferte Komponenten behalten ihre Abhängigkeiten; Packages und Ordner von IBX, REST und BDE werden zugeordnet
- Stückliste: Dieselbe Schwachstelle steht nur noch einmal darin, auch wenn erst eine spätere Meldung die gemeinsame Kennung nennt
- CycloneDX führt „LicenseRef-IndyBSD OR MPL-1.1“ als Lizenzausdruck; ungültige Zeichen in `DocumentRef-…` werden abgelehnt
- Der Bericht zur Stückliste kennzeichnet die Zeit der Map-Datei als UTC
