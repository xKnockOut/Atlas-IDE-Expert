/// <summary>Auswahl in „Meine Issues“ für einen Befehl auf mehrere Issues (#3804), ohne Steuerelemente.</summary>
/// <remarks>
/// - Gemerkt sind Kennung und Titel, nicht die Zeile: Fragt die Kachel neu,
///   bleibt die Auswahl, auch wenn ein Issue nicht mehr gezeigt wird.
/// - Das erste ausgewählte Issue legt den Tracker fest, denn ein Befehl geht an
///   genau einen. Ist nichts mehr ausgewählt, sind wieder alle Zeilen frei.
/// - Eine andere Abfrage, ein anderes Projekt oder ein anderer Filter beginnt
///   mit leerer Auswahl: Niemand soll ändern, was er nicht mehr vor sich hat.
///   Dasselbe gilt, wenn das Projekt der Auswahl einen anderen Tracker bekommt.
/// - Ein Klick, während „Alle Treffer“ laden, verwirft deren Antwort: Sie
///   machte ihn sonst rückgängig (#4343).
/// - Antworten, die danach noch kommen (alle Treffer, Ergebnis des Dialogs),
///   zählen nicht (Generation). Ihre Empfänger halten das Objekt als IInterface,
///   nicht die Kachel.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Selection;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  /// <summary>Was „Alle Treffer“ bei einer Ansicht anbietet.</summary>
  TAtlasPickHits = record
    /// <summary>Anbieten: ein Projekt mit Zeilen, nicht mehrere Tracker.</summary>
    Offered: Boolean;
    /// <summary>Anzahl der Treffer; -1 = unbekannt.</summary>
    Count: Integer;
    /// <summary>Nicht alle Treffer sind gezeigt: den Tracker fragen.</summary>
    Asks: Boolean;
    /// <summary>Angebot zu AView.</summary>
    class function ForView(const AView: TAtlasIssuesView): TAtlasPickHits; static;
  end;

  /// <summary>Gezeigte Zeilen und welche ihrer Issues ausgewählt sind; meldet nichts.</summary>
  TAtlasIssuesPickRows = class(TInterfacedObject)
  private
    /// <summary>Gezeigte Zeilen.</summary>
    FRows: TArray<TAtlasPickRow>;
    /// <summary>Ausgewählte Issues in der Reihenfolge der Klicks.</summary>
    FIssues: TArray<TAtlasBulkIssue>;
    /// <summary>Tracker der Auswahl; '' ohne Auswahl.</summary>
    FPlace: string;
    /// <summary>Projekt des ersten ausgewählten Issues.</summary>
    FProject: string;
    /// <summary>Stelle von AKey in FIssues; -1 ohne.</summary>
    function IndexOf(const AKey: string): Integer;
    /// <summary>Gibt es die Zeile AIndex?</summary>
    function HasRow(AIndex: Integer): Boolean;
    /// <summary>Nimmt die Zeile AIndex dazu, wenn das geht und sie fehlt.</summary>
    procedure Add(AIndex: Integer);
    /// <summary>Gehört das Projekt der Auswahl laut ARows inzwischen zu einem anderen Tracker?</summary>
    function HasMoved(const ARows: TArray<TAtlasPickRow>): Boolean;
    /// <summary>Übernimmt AIssues als Auswahl; eine leere gibt den Tracker frei.</summary>
    procedure Take(const AIssues: TArray<TAtlasBulkIssue>);
  public
    /// <summary>Ist die Zeile AIndex ausgewählt?</summary>
    function IsChosen(AIndex: Integer): Boolean;
    /// <summary>Lässt sich die Zeile AIndex auswählen? Nicht, wenn sie zu einem anderen Tracker gehört als die
    /// Auswahl oder dort kein Befehl geht.</summary>
    function CanChoose(AIndex: Integer): Boolean;
    /// <summary>Kennt der Tracker der Zeile AIndex Befehle?</summary>
    function KnowsCommands(AIndex: Integer): Boolean;
    /// <summary>Anzahl der gezeigten Zeilen.</summary>
    function RowCount: Integer;
    /// <summary>So viele ausgewählte Issues stehen nicht in den gezeigten Zeilen.</summary>
    function HiddenCount: Integer;
    /// <summary>Ausgewählte Issues in der Reihenfolge der Klicks.</summary>
    property Issues: TArray<TAtlasBulkIssue> read FIssues;
    /// <summary>Projekt, dessen Tracker den Befehl bekommt; '' ohne Auswahl.</summary>
    property Project: string read FProject;
    /// <summary>Tracker der Auswahl, wie ihn TAtlasPickRow.Place nennt; '' ohne Auswahl.</summary>
    property Place: string read FPlace;
  end;

  /// <summary>Welche Issues ausgewählt sind; aufrufen nur im Hauptthread.</summary>
  TAtlasIssuesSelection = class(TAtlasIssuesPickRows)
  private
    /// <summary>Auswählen ist an.</summary>
    FActive: Boolean;
    /// <summary>Abfrage, zu der die Auswahl gehört.</summary>
    FContext: string;
    /// <summary>Zeile des letzten einfachen Klicks: Anfang eines Bereichs; leer ohne.</summary>
    FAnchor: TAtlasPickRow;
    /// <summary>Zeile beim Anfragen aller Treffer: Zu ihrem Tracker gehören sie.</summary>
    FAsked: TAtlasPickRow;
    /// <summary>Alle Treffer sind ausgewählt.</summary>
    FHasAll: Boolean;
    /// <summary>Alle Treffer sind angefragt.</summary>
    FLoading: Boolean;
    /// <summary>Der Dialog ist offen.</summary>
    FBusy: Boolean;
    /// <summary>Antworten zählen nur, solange sie dieser gleicht.</summary>
    FGeneration: Integer;
    /// <summary>Generation, in der der Dialog aufging.</summary>
    FCommanded: Integer;
    /// <summary>Ergebnis des letzten Laufs bzw. Grund, warum die Treffer fehlen.</summary>
    FNote: string;
    /// <summary>Meldet jede Änderung.</summary>
    FOnChange: TProc;
    /// <summary>Leert die Auswahl; Antworten, die noch kommen, zählen nicht mehr.</summary>
    procedure Clear;
    /// <summary>Die Auswahl ist von Hand geändert: Hinweis und „alle“ gelten nicht mehr.</summary>
    procedure Touched;
    /// <summary>Ein Klick, während „Alle Treffer“ laden: Er gilt, ihre Antwort zählt nicht mehr.</summary>
    procedure DropLoading;
    /// <summary>Meldet OnChange.</summary>
    procedure Changed;
  public
    /// <summary>Auswählen einschalten.</summary>
    procedure Start;
    /// <summary>Auswählen beenden und alles vergessen.</summary>
    procedure Finish;
    /// <summary>Die Kachel zeigt ARows; bei einem anderen AContext (Projekt, Abfrage, Filter) oder einem anderen
    /// Tracker des Projekts ist die Auswahl danach leer. Meldet nichts: Der Aufrufer zeichnet ohnehin neu.</summary>
    procedure Show(const AContext: string; const ARows: TArray<TAtlasPickRow>);
    /// <summary>Klick: Zeile AIndex auswählen bzw. abwählen.</summary>
    procedure Toggle(AIndex: Integer);
    /// <summary>Umschalt+Klick: alle Zeilen vom letzten einfachen Klick bis AIndex dazunehmen.</summary>
    procedure ChooseTo(AIndex: Integer);
    /// <summary>„Alle Treffer“, wenn alle gezeigt sind: genau die gezeigten Zeilen auswählen.</summary>
    procedure ChooseShown;
    /// <summary>„Alle Treffer“ sind angefragt; liefert die Kennzahl für TakeAll. Die Zeilen gehören dann alle zu
    /// einem Projekt.</summary>
    function AskAll: Integer;
    /// <summary>Antwort auf AskAll: AIssues auswählen; sind es keine, bleibt die Auswahl, und AProblem steht als
    /// Hinweis da. Eine veraltete Antwort zählt nicht.</summary>
    procedure TakeAll(ATicket: Integer; const AIssues: TArray<TAtlasBulkIssue>; const AProblem: string);
    /// <summary>Lässt sich der Dialog jetzt öffnen?</summary>
    function CanCommand: Boolean;
    /// <summary>Der Dialog geht auf.</summary>
    procedure BeginCommand;
    /// <summary>Der Dialog ist zu: Ausgewählt bleibt, was AResult nennt.</summary>
    procedure TakeResult(const AResult: TAtlasBulkResult);
    /// <summary>Auswählen ist an.</summary>
    property Active: Boolean read FActive;
    /// <summary>Zeile, für deren Projekt und Tracker AskAll zuletzt gefragt hat.</summary>
    property Asked: TAtlasPickRow read FAsked;
    /// <summary>Alle Treffer sind ausgewählt.</summary>
    property HasAll: Boolean read FHasAll;
    /// <summary>Alle Treffer sind angefragt.</summary>
    property Loading: Boolean read FLoading;
    /// <summary>Der Dialog ist offen.</summary>
    property Busy: Boolean read FBusy;
    /// <summary>Hinweis unter der Leiste: Ergebnis des letzten Laufs bzw. warum die Treffer fehlen; '' ohne.
    /// </summary>
    property Note: string read FNote;
    /// <summary>Auswahl, Hinweis oder Zustand haben sich geändert.</summary>
    property OnChange: TProc read FOnChange write FOnChange;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Calls.Optional;

