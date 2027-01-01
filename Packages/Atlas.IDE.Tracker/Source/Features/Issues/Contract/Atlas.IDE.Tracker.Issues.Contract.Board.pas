/// <summary>Vertrag der Boards: Spalten, Karten, Stand, Verschieben, Ansicht und Fenster „Atlas-Board“.</summary>
/// <remarks>
/// Typen der Boards (Spalten, Karten, Stand, Verschieben), gemeinsam für Logik und Fenster.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Board;

interface

uses
  Atlas.Plugin.ActivityBar.Contract,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Plugin.Markdown.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Herkunft des Boards: YouTrack-Agile-Board, GitHub-Projekt (v2) oder GitHub ohne Projekt
  /// (Spalten Offen und Geschlossen).</summary>
  TAtlasBoardKind = (Agile, Project, Repository);
  /// <summary>Stufe der Priorität einer Karte; bestimmt die Farbe ihres Balkens.</summary>
  TAtlasBoardPriority = (Unknown, Low, Normal, High, Critical);
{$SCOPEDENUMS OFF}

  /// <summary>Spalte eines Boards.</summary>
  TAtlasBoardColumn = record
    /// <summary>Beschriftung wie auf dem Board des Servers ("In Arbeit", "Zur Prüfung").</summary>
    Name: string;
    /// <summary>Werte des Spaltenfeldes, die in diese Spalte fallen; der erste wird beim Verschieben gesetzt.
    /// </summary>
    Values: TArray<string>;
    /// <summary>GitHub-Projekt: ID der Option des Feldes „Status“; sonst ''.</summary>
    OptionId: string;
    /// <summary>Spalte für erledigte Issues.</summary>
    Resolved: Boolean;
    /// <summary>Spalte mit Beschriftung, Werten, Option (GitHub-Projekt) und Kennzeichen „erledigt“.</summary>
    class function Create(const AName: string; const AValues: TArray<string>; const AOptionId: string;
      AResolved: Boolean): TAtlasBoardColumn; static;
  end;

  /// <summary>Sprint bzw. Iteration.</summary>
  TAtlasBoardSprint = record
    Id: string;
    Name: string;
    /// <summary>UTC; 0 = unbekannt.</summary>
    Start: TDateTime;
    Finish: TDateTime;
    Archived: Boolean;
  end;

  /// <summary>Eintrag der Klappliste „Board“.</summary>
  TAtlasBoardRef = record
    Id: string;
    Name: string;
    /// <summary>Verweis auf das Board mit Kennung AId und Namen AName.</summary>
    class function Create(const AId, AName: string): TAtlasBoardRef; static;
  end;

  /// <summary>Swimlanes des Boards nach einem Feld (YouTrack „AttributeBasedSwimlaneSettings“); ohne Fields
  /// keine.</summary>
  TAtlasBoardSwimlanes = record
    /// <summary>Namen des Swimlane-Feldes, unter denen es an einer Karte stehen kann ("Assignee"); leer = keine
    /// Swimlanes.</summary>
    Fields: TArray<string>;
    /// <summary>Beschriftung über den Zeilennamen ("Zugewiesen an").</summary>
    Caption: string;
    /// <summary>Werte in der Reihenfolge des Boards; weitere Werte der Karten folgen dahinter.</summary>
    Values: TArray<string>;
    /// <summary>Zeile der Karten ohne Wert oben statt unten.</summary>
    OrphansAtTop: Boolean;
    /// <summary>Karten ohne Wert werden nicht gezeigt.</summary>
    HideOrphans: Boolean;
    /// <summary>Sind Schwimmbahnen eingestellt (mindestens ein Feld)?</summary>
    function Active: Boolean;
  end;

  /// <summary>Karte je Issue.</summary>
  TAtlasBoardCard = record
  public const
    cMaxTitle = 300;
  public
    /// <summary>"ATL-123" bzw. "#753"; aus einem anderen Repository "owner/repo#12".</summary>
    Key: string;
    Number: Integer;
    Title: string;
    /// <summary>Wert des Spaltenfeldes ("In Arbeit"; GitHub ohne Projekt "open"/"closed").</summary>
    State: string;
    /// <summary>Anzeigename der (ersten) Zuständigen; '' ohne.</summary>
    Assignee: string;
    /// <summary>Adresse seines Bildes (#2455) wie TAtlasTrackerUser.Avatar; '' ohne.</summary>
    Avatar: string;
    /// <summary>Anmeldenamen aller Zuständigen.</summary>
    Logins: TArray<string>;
    /// <summary>Anmeldename des Verfassers für die Rechte an eigenen Issues (#2437); '' = unbekannt.</summary>
    Author: string;
    Priority: string;
    /// <summary>Farbe der Priorität vom Tracker ("#e30000"); '' ohne.</summary>
    PriorityColor: string;
    /// <summary>Checkliste der Beschreibung (#1273).</summary>
    Checklist: TAtlasChecklistProgress;
    /// <summary>Ein offenes „hängt ab von“-Issue blockiert die Karte (#1279).</summary>
    Locked: Boolean;
    /// <summary>GitHub-Projekt: ID des Eintrags im Projekt; sonst ''.</summary>
    ItemId: string;
    /// <summary>Seite im Browser.</summary>
    Page: string;
    /// <summary>Erledigt seit (UTC, #1277); 0 = offen bzw. unbekannt.</summary>
    ResolvedAt: TDateTime;
    /// <summary>Schätzung aus dem Schätzfeld des Boards (#1277); nur mit HasPoints.</summary>
    Points: Double;
    HasPoints: Boolean;
    /// <summary>Wert des Swimlane-Feldes zur Anzeige ("Bähring, Marco"); '' ohne Wert.</summary>
    Lane: string;
    /// <summary>Kennung des Werts (Anmeldename bzw. Name), um ihn den Werten des Boards zuzuordnen.</summary>
    LaneId: string;
    /// <summary>Tags bzw. Labels mit Farben (#3803).</summary>
    Tags: TArray<TAtlasIssueTag>;
    /// <summary>Workflow-Regeln des Spaltenfeldes (YouTrack); ohne Zustandsmaschine leer. Nicht im
    /// Zwischenspeicher, ohne Netz wird ohnehin nicht verschoben.</summary>
    Workflow: TAtlasTrackerStateRules;
    /// <summary>Für „Beginnen“ und die Vorschau.</summary>
    function Issue: TAtlasTrackerIssue;
  end;

  /// <summary>Sperre einer Karte, weil im Tracker ein Recht fehlt (#2437): der Grund je Aktion, '' = frei. Nicht zu
  /// verwechseln mit TAtlasBoardCard.Locked („hängt ab von“).</summary>
  TAtlasBoardCardLock = record
    /// <summary>Ziehen; in GitHub Projects v2 immer frei, das Projekt hat eigene Rechte.</summary>
    Move: string;
    /// <summary>„Mir zuweisen“, ändert das Issue selbst.</summary>
    Change: string;
    /// <summary>„Beginnen“.</summary>
    Start: string;
    /// <summary>„Prüfen …“.</summary>
    Review: string;
  end;

  /// <summary>Stand eines Boards zu einem Zeitpunkt.</summary>
  TAtlasBoardSnapshot = record
  public const
    /// <summary>Höchstens so viele Karten werden gelesen.</summary>
    cMaxCards = 300;
    /// <summary>Höchstens so viele Boards bzw. Sprints für die Klapplisten.</summary>
    cMaxBoards = 50;
    cMaxSprints = 50;
    /// <summary>Version des Zwischenspeichers (2: Spalten nach ordinal, Swimlanes).</summary>
    cVersion = 2;
  public
    Kind: TAtlasBoardKind;
    /// <summary>Boards bzw. Projekte zur Auswahl.</summary>
    Boards: TArray<TAtlasBoardRef>;
    /// <summary>Das gezeigte Board; Id '' ohne Board (GitHub ohne Projekt).</summary>
    Board: TAtlasBoardRef;
    /// <summary>Name des Spaltenfeldes ("State", "Status").</summary>
    Field: string;
    /// <summary>GitHub-Projekt: IDs von Projekt und Feld „Status“ für die Änderung.</summary>
    ProjectId: string;
    FieldId: string;
    Columns: TArray<TAtlasBoardColumn>;
    /// <summary>Swimlanes des Boards; ohne Fields keine.</summary>
    Swimlanes: TAtlasBoardSwimlanes;
    Sprints: TArray<TAtlasBoardSprint>;
    /// <summary>Gezeigter Sprint; Id '' ohne Sprints.</summary>
    Sprint: TAtlasBoardSprint;
    Cards: TArray<TAtlasBoardCard>;
    /// <summary>Anmeldename beim Tracker; '' unbekannt (dann filtert „Nur meine“ nicht).</summary>
    Me: string;
    /// <summary>Schätzfeld des Boards ("Story points", "Estimate"); '' ohne Schätzung (#1277).</summary>
    PointsField: string;
    /// <summary>Board im Browser (#1277); '' unbekannt.</summary>
    Page: string;
    /// <summary>GitHub: Projekte durften nicht gelesen werden (Token ohne „read:project“); das Board zeigt
    /// Offen/Geschlossen. Nicht im Zwischenspeicher.</summary>
    ProjectsDenied: Boolean;
    /// <summary>Zeitpunkt der Abfrage (UTC); für „Stand vom …“.</summary>
    Fetched: TDateTime;
    /// <summary>Leerer Stand ohne Spalten und Karten.</summary>
    class function Empty: TAtlasBoardSnapshot; static;
    /// <summary>Spalte, in die AState fällt; -1 ohne.</summary>
    function ColumnOf(const AState: string): Integer;
    /// <summary>Karte mit der Kennung AKey; -1 ohne.</summary>
    function CardIndex(const AKey: string): Integer;
    /// <summary>Spalte der Karte ACard; -1 ohne.</summary>
    function CardColumn(ACard: Integer): Integer;
  end;

  /// <summary>Anfrage an IAtlasTrackerBoards.LoadBoard: Board BoardId ('' = das erste zum Projekt des Ziels) mit
  /// Sprint SprintId ('' = aktueller), insgesamt höchstens TimeoutMs.</summary>
  TAtlasBoardRequest = record
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
    BoardId: string;
    SprintId: string;
    TimeoutMs: Integer;
    /// <summary>Anfrage nach Board ABoardId und Sprint ASprintId beim Tracker ATarget, höchstens ATimeoutMs.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const ABoardId, ASprintId: string; ATimeoutMs: Integer): TAtlasBoardRequest; static;
  end;

  /// <summary>Auftrag an IAtlasTrackerBoards.MoveCard: Card in die Spalte Column, mit Kommentar Comment
  /// ('' = keiner), höchstens TimeoutMs.</summary>
  TAtlasBoardMove = record
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
    Card: TAtlasBoardCard;
    Column: Integer;
    Comment: string;
    /// <summary>Wer den Kommentar sieht (#2436); ohne Wahl wie im Projekt vorgegeben.</summary>
    Audience: TAtlasCommentAudience;
    TimeoutMs: Integer;
    /// <summary>Auftrag: Karte ACard in die Spalte AColumn, mit Kommentar AComment ('' = keiner), höchstens
    /// ATimeoutMs.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const ACard: TAtlasBoardCard; AColumn: Integer; const AComment: string; ATimeoutMs: Integer): TAtlasBoardMove;
      static;
  end;

  /// <summary>Board lesen und Karten verschieben (#1272); optional neben IAtlasTrackerProvider. Im Hintergrund;
  /// zum Verschieben muss der Transport IAtlasCiSend können.</summary>
  IAtlasTrackerBoards = interface
    ['{4E7B2A93-5C1D-4F68-A0E2-9B3D6C8F1A57}']
    /// <summary>Board und Sprint nach ARequest mit den Karten des Sprints. False mit AError, wenn nichts gelesen
    /// werden konnte.</summary>
    function LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Karte nach AMove in eine Spalte von ASnapshot verschieben. YouTrack: ein Befehl; GitHub:
    /// Kommentar, dann Feld „Status“ bzw. Zustand des Issues.</summary>
    function MoveCard(const AMove: TAtlasBoardMove; const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
  end;

  /// <summary>Klick auf eine Karte (Nummer im Stand).</summary>
  TAtlasBoardCardEvent = reference to procedure(ACard: Integer);
  /// <summary>Karte ACard in die Spalte AColumn gezogen.</summary>
  TAtlasBoardMoveEvent = reference to procedure(ACard, AColumn: Integer);

  /// <summary>Ereignisse des Fensters „Atlas-Board“; nil = nichts.</summary>
  TAtlasBoardFrameEvents = record
    Open: TAtlasBoardCardEvent;
    Start: TAtlasBoardCardEvent;
    /// <summary>„Prüfen …“ (#2126).</summary>
    Review: TAtlasBoardCardEvent;
    Browse: TAtlasBoardCardEvent;
    Assign: TAtlasBoardCardEvent;
    Move: TAtlasBoardMoveEvent;
    Refresh: TProc;
    /// <summary>Anderes Board gewählt (ID).</summary>
    Board: TProc<string>;
    /// <summary>Anderer Sprint gewählt (ID).</summary>
    Sprint: TProc<string>;
    OnlyMine: TProc<Boolean>;
    /// <summary>Fenster geschlossen bzw. versteckt.</summary>
    Hidden: TProc;
  end;

  /// <summary>Regeln des Boards, die das Fenster beim Filtern, Ziehen und Zeichnen fragt; die Logik liegt in
  /// Atlas.IDE.Tracker.Issues.Internals.Board.</summary>
  IAtlasBoardRules = interface
    ['{E63BDD48-DD16-49B8-905F-29AB840977DD}']
    /// <summary>Nummern der Karten, die nach „Nur meine“ und Suche sichtbar sind.</summary>
    function Visible(const ASnapshot: TAtlasBoardSnapshot; AOnlyMine: Boolean;
      const ASearch: string): TArray<Integer>;
    /// <summary>Karte ACard darf nach AColumn (andere Spalte mit Wert bzw. Option).</summary>
    function CanMove(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
    /// <summary>Wie CanMove und nach dem Workflow des Trackers erreichbar.</summary>
    function Allowed(const ASnapshot: TAtlasBoardSnapshot; ACard, AColumn: Integer): Boolean;
    /// <summary>Stufe der Priorität aus ihrem Namen (deutsche und englische Werte von YouTrack und GitHub).</summary>
    function PriorityOf(const APriority: string): TAtlasBoardPriority;
    /// <summary>Suchtext für genau das Tag AName (#3803).</summary>
    function TagTerm(const AName: string): string;
  end;

  /// <summary>Inhalt des Fensters „Atlas-Board“, wie ihn die Steuerung (Atlas.IDE.Tracker.Issues.Internals.IdeBoard)
  /// sieht.
  /// </summary>
  IAtlasBoardView = interface
    ['{58E74E64-0AF8-40A7-AA0D-69653A36C2E0}']
    /// <summary>Regeln der Darstellung setzen.</summary>
    procedure SetRules(const ARules: IAtlasBoardRules);
    /// <summary>Ereignisse des Inhalts setzen.</summary>
    procedure SetEvents(const AEvents: TAtlasBoardFrameEvents);
    /// <summary>Farben des IDE-Themas (issues.ideColors) oder die eigenen.</summary>
    procedure UseIdeColors(AEnabled: Boolean);
    /// <summary>Stand zeigen; AStatus: Zeile über den Karten ("Stand vom …", Fehler), '' = keine.</summary>
    procedure SetSnapshot(const ASnapshot: TAtlasBoardSnapshot; const AStatus: string);
    /// <summary>Gezeigten Stand neu anordnen, nachdem sich eine Einstellung geändert hat (issues.tags).</summary>
    procedure Rearrange;
    /// <summary>Kein Board zu zeigen (kein Tracker, kein Board): Text in der Mitte.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Statuszeile über den Karten setzen; '' blendet sie aus.</summary>
    procedure SetStatus(const AText: string);
    /// <summary>Laden an: „Aktualisieren“ gesperrt und Ladehinweis in der Statuszeile; aus: wieder frei.</summary>
    procedure SetLoading(AValue: Boolean);
    /// <summary>Karte ACard steht sofort in Spalte AColumn (vor dem Schreiben); liefert den alten Wert.</summary>
    function MoveCard(ACard, AColumn: Integer): string;
    /// <summary>Karte AKey springt zurück auf den Wert AState.</summary>
    procedure RevertMove(const AKey, AState: string);
    /// <summary>Kennung des aktuellen Issues (#765): Rahmen in Akzentfarbe.</summary>
    procedure SetActiveKey(const AKey: string);
    /// <summary>Ziehen erlaubt (Verbindung und Schreibweg da).</summary>
    procedure SetCanDrag(AValue: Boolean);
    /// <summary>Sperren der Karten des gezeigten Stands ohne Recht (#2437), je Karte in ihrer Reihenfolge; nil = alles
    /// frei. SetSnapshot und ShowNotice vergessen sie.</summary>
    procedure SetLocks(const ALocks: TArray<TAtlasBoardCardLock>);
    /// <summary>Umschalter „Nur meine“/„Alle“ ohne OnlyMine-Ereignis.</summary>
    procedure SetOnlyMine(AValue: Boolean);
    /// <summary>Abschnitt „Versionen“ aus ASource zeigen, bei gleicher Quelle neu lesen; nil blendet ihn aus.
    /// </summary>
    procedure ShowVersions(const ASource: IAtlasTrackerVersionsSource);
    /// <summary>Karte mit dem Index AIndex im gezeigten Stand.</summary>
    function Card(AIndex: Integer): TAtlasBoardCard;
    /// <summary>Beschriftung der Spalte AColumn (-1 = „Ohne Spalte“; GitHub ohne Projekt übersetzt).</summary>
    function ColumnCaption(AColumn: Integer): string;
    /// <summary>Lesezugriff für Snapshot.</summary>
    function GetSnapshot: TAtlasBoardSnapshot;
    /// <summary>Lesezugriff für HasSnapshot.</summary>
    function GetHasSnapshot: Boolean;
    /// <summary>Zuletzt gezeigter Stand.</summary>
    property Snapshot: TAtlasBoardSnapshot read GetSnapshot;
    /// <summary>Wird ein Stand gezeigt?</summary>
    property HasSnapshot: Boolean read GetHasSnapshot;
  end;

  /// <summary>Ein neuer Inhalt des Fensters ist entstanden (auch beim Laden des Desktops).</summary>
  TAtlasBoardViewCreated = reference to procedure(const AView: IAtlasBoardView);

  /// <summary>Rückfrage vor dem Verschieben einer Karte.</summary>
  TAtlasBoardMoveAsk = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Name der Zielspalte.</summary>
    Column: string;
    /// <summary>Grund, warum der Benutzer nicht kommentieren darf (#2437); '' = frei.</summary>
    CommentLock: string;
    /// <summary>Wählt, wer den Kommentar sieht (#2436); nil = keine Auswahl.</summary>
    Audience: IAtlasAudienceChoice;
    /// <summary>Rückfrage zu AKey nach AColumn, Kommentar frei, ohne Auswahl.</summary>
    class function Create(const AKey, AColumn: string): TAtlasBoardMoveAsk; static;
  end;

  /// <summary>Fenster „Atlas-Board“: andockbar, im Desktop der IDE gespeichert (#879).</summary>
  IAtlasBoardWindow = interface
    ['{9AA2C4FA-4763-4F90-BCD4-3E82E2C8859F}']
    /// <summary>Ereignis für jeden neuen Inhalt des Fensters setzen.</summary>
    procedure SetOnView(const AEvent: TAtlasBoardViewCreated);
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Show: IAtlasBoardView;
    /// <summary>Inhalt, falls das Fenster existiert; legt nichts an.</summary>
    function View: IAtlasBoardView;
    /// <summary>Ist das Fenster sichtbar?</summary>
    function Visible: Boolean;
    /// <summary>Fenster ausblenden.</summary>
    procedure Hide;
    /// <summary>Fenster auf der Seite ASide einer Aktivitätsleiste andocken (#3055); nichts ohne Fenster.</summary>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <summary>Farben des IDE-Themas neu übernehmen.</summary>
    procedure ApplyTheme;
    /// <summary>Früh bei der IDE anmelden, damit der Desktop das Fenster wiederherstellt (#879).</summary>
    procedure Prepare;
    /// <summary>Fenster abmelden und freigeben (Entladen des Moduls).</summary>
    procedure Release;
    /// <summary>Rückfrage AAsk vor dem Verschieben mit Kommentar und „Nicht mehr fragen“; wer den Kommentar sieht,
    /// steht danach in AAsk.Audience.</summary>
    function AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string; out ADontAsk: Boolean): Boolean;
  end;

implementation

class function TAtlasBoardMoveAsk.Create(const AKey, AColumn: string): TAtlasBoardMoveAsk;
begin
  Result := Default(TAtlasBoardMoveAsk);
  Result.Key := AKey;
  Result.Column := AColumn;
end;

class function TAtlasBoardRequest.Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const ABoardId, ASprintId: string; ATimeoutMs: Integer): TAtlasBoardRequest;
begin
  Result.Target := ATarget;
  Result.Transport := ATransport;
  Result.BoardId := ABoardId;
  Result.SprintId := ASprintId;
  Result.TimeoutMs := ATimeoutMs;
