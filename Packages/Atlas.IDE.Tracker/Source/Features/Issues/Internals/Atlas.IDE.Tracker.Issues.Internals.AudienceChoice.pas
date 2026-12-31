/// <summary>Auswahl „Für alle“ bzw. einer Gruppe an einem Kommentarfeld (#2436).</summary>
/// <remarks>
/// Zur Wahl stehen die Gruppen, die der Tracker dem Benutzer nennt, die an gezeigten Kommentaren stehen und die Vorgabe
/// des Projekts; gleiche nur einmal. Die Vorgabe kennt nur den Namen; sobald die Gruppen gelesen sind, kommt ihre
/// Kennung dazu. Nach einem Fehler liest das nächste Binden erneut.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.AudienceChoice;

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
    /// <summary>Gelesene und angebotene Gruppen nach Namen.</summary>
    FKnown: TArray<TAtlasCommentGroup>;
    /// <summary>Zeilen nach Namen, ohne „Für alle“: FKnown, die Vorgabe und die Wahl des Benutzers.</summary>
    FGroups: TArray<TAtlasCommentGroup>;
    /// <summary>Name der Gruppe, die das Projekt vorgibt; '' = für alle.</summary>
    FDefaultOf: TFunc<string>;
    /// <summary>Vorgabe, wie FDefaultOf sie zuletzt nannte; leer = für alle.</summary>
    FDefault: TAtlasCommentGroup;
    /// <summary>Vom Benutzer gewählte Gruppe; leer = für alle. Gilt nur mit FPicked.</summary>
    FChosen: TAtlasCommentGroup;
    /// <summary>Der Benutzer hat gewählt; sonst gilt FDefault.</summary>
    FPicked: Boolean;
    /// <summary>Die Wahl gilt nur für den Text im Feld (Hold, HoldGroup).</summary>
    FHeld: Boolean;
    /// <summary>FChosen und FPicked, wie sie nach Release wieder gelten.</summary>
    FPrior: TAtlasCommentGroup;
    /// <summary>Nach Release gilt FPrior; sonst die Vorgabe.</summary>
    FPriorPicked: Boolean;
    /// <summary>Liest die Gruppen; nil = keine zu lesen.</summary>
    FRead: TAtlasCommentGroupsRead;
    /// <summary>Eine Abfrage mit dem jetzigen Zugang läuft.</summary>
    FReading: Boolean;
    /// <summary>Gruppen mit dem jetzigen Zugang gelesen.</summary>
    FLoaded: Boolean;
    /// <summary>Zählt die Wechsel des Zugangs; die Antwort einer Abfrage aus der Zeit davor zählt nicht.</summary>
    FAccess: Integer;
    /// <summary>Ein Feld zeigt die Auswahl.</summary>
    FWatched: Boolean;
    /// <summary>Meldung aus Watch; nil ohne.</summary>
    FChanged: TProc;
    /// <summary>Gelesen und leer.</summary>
    FNoGroups: Boolean;
    /// <summary>Gewählte Gruppe: die des Benutzers, sonst die Vorgabe.</summary>
    function Current: TAtlasCommentGroup;
    /// <summary>FGroups neu zusammenstellen.</summary>
    procedure Build;
    /// <summary>FGroups neu zusammenstellen und dem Feld melden.</summary>
    procedure Changed;
    /// <summary>Gruppen lesen, wenn sie fehlen und keine Abfrage läuft.</summary>
    procedure Ask;
    /// <summary>Antwort des Trackers übernehmen.</summary>
    procedure Loaded(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>);
  public
    /// <summary>Auswahl, die ohne Wahl des Benutzers der Vorgabe ADefault folgt (Name der Gruppe, '' = für alle); ARead
    /// liest die Gruppen.</summary>
    constructor Create(const ADefault: TFunc<string>; const ARead: TAtlasCommentGroupsRead);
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
    /// <inheritdoc/>
    procedure FollowDefault;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure Hold;
    /// <inheritdoc/>
    procedure HoldGroup(const AGroup: TAtlasCommentGroup);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    procedure Reload;
    /// <inheritdoc/>
    procedure AccessChanged;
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
    /// <summary>Alle vergessen, wenn kein Feld mehr eine zeigt; die nächste folgt wieder der Vorgabe des Projekts.
    /// </summary>
    procedure Clear;
    /// <summary>Einstellungen geändert: Jede ohne Wahl des Benutzers folgt der neuen Vorgabe.</summary>
    procedure FollowDefaults;
    /// <summary>Wahl des Benutzers in allen außer AKeep (nil = in allen) vergessen; die von AKeep gilt nur noch für den
    /// stehenden Text (Hold).</summary>
    procedure Reset(const AKeep: IAtlasAudienceChoice);
    /// <summary>„Aktualisieren“: Gruppen lesen, wo sie fehlen.</summary>
    procedure Reload;
    /// <summary>Anderer Zugang (Token): Gruppen des alten in allen Auswahlen verwerfen.</summary>
    procedure AccessChanged;
    /// <summary>Für wen ein Kommentar mit AChoice geschrieben wird; ohne Auswahl wie im Projekt vorgegeben.</summary>
    class function AudienceOf(const AChoice: IAtlasAudienceChoice): TAtlasCommentAudience; static;
  end;

