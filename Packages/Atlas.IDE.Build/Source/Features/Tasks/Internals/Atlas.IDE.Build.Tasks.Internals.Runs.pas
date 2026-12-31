/// <summary>Läufe von Projektaufgaben ohne VCL und Open Tools API: Ergebnis, Entscheidung vor dem Build und
/// Verlauf.</summary>
/// <remarks>
/// Läufe von Projektaufgaben (#900), ohne VCL und Open Tools API:
/// - Die Zerlegung der Ausgabe in Zeilen (UTF-8, sonst Codepage der Konsole)
///   steht in Base (TAtlasOutputLines, Atlas.Plugin.Processes.OutputLines), weil
///   auch die angedockte Konsolenausgabe des Debuggers (#581) sie braucht.
/// - TAtlasTaskRun: Ergebnis eines Laufs mit Ausgabe, Befunden, Exit-Code,
///   Dauer und Ausgang (fertig, Programm fehlt, Start fehlgeschlagen,
///   Zeitlimit, abgebrochen).
/// - TAtlasTaskGate: Entscheidung vor dem Build. warn bricht nie ab; block
///   bricht ab, wenn eine Aufgabe nicht sauber endet (Exit-Code ≠ 0, nicht
///   gestartet, Zeitlimit, abgebrochen) oder Befunde der Schwere error hat.
/// - TAtlasTaskHistory: letzter Lauf je Aufgabe und ausgeblendete Aufgaben je
///   Projekt, als JSON für %APPDATA%\Atlas\tasks.json (Statusfeld #591,
///   Auswahl „Aufgabe ausführen …“, Problemliste).</remarks>
unit Atlas.IDE.Build.Tasks.Internals.Runs;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Build.Tasks.Contract;

type
  TAtlasTaskGateEntry = record
    Mode: TAtlasTaskBeforeBuild;
    Run: TAtlasTaskRun;
  end;

  TAtlasTaskGateDecision = record
    /// <summary>Build abbrechen.</summary>
    Block: Boolean;
    /// <summary>Läufe, die mit block den Abbruch verursachen.</summary>
    Blocking: TArray<TAtlasTaskRun>;
    /// <summary>Läufe mit warn, die nicht sauber enden oder Befunde haben (nur Meldung).</summary>
    Warnings: TArray<TAtlasTaskRun>;
  end;

  TAtlasTaskGate = class
  public
    /// <summary>Verursacht ARun bei block einen Abbruch?</summary>
    class function Fails(const ARun: TAtlasTaskRun): Boolean; static;
    /// <summary>Entscheidet aus den Einträgen AEntries, welche Läufe den Build sperren und welche warnen.</summary>
    class function Decide(const AEntries: TArray<TAtlasTaskGateEntry>): TAtlasTaskGateDecision; static;
  end;

  /// <summary>Letzter Lauf einer Aufgabe ohne Ausgabe (für Statusfeld und Auswahl).</summary>
  TAtlasTaskLastRun = record
    Name: string;
    Outcome: TAtlasTaskOutcome;
    ExitCode: Integer;
    Counts: TAtlasTaskCounts;
    DurationMs: Int64;
    FinishedAt: TDateTime;
    /// <summary>Letzter Lauf aus dem Ergebnis ARun.</summary>
    class function From(const ARun: TAtlasTaskRun): TAtlasTaskLastRun; static;
    /// <summary>Ist der Lauf fertig, mit Exit-Code 0 und ohne Fehler?</summary>
    function Passed: Boolean;
  end;

  TAtlasTaskHistory = class
  public const
    cFileName = 'tasks.json';
    cFormatVersion = 1;
    cMaxProjects = 50;
  private type
    TProject = class
      FKey: string;
      FLast: TArray<TAtlasTaskLastRun>;
      FHidden: TArray<string>;
      FUsed: TDateTime;
    end;
  private
    FProjects: TObjectList<TProject>;
    /// <summary>Verlauf des Projekts AProject; nil ohne.</summary>
    function Find(const AProject: string): TProject;
    /// <summary>Verlauf des Projekts AProject; legt ihn an und verdrängt bei voller Liste den am längsten
    /// unbenutzten.</summary>
    function Ensure(const AProject: string): TProject;
  public
    /// <summary>Legt einen leeren Verlauf an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Schlüssel des Projekts AProject (klein, mit Backslashes).</summary>
    class function Key(const AProject: string): string; static;
    /// <summary>Leert den Verlauf.</summary>
    procedure Clear;
    /// <summary>Letzter Lauf von ARun.Name im Projekt AProject merken.</summary>
    procedure Remember(const AProject: string; const ARun: TAtlasTaskRun);
    /// <summary>Letzter Lauf von AName im Projekt AProject in ARun; False ohne.</summary>
    function LastRun(const AProject, AName: string; out ARun: TAtlasTaskLastRun): Boolean;
    /// <summary>Letzte Läufe aller Aufgaben des Projekts AProject.</summary>
    function LastRuns(const AProject: string): TArray<TAtlasTaskLastRun>;
    /// <summary>Sind die Befunde der Aufgabe AName im Projekt AProject ausgeblendet?</summary>
    function IsHidden(const AProject, AName: string): Boolean;
    /// <summary>Blendet die Befunde der Aufgabe AName im Projekt AProject aus (AHidden) oder ein.</summary>
    procedure SetHidden(const AProject, AName: string; AHidden: Boolean);
    /// <summary>Namen der Aufgaben des Projekts AProject mit ausgeblendeten Befunden.</summary>
    function HiddenNames(const AProject: string): TArray<string>;
    /// <summary>Verlauf als JSON.</summary>
    function ToJson: string;
    /// <summary>Übernimmt AText; False bei ungültigem Text (die Ablage bleibt leer).</summary>
    function FromJson(const AText: string): Boolean;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Text.Json;