{ TAtlasPickHits }

class function TAtlasPickHits.ForView(const AView: TAtlasIssuesView): TAtlasPickHits;
var
  mShown: Integer;
  mAtLeast: Boolean;
begin
  mShown := Length(AView.Items);
  Result.Offered := (mShown > 0) and (AView.Groups = nil) and not AView.Together.Active;
  Result.Count := mShown;
  Result.Asks := False;
  if not Result.Offered then
  begin
    Exit;
  end;
  Result.Count := AView.Hits(mAtLeast);
  if mAtLeast then
  begin
    Result.Count := -1;
  end;
  Result.Asks := Result.Count <> mShown;
end;

{ TAtlasIssuesPickRows }

function TAtlasIssuesPickRows.IndexOf(const AKey: string): Integer;
begin
  Result := High(FIssues);
  while (Result >= 0) and not SameText(FIssues[Result].Key, AKey) do
  begin
    Dec(Result);
  end;
end;

function TAtlasIssuesPickRows.HasRow(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(FRows));
end;

function TAtlasIssuesPickRows.RowCount: Integer;
begin
  Result := Length(FRows);
end;

function TAtlasIssuesPickRows.HiddenCount: Integer;
var
  mIndex: Integer;
begin
  Result := Length(FIssues);
  for mIndex := 0 to High(FRows) do
  begin
    if IsChosen(mIndex) then
    begin
      Dec(Result);
    end;
  end;