implementation

uses
  System.Generics.Defaults,
  Atlas.IDE.Tracker.Issues.Internals.PaletteSearch,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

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

/// <summary>AGroup in AGroups aufnehmen; steht sie schon da, nur ihre Kennung ergänzen.</summary>
procedure AddGroup(var AGroups: TArray<TAtlasCommentGroup>; const AGroup: TAtlasCommentGroup);
var
  mIndex: Integer;
begin
  if AGroup.Name = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AGroups) do
  begin
    if AGroups[mIndex].SameAs(AGroup) then
    begin
      if AGroups[mIndex].Id = '' then
      begin
        AGroups[mIndex] := AGroup;
      end;
      Exit;
    end;
  end;
  AGroups := AGroups + [AGroup];
  TArray.Sort<TAtlasCommentGroup>(AGroups, ByName);
end;

{ TAtlasAudienceChoice }

constructor TAtlasAudienceChoice.Create(const ADefault: TFunc<string>; const ARead: TAtlasCommentGroupsRead);
begin
  inherited Create;
  FRead := ARead;
  FDefaultOf := ADefault;
  FDefault := TAtlasCommentGroup.Create('', FDefaultOf());
  Build;
end;

function TAtlasAudienceChoice.Current: TAtlasCommentGroup;
begin
  Result := FDefault;
  if FPicked then
  begin
    Result := FChosen;
  end;
end;

procedure TAtlasAudienceChoice.Build;
begin
  FGroups := Copy(FKnown);
  AddGroup(FGroups, FDefault);
  AddGroup(FGroups, Current);
end;

procedure TAtlasAudienceChoice.Changed;
begin
  Build;
  if Assigned(FChanged) then
  begin
    FChanged();
  end;
end;

procedure TAtlasAudienceChoice.Offer(const AGroups: TArray<TAtlasCommentGroup>);
var
  mGroup: TAtlasCommentGroup;
begin
  for mGroup in AGroups do
  begin
    AddGroup(FKnown, mGroup);
  end;
  Changed;
end;

procedure TAtlasAudienceChoice.Loaded(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>);
begin
  FReading := False;
  FLoaded := ASucceeded;
  FNoGroups := ASucceeded and (Length(AGroups) = 0);
  Offer(AGroups);
end;

procedure TAtlasAudienceChoice.Ask;
var
  mKeep: IAtlasAudienceChoice;
  mAccess: Integer;
