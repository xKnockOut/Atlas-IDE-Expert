/// <summary>Compilermeldungen gruppieren und mit dem vorigen Build vergleichen; Verlauf der Builds je
/// Projekt.</summary>
/// <remarks>
/// Compilermeldungen gruppieren und vergleichen (#518), ohne VCL und Open Tools API:
/// - TAtlasBuildHistory merkt sich je Projekt die letzten 20 Builds (Zeit, Dauer, Ergebnis, Zahl der Fehler, Warnungen
///   und Hinweise) und von jedem Ziel (Plattform und Konfiguration) die Meldungen der letzten beiden Builds. Mehr
///   braucht der Vergleich nicht; ältere Builds behalten nur ihre Zahlen.
/// - Report macht aus dem Stand je Ziel den Bericht: Die Meldungen aller Ziele stehen einmal, mit der Liste der Ziele,
///   in denen sie vorkommen (dieselbe Warnung für Win32 und Win64). Gegen den vorigen Build desselben Ziels sind
///   Meldungen „neu“; Meldungen des vorigen Builds, die nicht mehr vorkommen, stehen als „behoben“ in einer eigenen
///   Gruppe. Gruppiert wird nach Unit, Meldungsnummer oder Schweregrad; Filter und Suche wirken auf alles.
/// Die Gleichheit einer Meldung zwischen zwei Builds bestimmen Datei, Nummer und Text, nicht die Zeile: Eine Warnung,
/// die nur wandert, weil davor Zeilen dazukamen, ist weder neu noch behoben. Kommt dieselbe Meldung in einer Datei
/// mehrfach vor, zählen die Vorkommen; jedes über die Zahl im vorigen Build hinaus ist neu.
/// Info-Meldungen (keine Warnung, kein Hinweis, kein Fehler) bleiben außen vor.
/// </remarks>
unit Atlas.IDE.Build.Framework.BuildReport.History;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.Framework.BuildReport.Contract;

type
  TAtlasBuildHistory = class
  public const
    /// <summary>Builds je Projekt im Verlauf.</summary>
    cMaxBuilds = 20;
    /// <summary>Projekte mit Verlauf; darüber fällt das mit dem ältesten letzten Build weg.</summary>
    cMaxProjects = 8;
    /// <summary>Builds je Ziel, deren Meldungen bleiben.</summary>
    cKeptMessages = 2;
  private
    /// <summary>Älteste zuerst.</summary>
    FBuilds: TList<TAtlasBuildRecord>;
    FRoutineStart: TAtlasRoutineStart;
    /// <summary>Nur die jüngsten Builds des Projekts AProject behalten.</summary>
    procedure DropOldBuilds(const AProject: string);
    /// <summary>Meldungen nur der jüngsten Builds von Projekt AProject und Ziel ATarget behalten.</summary>
    procedure DropOldMessages(const AProject, ATarget: string);
    /// <summary>Nur die Projekte mit den jüngsten Builds behalten; die übrigen fallen ganz weg.</summary>
    procedure DropOldProjects;
  public
    /// <summary>Leerer Verlauf.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Einen Build eintragen; der Verlauf bleibt auf cMaxBuilds je Projekt, die Meldungen auf die letzten
    /// beiden je Ziel beschränkt.</summary>
    procedure Add(const ARecord: TAtlasBuildRecord);
    /// <summary>Projekte mit Verlauf, das mit dem jüngsten Build zuerst.</summary>
    function Projects: TArray<string>;
    /// <summary>Builds von AProject, der jüngste zuerst.</summary>
    function Builds(const AProject: string): TArray<TAtlasBuildRecord>;
    /// <summary>Bericht zum Stand von AProject: der jüngste Build jedes Ziels gegen den davor.</summary>
    function Report(const AProject: string; AGrouping: TAtlasMessageGrouping;
      const AFilter: TAtlasReportFilter): TAtlasMessageReport;
    /// <summary>Wo eine Routine beginnt (#560): Der Bericht erkennt damit Folgefehler in derselben Routine; nil = nur
    /// nach der Nummer der Meldung.</summary>
    property RoutineStart: TAtlasRoutineStart read FRoutineStart write FRoutineStart;
    /// <summary>Dauer als „3,4 s“ bzw. „1:23 min“; ADecimal ist das Dezimalzeichen.</summary>
    class function DurationText(AMs: Int64; ADecimal: Char): string; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Messages,
  Atlas.IDE.Build.Framework.BuildReport.Internals.FollowUps;