{ TAtlasTaskGate }

class function TAtlasTaskGate.Fails(const ARun: TAtlasTaskRun): Boolean;
begin
  Result := not ARun.Passed;
end;

class function TAtlasTaskGate.Decide(const AEntries: TArray<TAtlasTaskGateEntry>): TAtlasTaskGateDecision;
var
  mEntry: TAtlasTaskGateEntry;
begin
  Result := Default(TAtlasTaskGateDecision);
  for mEntry in AEntries do
    case mEntry.Mode of
      TAtlasTaskBeforeBuild.Block:
        if Fails(mEntry.Run) then
        begin
          Result.Blocking := Result.Blocking + [mEntry.Run];
        end;
      TAtlasTaskBeforeBuild.Warn:
        if Fails(mEntry.Run) or (mEntry.Run.Counts.Total > 0) then
        begin
          Result.Warnings := Result.Warnings + [mEntry.Run];
        end;
      TAtlasTaskBeforeBuild.Off: ;
    end;
  Result.Block := Length(Result.Blocking) > 0;
end;

{ TAtlasTaskLastRun }

class function TAtlasTaskLastRun.From(const ARun: TAtlasTaskRun): TAtlasTaskLastRun;
begin
  Result.Name := ARun.Name;
  Result.Outcome := ARun.Outcome;
  Result.ExitCode := ARun.ExitCode;
  Result.Counts := ARun.Counts;
  Result.DurationMs := ARun.DurationMs;
  Result.FinishedAt := ARun.FinishedAt;
end;

function TAtlasTaskLastRun.Passed: Boolean;
begin
  Result := (Outcome = TAtlasTaskOutcome.Finished) and (ExitCode = 0) and (Counts.Errors = 0);
end;

{ TAtlasTaskHistory }

const
  cOutcomeNames: array[TAtlasTaskOutcome] of string = ('finished', 'programMissing', 'startFailed', 'timedOut',
    'cancelled');

{ TAtlasTaskHistory }

constructor TAtlasTaskHistory.Create;
begin
  inherited Create;
  FProjects := TObjectList<TProject>.Create(True);
end;

destructor TAtlasTaskHistory.Destroy;
begin
  FProjects.Free;
  inherited Destroy;
end;

function TAtlasTaskHistory.Find(const AProject: string): TProject;
var
  mProject: TProject;
  mWanted: string;
begin
  mWanted := Key(AProject);
  for mProject in FProjects do
  begin
    if mProject.FKey = mWanted then
    begin
      Exit(mProject);
    end;
  end;
  Result := nil;
