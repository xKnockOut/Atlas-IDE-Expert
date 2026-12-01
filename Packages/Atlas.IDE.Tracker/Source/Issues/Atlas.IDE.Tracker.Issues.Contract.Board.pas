unit Atlas.IDE.Tracker.Issues.Contract.Board;

// Typen der Boards (Spalten, Karten, Stand, Verschieben), gemeinsam für Logik und Fenster.

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Checklist;

type
{$SCOPEDENUMS ON}
  /// <summary>Herkunft des Boards: YouTrack-Agile-Board, GitHub-Projekt (v2) oder GitHub ohne Projekt
  /// (Spalten Offen und Geschlossen).</summary>
  TAtlasBoardKind = (Agile, Project, Repository);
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
    /// <summary>Anmeldenamen aller Zuständigen.</summary>
    Logins: TArray<string>;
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
    /// <summary>Workflow-Regeln des Spaltenfeldes (YouTrack); ohne Zustandsmaschine leer. Nicht im
    /// Zwischenspeicher, ohne Netz wird ohnehin nicht verschoben.</summary>
    Workflow: TAtlasTrackerStateRules;
    /// <summary>Für „Beginnen“ und die Vorschau.</summary>
    function Issue: TAtlasTrackerIssue;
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
    TimeoutMs: Integer;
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

implementation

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