const
  cMsPerTenth = 100;
  cMsPerSecond = 1000;
  cSecondsPerMinute = 60;
  cMsPerMinute = cMsPerSecond * cSecondsPerMinute;
  /// <summary>Dauer unter einer Minute: Sekunden, Dezimalzeichen, Zehntel.</summary>
  cSecondsFormat = '%d%s%d s';
  /// <summary>Dauer ab einer Minute: Minuten und Sekunden.</summary>
  cMinutesFormat = '%d:%.2d min';

type
  /// <summary>Stand eines Ziels: der jüngste Build und der davor.</summary>
  TTargetState = record
    Current: TAtlasBuildRecord;
    Previous: TAtlasBuildRecord;
    HasPrevious: Boolean;
    /// <summary>Anzeigename des Ziels.</summary>
    Name: string;
  end;

  /// <summary>Meldungen mehrerer Ziele zusammenführen: Dieselbe Meldung (Datei, Zeile, Spalte, Nummer, Text) steht
  /// einmal, mit allen Zielen.</summary>
  TItemMerge = class
  private
    FItems: TList<TAtlasReportItem>;
    FIndex: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const AMessage: TAtlasCompilerMessage; const ATarget: string; AChange: TAtlasMessageChange);
    function ToArray: TArray<TAtlasReportItem>;
  end;

  /// <summary>Anzahl je Meldung (Datei, Nummer, Text) in einem Build.</summary>
  TOccurrences = class
  private
    FCounts: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Zählt eine Meldung mehr; liefert die Zahl der Vorkommen bis hier.</summary>
    function Count(const AMessage: TAtlasCompilerMessage): Integer;
    /// <summary>Vorkommen, ohne zu zählen.</summary>
    function Peek(const AMessage: TAtlasCompilerMessage): Integer;
    procedure Clear;
  end;

function IdentityOf(const AMessage: TAtlasCompilerMessage): string;
begin
  Result := TPathKeys.KeyOf(AMessage.FileName) + #1 + AnsiUpperCase(AMessage.Code) + #1 + AMessage.Text;
end;

function PlaceOf(const AMessage: TAtlasCompilerMessage): string;
begin
  Result := IdentityOf(AMessage) + #1 + IntToStr(AMessage.Line) + #1 + IntToStr(AMessage.Column) + #1 +
    IntToStr(Ord(AMessage.Severity));
end;

function CompareMessages(const ALeft, ARight: TAtlasCompilerMessage): Integer;
begin
  Result := CompareStr(TPathKeys.KeyOf(ALeft.FileName), TPathKeys.KeyOf(ARight.FileName));
  if Result = 0 then
  begin
    Result := ALeft.Line - ARight.Line;
  end;
  if Result = 0 then
  begin
    Result := ALeft.Column - ARight.Column;
  end;
  if Result = 0 then
  begin
    Result := CompareStr(AnsiUpperCase(ALeft.Code), AnsiUpperCase(ARight.Code));
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Text, ARight.Text);
  end;
end;

/// <summary>Fehler, Warnungen und Hinweise nach Datei und Position.</summary>
function Relevant(const AMessages: TArray<TAtlasCompilerMessage>): TArray<TAtlasCompilerMessage>;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := nil;
  for mMessage in AMessages do
  begin
    if mMessage.Severity <> TAtlasCompilerSeverity.Info then
    begin
      Result := Result + [mMessage];
    end;
  end;
  TArray.Sort<TAtlasCompilerMessage>(Result, TComparer<TAtlasCompilerMessage>.Construct(CompareMessages));
end;

{ TItemMerge }

constructor TItemMerge.Create;
begin
  inherited Create;
  FItems := TList<TAtlasReportItem>.Create;
  FIndex := TDictionary<string, Integer>.Create;
end;

destructor TItemMerge.Destroy;
begin
  FIndex.Free;
  FItems.Free;
  inherited;
end;

procedure TItemMerge.Add(const AMessage: TAtlasCompilerMessage; const ATarget: string; AChange: TAtlasMessageChange);
var
  mPosition: Integer;
  mItem: TAtlasReportItem;
  mTarget: string;
  mKnown: Boolean;
