/// <summary>Vertrag zwischen Modulen: lesende Prüfpunkte für den Selbsttest.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#3638, Modulregel 6): lesende Prüfpunkte für den Selbsttest. Ein Modul meldet über
/// seinen IAtlasModuleScope (Provide) eine IAtlasSelfTestSource an, die seine Prüfpunkte nennt, etwa Editor
/// completion.items, hover.text, signature.text, Bookmarks bookmarks.count, Problems problems.forFile. Das Modul
/// Atlas.IDE.SelfTest (nur im Testprofil installiert) fragt sie über die Registry und liest damit, was Atlas in der
/// laufenden IDE anzeigt; ohne das Modul kostet die Anmeldung einen Eintrag in der Registry und sonst nichts.
/// Ein Prüfpunkt liefert einen Wert als Text oder Liste, darf nichts verändern und keine Last erzeugen. Er
/// meldet „noch nicht bereit“ (Ready = False), statt zu raten: Der Selbsttest wartet auf Bedingungen, nie auf feste
/// Pausen. Beim Abmelden eines Moduls fällt seine Quelle aus der Registry weg (Regeln 2 und 3).
/// Nur Interfaces, Records und Methodenreferenzen, kein Code. Liegt in Base (Source/Foundation).</remarks>
unit Atlas.IDE.Base.Foundation.SelfTest;

interface

type
  /// <summary>Wert eines Prüfpunkts. Ready = False: Der Wert gilt noch nicht (nichts angezeigt, Antwort
  /// unterwegs); Text und Items sind dann leer. IsList wählt, welches der beiden Felder gilt; eine Liste ohne
  /// Einträge ist ein bereiter, leerer Wert.</summary>
  TAtlasSelfTestValue = record
    Ready: Boolean;
    IsList: Boolean;
    Text: string;
    Items: TArray<string>;
  end;

  /// <summary>Liest einen Prüfpunkt. AArgument: z. B. die Datei bei problems.forFile; '' ohne Argument. Läuft im
  /// Hauptthread der IDE.</summary>
  TAtlasSelfTestReader = reference to function(const AArgument: string): TAtlasSelfTestValue;

  /// <summary>Meldet den neuen Wert eines Prüfpunkts, den eine Ansicht zeigt (Editor: Liste, Hover, Hint): Die Ansicht
  /// ruft es beim Zeigen, Ändern und Schließen; Ready = False nimmt den Wert zurück („nichts angezeigt“). Nur im
  /// Hauptthread; der Wert gehört dem Modul, das den Prüfpunkt anbietet.</summary>
  TAtlasSelfTestPublish = reference to procedure(const AValue: TAtlasSelfTestValue);

  /// <summary>Ein Prüfpunkt mit Kennung („bereich.name“, klein geschrieben, eindeutig über alle Module), kurzer
  /// Beschreibung in der Sprache der Oberfläche (für Fenster und Doku) und der Lesefunktion.</summary>
  TAtlasSelfTestProbe = record
    Id: string;
    Caption: string;
    Read: TAtlasSelfTestReader;
  end;

  /// <summary>Prüfpunkte eines Moduls, die der Selbsttest lesen darf. Das Modul stellt sie über
  /// IAtlasModuleScope.Provide bereit.</summary>
  IAtlasSelfTestSource = interface
    ['{4A1EBA6E-B918-4EB3-9F2E-788CACDC345F}']
    /// <summary>Alle Prüfpunkte des Moduls; darf bei jedem Aufruf neu gebildet werden.</summary>
    function Probes: TArray<TAtlasSelfTestProbe>;
  end;

implementation

end.
