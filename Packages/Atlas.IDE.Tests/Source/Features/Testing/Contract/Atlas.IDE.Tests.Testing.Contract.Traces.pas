/// <summary>Typen und Schnittstellen der Spurensuche, die Kern, Quellen, Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Typen und Schnittstellen der Spurensuche (#2625), die Kern, Quellen, Ablauf und Fenster teilen, ohne VCL und
/// Windows:
/// - Eintrag: eine Datei (Name, Größe, Änderungszeit als Stempel) oder ein Registry-Schlüssel (Prüfsumme seiner
///   Werte als Stempel). Der Stand ist die nach Pfad sortierte Liste der Einträge der überwachten Orte.
/// - Quellen: IAtlasTraceSource liest Einträge unter einer Wurzel (Ordner oder Registry-Pfad) und löscht einen neu
///   angelegten Eintrag wieder. Das Dateisystem (Atlas.IDE.Tests.Testing.Internals.Traces) und die Registry
///   (Atlas.IDE.Tests.Testing.Providers.TraceRegistry) sind zwei Quellen; Tests tauschen sie gegen eigene.
/// - Sammler: IAtlasTraceCollector nimmt die Einträge einer Quelle an, bricht bei der Obergrenze (Zahl, Zeit) ab und
///   sagt, welche Orte erlaubt sind und daher gar nicht erst gelesen werden.
/// - Sicht: TAtlasTraceView ist das fertige Ergebnis für das Fenster „Spuren der Tests“.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Traces;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Was ein Eintrag ist: eine Datei oder ein Registry-Schlüssel.</summary>
  TAtlasTraceKind = (Files, Registry);
  /// <summary>Was sich seit dem früheren Stand geändert hat.</summary>
  TAtlasTraceChangeKind = (Added, Changed, Removed);
{$SCOPEDENUMS OFF}

  /// <summary>Eintrag eines Standes.</summary>
  TAtlasTraceEntry = record
    Kind: TAtlasTraceKind;
    /// <summary>Pfad der Datei bzw. Schlüssel der Registry („HKCU\Software\Demo“), in der Schreibweise des Fundes.
    /// </summary>
    Path: string;
    /// <summary>Kennung des Standes: Datei „Größe|Zeit“, Schlüssel die Prüfsumme seiner Werte. Gleicher Stempel
    /// heißt unverändert.</summary>
    Stamp: string;
  end;

  /// <summary>Obergrenzen eines Standes: Zahl der Einträge und Zeit in Millisekunden.</summary>
  TAtlasTraceLimits = record
    MaxEntries: Integer;
    MaxMs: Integer;
  end;

  /// <summary>Stand der überwachten Orte.</summary>
  TAtlasTraceSnapshot = record
    /// <summary>Nach Pfad (ohne Groß- und Kleinschreibung) sortiert.</summary>
    Entries: TArray<TAtlasTraceEntry>;
    /// <summary>Die Obergrenze wurde erreicht; der Stand ist unvollständig.</summary>
    Truncated: Boolean;
  end;

  /// <summary>Eine Änderung zwischen zwei Ständen.</summary>
  TAtlasTraceChange = record
    Kind: TAtlasTraceChangeKind;
    /// <summary>Der neue Stand des Eintrags, bei Removed der frühere.</summary>
    Entry: TAtlasTraceEntry;
    /// <summary>Schritt der Spur: Index in die Schritte des Laufs (je Fixture einer); -1 = der Lauf als Ganzes.
    /// </summary>
    Step: Integer;
  end;

  /// <summary>Nimmt die Einträge einer Quelle an.</summary>
  IAtlasTraceCollector = interface
    ['{28D93D12-4983-4BE7-BC8D-F8C82160B52F}']
    /// <summary>Eintrag merken; False, wenn die Obergrenze erreicht ist (die Quelle hört auf).</summary>
    function Add(const AEntry: TAtlasTraceEntry): Boolean;
    /// <summary>Ist APath ein erlaubter Ort (er und alles darunter zählt nicht und wird nicht gelesen)?</summary>
    function Allowed(const APath: string): Boolean;
  end;

  /// <summary>Quelle von Einträgen: Dateien oder Registry.</summary>
  IAtlasTraceSource = interface
    ['{288BFD56-4EAD-49E0-9286-C10F4AAEC939}']
    /// <summary>Liest die Quelle ARoot (Ordner bzw. Registry-Pfad)?</summary>
    function Handles(const ARoot: string): Boolean;
    /// <summary>Einträge unter ARoot an ACollector geben, bis er False antwortet.</summary>
    procedure Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
    /// <summary>Den Eintrag löschen (Datei bzw. Schlüssel); False, wenn es nicht gelang.</summary>
    function Remove(const AEntry: TAtlasTraceEntry): Boolean;
  end;

  /// <summary>Wo gesucht wird und was erlaubt ist, schon mit aufgelösten Umgebungsvariablen.</summary>
  TAtlasTraceScope = record
    /// <summary>Überwachte Ordner und Registry-Pfade.</summary>
    Roots: TArray<string>;
    /// <summary>Erlaubte Orte (Muster mit * und ?); ein Ort schließt alles darunter ein.</summary>
    Allow: TArray<string>;
    Limits: TAtlasTraceLimits;
  end;

  /// <summary>Ein Schritt des Laufs: die Fixture, die allein gestartet wurde.</summary>
  TAtlasTraceStep = record
    /// <summary>„Unit.Fixture“.</summary>
    Caption: string;
    /// <summary>Datei der Fixture und Zeile ihrer Deklaration (-1 ohne), Sprungziel im Fenster.</summary>
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Zeile der Liste im Fenster „Spuren der Tests“.</summary>
  TAtlasTraceRow = record
    /// <summary>Fixture, der die Spur gehört, oder der Text für „Lauf“.</summary>
    Fixture: string;
    /// <summary>„+ HKCU\Software\Demo\Test1 (angelegt, nicht gelöscht)“.</summary>
    Text: string;
    /// <summary>Datei und Zeile der Fixture für „Zur Fixture“; '' beim Lauf.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Neu angelegt: „Spuren entfernen“ darf es löschen.</summary>
    Removable: Boolean;
  end;

  /// <summary>Inhalt des Fensters „Spuren der Tests“.</summary>
  TAtlasTraceView = record
    /// <summary>„Lauf je Fixture, 14 Fixtures“.</summary>
    Title: string;
    Rows: TArray<TAtlasTraceRow>;
    /// <summary>Hinweise unter der Liste: abgeschnittener Stand, nicht entfernte Einträge.</summary>
    Notes: TArray<string>;
  end;

  /// <summary>„Spuren entfernen“ im Fenster: fragt nach, löscht die neu angelegten Einträge und liefert die Sicht
  /// danach (unverändert, wenn der Benutzer verneint).</summary>
  TAtlasTraceRemoveFunc = reference to function: TAtlasTraceView;

  /// <summary>Texte der Liste in der Sprache der Oberfläche; die Platzhalter stehen bei den Feldern.</summary>
  TAtlasTraceTexts = record
    /// <summary>Bezeichnung des ganzen Laufs („Lauf“) in der Spalte der Fixture.</summary>
    Run: string;
    /// <summary>„+ %s (angelegt)“.</summary>
    AddedFile: string;
    /// <summary>„+ %s (angelegt, nicht gelöscht)“.</summary>
    AddedKey: string;
    /// <summary>„~ %s (geändert)“.</summary>
    Changed: string;
    /// <summary>„− %s (gelöscht)“.</summary>
    Removed: string;
    /// <summary>„Spuren der Tests (Lauf je Fixture, %d Fixtures)“.</summary>
    TitleSteps: string;
    /// <summary>„Spuren der Tests (ein Lauf)“.</summary>
    TitleRun: string;
    /// <summary>„Keine Spuren“.</summary>
    NoTraces: string;
    /// <summary>„Der Stand wurde bei %d Einträgen abgeschnitten: Spuren können fehlen.“</summary>
    NoteTruncated: string;
    /// <summary>„%d Einträge ließen sich nicht entfernen.“</summary>
    NoteNotRemoved: string;
  end;

implementation

end.
