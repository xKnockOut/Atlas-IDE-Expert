/// <summary>Auswahl „Für alle“ bzw. einer Gruppe an einem Kommentarfeld (#2436).</summary>
/// <remarks>
/// Zur Wahl stehen die Gruppen, die der Tracker dem Benutzer nennt, die an gezeigten Kommentaren stehen und die Vorgabe
/// des Projekts; gleiche nur einmal. Die Vorgabe kennt nur den Namen; sobald die Gruppen gelesen sind, kommt ihre
/// Kennung dazu.</remarks>
unit Atlas.IDE.Tracker.Issues.AudienceChoice;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Gelesene Gruppen; ASucceeded ist False bei einem Fehler.</summary>
  TAtlasCommentGroupsDone = reference to procedure(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>);
  /// <summary>Gruppen im Hintergrund lesen; ADone im Hauptthread, höchstens einmal.</summary>
  TAtlasCommentGroupsRead = reference to procedure(const ADone: TAtlasCommentGroupsDone);

  /// <summary>Die Auswahl eines Fensters für ein Tracker-Projekt.</summary>
  TAtlasAudienceChoice = class(TInterfacedObject, IAtlasAudienceChoice)
  strict private
    /// <summary>Gruppen nach Namen, ohne „Für alle“.</summary>
    FGroups: TArray<TAtlasCommentGroup>;
    /// <summary>Gewählte Gruppe; leer = für alle.</summary>
    FChosen: TAtlasCommentGroup;
    /// <summary>Liest die Gruppen; nil nach dem ersten Aufruf.</summary>
    FRead: TAtlasCommentGroupsRead;
    /// <summary>Meldung aus Watch; nil ohne.</summary>
    FChanged: TProc;
    /// <summary>Gelesen und leer.</summary>
    FNoGroups: Boolean;
    /// <summary>AGroup aufnehmen; steht sie schon da, nur ihre Kennung ergänzen.</summary>
    procedure Add(const AGroup: TAtlasCommentGroup);
    /// <summary>Antwort des Trackers übernehmen.</summary>
    procedure Loaded(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>);
  public
    /// <summary>Auswahl mit der Vorgabe ADefault ('' = für alle); ARead liest die Gruppen.</summary>
    constructor Create(const ADefault: string; const ARead: TAtlasCommentGroupsRead);
    { IAtlasAudienceChoice }
    /// <inheritdoc/>
    function Rows: TArray<TAtlasCommentGroup>;
    /// <inheritdoc/>
    function Selected: Integer;
    /// <inheritdoc/>
    procedure Select(AIndex: Integer);
    /// <inheritdoc/>
    function Audience: TAtlasCommentAudience;
    /// <inheritdoc/>
    procedure Offer(const AGroups: TArray<TAtlasCommentGroup>);
    /// <inheritdoc/>
    procedure Watch(const AChanged: TProc);
    /// <inheritdoc/>
    procedure Unwatch;
    /// <inheritdoc/>
    function NoGroups: Boolean;
  end;

  /// <summary>Die Auswahlen eines Fensters, je Tracker-Projekt eine: Beim Wechsel des Issues bleibt die Wahl.</summary>
  TAtlasAudienceChoices = class
  strict private
    /// <summary>Liefert eine neue Auswahl; nil = nie eine.</summary>
    FHook: TAtlasAudienceHook;
    /// <summary>Auswahl je Tracker-Projekt.</summary>
    FItems: TDictionary<string, IAtlasAudienceChoice>;
  public
    /// <summary>Noch ohne Auswahl; AHook liefert die erste je Projekt.</summary>
    constructor Create(const AHook: TAtlasAudienceHook);
    /// <summary>Gibt die Auswahlen frei.</summary>
    destructor Destroy; override;
    /// <summary>Auswahl für Kommentare zu AKey bei ATarget; nil, wenn der Tracker keine Sichtbarkeit kennt.</summary>
    function Choice(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
    /// <summary>Alle vergessen: Danach gilt wieder die Vorgabe des Projekts.</summary>
    procedure Clear;
    /// <summary>Für wen ein Kommentar mit AChoice geschrieben wird; ohne Auswahl wie im Projekt vorgegeben.</summary>
    class function AudienceOf(const AChoice: IAtlasAudienceChoice): TAtlasCommentAudience; static;
  end;

implementation

uses
  System.Generics.Defaults,
  Atlas.IDE.Tracker.Issues.PaletteSearch,
  Atlas.IDE.Tracker.Issues.YouTrackApi;

/// <summary>Ordnung der Gruppen: nach Namen, bei Gleichstand nach Kennung.</summary>
function ByName: IComparer<TAtlasCommentGroup>;
begin
  Result := TComparer<TAtlasCommentGroup>.Construct(
    function(const ALeft, ARight: TAtlasCommentGroup): Integer
    begin
      Result := AnsiCompareText(ALeft.Name, ARight.Name);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Id, ARight.Id);
      end;
    end);