end;

class function TAtlasBoardMove.Create(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const ACard: TAtlasBoardCard; AColumn: Integer; const AComment: string; ATimeoutMs: Integer): TAtlasBoardMove;
begin
  Result.Target := ATarget;
  Result.Transport := ATransport;
  Result.Card := ACard;
  Result.Column := AColumn;
  Result.Comment := AComment;
  Result.Audience := TAtlasCommentAudience.ProjectDefault;
  Result.TimeoutMs := ATimeoutMs;
end;

class function TAtlasBoardColumn.Create(const AName: string; const AValues: TArray<string>; const AOptionId: string;
  AResolved: Boolean): TAtlasBoardColumn;
begin
  Result.Name := AName;
  Result.Values := AValues;
  Result.OptionId := AOptionId;
  Result.Resolved := AResolved;
end;

class function TAtlasBoardRef.Create(const AId, AName: string): TAtlasBoardRef;
begin
  Result.Id := AId;
  Result.Name := AName;
end;

function TAtlasBoardSwimlanes.Active: Boolean;
begin
  Result := Length(Fields) > 0;
end;

function TAtlasBoardCard.Issue: TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := Key;
  Result.Number := Number;
  Result.Title := Copy(Title, 1, TAtlasTrackerIssue.cMaxTitle);
  Result.State := State;
  Result.Priority := Priority;
  Result.Author := Author;
end;

class function TAtlasBoardSnapshot.Empty: TAtlasBoardSnapshot;
begin
  Result := Default(TAtlasBoardSnapshot);
end;

function TAtlasBoardSnapshot.ColumnOf(const AState: string): Integer;
var
  mColumn: Integer;
  mValue, mState: string;
begin
  Result := -1;
  mState := Trim(AState);
  if mState = '' then
  begin
    Exit;
  end;
  for mColumn := 0 to High(Columns) do
  begin
    for mValue in Columns[mColumn].Values do
    begin
      if SameText(Trim(mValue), mState) then
      begin
        Exit(mColumn);
      end;
    end;
  end;
end;

function TAtlasBoardSnapshot.CardIndex(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Cards) do
  begin
    if SameText(Cards[mIndex].Key, Trim(AKey)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasBoardSnapshot.CardColumn(ACard: Integer): Integer;
begin
  Result := -1;
  if (ACard >= 0) and (ACard <= High(Cards)) then
  begin
    Result := ColumnOf(Cards[ACard].State);
  end;
end;

end.
