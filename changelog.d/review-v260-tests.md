### Behoben
- Atlas-Tests mit dem üblichen NUnit-Bericht von DUnitX (`TDUnitXXMLNUnitFileLogger`), der keine Unit nennt: Atlas ordnet jeden Test jetzt über die Testunits des Testprojekts zu. Fehlschläge stehen jetzt als Problem am Methodenkopf, Verlauf und veraltete Ergebnisse gelten auch für sie, und ein Lauf einer Fixture löscht keine Ergebnisse gleichnamiger Tests anderer Fixtures mehr (vorher schon)
- „Fehlgeschlagene Tests erneut ausführen“ und „Zuletzt rote zuerst“ treffen mit diesem Bericht jetzt die roten Tests statt keinen (vorher schon)
- Fenster *Atlas-Tests*: Ein Test, der einmal hing und mit diesem Bericht danach ein Ergebnis hat, steht nicht mehr bis zum Neustart der IDE als hängend da (vorher schon)
- JUnit-Bericht von DUnitX (`TDUnitXXMLJUnitFileLogger`): Atlas liest die Unit aus dem Namen der `testsuite`, mit denselben Folgen wie beim NUnit-Bericht (vorher schon)
- Hängt das TearDown einer Fixture, bleibt sie im Fenster *Atlas-Tests* als hängend stehen und lässt sich mit „Rest ohne den hängenden Test“ auslassen; bisher verschwand die Marke sofort, weil ihre Tests schon ein Ergebnis hatten (vorher schon)
