/// <summary>Vertrag zwischen Modulen: Testprojekt ausführen, einzelnen Test debuggen oder finden.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#1455, Modulregel 6): Das Modul Tests stellt
/// über seinen Scope eine IAtlasTestsSource bereit (Testprojekt ausführen,
/// einzelnen Test debuggen oder finden, #69, #585); die Willkommensseite
/// (Karte Tests #763, Schnellaktionen #764) fragt sie über die Registry und
/// kommt ohne das Modul aus. Tests ausführen geht über IAtlasTestRunner von
/// Base, weil auch Base (Auswirkungsanalyse #1120) Tests startet. Wer das
/// Ergebnis eines Laufs wissen will, stellt einen IAtlasTestsListener bereit;
/// den ganzen Lauf schreibt das Modul in die Projekt-Zusammenfassung (Base).
/// Erwartet und erhalten eines Fehlschlags (#1779) vergleicht das Modul
/// (IAtlasTestValues): Befund-Hover (Base) und Kachel „Testergebnisse“ der
/// Willkommensseite fragen, ob es zu einem Test Werte gibt, und zeigen dann
/// „Vergleichen“. Ohne Modul fehlt der Eintrag.
/// Testliste (#2644, #2053): IAtlasTestCatalog nennt den letzten Stand benannter Tests, lässt Tests wählen und
/// führt zu ihnen. Das Fenster „Atlas-Issue“ verknüpft damit Punkte einer Checkliste, die Prüfung beim Beenden
/// eines Issues liest die Ergebnisse. Ohne Modul fehlen Marken und Menü.
/// Nur Interfaces, kein Code. Liegt in Base (Source/Foundation, #1456).</remarks>
unit Atlas.IDE.Base.Foundation.Tests;

interface