end;

function TAtlasIssuesPickRows.HasMoved(const ARows: TArray<TAtlasPickRow>): Boolean;
var
  mRow: TAtlasPickRow;
begin
  Result := False;
  for mRow in ARows do
  begin
    Result := Result or ((FPlace <> '') and (mRow.Project = FProject) and (mRow.Place <> FPlace));
  end;
end;

procedure TAtlasIssuesPickRows.Take(const AIssues: TArray<TAtlasBulkIssue>);
begin
  FIssues := AIssues;
  if FIssues = nil then
  begin
    FPlace := '';
    FProject := '';
  end;
end;

function TAtlasIssuesPickRows.IsChosen(AIndex: Integer): Boolean;
begin
  Result := HasRow(AIndex) and (FRows[AIndex].Place = FPlace) and (IndexOf(FRows[AIndex].Issue.Key) >= 0);
end;

function TAtlasIssuesPickRows.KnowsCommands(AIndex: Integer): Boolean;
begin
  Result := HasRow(AIndex) and (FRows[AIndex].Place <> '');
end;

function TAtlasIssuesPickRows.CanChoose(AIndex: Integer): Boolean;
begin
  Result := KnowsCommands(AIndex) and ((FPlace = '') or (FRows[AIndex].Place = FPlace));
end;

procedure TAtlasIssuesPickRows.Add(AIndex: Integer);
begin
  if not CanChoose(AIndex) or IsChosen(AIndex) then
  begin
    Exit;
  end;
  if FPlace = '' then
  begin
    FPlace := FRows[AIndex].Place;
    FProject := FRows[AIndex].Project;
  end;
  SetLength(FIssues, Length(FIssues) + 1);
  FIssues[High(FIssues)] := FRows[AIndex].Issue;
end;

{ TAtlasIssuesSelection }

procedure TAtlasIssuesSelection.Changed;
begin
  TAtlasCalls.Call(FOnChange);
end;

procedure TAtlasIssuesSelection.Clear;
begin
  Take(nil);
  Touched;
  FAnchor := Default(TAtlasPickRow);
  FLoading := False;
  Inc(FGeneration);
end;

procedure TAtlasIssuesSelection.Touched;
begin
  FHasAll := False;
  FNote := '';
end;

