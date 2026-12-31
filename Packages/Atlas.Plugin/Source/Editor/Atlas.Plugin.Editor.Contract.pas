/// <summary>Contract des Features Editor: Marken der Übersichtsleiste, Ersetzungen, Editorpuffer und
/// Planerumgebung.</summary>
/// <remarks>
/// Contract des Plugin-Features Editor (#1443): Marken der Übersichtsleiste (#1104),
/// Ersetzungen im Text und die Schnittstellen zum Editorpuffer (IAtlasEditSurface), zur
/// Umgebung des Planers von Arbeitsbereichsänderungen (IAtlasEditEnvironment) und zu eigenen
/// Lesezeichen eines Moduls (#1455) sowie die Blöcke der Änderungsmarken (#507, beiseitegelegt #898),
/// die Abschnitte einer Unit, die gezeichneten Elemente samt Ziel des Ausblendens (#628), der Umgang mit
/// nicht geöffneten Dateien und Codeausschnitte für Vorschauen (#2560). Die Root-Units des Features führen
/// die Typen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Editor.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.Types,
  Atlas.Plugin.Files.Contract;

type
  /// <summary>Sprungziele der Editorleiste.</summary>
  TAtlasSectionTarget = (InterfacePart, ImplementationPart, UsesClause, Initialization_);
  /// <summary>Abschnitt der Unit an einer Stelle (Editorleiste, Brotkrumen).</summary>
  TAtlasCodeSection = (None, InterfacePart, ImplementationPart, UsesClause, Initialization_, Finalization_);

  /// <summary>Art einer Marke; die Reihenfolge ist zugleich die Zeichenreihenfolge (spätere liegen oben).</summary>
  TAtlasOverviewMarkKind = (Cursor, Added, Modified, Deleted, Search, Bookmark, Breakpoint, Info, Warning, Error);

  TAtlasOverviewMark = record
    Kind: TAtlasOverviewMarkKind;
    Line: Integer;
    /// <summary>Zeilen ab Line (mindestens 1).</summary>
    Count: Integer;
    /// <summary>Beschreibung für die Vorschau (etwa die Meldung); '' ohne.</summary>
    Text: string;
    /// <summary>Marke der Art AKind ab Zeile ALine über ACount Zeilen, ohne Beschreibung.</summary>
    class function Create(AKind: TAtlasOverviewMarkKind; ALine, ACount: Integer): TAtlasOverviewMark; overload; static;
    /// <summary>Marke der Art AKind ab Zeile ALine über ACount Zeilen mit der Beschreibung AText.</summary>
    class function Create(AKind: TAtlasOverviewMarkKind; ALine, ACount: Integer;
      const AText: string): TAtlasOverviewMark; overload; static;
    /// <summary>Indizes der Marken von AKind in AMarks, nach Zeile sortiert (bei gleicher Zeile in Eingabefolge).
    /// </summary>
    class function IndexesOfKind(const AMarks: TArray<TAtlasOverviewMark>;
      AKind: TAtlasOverviewMarkKind): TArray<Integer>; static;
  end;

  TAtlasOverviewMarks = TArray<TAtlasOverviewMark>;

  /// <summary>Eigene Lesezeichen eines Moduls für die Übersichtsleiste (#1104, #1455): Das Modul stellt die Quelle
  /// über seinen Scope bereit; die Leiste fragt bei jedem Sammeln die Registry. Nur im Hauptthread.</summary>
  IAtlasOverviewBookmarks = interface
    ['{CF205299-AA82-4210-8294-D1E4064066BA}']
    /// <summary>Lesezeichen für AFileName; False: keine eigenen, die Leiste zeigt die der IDE.</summary>
    function Marks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
  end;

  /// <summary>Ersetzung im Text: ab Start (Zeichenversatz, 0-basiert) Count Zeichen durch Insert.</summary>
  TAtlasTextEdit = record
    Start: Integer;
    Count: Integer;
    Insert: string;
    /// <summary>Ersetzung ab AStart über ACount Zeichen durch AInsert.</summary>
    class function Create(AStart, ACount: Integer; const AInsert: string): TAtlasTextEdit; static;
  end;

  TAtlasTextEdits = TArray<TAtlasTextEdit>;

  /// <summary>Der Editorpuffer einer Ansicht, wie eine Bearbeitungssitzung ihn braucht.</summary>
  IAtlasEditSurface = interface
    ['{48874E87-1C11-4114-8B01-084EBC6F5C55}']
    /// <summary>Dateiname des Puffers.</summary>
    function FileName: string;
    /// <summary>Ist der Puffer schreibgeschützt?</summary>
    function IsReadOnly: Boolean;
    /// <summary>Ungespeicherte Änderungen?</summary>
    function IsModified: Boolean;
    /// <summary>Tabulatorweite des Puffers (für Anzeigespalten).</summary>
    function TabWidth: Integer;
    /// <summary>Ganzer Text des Puffers.</summary>
    function Text: string;
    /// <summary>Zeile ALine ohne Umbruch; '' außerhalb. Billiger als Text, etwa für einen Takt.</summary>
    function LineText(ALine: Integer): string;
    /// <summary>Gibt es eine Markierung?</summary>
    function HasSelection: Boolean;
    /// <summary>Cursorstelle: Zeile ALine und Zeichen ACharacter.</summary>
    procedure ReadCaret(out ALine, ACharacter: Integer);
    /// <summary>Cursor setzen, Markierung aufheben, den Cursor sichtbar machen und neu zeichnen.</summary>
    procedure WriteCaret(ALine, ACharacter: Integer);
    /// <summary>Markierung als Anker und Cursor; ohne Markierung steht der Anker am Cursor.</summary>
    procedure ReadSelection(out AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer);
    /// <summary>Markierung vom Anker zum Cursor setzen (ohne Markierung, wenn beide gleich sind) und den Cursor
    /// sichtbar machen; zeichnet nicht neu.</summary>
    procedure WriteSelection(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer);
    /// <summary>Zeile ALine in den sichtbaren Bereich holen, ohne den Cursor zu bewegen.</summary>
    procedure Reveal(ALine: Integer);
    /// <summary>Ansicht neu zeichnen.</summary>
    procedure Paint;
    /// <summary>AEdits (aufsteigend, ohne Überlappung) als einen Rückgängig-Schritt schreiben. Die Versätze
    /// beziehen sich auf ABase, den Text des Puffers vor dem Schreiben.</summary>
    procedure Write(const ABase: string; const AEdits: TAtlasTextEdits);
    /// <summary>Letzten Schritt des Puffers zurücknehmen; False, wenn es keinen gibt.</summary>
    function Undo: Boolean;
    /// <summary>Zurückgenommenen Schritt wiederholen; False, wenn es keinen gibt.</summary>
    function Redo: Boolean;
  end;

  /// <summary>Was der Planer über Dateien und Projekte wissen muss; in der IDE TAtlasIdeEditEnvironment.</summary>
  IAtlasEditEnvironment = interface
    ['{7A9F35E4-0FD4-4DD2-9F8D-1B75CDA6E1C1}']
    /// <summary>Datei auf der Platte oder offener Puffer.</summary>
    function Exists(const AFileName: string): Boolean;
    /// <summary>Ist AFileName ein Ordner?</summary>
    function IsDirectory(const AFileName: string): Boolean;
    /// <summary>Wie IAtlasUndoTarget.Read: Puffer, Designer oder Platte; False, wenn sie fehlt.</summary>
    function Read(const AFileName: string; out AContent: TAtlasTextFileContent): Boolean;
    /// <summary>Kodierung der Datei auf der Platte (Text leer); UTF-8 mit BOM, wenn sie fehlt.</summary>
    function DiskEncoding(const AFileName: string): TAtlasTextFileContent;
    /// <summary>Projektdatei des Projekts, das AFileName enthält; '' wenn keins.</summary>
    function ProjectOfFile(const AFileName: string): string;
    /// <summary>Aktives Projekt für eine neue Unit; '' wenn keins passt.</summary>
    function ProjectForNewFile(const AFileName: string): string;
    /// <summary>Ist die Projektdatei in der IDE geladen?</summary>
    function ProjectLoaded(const AProjectFile: string): Boolean;
  end;

  /// <summary>Art eines Blocks der Änderungsmarken (#507).</summary>
  TAtlasLineChangeKind = (Added, Modified, Deleted);

  /// <summary>Block der Änderungsmarken zwischen dem Stand im Repository und dem Puffer (#507).</summary>
  TAtlasLineChange = record
    Kind: TAtlasLineChangeKind;
    /// <summary>Erste Zeile im Puffer; bei Deleted die Zeile, vor der gelöscht wurde (am Ende = Zeilenzahl).</summary>
    Line: Integer;
    /// <summary>Zeilen im Puffer; bei Deleted 0.</summary>
    Count: Integer;
    /// <summary>Erste Zeile im Stand des Repositorys.</summary>
    OldLine: Integer;
    /// <summary>Alter Stand des Blocks; bei Added leer.</summary>
    OldLines: TArray<string>;
  end;

  TAtlasLineChangeList = TArray<TAtlasLineChange>;

  /// <summary>Vergleich, aus dem die Änderungsmarken stammen (#898).</summary>
  TAtlasLineDiff = record
    /// <summary>Zeilen im Stand des Repositorys.</summary>
    Old: TArray<string>;
    /// <summary>Zeilen im Puffer.</summary>
    New: TArray<string>;
    /// <summary>Blöcke von Old nach New, aufsteigend.</summary>
    Changes: TAtlasLineChangeList;
    /// <summary>Zeilenende von New, für einen Text ohne eigenen Umbruch; '' = LF.</summary>
    LineBreak: string;
  end;

  /// <summary>Textänderung an einer Stelle des Puffers (0-basiert, Ende ausschließlich).</summary>
  TAtlasLineEdit = record
    /// <summary>Erste ersetzte Zeile.</summary>
    StartLine: Integer;
    /// <summary>Erstes ersetztes Zeichen in StartLine.</summary>
    StartCharacter: Integer;
    /// <summary>Zeile hinter dem ersetzten Text.</summary>
    EndLine: Integer;
    /// <summary>Zeichen hinter dem ersetzten Text in EndLine.</summary>
    EndCharacter: Integer;
    /// <summary>Neuer Text; '' löscht.</summary>
    NewText: string;
  end;

  /// <summary>Beiseitegelegter Block der Änderungsmarken mit Umgebung (#898).</summary>
  TAtlasShelvedHunk = record
    /// <summary>Erste Zeile des Blocks im Puffer beim Beiseitelegen (bei einer Löschung die Zeile danach).</summary>
    Line: Integer;
    /// <summary>Kontextzeilen über dem Block.</summary>
    Before: TArray<string>;
    /// <summary>Kontextzeilen unter dem Block.</summary>
    After: TArray<string>;
    /// <summary>Stand der Basis; steht nach dem Beiseitelegen im Puffer.</summary>
    OldLines: TArray<string>;
    /// <summary>Beiseitegelegte Zeilen des Puffers.</summary>
    NewLines: TArray<string>;
  end;

  /// <summary>Nicht geöffnete Dateien: im Editor öffnen oder auf die Platte schreiben.</summary>
  TAtlasUnopenedPolicy = (OpenInEditor, WriteToDisk);

  /// <summary>Gezeichnetes Element. Neue Elemente hinten anhängen; der Wächtertest prüft, dass jedes einen
  /// Schlüssel im Einstellungskatalog hat.</summary>
  TAtlasDrawnElement = (
    /// <summary>Code Lens mit Kennzahlen der Methode (#66).</summary>
    CodeLensMetrics,
    /// <summary>Code Lens „Test ausführen“/„Debuggen“ (#69, #585).</summary>
    CodeLensTests,
    /// <summary>Code Lens „Testunit“/„Unit“ hinter unit … (#189).</summary>
    CodeLensTestUnit,
    /// <summary>Beschriftung hinter end (#620).</summary>
    BlockEndLabels,
    /// <summary>Parameternamen vor Literal-Argumenten (#401).</summary>
    InlayHints,
    /// <summary>Unterstreichung eines Befunds (#398).</summary>
    Problems,
    /// <summary>Symbol einer Notiz in der Rinne (#545).</summary>
    Notes,
    /// <summary>Band eines benannten Lesezeichens in der Rinne (#622).</summary>
    Bookmarks,
    /// <summary>Klammerfarben (#514).</summary>
    PairColors,
    /// <summary>Blocklinien (#514).</summary>
    PairGuides,
    /// <summary>Schlüsselwörter in der Farbe ihres Blocks (#653).</summary>
    PairOwners,
    /// <summary>Abgeblendete inaktive {$IFDEF}-Zweige (#615).</summary>
    InactiveDim,
    /// <summary>Vorschau des gewählten Vorschlags im Editor (#434).</summary>
    CompletionPreview,
    /// <summary>Abgeblendete ungenutzte uses-Einträge (#621).</summary>
    UnusedUses,
    /// <summary>Rekursionssymbol in der Rinne (#623).</summary>
    Recursion,
    /// <summary>Fehlertext am Zeilenende (#509).</summary>
    InlineDiagnostics,
    /// <summary>Abgeleiteter Typ von Inline-Variablen (#453).</summary>
    InlayTypeHints,
    /// <summary>Änderungsmarke gegenüber dem Repository in der Rinne (#507).</summary>
    GitGutter,
    /// <summary>Zeilenhistorie (blame) am Ende der Cursorzeile (#507).</summary>
    GitBlame,
    /// <summary>Vorgeschlagene nächste Zeile eines Musters (#671).</summary>
    PatternPreview,
    /// <summary>Symbol der Atlas-Spalte in der Zeilenleiste (#768).</summary>
    GutterColumn,
    /// <summary>Hervorhebung gleichen Texts wie die Markierung samt Anzahl (#709).</summary>
    SelectionMatches,
    /// <summary>Symbole aus Include-Dateien hinter {$I} (#860).</summary>
    InlayDefineHints,
    /// <summary>Codes von Steuerzeichen wie ^C (#862).</summary>
    InlayCharHints,
    /// <summary>Marker der schnellen Lesezeichen links der Zeilennummern (#1104).</summary>
    QuickBookmarks,
    /// <summary>Marke „braucht kein Self“ hinter Methoden, die Self nicht brauchen (#686).</summary>
    InlayMethodHints,
    /// <summary>Hervorgehobene Austrittspunkte samt Marke am Routinenkopf (#698).</summary>
    ExitPoints,
    /// <summary>Unterstreichung neu zugewiesener Variablen (#712).</summary>
    Reassigned,
    /// <summary>Gelernter Vorschlag als Schattentext (#1890).</summary>
    LearnedSuggestions,
    /// <summary>Marke „getestet von“ an Methoden normaler Units (#1778).</summary>
    CodeLensCoveredBy,
    /// <summary>Zeichen der anderen Threads in der Rinne beim Halt (#852).</summary>
    ThreadsInSource,
    /// <summary>Marke „n von m Methoden getestet“ an der unit-Zeile (#1783).</summary>
    CodeLensUntested,
    /// <summary>Balken der Testabdeckung in der Rinne (#275).</summary>
    TestCoverage,
    /// <summary>Marke „Wer gibt das frei?“ hinter jedem T.Create(…) (#1877).</summary>
    OwnershipHints,
    /// <summary>Symbole des Mutationslaufs in der Rinne (#1460).</summary>
    MutationResults,
    /// <summary>uses-Einträge in Hinweisfarbe, die nur die implementation braucht (#2465).</summary>
    MovableUses,
    /// <summary>Marke an Zeilen, die ein KI-Assistent geändert hat, bis zum Speichern (#2616).</summary>
    AssistantEdits,
    /// <summary>Hinweis „N offene Issues erwähnen diese Unit“ hinter unit … (#2440).</summary>
    IssueCounts);

  /// <summary>Das Element, an dem ausgeblendet wird (#628); Anlegen und Bereiche über TAtlasHideTargetHelper
  /// (Atlas.Plugin.Editor.Hide).</summary>
  TAtlasHideTarget = record
    Element: TAtlasDrawnElement;
    /// <summary>Vollständiger Pfad der Datei im Editor.</summary>
    FileName: string;
    /// <summary>Zeile des Elements, 0-basiert (bei Befunden die erste Zeile).</summary>
    Line: Integer;
    /// <summary>Anker für .atlas (TAtlasDrawnElements.Anchor in Atlas.Plugin.Editor.Elements).</summary>
    Anchor: string;
    /// <summary>Nur Befunde: Regel des Servers; '' bei Compiler- und Syntaxfehlern.</summary>
    RuleId: string;
    /// <summary>Kurzer Text zum Element für das Menü (Beschriftung, Meldung); darf leer sein.</summary>
    Caption: string;
  end;

  /// <summary>Rechtsklick auf überlagerte Elemente (Code Lens, Inlay-Hint, Blockende-Beschriftung): die Elemente
  /// und die Mausposition (Bildschirm).</summary>
  TAtlasOverlayMenuProc = reference to procedure(const ATargets: TArray<TAtlasHideTarget>; const AScreen: TPoint);

  /// <summary>Ergebnis von IAtlasCodeEdits.Apply (Atlas.IDE.Base.Foundation.CodeEdits).</summary>
  TAtlasWorkspaceEditResult = record
    Files: Integer;
    Edits: Integer;
    /// <summary>Davon direkt auf die Platte geschrieben.</summary>
    Written: Integer;
    /// <summary>Leer bei Erfolg, sonst warum es nicht ging. Mit Files = 0 ist nichts geändert, sonst brach das
    /// Anwenden mittendrin ab: So viele Dateien sind geändert, der Rest fehlt.</summary>
    Error: string;
  end;

  /// <summary>Codeausschnitt um eine Zeile für Vorschauen (#2560); gebildet von TAtlasCodeSnippets
  /// (Atlas.Plugin.Editor.CodeSnippet).</summary>
  TAtlasCodeSnippet = record
    /// <summary>Umgebende Methode (z. B. TFoo.Run); '' außerhalb jeder Methode.</summary>
    Title: string;
    /// <summary>Zeilennummer (ab 1) von Lines[0].</summary>
    FirstLine: Integer;
    Lines: TArray<string>;
    /// <summary>Index der hervorgehobenen Zeile in Lines; -1 ohne.</summary>
    Marked: Integer;
    /// <summary>Hinweis über dem Code, z. B. „nicht gefunden“; '' ohne.</summary>
    Hint: string;
    /// <summary>Ohne Zeilen.</summary>
    function IsEmpty: Boolean;
    /// <summary>Leerer Ausschnitt.</summary>
    class function None: TAtlasCodeSnippet; static;
  end;