begin
  if not FIndex.TryGetValue(PlaceOf(AMessage), mPosition) then
  begin
    mItem := Default(TAtlasReportItem);
    mItem.Message := AMessage;
    mItem.Targets := TArray<string>.Create(ATarget);
    mItem.Change := AChange;
    FIndex.Add(PlaceOf(AMessage), FItems.Add(mItem));
    Exit;
  end;
  mItem := FItems[mPosition];
  mKnown := False;
  for mTarget in mItem.Targets do
  begin
    mKnown := mKnown or (mTarget = ATarget);
  end;
  if not mKnown then
  begin
    mItem.Targets := mItem.Targets + [ATarget];
    TArray.Sort<string>(mItem.Targets);
  end;
  if AChange = TAtlasMessageChange.Added then
  begin
    mItem.Change := AChange;
  end;
  FItems[mPosition] := mItem;
end;

function TItemMerge.ToArray: TArray<TAtlasReportItem>;
begin
  Result := FItems.ToArray;
end;

{ TOccurrences }

constructor TOccurrences.Create;
begin
  inherited Create;
  FCounts := TDictionary<string, Integer>.Create;
end;

destructor TOccurrences.Destroy;
begin
  FCounts.Free;
  inherited;
end;

procedure TOccurrences.Clear;
begin
  FCounts.Clear;
end;

function TOccurrences.Peek(const AMessage: TAtlasCompilerMessage): Integer;
var
  mCount: Integer;
begin
  mCount := 0;
  if FCounts.TryGetValue(IdentityOf(AMessage), mCount) then
  begin
    Result := mCount;
  end
  else
  begin
    Result := 0;
  end;
end;

function TOccurrences.Count(const AMessage: TAtlasCompilerMessage): Integer;
begin
  Result := Peek(AMessage) + 1;
  FCounts.AddOrSetValue(IdentityOf(AMessage), Result);
end;

{ TAtlasBuildHistory }

constructor TAtlasBuildHistory.Create;
begin
  inherited Create;
  FBuilds := TList<TAtlasBuildRecord>.Create;
end;

destructor TAtlasBuildHistory.Destroy;
begin
  FBuilds.Free;
  inherited;
end;

procedure TAtlasBuildHistory.DropOldBuilds(const AProject: string);
var
  mIndex, mCount: Integer;
begin
  mCount := 0;
  for mIndex := FBuilds.Count - 1 downto 0 do
  begin
    if TPathKeys.Same(FBuilds[mIndex].Project, AProject) then
    begin
      Inc(mCount);
      if mCount > cMaxBuilds then
      begin
        FBuilds.Delete(mIndex);
      end;
    end;
  end;
end;

procedure TAtlasBuildHistory.DropOldMessages(const AProject, ATarget: string);
var
  mIndex, mCount: Integer;
  mBuild: TAtlasBuildRecord;
begin
  mCount := 0;
  for mIndex := FBuilds.Count - 1 downto 0 do
  begin
    if TPathKeys.Same(FBuilds[mIndex].Project, AProject) and (FBuilds[mIndex].Target = ATarget) then
    begin
      Inc(mCount);
      if mCount > cKeptMessages then
      begin
        mBuild := FBuilds[mIndex];
        mBuild.Messages := nil;
        FBuilds[mIndex] := mBuild;
      end;
    end;
  end;
end;

procedure TAtlasBuildHistory.DropOldProjects;
var
  mProjects: TArray<string>;
  mOldest: string;
  mIndex: Integer;
begin
  mProjects := Projects;
  while Length(mProjects) > cMaxProjects do
  begin
    // Der letzte der Liste hat den ältesten jüngsten Build.
    mOldest := mProjects[High(mProjects)];
    for mIndex := FBuilds.Count - 1 downto 0 do
    begin
      if TPathKeys.Same(FBuilds[mIndex].Project, mOldest) then
      begin
        FBuilds.Delete(mIndex);
      end;
    end;
    SetLength(mProjects, Length(mProjects) - 1);
  end;
end;

procedure TAtlasBuildHistory.Add(const ARecord: TAtlasBuildRecord);
begin
  FBuilds.Add(ARecord);
  DropOldBuilds(ARecord.Project);
  DropOldMessages(ARecord.Project, ARecord.Target);
  DropOldProjects;
end;

