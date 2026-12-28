# System.JSON der vcl-compat (FPC)

Kopie von `packages/vcl-compat/src/system.json.pp` aus Free Pascal im Stand `FPC_COMMIT` von
`Tools/Linux/Build-AtlasServer.sh` (Lizenz: modifizierte LGPL von FPC, siehe COPYING.FPC im FPC-Quelltext).

Warum hier: Die Unit steht unter `{$mode objfpc}{$h+}`, dort ist `String` ein AnsiString. `GetValue<string>`,
`TryGetValue<string>` und `AsType<string>` gehen über `CreateTValue(S : String; …)` und wandeln jeden Text in die
Codepage des Systems: Zeichen außerhalb davon werden zu `?` oder umschrieben (`→` zu `->`). Unter Delphi und mit
`(… as TJSONString).Value` bleibt der Text erhalten. Betroffen waren alle Lesestellen mit `GetValue<string>` im
Linux-Server und unter FPC der Test `TCompletionDetailsTests.DescribesMethodWithXmlDoc`.

Eigene Korrekturen gegenüber FPC (bei einem neuen Stand prüfen, ob sie noch nötig sind): `CreateTValue` nimmt
`UnicodeString`; der Pfad in Fehlermeldungen des Parsers (`lPath`, `AddToPath`) ebenso. `CreateTValue` prüft den Bereich einer Ganzzahl als Int64 (der Vergleich
Int32 gegen QWord machte jede negative Zahl, z. B. den JSON-RPC-Fehlercode -32700, zum Bereichsfehler; Cardinal
hatte die Grenzen von Word), die Meldung nennt beide Grenzen mit %d. Ein Namensteil im Pfad endet auch vor `[`
(`result[0].name`; vorher war „result[0]“ ein Name und nichts wurde gefunden). `TJSONValue.AsTValue` liefert eine
Klasse nur, wenn der Wert zu ihr passt: `TryGetValue<TJSONObject>` auf einen Text ergab sonst True und einen Text
als `TJSONObject` (Zugriffsverletzung in `Atlas.Plugin.Documentation.Tests`); unter Delphi ergibt es False.

Build-AtlasServer.sh und Test-Fpc.sh übersetzen die Unit aus dem Quelltext statt der vorkompilierten.
