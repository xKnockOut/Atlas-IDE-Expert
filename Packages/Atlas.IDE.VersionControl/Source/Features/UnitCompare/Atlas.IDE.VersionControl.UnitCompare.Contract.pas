/// <summary>Verträge des Fensters „Atlas-Vergleich“ (#2055): verglichene Units, ihre Einträge und die Zeilen beider
/// Seiten; ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Eine Unit steht mit beiden Ständen im Speicher. Was sich nach Klassen und Methoden geändert hat, rechnet der Server
/// (atlas.server.compareUnits mit "tree"); Baum, Zählung und Zeilenvergleich entstehen daraus im Plugin
/// (IAtlasUnitComparePlan). Woher die Stände kommen, sagt TAtlasCompareQuery; gelesen werden sie über die
/// Versionsverwaltung (IAtlasUnitCompareStands), Git und SVN gleich. Beim Branch hält der Ablauf nur die Texte der
/// gewählten Unit (Release); für eine andere liest er sie neu (WithTexts).</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Contract;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

type
{$SCOPEDENUMS ON}
  /// <summary>Was mit einem Eintrag geschehen ist. Renamed: unter anderem Namen fast gleich („umbenannt?“).</summary>
  TAtlasCompareState = (Same, Moved, Changed, Added, Removed, Renamed);
  /// <summary>Richtung, in die ein Eintrag gewandert ist.</summary>
  TAtlasCompareMove = (Stayed, Up, Down);
  /// <summary>Art eines Eintrags. Rest: was zu keinem anderen gehört (Kopf der Unit, lose Kommentare, Direktiven).
  /// </summary>
  TAtlasCompareKind = (UsedUnit, TypeDecl, Field, Routine, PropertyDecl, Value, Section, Rest);
  /// <summary>Gibt es die Unit in beiden Ständen, nur im neuen oder nur im alten?</summary>
  TAtlasCompareUnitKind = (Both, NewUnit, RemovedUnit);
  /// <summary>Wie weit der Vergleich einer Unit ist. ByLines: Ein Stand lässt sich nicht zerlegen, oder der Server
  /// fehlt; dann gilt der Zeilenvergleich. Unreadable: Ein Stand ließ sich nicht lesen.</summary>
  TAtlasCompareProgress = (Waiting, Ready, ByLines, Unreadable);
  /// <summary>Ob eine verglichene Unit ihre Texte noch hat. Released: freigegeben, sie lassen sich neu lesen.
  /// Outdated: neu gelesen, aber der neue Stand ist seit dem Vergleich ein anderer; Zeilen aus Entries passen nicht
  /// dazu. Lost: Sie ließen sich nicht noch einmal lesen.</summary>
  TAtlasCompareTexts = (Present, Released, Outdated, Lost);
  /// <summary>Warum es nur den Zeilenvergleich gibt.</summary>
  TAtlasCompareReason = (None, OldBroken, NewBroken, NoServer, NoAnswer, NotPascal);
  /// <summary>Welche Stände verglichen werden. LastCommit: eine Unit, Git HEAD bzw. SVN BASE gegen die Arbeitskopie.
  /// BranchPoint: alle geänderten Units des Branchs gegen den Abzweigpunkt. Commit: eine Unit vor und nach einem
  /// Commit. Texts: zwei Texte, die der Verlauf der IDE übergibt.</summary>
  TAtlasCompareSource = (LastCommit, BranchPoint, Commit, Texts);
  /// <summary>Art einer Zeile im Baum. Uses und Owner sind Überschriften; Owner trägt den Eintrag der Klasse, wenn es
  /// einen gibt.</summary>
  TAtlasCompareRowKind = (UnitRow, UsesRow, OwnerRow, EntryRow);
  /// <summary>Art einer Zeile im Zeilenvergleich. Gap: Hier fehlen Zeilen.</summary>
  TAtlasCompareLineKind = (Same, Removed, Added, Gap);
{$SCOPEDENUMS OFF}

  /// <summary>Zusammenhängende Zeilen eines Standes, ab 1.</summary>
  TAtlasCompareSpan = record
    First: Integer;
    Last: Integer;
  end;

  /// <summary>Teil einer Unit mit seinem Zustand: Deklaration und Rumpf einer Methode zählen als einer.</summary>
  TAtlasCompareEntry = record
    State: TAtlasCompareState;
    Move: TAtlasCompareMove;
    Kind: TAtlasCompareKind;
    /// <summary>Klasse, zu der er gehört; '' ohne. Eine Klasse selbst hat nur Owner, keinen Namen.</summary>
    Owner: string;
    /// <summary>Name, bei Routinen mit den Typen der Parameter.</summary>
    Name: string;
    /// <summary>Alter Name bei Renamed.</summary>
    OldName: string;
    /// <summary>Ort: interface, implementation oder Sichtbarkeit; '' ohne.</summary>
    Place: string;
    /// <summary>Ort im alten Stand, wenn er anders ist.</summary>
    OldPlace: string;
    /// <summary>Renamed: Stellen, an denen der neue Name den alten ersetzt; 0, wenn unbekannt.</summary>
    Places: Integer;
    /// <summary>Zeilen im alten Stand; leer bei Added.</summary>
    OldSpans: TArray<TAtlasCompareSpan>;
    /// <summary>Zeilen im neuen Stand; leer bei Removed.</summary>
    NewSpans: TArray<TAtlasCompareSpan>;
  end;

  /// <summary>Zahl der Einträge je Zustand.</summary>
  TAtlasCompareCounts = array[TAtlasCompareState] of Integer;

  /// <summary>Unit mit beiden Ständen und, sobald sie verglichen ist, ihren Einträgen.</summary>
  TAtlasCompareUnit = record
    /// <summary>Datei in der Arbeitskopie; bei RemovedUnit die frühere.</summary>
    FileName: string;
    /// <summary>Früherer Dateiname, wenn sie umbenannt wurde; sonst ''.</summary>
    OldFileName: string;
    Kind: TAtlasCompareUnitKind;
    Progress: TAtlasCompareProgress;
    Reason: TAtlasCompareReason;
    /// <summary>Ergebnis des Lesens; warum die Unit Unreadable ist.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Zeile des ersten Syntaxfehlers ab 1 bei OldBroken und NewBroken.</summary>
    BrokenLine: Integer;
    /// <summary>Beide Stände; leer, wenn Texts Released oder Lost ist.</summary>
    OldText: string;
    NewText: string;
    Texts: TAtlasCompareTexts;
    /// <summary>Ohne Texte: Kennung des verglichenen neuen Standes und die Zeile (0-basiert) seiner ersten Änderung.
    /// </summary>
    Fingerprint: Int64;
    FirstChange: Integer;
    /// <summary>Ohne Texte: Prüfsumme je Zeile des verglichenen neuen Standes; PlaceOf und PlaceIn finden damit die
    /// Zeilen der Einträge in einem späteren Text wieder.</summary>
    LineHashes: TArray<Integer>;
    Entries: TArray<TAtlasCompareEntry>;
    /// <summary>Neue und entfallene Zeilen bei ByLines.</summary>
    LinesAdded: Integer;
    LinesRemoved: Integer;
    /// <summary>Zahl der Einträge je Zustand.</summary>
    function Counts: TAtlasCompareCounts;
  end;

  /// <summary>Welche Stände verglichen werden sollen.</summary>
  TAtlasCompareQuery = record
    Source: TAtlasCompareSource;
    /// <summary>Unit; bei BranchPoint Projektdatei oder eine Datei der Arbeitskopie.</summary>
    FileName: string;
    /// <summary>Commit: seine Revision.</summary>
    Revision: string;
    /// <summary>Commit: Datei in dieser Revision wie in TAtlasVcsLogFile.RepositoryPath (vor einer Umbenennung, SVN im
    /// Branch hinter einem Merge); '' = wie FileName.</summary>
    RepositoryPath: string;
    /// <summary>Texts: Dateiname der alten Seite; der Verlauf der IDE zeigt auch Sicherungen
    /// (Kasse.pas.~2~).</summary>
    OldFileName: string;
    /// <summary>BranchPoint: Hauptbranch des Projekts; '' = main bzw. master.</summary>
    MainBranch: string;
    /// <summary>Texts: Bezeichnung und Text der alten Seite.</summary>
    OldLabel: string;
    OldText: string;
    /// <summary>Bezeichnung der neuen Seite bei Texts, kurze Revision bei Commit.</summary>
    NewLabel: string;
    /// <summary>Text der neuen Seite bei Texts; bei LastCommit der Text im Editor, '' liest die Datei.</summary>
    NewText: string;
  end;

  /// <summary>Gelesene Stände zu einer Anfrage.</summary>
  TAtlasCompareReading = record
    Outcome: TAtlasVcsOutcome;
    /// <summary>Git oder SVN; bestimmt die Bezeichnung der Stände.</summary>
    Kind: TAtlasVcsKind;
    /// <summary>Aktueller Branch; '' ohne.</summary>
    Branch: string;
    /// <summary>Kurze Revision des alten Standes; '' = letzter Commit.</summary>
    OldRevision: string;
    /// <summary>Alter Stand für ReadUnit.</summary>
    Stand: TAtlasVcsBaseStand;
    /// <summary>Units; bei BranchPoint noch ohne Texte (Waiting).</summary>
    Units: TArray<TAtlasCompareUnit>;
  end;

  /// <summary>Was der Baum zeigt.</summary>
  TAtlasCompareFilter = record
    /// <summary>Gleiche Einträge weglassen.</summary>
    OnlyChanges: Boolean;
    /// <summary>Nur verschobene Einträge weglassen.</summary>
    HideMoved: Boolean;
  end;

  /// <summary>Zeile im Baum.</summary>
  TAtlasCompareRow = record
    Kind: TAtlasCompareRowKind;
    /// <summary>Tiefe, 0 oben.</summary>
    Level: Integer;
    /// <summary>Index der Unit.</summary>
    UnitIndex: Integer;
    /// <summary>Index des Eintrags in der Unit; -1 bei einer Überschrift ohne eigenen Eintrag.</summary>
    Entry: Integer;
    /// <summary>Überschrift: Name der Klasse bzw. Ort der uses-Klausel.</summary>
    Heading: string;
    /// <summary>Einträge, deren Zeilen rechts stehen: der eigene, wenn er sich geändert hat, sonst die darunter. Leer
    /// bei einer Unit: ihr ganzer Text.</summary>
    Shown: TArray<Integer>;
  end;

  /// <summary>Zeile im Zeilenvergleich.</summary>
  TAtlasCompareLine = record
    Kind: TAtlasCompareLineKind;
    /// <summary>Nummer im alten Stand ab 1; 0 ohne.</summary>
    OldNumber: Integer;
    /// <summary>Nummer im neuen Stand ab 1; 0 ohne.</summary>
    NewNumber: Integer;
    Text: string;
  end;

  /// <summary>Zählung über alle Units.</summary>
  TAtlasCompareTotals = record
    States: TAtlasCompareCounts;
    NewUnits: Integer;
    RemovedUnits: Integer;
    /// <summary>Units, die noch nicht verglichen sind.</summary>
    Waiting: Integer;
    /// <summary>Neue und entfallene Zeilen der Units, die es in beiden Ständen gibt und die nur nach Zeilen
    /// verglichen werden.</summary>
    LinesAdded: Integer;
    LinesRemoved: Integer;
  end;

  /// <summary>Rechnung zum Vergleich; ohne VCL und Open Tools API.</summary>
  IAtlasUnitComparePlan = interface
    ['{7E1B0C52-64D9-4A38-9F17-C25A8D3E6B40}']
    /// <summary>Argumente von atlas.server.compareUnits zu beiden Ständen von AUnit.</summary>
    function Arguments(const AUnit: TAtlasCompareUnit): string;
    /// <summary>AUnit mit den Einträgen aus der Antwort AJson des Servers; ByLines, wenn es keine gibt.</summary>
    function Read(const AUnit: TAtlasCompareUnit; const AJson: string): TAtlasCompareUnit;
    /// <summary>AUnit, für die nur der Zeilenvergleich gilt.</summary>
    function ByLines(const AUnit: TAtlasCompareUnit; AReason: TAtlasCompareReason): TAtlasCompareUnit;
    /// <summary>Verglichene Unit AUnit ohne ihre Texte; WithTexts gibt sie ihr wieder.</summary>
    function Release(const AUnit: TAtlasCompareUnit): TAtlasCompareUnit;
    /// <summary>AUnit mit den Texten aus ARead, der neu gelesenen Unit. Outdated, wenn der neue Stand nicht mehr der
    /// verglichene ist; Zeilenenden und Leerzeilen am Schluss zählen nicht, weil sie im Editor andere sind als auf der
    /// Platte.</summary>
    function WithTexts(const AUnit, ARead: TAtlasCompareUnit): TAtlasCompareUnit;
    /// <summary>Zeilen des Baums von oben nach unten. ATree: Units als oberste Ebene (Branch); sonst steht nur die
    /// erste ohne eigene Zeile da.</summary>
    function Rows(const AUnits: TArray<TAtlasCompareUnit>; ATree: Boolean;
      const AFilter: TAtlasCompareFilter): TArray<TAtlasCompareRow>;
    /// <summary>Zählung über AUnits.</summary>
    function Totals(const AUnits: TArray<TAtlasCompareUnit>): TAtlasCompareTotals;
    /// <summary>Zeilenvergleich der Einträge AEntries von AUnit; leer oder Outdated: die ganze Unit, um Änderungen
    /// herum. Nichts ohne Texte.</summary>
    function Lines(const AUnit: TAtlasCompareUnit; const AEntries: TArray<Integer>): TArray<TAtlasCompareLine>;
    /// <summary>Zeile (0-basiert) im neuen Stand, an der der Editor aufgehen soll; -1, wenn es dort nichts gibt. Bei
    /// Outdated im neu gelesenen Text, wie die Zeilen aus Lines.</summary>
    function PlaceOf(const AUnit: TAtlasCompareUnit; const ARow: TAtlasCompareRow): Integer;
    /// <summary>Zeile (0-basiert) in AEditorText, die der Zeile ALine im neuen Stand von AUnit (bei Outdated im neu
    /// gelesenen) entspricht; ist sie seitdem geändert, der Anfang der Änderung. Ohne AEditorText ALine.</summary>
    function PlaceIn(const AUnit: TAtlasCompareUnit; const AEditorText: string; ALine: Integer): Integer;
    /// <summary>Datei eines Vergleichs zweier Fassungen ANew und AOld: die mit Pascal-Endung, zuerst die neue; sonst
    /// die neue bzw. alte ohne den Zusatz einer Sicherung (Kasse.pas.~2~).</summary>
    function FileNameOf(const ANew, AOld: string): string;
  end;

  /// <summary>Liest die Stände über die Versionsverwaltung. Nur im Hintergrund.</summary>
  IAtlasUnitCompareStands = interface
    ['{C4A96E1D-3B70-4F85-8D2E-51F7B09A6C38}']
    /// <summary>Stände zu AQuery; bei BranchPoint nur die Liste der Units.</summary>
    function Read(const AQuery: TAtlasCompareQuery): TAtlasCompareReading;
    /// <summary>AUnit mit beiden Texten: alt aus dem Stand AReading.Stand, neu AEditorText bzw. ohne ihn von der
    /// Platte. Fehlt eine Seite, die es laut AUnit.Kind gibt, Unreadable; Outcome nennt den Grund.</summary>
    function ReadUnit(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
      const AEditorText: string): TAtlasCompareUnit;
  end;

implementation

{ TAtlasCompareUnit }

function TAtlasCompareUnit.Counts: TAtlasCompareCounts;
var
  mEntry: TAtlasCompareEntry;
begin
  Result := Default(TAtlasCompareCounts);
  for mEntry in Entries do
  begin
    Inc(Result[mEntry.State]);
  end;
end;

end.