type
  /// <summary>Testprojekte ausführen, einzelne Tests debuggen und finden. Alle Aufrufe im Hauptthread der IDE.
  /// </summary>
  IAtlasTestsSource = interface
    ['{51F6CD1A-74CF-4337-9589-5966736B0611}']
    /// <summary>Alle Tests des Testprojekts ATestProject (.dproj) bauen und ausführen; das Ergebnis meldet
    /// IAtlasTestsListener. False mit Grund.</summary>
    function RunProject(const ATestProject: string; out AReason: string): Boolean;
    /// <summary>Test AFullName aus AProject im Debugger starten (#585). False mit Grund ('' = nichts zu melden).
    /// </summary>
    function DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
    /// <summary>Datei und Zeile (ab 1) des Tests AFullName im Testprojekt AProject; False, wenn er nicht zu finden
    /// ist.</summary>
    function LocateByName(const AProject, AFullName: string; out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Läuft gerade ein Testlauf oder eine Debug-Sitzung eines Tests?</summary>
    function Busy: Boolean;
  end;

  /// <summary>Erwartet und erhalten eines fehlgeschlagenen Tests vergleichen (#1779, tests.compare). Aufrufe im
  /// Hauptthread der IDE.</summary>
  IAtlasTestValues = interface
    ['{44E95396-83E2-4D63-B2AA-68E3F5E31689}']
    /// <summary>Hat der Test an ALine (0-basiert) der Testunit im oberen Editor einen Fehlschlag mit erwartetem und
    /// erhaltenem Wert? False auch mit tests.compare aus.</summary>
    function HasValuesAt(ALine: Integer): Boolean;
    /// <summary>Fenster „Erwartet und erhalten“ für den Test an ALine im oberen Editor; ohne Werte nichts.</summary>
    procedure CompareAt(ALine: Integer);
    /// <summary>Wie HasValuesAt für den Test AFullName (Unit.Fixture.Methode[.Fall]).</summary>
    function HasValues(const AFullName: string): Boolean;
    /// <summary>Wie CompareAt für den Test AFullName.</summary>
    procedure Compare(const AFullName: string);
  end;

{$SCOPEDENUMS ON}
  /// <summary>Letzter Stand eines benannten Tests: in keinem bekannten Lauf (oder übersprungen), bestanden,
  /// fehlgeschlagen (auch mit Ausnahme abgebrochen).</summary>
  TAtlasNamedTestState = (NotRun, Passed, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Tests der Projektgruppe nach ihrem vollen Namen (Unit.Fixture.Methode): letzter Stand, Auswahl, Sprung
  /// und Lauf (#2644). Aufrufe im Hauptthread der IDE.</summary>
  IAtlasTestCatalog = interface
    ['{A8E34171-73FE-4E93-9FCE-9D27CE4CAB21}']
    /// <summary>Letzter Stand der Tests ANames, je Name ein Eintrag in derselben Reihenfolge. Mehrere Fälle einer
    /// Methode zählen zusammen: Einer rot macht sie rot. Liest nur bekannte Ergebnisse, startet nichts.</summary>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <summary>War der Test im letzten beendeten Lauf dieser Sitzung dabei? Je Name ein Eintrag in derselben
    /// Reihenfolge; übersprungene Tests zählen nicht.</summary>
    function RanLast(const ANames: TArray<string>): TArray<Boolean>;
    /// <summary>Stammt der Stand aus StatesOf aus einem Testprogramm mit dem Code von ASinceUtc (UTC) oder später
    /// (#2053)? Je Name ein Eintrag in derselben Reihenfolge; ohne Ergebnis nein.</summary>
    function BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
    /// <summary>Testmethoden zu ANames (#2053): Ein Name ohne Methode (Unit.Fixture) steht für alle Methoden der
    /// Fixture in den offenen Testprojekten, jeder andere für sich, auch ein unbekannter. Tests mit [Ignore] fallen
    /// weg: Sie laufen nie.</summary>
    function MethodsOf(const ANames: TArray<string>): TArray<string>;
    /// <summary>Alle Testmethoden der offenen Testprojekte ohne die mit [Ignore] (#2053); leer ohne Testprojekt. Liest
    /// sofort: Beim ersten Mal steht die IDE bei großen Testprojekten spürbar. Wer warten kann, nimmt
    /// TryAllMethods.</summary>
    function AllMethods: TArray<string>;
    /// <summary>Wie AllMethods, ohne auf das Lesen zu warten: False (ANames leer), solange die Testunits im Hintergrund
    /// gelesen werden; dann nach etwa 100 ms wieder fragen. Fragt niemand mehr, hört das Lesen nach kurzer Zeit
    /// auf.</summary>
    function TryAllMethods(out ANames: TArray<string>): Boolean;
    /// <summary>Voller Name des Tests an der Schreibmarke im oberen Editor; False ohne Testmethode dort.</summary>
    function AtCursor(out AFullName: string): Boolean;
    /// <summary>Tests der offenen Testprojekte zur Wahl zeigen, mit Suche und Mehrfachauswahl; ACaption nennt, wofür.
    /// ANames sind die vorgewählten und danach die gewählten Namen. False bei Abbruch oder ohne Testprojekt.
    /// </summary>
    function Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
    /// <summary>Zum Test AFullName im Editor springen; False, wenn er in keinem offenen Testprojekt steht.</summary>
    function GoToTest(const AFullName: string): Boolean;
    /// <summary>Test AFullName bauen und ausführen; das Ergebnis meldet IAtlasTestsListener. False mit Grund.
    /// </summary>
    function RunTest(const AFullName: string; out AReason: string): Boolean;
    /// <summary>Tests ANames (Namen für --run) bauen und ausführen (#2053), nil = alle; das Ergebnis meldet
    /// IAtlasTestsListener. AFileName ist eine Datei ihres Testprojekts, '' = der Benutzer wählt es, wenn mehrere offen
    /// sind. False mit Grund.</summary>
    function RunTests(const AFileName: string; const ANames: TArray<string>; out AReason: string): Boolean;
  end;

  /// <summary>Hört auf das Ende eines Testlaufs (Hauptthread).</summary>
  IAtlasTestsListener = interface
    ['{ACFE6EC5-F063-4C02-B238-275945ECAE58}']
    /// <summary>ATestProject: das Testprojekt (.dproj); APassed bestanden, AFailed fehlgeschlagen einschließlich
    /// Fehler (0 und 0, wenn nichts auszuwerten war).</summary>
    procedure TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
  end;

implementation

end.