end;

function TAtlasTaskHistory.Ensure(const AProject: string): TProject;
var
  mOldest, mIndex: Integer;
begin
  Result := Find(AProject);
  if Result <> nil then
  begin
    Exit;
  end;
  // Höchstens MaxProjects: das am längsten nicht benutzte fällt weg.
  if FProjects.Count >= cMaxProjects then
  begin
    mOldest := 0;
    for mIndex := 1 to FProjects.Count - 1 do
    begin
      if FProjects[mIndex].FUsed < FProjects[mOldest].FUsed then
      begin
        mOldest := mIndex;
      end;
    end;
    FProjects.Delete(mOldest);
  end;
  Result := TProject.Create;
  Result.FKey := Key(AProject);
  FProjects.Add(Result);
end;

class function TAtlasTaskHistory.Key(const AProject: string): string;
begin
  Result := AnsiLowerCase(StringReplace(Trim(AProject), '/', '\', [rfReplaceAll]));
end;

procedure TAtlasTaskHistory.Clear;
begin
  FProjects.Clear;
end;

procedure TAtlasTaskHistory.Remember(const AProject: string; const ARun: TAtlasTaskRun);
var
  mProject: TProject;
  mIndex: Integer;
begin
  mProject := Ensure(AProject);
  mProject.FUsed := ARun.FinishedAt;
  for mIndex := 0 to High(mProject.FLast) do
  begin
    if SameText(mProject.FLast[mIndex].Name, ARun.Name) then
    begin
      mProject.FLast[mIndex] := TAtlasTaskLastRun.From(ARun);
      Exit;
    end;
  end;
  mProject.FLast := mProject.FLast + [TAtlasTaskLastRun.From(ARun)];
end;

function TAtlasTaskHistory.LastRun(const AProject, AName: string; out ARun: TAtlasTaskLastRun): Boolean;
var
  mProject: TProject;
  mRun: TAtlasTaskLastRun;
begin
  ARun := Default(TAtlasTaskLastRun);
  mProject := Find(AProject);
  if mProject <> nil then
  begin
    for mRun in mProject.FLast do
    begin
      if SameText(mRun.Name, AName) then
      begin
        ARun := mRun;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TAtlasTaskHistory.LastRuns(const AProject: string): TArray<TAtlasTaskLastRun>;
var
  mProject: TProject;
begin
  Result := nil;
  mProject := Find(AProject);
  if mProject <> nil then
  begin
    Result := Copy(mProject.FLast);
  end;
end;

function TAtlasTaskHistory.IsHidden(const AProject, AName: string): Boolean;
var
  mName: string;
begin
  for mName in HiddenNames(AProject) do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasTaskHistory.SetHidden(const AProject, AName: string; AHidden: Boolean);
var
  mProject: TProject;
  mKept: TArray<string>;
  mName: string;
begin
  if IsHidden(AProject, AName) = AHidden then
  begin
    Exit;
  end;
  mProject := Ensure(AProject);
  if AHidden then
  begin
    mProject.FHidden := mProject.FHidden + [AName];
    Exit;
  end;
  mKept := nil;
  for mName in mProject.FHidden do
  begin
    if not SameText(mName, AName) then
    begin
      mKept := mKept + [mName];
    end;
  end;
  mProject.FHidden := mKept;
end;

function TAtlasTaskHistory.HiddenNames(const AProject: string): TArray<string>;
var
  mProject: TProject;
begin
  Result := nil;
  mProject := Find(AProject);
  if mProject <> nil then
  begin
    Result := Copy(mProject.FHidden);
  end;
end;

function TAtlasTaskHistory.ToJson: string;
var
  mRoot, mProjects, mItem, mLast, mRunObject: TJSONObject;
  mHidden: TJSONArray;
  mProject: TProject;
  mRun: TAtlasTaskLastRun;
  mName: string;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormatVersion));
    mProjects := TJSONObject.Create;
    mRoot.AddPair('projects', mProjects);
    for mProject in FProjects do
    begin
      mItem := TJSONObject.Create;
      mProjects.AddPair(mProject.FKey, mItem);
      mItem.AddPair('used', DateToISO8601(mProject.FUsed, False));
      mHidden := TJSONArray.Create;
      for mName in mProject.FHidden do
      begin
        mHidden.Add(mName);
      end;
      mItem.AddPair('hidden', mHidden);
      mLast := TJSONObject.Create;
      mItem.AddPair('last', mLast);
      for mRun in mProject.FLast do
      begin
        mRunObject := TJSONObject.Create;
        mRunObject.AddPair('outcome', cOutcomeNames[mRun.Outcome]);
        mRunObject.AddPair('exitCode', TJSONNumber.Create(mRun.ExitCode));
        mRunObject.AddPair('errors', TJSONNumber.Create(mRun.Counts.Errors));
        mRunObject.AddPair('warnings', TJSONNumber.Create(mRun.Counts.Warnings));
        mRunObject.AddPair('infos', TJSONNumber.Create(mRun.Counts.Infos));
        mRunObject.AddPair('durationMs', TJSONNumber.Create(mRun.DurationMs));
        mRunObject.AddPair('finished', DateToISO8601(mRun.FinishedAt, False));
        mLast.AddPair(mRun.Name, mRunObject);
      end;
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function ReadOutcome(AValue: TJSONValue): TAtlasTaskOutcome;
var
  mOutcome: TAtlasTaskOutcome;