function TAtlasBuildHistory.Projects: TArray<string>;
var
  mIndex: Integer;
  mProject: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mIndex := FBuilds.Count - 1 downto 0 do
  begin
    mKnown := False;
    for mProject in Result do
    begin
      mKnown := mKnown or TPathKeys.Same(mProject, FBuilds[mIndex].Project);
    end;
    if not mKnown then
    begin
      Result := Result + [FBuilds[mIndex].Project];
    end;
  end;
end;

function TAtlasBuildHistory.Builds(const AProject: string): TArray<TAtlasBuildRecord>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := FBuilds.Count - 1 downto 0 do
  begin
    if TPathKeys.Same(FBuilds[mIndex].Project, AProject) then
    begin
      Result := Result + [FBuilds[mIndex]];
    end;
  end;
end;

class function TAtlasBuildHistory.DurationText(AMs: Int64; ADecimal: Char): string;
var
  mSeconds: Int64;
begin
  if AMs < 0 then
  begin
    AMs := 0;
  end;
  if AMs < cMsPerMinute then
  begin
    Result := Format(cSecondsFormat, [AMs div cMsPerSecond, ADecimal, (AMs mod cMsPerSecond) div cMsPerTenth]);
    Exit;
  end;
  mSeconds := (AMs + cMsPerSecond div 2) div cMsPerSecond;
  Result := Format(cMinutesFormat, [mSeconds div cSecondsPerMinute, mSeconds mod cSecondsPerMinute]);
end;

/// <summary>Index des jüngsten Builds von AProject und ATarget vor Index ABefore; -1 ohne.</summary>
function IndexOfLatest(const ABuilds: TList<TAtlasBuildRecord>; const AProject, ATarget: string;
  ABefore: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := Min(ABefore, ABuilds.Count) - 1 downto 0 do
  begin
    if TPathKeys.Same(ABuilds[mIndex].Project, AProject) and (ABuilds[mIndex].Target = ATarget) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Namen der Ziele: die Plattform, bei mehr als einer Konfiguration mit ihr.</summary>
function TargetLabels(const ACurrent: TArray<TAtlasBuildRecord>): TArray<string>;
var
  mIndex: Integer;
  mSame: Boolean;
begin
  mSame := True;
  for mIndex := 1 to High(ACurrent) do
  begin
    mSame := mSame and AnsiSameText(ACurrent[mIndex].Configuration, ACurrent[0].Configuration);
  end;
  SetLength(Result, Length(ACurrent));
  for mIndex := 0 to High(ACurrent) do
  begin
    if mSame then
    begin
      Result[mIndex] := ACurrent[mIndex].Platform;
    end
    else
    begin
      Result[mIndex] := Trim(ACurrent[mIndex].Platform + ' ' + ACurrent[mIndex].Configuration);
    end;
  end;
end;

/// <summary>Die Meldungen eines Ziels gegen den Build davor: jede über die Zahl im vorigen Build hinaus ist neu, jede
/// über die Zahl im jetzigen hinaus im vorigen ist behoben.</summary>
procedure CompareTarget(const AState: TTargetState; const AItems, AFixed: TItemMerge);
var
  mCurrent, mPrevious: TArray<TAtlasCompilerMessage>;
  mMessage: TAtlasCompilerMessage;
  mBefore, mNow, mSeen: TOccurrences;
  mAdded: Boolean;
begin
  mCurrent := Relevant(AState.Current.Messages);
  mPrevious := nil;
  if AState.HasPrevious then
  begin
    mPrevious := Relevant(AState.Previous.Messages);
  end;
  mBefore := nil;
  mNow := nil;
  mSeen := nil;
  try
    mBefore := TOccurrences.Create;
    mNow := TOccurrences.Create;
    mSeen := TOccurrences.Create;
    for mMessage in mPrevious do
    begin
      mBefore.Count(mMessage);
    end;
    for mMessage in mCurrent do
    begin
      mNow.Count(mMessage);
    end;
    for mMessage in mCurrent do
    begin
      mAdded := AState.HasPrevious and (mSeen.Count(mMessage) > mBefore.Peek(mMessage));
      if mAdded then
      begin
        AItems.Add(mMessage, AState.Name, TAtlasMessageChange.Added);
      end
      else
      begin
        AItems.Add(mMessage, AState.Name, TAtlasMessageChange.Unchanged);
      end;
    end;
    mSeen.Clear;
    for mMessage in mPrevious do
    begin
      if mSeen.Count(mMessage) > mNow.Peek(mMessage) then
      begin
        AFixed.Add(mMessage, AState.Name, TAtlasMessageChange.Fixed);
      end;
    end;
  finally
    mSeen.Free;
    mNow.Free;
    mBefore.Free;
  end;
end;

function GroupKeyOf(AGrouping: TAtlasMessageGrouping; const AItem: TAtlasReportItem): string;
begin
  case AGrouping of
    TAtlasMessageGrouping.ByUnit: Result := TPathKeys.KeyOf(AItem.Message.FileName);
    TAtlasMessageGrouping.ByCode: Result := AnsiUpperCase(AItem.Message.Code);
  else
    Result := IntToStr(Ord(AItem.Message.Severity));
  end;
end;

function GroupTitleOf(AGrouping: TAtlasMessageGrouping; const AItem: TAtlasReportItem): string;
begin
  case AGrouping of
    TAtlasMessageGrouping.ByUnit: Result := TAtlasCompilerMessages.PlainFileName(AItem.Message.FileName);
    TAtlasMessageGrouping.ByCode: Result := AnsiUpperCase(AItem.Message.Code);
  else
    Result := TAtlasCompilerMessages.SeverityText(AItem.Message.Severity);
  end;
end;

function CompareItems(const ALeft, ARight: TAtlasReportItem): Integer;
begin
  Result := CompareMessages(ALeft.Message, ARight.Message);
end;

function CompareGroups(const ALeft, ARight: TAtlasReportGroup; AGrouping: TAtlasMessageGrouping): Integer;
begin
  if AGrouping = TAtlasMessageGrouping.BySeverity then
  begin
    // Der schwerste Grad zuerst.
    Result := Ord(ARight.Severity) - Ord(ALeft.Severity);
    Exit;
  end;
  Result := CompareText(ALeft.Title, ARight.Title);
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Key, ARight.Key);
  end;