end;

{ TAtlasAudienceChoice }

constructor TAtlasAudienceChoice.Create(const ADefault: string; const ARead: TAtlasCommentGroupsRead);
begin
  inherited Create;
  FRead := ARead;
  FChosen := TAtlasCommentGroup.Create('', ADefault);
  Add(FChosen);
end;

procedure TAtlasAudienceChoice.Add(const AGroup: TAtlasCommentGroup);
var
  mIndex: Integer;
begin
  if AGroup.Name = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FGroups) do
  begin
    if FGroups[mIndex].SameAs(AGroup) then
    begin
      if FGroups[mIndex].Id = '' then
      begin
        FGroups[mIndex] := AGroup;
      end;
      Exit;
    end;
  end;
  FGroups := FGroups + [AGroup];
  TArray.Sort<TAtlasCommentGroup>(FGroups, ByName);
end;

procedure TAtlasAudienceChoice.Offer(const AGroups: TArray<TAtlasCommentGroup>);
var
  mGroup: TAtlasCommentGroup;
begin
  for mGroup in AGroups do
  begin
    Add(mGroup);
  end;
  if Assigned(FChanged) then
  begin
    FChanged();
  end;
end;

procedure TAtlasAudienceChoice.Loaded(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>);
begin
  FNoGroups := ASucceeded and (Length(AGroups) = 0);
  Offer(AGroups);
end;

procedure TAtlasAudienceChoice.Watch(const AChanged: TProc);
var
  mKeep: IAtlasAudienceChoice;
  mRead: TAtlasCommentGroupsRead;
begin
  FChanged := AChanged;
  if not Assigned(FRead) then
  begin
    Exit;
  end;
  mRead := FRead;
  FRead := nil;
  // Die Antwort hält die Auswahl, auch wenn das Fenster inzwischen geschlossen ist.
  mKeep := Self;
  mRead(
    procedure(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>)
    begin
      if mKeep <> nil then
      begin
        Loaded(ASucceeded, AGroups);
      end;
    end);
end;

procedure TAtlasAudienceChoice.Unwatch;
begin
  FChanged := nil;
end;

function TAtlasAudienceChoice.Rows: TArray<TAtlasCommentGroup>;
begin
  Result := TArray<TAtlasCommentGroup>.Create(Default(TAtlasCommentGroup)) + FGroups;
end;

function TAtlasAudienceChoice.Selected: Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if FChosen.IsEmpty then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FGroups) do
  begin
    if FGroups[mIndex].SameAs(FChosen) then
    begin
      Exit(mIndex + 1);
    end;
  end;
end;

procedure TAtlasAudienceChoice.Select(AIndex: Integer);
var
  mRows: TArray<TAtlasCommentGroup>;
begin
  mRows := Rows;
  if (AIndex >= 0) and (AIndex < Length(mRows)) then
  begin
    FChosen := mRows[AIndex];
  end;
end;

function TAtlasAudienceChoice.Audience: TAtlasCommentAudience;
begin
  Result := TAtlasCommentAudience.Only(Rows[Selected]);
end;

function TAtlasAudienceChoice.NoGroups: Boolean;
begin
  Result := FNoGroups;
end;

{ TAtlasAudienceChoices }

constructor TAtlasAudienceChoices.Create(const AHook: TAtlasAudienceHook);
begin
  inherited Create;
  FHook := AHook;
  FItems := TDictionary<string, IAtlasAudienceChoice>.Create;
end;

destructor TAtlasAudienceChoices.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TAtlasAudienceChoices.Choice(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
var
  mProject: string;
begin
  mProject := (TAtlasRecentIssues.TrackerKey(ATarget) + '|' + TAtlasYouTrackApi.ProjectOfKey(AKey)).ToLower;
  if FItems.TryGetValue(mProject, Result) then
  begin
    Exit;
  end;
  Result := nil;
  if Assigned(FHook) then
  begin
    Result := FHook(ATarget, AKey);
  end;
  if Result <> nil then
  begin
    FItems.Add(mProject, Result);
  end;
end;

procedure TAtlasAudienceChoices.Clear;
begin
  FItems.Clear;
end;

class function TAtlasAudienceChoices.AudienceOf(const AChoice: IAtlasAudienceChoice): TAtlasCommentAudience;
begin
  Result := TAtlasCommentAudience.ProjectDefault;
  if AChoice <> nil then
  begin
    Result := AChoice.Audience;
  end;
end;

end.