implementation

uses
  System.Math;

{ TAtlasOverviewMark }

class function TAtlasOverviewMark.Create(AKind: TAtlasOverviewMarkKind; ALine, ACount: Integer): TAtlasOverviewMark;
begin
  Result := Create(AKind, ALine, ACount, '');
end;

class function TAtlasOverviewMark.Create(AKind: TAtlasOverviewMarkKind; ALine, ACount: Integer;
  const AText: string): TAtlasOverviewMark;
begin
  Result.Kind := AKind;
  Result.Line := Max(0, ALine);
  Result.Count := Max(1, ACount);
  Result.Text := AText;
end;

/// <summary>Marken der Art AKind nach Zeile (Einfügen; die Listen sind meist schon sortiert).</summary>
class function TAtlasOverviewMark.IndexesOfKind(const AMarks: TArray<TAtlasOverviewMark>;
  AKind: TAtlasOverviewMarkKind): TArray<Integer>;
var
  mIndex, mPosition, mMoved: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AMarks) do
  begin
    if AMarks[mIndex].Kind = AKind then
    begin
      Result := Result + [mIndex];
      mPosition := High(Result);
      while (mPosition > 0) and (AMarks[Result[mPosition - 1]].Line > AMarks[mIndex].Line) do
      begin
        mMoved := Result[mPosition - 1];
        Result[mPosition - 1] := Result[mPosition];
        Result[mPosition] := mMoved;
        Dec(mPosition);
      end;
    end;
  end;
end;

{ TAtlasTextEdit }

class function TAtlasTextEdit.Create(AStart, ACount: Integer; const AInsert: string): TAtlasTextEdit;
begin
  Result.Start := AStart;
  Result.Count := ACount;
  Result.Insert := AInsert;
end;

{ TAtlasCodeSnippet }

function TAtlasCodeSnippet.IsEmpty: Boolean;
begin
  Result := Length(Lines) = 0;
end;

class function TAtlasCodeSnippet.None: TAtlasCodeSnippet;
begin
  Result := Default(TAtlasCodeSnippet);
  Result.Marked := -1;
end;

end.