end;

function GroupItems(const AItems: TArray<TAtlasReportItem>; AGrouping: TAtlasMessageGrouping):
  TArray<TAtlasReportGroup>;
var
  mGroups: TList<TAtlasReportGroup>;
  mIndex: TDictionary<string, Integer>;
  mItem: TAtlasReportItem;
  mGroup: TAtlasReportGroup;
  mPosition: Integer;
begin
  mGroups := TList<TAtlasReportGroup>.Create;
  mIndex := TDictionary<string, Integer>.Create;
  try
    for mItem in AItems do
    begin
      if not mIndex.TryGetValue(GroupKeyOf(AGrouping, mItem), mPosition) then
      begin
        mGroup := Default(TAtlasReportGroup);
        mGroup.Key := GroupKeyOf(AGrouping, mItem);
        mGroup.Title := GroupTitleOf(AGrouping, mItem);
        mPosition := mGroups.Add(mGroup);
        mIndex.Add(mGroup.Key, mPosition);
      end;
      mGroup := mGroups[mPosition];
      mGroup.Items := mGroup.Items + [mItem];
      if mItem.Message.Severity > mGroup.Severity then
      begin
        mGroup.Severity := mItem.Message.Severity;
      end;
      mGroups[mPosition] := mGroup;
    end;
    for mPosition := 0 to mGroups.Count - 1 do
    begin
      mGroup := mGroups[mPosition];
      TArray.Sort<TAtlasReportItem>(mGroup.Items, TComparer<TAtlasReportItem>.Construct(CompareItems));
      mGroups[mPosition] := mGroup;
    end;
    mGroups.Sort(TComparer<TAtlasReportGroup>.Construct(
      function(const ALeft, ARight: TAtlasReportGroup): Integer
      begin
        Result := CompareGroups(ALeft, ARight, AGrouping);
      end));
    Result := mGroups.ToArray;
  finally
    mIndex.Free;
    mGroups.Free;
  end;
end;

function Filtered(const AItems: TArray<TAtlasReportItem>; const AFilter: TAtlasReportFilter):
  TArray<TAtlasReportItem>;
var
  mItem: TAtlasReportItem;
begin
  Result := nil;
  for mItem in AItems do
  begin
    if AFilter.Accepts(mItem) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