procedure TAtlasIssuesSelection.DropLoading;
begin
  if FLoading then
  begin
    FLoading := False;
    Inc(FGeneration);
  end;
end;

procedure TAtlasIssuesSelection.Start;
begin
  FActive := True;
  Changed;
end;

procedure TAtlasIssuesSelection.Finish;
begin
  FActive := False;
  Clear;
  Changed;
end;

procedure TAtlasIssuesSelection.Show(const AContext: string; const ARows: TArray<TAtlasPickRow>);
begin
  if (AContext <> FContext) or HasMoved(ARows) then
  begin
    FContext := AContext;
    Clear;
  end;
  FRows := ARows;
end;

procedure TAtlasIssuesSelection.Toggle(AIndex: Integer);
var
  mIssues: TArray<TAtlasBulkIssue>;
begin
  if not CanChoose(AIndex) then
  begin
    Exit;
  end;
  DropLoading;
  if IsChosen(AIndex) then
  begin
    // Eigene Kopie: Ein offener Dialog hält die alte Liste.
    mIssues := Copy(FIssues);
    Delete(mIssues, IndexOf(FRows[AIndex].Issue.Key), 1);
    Take(mIssues);
  end
  else
  begin
    Add(AIndex);
  end;
  FAnchor := FRows[AIndex];
  Touched;
  Changed;
end;

procedure TAtlasIssuesSelection.ChooseTo(AIndex: Integer);
var
  mFrom, mIndex: Integer;
begin
  if not HasRow(AIndex) then
  begin
    Exit;
  end;
  DropLoading;
  mFrom := High(FRows);
  while (mFrom >= 0) and not ((FRows[mFrom].Place = FAnchor.Place) and
    SameText(FRows[mFrom].Issue.Key, FAnchor.Issue.Key)) do
  begin
    Dec(mFrom);
  end;
  if mFrom < 0 then
  begin
    // Noch kein Klick, oder seine Zeile ist nicht mehr da: Dieser zählt als erster.
    mFrom := AIndex;
    FAnchor := FRows[AIndex];
  end;
  for mIndex := Min(mFrom, AIndex) to Max(mFrom, AIndex) do
  begin
    Add(mIndex);
  end;
  Touched;
  Changed;
end;

procedure TAtlasIssuesSelection.ChooseShown;
var
  mIndex: Integer;
begin
  Clear;
  for mIndex := 0 to High(FRows) do
  begin
    Add(mIndex);
  end;
  FHasAll := FIssues <> nil;
  Changed;
end;

function TAtlasIssuesSelection.AskAll: Integer;
begin
  Inc(FGeneration);
  Result := FGeneration;
  FAsked := Default(TAtlasPickRow);
  if HasRow(0) then
  begin
    FAsked := FRows[0];
  end;
  FLoading := True;
  FNote := '';
  Changed;
end;

procedure TAtlasIssuesSelection.TakeAll(ATicket: Integer; const AIssues: TArray<TAtlasBulkIssue>;
  const AProblem: string);
begin
  if ATicket <> FGeneration then
  begin
    Exit;
  end;
  FLoading := False;
  if AIssues <> nil then
  begin
    Take(AIssues);
    FPlace := FAsked.Place;
    FProject := FAsked.Project;
    FHasAll := True;
  end;
  FNote := AProblem;
  Changed;
end;

function TAtlasIssuesSelection.CanCommand: Boolean;
begin
  Result := (FIssues <> nil) and not FLoading and not FBusy;
end;

procedure TAtlasIssuesSelection.BeginCommand;
begin
  FBusy := True;
  FCommanded := FGeneration;
  Changed;
end;

procedure TAtlasIssuesSelection.TakeResult(const AResult: TAtlasBulkResult);
var
  mIssues: TArray<TAtlasBulkIssue>;
  mKey: string;
  mIndex: Integer;
begin
  FBusy := False;
  // Während des Dialogs kam eine andere Abfrage: Seine Auswahl gibt es nicht mehr.
  if FCommanded = FGeneration then
  begin
    mIssues := nil;
    for mKey in AResult.Stay do
    begin
      mIndex := IndexOf(mKey);
      if mIndex >= 0 then
      begin
        mIssues := mIssues + [FIssues[mIndex]];
      end;
    end;
    FHasAll := FHasAll and (Length(mIssues) = Length(FIssues));
    Take(mIssues);
    FNote := AResult.Summary;
  end;
  Changed;
end;

end.