begin
  if FReading or FLoaded or not Assigned(FRead) then
  begin
    Exit;
  end;
  FReading := True;
  // Die Antwort hält die Auswahl, auch wenn das Fenster inzwischen geschlossen ist.
  mKeep := Self;
  mAccess := FAccess;
  FRead(
    procedure(ASucceeded: Boolean; const AGroups: TArray<TAtlasCommentGroup>)
    begin
      if (mKeep <> nil) and (mAccess = FAccess) then
      begin
        Loaded(ASucceeded, AGroups);
      end;
    end);
end;

procedure TAtlasAudienceChoice.Watch(const AChanged: TProc);
begin
  FWatched := True;
  FChanged := AChanged;
  Ask;
end;

procedure TAtlasAudienceChoice.Unwatch;
begin
  FWatched := False;
  FChanged := nil;
end;

function TAtlasAudienceChoice.Rows: TArray<TAtlasCommentGroup>;
begin
  Result := TArray<TAtlasCommentGroup>.Create(Default(TAtlasCommentGroup)) + FGroups;
end;

function TAtlasAudienceChoice.Selected: Integer;
var
  mCurrent: TAtlasCommentGroup;
  mIndex: Integer;
begin
  Result := 0;
  mCurrent := Current;
  if mCurrent.IsEmpty then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FGroups) do
  begin
    if FGroups[mIndex].SameAs(mCurrent) then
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
    FPicked := True;
    FHeld := False;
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

procedure TAtlasAudienceChoice.FollowDefault;
var
  mName: string;
begin
  mName := FDefaultOf();
  if mName <> FDefault.Name then
  begin
    FDefault := TAtlasCommentGroup.Create('', mName);
    Changed;
  end;
end;

procedure TAtlasAudienceChoice.Reset;
begin
  FPicked := False;
  FHeld := False;
  FDefault := TAtlasCommentGroup.Create('', FDefaultOf());
  Changed;
end;

procedure TAtlasAudienceChoice.Hold;
begin
  FHeld := True;
  FPriorPicked := False;
end;

procedure TAtlasAudienceChoice.HoldGroup(const AGroup: TAtlasCommentGroup);
begin
  if AGroup.IsEmpty then
  begin
    Exit;
  end;
  if not FHeld then
  begin
    FPrior := FChosen;
    FPriorPicked := FPicked;
  end;
  FChosen := AGroup;
  FPicked := True;
  FHeld := True;
  Offer(TArray<TAtlasCommentGroup>.Create(AGroup));
end;

procedure TAtlasAudienceChoice.Release;
begin
  if FHeld then
  begin
    FChosen := FPrior;
    FPicked := FPriorPicked;
    FHeld := False;
    FDefault := TAtlasCommentGroup.Create('', FDefaultOf());
    Changed;
  end;
end;

procedure TAtlasAudienceChoice.Reload;
begin
  if FWatched then
  begin
    Ask;
  end;
end;

procedure TAtlasAudienceChoice.AccessChanged;
begin
  Inc(FAccess);
  FReading := False;
  FLoaded := False;
  FNoGroups := False;
  FKnown := nil;
  Changed;
  Reload;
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

procedure TAtlasAudienceChoices.FollowDefaults;
var
  mChoice: IAtlasAudienceChoice;
begin
  for mChoice in FItems.Values do
  begin
    mChoice.FollowDefault;
  end;
end;

procedure TAtlasAudienceChoices.Reset(const AKeep: IAtlasAudienceChoice);
var
  mChoice: IAtlasAudienceChoice;
begin
  for mChoice in FItems.Values do
  begin
    if mChoice = AKeep then
    begin
      mChoice.Hold;
    end
    else
    begin
      mChoice.Reset;
    end;
  end;
end;

procedure TAtlasAudienceChoices.Reload;
var
  mChoice: IAtlasAudienceChoice;
begin
  for mChoice in FItems.Values do
  begin
    mChoice.Reload;
  end;
end;

procedure TAtlasAudienceChoices.AccessChanged;
var
  mChoice: IAtlasAudienceChoice;
begin
  for mChoice in FItems.Values do
  begin
    mChoice.AccessChanged;
  end;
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