/// <summary>Der jüngste Build jedes Ziels von AProject und der davor, mit den Namen der Ziele.</summary>
function TargetStates(const ABuilds: TList<TAtlasBuildRecord>; const AProject: string): TArray<TTargetState>;
var
  mIndex, mBefore: Integer;
  mState: TTargetState;
  mTarget: string;
  mSeen: TArray<string>;
  mKnown: Boolean;
  mLabels: TArray<string>;
  mCurrent: TArray<TAtlasBuildRecord>;
begin
  Result := nil;
  mSeen := nil;
  mCurrent := nil;
  for mIndex := ABuilds.Count - 1 downto 0 do
  begin
    mKnown := not TPathKeys.Same(ABuilds[mIndex].Project, AProject);
    for mTarget in mSeen do
    begin
      mKnown := mKnown or (mTarget = ABuilds[mIndex].Target);
    end;
    if mKnown then
    begin
      Continue;
    end;
    mSeen := mSeen + [ABuilds[mIndex].Target];
    mBefore := IndexOfLatest(ABuilds, AProject, ABuilds[mIndex].Target, mIndex);
    mState := Default(TTargetState);
    mState.Current := ABuilds[mIndex];
    mState.HasPrevious := mBefore >= 0;
    if mState.HasPrevious then
    begin
      mState.Previous := ABuilds[mBefore];
    end;
    Result := Result + [mState];
    mCurrent := mCurrent + [mState.Current];
  end;
  mLabels := TargetLabels(mCurrent);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Name := mLabels[mIndex];
  end;
end;

/// <summary>Zeiten, Ziele und Vergleichbarkeit des Berichts aus den Zielen.</summary>
procedure FillHeader(var AReport: TAtlasMessageReport; const AStates: TArray<TTargetState>);
var
  mState: TTargetState;
begin
  AReport.Targets := nil;
  for mState in AStates do
  begin
    AReport.Targets := AReport.Targets + [mState.Name];
    AReport.Comparable := AReport.Comparable or mState.HasPrevious;
    if mState.Current.Time > AReport.CurrentTime then
    begin
      AReport.CurrentTime := mState.Current.Time;
    end;
    if mState.HasPrevious and (mState.Previous.Time > AReport.PreviousTime) then
    begin
      AReport.PreviousTime := mState.Previous.Time;
    end;
  end;
end;

function TAtlasBuildHistory.Report(const AProject: string; AGrouping: TAtlasMessageGrouping;
  const AFilter: TAtlasReportFilter): TAtlasMessageReport;
var
  mStates: TArray<TTargetState>;
  mState: TTargetState;
  mItems, mFixed: TItemMerge;
  mAll, mFixedAll: TArray<TAtlasReportItem>;
  mItem: TAtlasReportItem;
begin
  Result := Default(TAtlasMessageReport);
  Result.Project := AProject;
  Result.Grouping := AGrouping;
  mStates := TargetStates(FBuilds, AProject);
  FillHeader(Result, mStates);
  mItems := nil;
  mFixed := nil;
  try
    mItems := TItemMerge.Create;
    mFixed := TItemMerge.Create;
    for mState in mStates do
    begin
      CompareTarget(mState, mItems, mFixed);
    end;
    mAll := mItems.ToArray;
    mFixedAll := mFixed.ToArray;
  finally
    mFixed.Free;
    mItems.Free;
  end;
  Result.Total := Length(mAll);
  Result.FixedCount := Length(mFixedAll);
  // Folgefehler aus allen Meldungen des Stands, nicht aus den gefilterten: Die Ursache kann ausgeblendet sein.
  TAtlasFollowUps.Mark(mAll, FRoutineStart);
  for mItem in mAll do
  begin
    if mItem.Change = TAtlasMessageChange.Added then
    begin
      Inc(Result.AddedCount);
    end;
    if mItem.FollowUp.IsFollowUp then
    begin
      Inc(Result.FollowUpCount);
    end;
  end;
  mAll := Filtered(mAll, AFilter);
  Result.Shown := Length(mAll);
  Result.Groups := GroupItems(mAll, AGrouping);
  Result.Fixed := Filtered(mFixedAll, AFilter);
  TArray.Sort<TAtlasReportItem>(Result.Fixed, TComparer<TAtlasReportItem>.Construct(CompareItems));
end;

end.