begin
  Result := TAtlasTaskOutcome.Finished;
  if not (AValue is TJSONString) then
  begin
    Exit;
  end;
  for mOutcome := Low(TAtlasTaskOutcome) to High(TAtlasTaskOutcome) do
  begin
    if SameText(AValue.Value, cOutcomeNames[mOutcome]) then
    begin
      Result := mOutcome;
    end;
  end;
end;

function ReadRun(const AName: string; AObject: TJSONObject): TAtlasTaskLastRun;
begin
  Result := Default(TAtlasTaskLastRun);
  Result.Name := AName;
  Result.Outcome := ReadOutcome(AObject.GetValue('outcome'));
  Result.ExitCode := Integer(TJsonRead.Int64Or(AObject, 'exitCode', 0));
  Result.Counts.Errors := Integer(TJsonRead.Int64Or(AObject, 'errors', 0));
  Result.Counts.Warnings := Integer(TJsonRead.Int64Or(AObject, 'warnings', 0));
  Result.Counts.Infos := Integer(TJsonRead.Int64Or(AObject, 'infos', 0));
  Result.DurationMs := TJsonRead.Int64Or(AObject, 'durationMs', 0);
  Result.FinishedAt := TJsonRead.IsoTime(AObject, 'finished', False);
end;

function ReadRuns(AValue: TJSONValue): TArray<TAtlasTaskLastRun>;
var
  mPair: TJSONPair;
begin
  Result := nil;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  for mPair in TJSONObject(AValue) do
  begin
    if mPair.JsonValue is TJSONObject then
    begin
      Result := Result + [ReadRun(mPair.JsonString.Value, TJSONObject(mPair.JsonValue))];
    end;
  end;
end;

function TAtlasTaskHistory.FromJson(const AText: string): Boolean;
var
  mParsed, mProjects: TJSONValue;
  mPair: TJSONPair;
  mItem: TJSONObject;
  mProject: TProject;
begin
  Clear;
  mParsed := TJSONObject.ParseJSONValue(AText);
  try
    Result := mParsed is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mProjects := TJSONObject(mParsed).GetValue('projects');
    if not (mProjects is TJSONObject) then
    begin
      Exit;
    end;
    for mPair in TJSONObject(mProjects) do
    begin
      if not (mPair.JsonValue is TJSONObject) or (FProjects.Count >= cMaxProjects) then
      begin
        Continue;
      end;
      mItem := TJSONObject(mPair.JsonValue);
      mProject := TProject.Create;
      FProjects.Add(mProject);
      mProject.FKey := Key(mPair.JsonString.Value);
      mProject.FUsed := TJsonRead.IsoTime(mItem, 'used', False);
      mProject.FHidden := TJsonRead.Strings(mItem.GetValue('hidden'));
      mProject.FLast := ReadRuns(mItem.GetValue('last'));
    end;
  finally
    mParsed.Free;
  end;
end;

end.
