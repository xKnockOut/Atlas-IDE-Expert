/// <summary>Abschnitte setup, tests, release, gate, ci und references der Projekt-Zusammenfassung lesen und
/// schreiben.</summary>
/// <remarks>
/// Abschnitte "setup" (#759), "tests" (#69, mit den langsamsten Tests #1772),
/// "release" (#533), "gate" (#2639) und "ci" (#763) sowie die Vergleichsstände "references" im Abschnitt "build"
/// (#2637)
/// der Projekt-Zusammenfassung (#592), ohne VCL und Open Tools API: Typen,
/// Lesen aus und Schreiben nach JSON. Unbekannte Felder bleiben beim Schreiben
/// erhalten. Atlas.Plugin.Projects.Summary gibt die Typen unter gleichem Namen
/// weiter; das Format steht dort.
/// </remarks>
unit Atlas.Plugin.Projects.Summary.Sections;

interface

uses
  System.JSON,
  Atlas.Plugin.Projects.Contract.Summary;

type
  TAtlasSetupFinding = Atlas.Plugin.Projects.Contract.Summary.TAtlasSetupFinding;
  TAtlasProjectSetup = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectSetup;
  TAtlasProjectTestFailure = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectTestFailure;
  TAtlasProjectSlowTest = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectSlowTest;
  TAtlasProjectTests = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectTests;
  TAtlasProjectReleaseBuild = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectReleaseBuild;
  TAtlasProjectRelease = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectRelease;
  TAtlasProjectCi = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectCi;
  TAtlasProjectGateKind = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectGateKind;
  TAtlasProjectGateOverride = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectGateOverride;
  TAtlasProjectGate = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectGate;
  TAtlasProjectBuildReference = Atlas.Plugin.Projects.Contract.Summary.TAtlasProjectBuildReference;

  /// <summary>Lesen und Schreiben der Abschnitte; AOriginal ist der Abschnitt der gelesenen Datei (darf nil sein),
  /// seine unbekannten Felder bleiben erhalten.</summary>
  TAtlasSummarySections = class
  private
    /// <summary>Liste "slowest" des Abschnitts "tests" (#1772).</summary>
    class function SlowestOf(ASection: TJSONObject): TArray<TAtlasProjectSlowTest>; static;
    /// <summary>Liste "slowest" zu ASlowest.</summary>
    class function SlowestJson(const ASlowest: TArray<TAtlasProjectSlowTest>): TJSONArray; static;
  public
    /// <summary>Abschnitt "setup"; Empty ohne Abschnitt.</summary>
    class function SetupOf(ASection: TJSONObject): TAtlasProjectSetup; static;
    /// <summary>Abschnitt "setup" zu ASetup, mit den unbekannten Feldern aus AOriginal.</summary>
    class function SetupJson(const ASetup: TAtlasProjectSetup; AOriginal: TJSONObject): TJSONObject; static;
    /// <summary>Abschnitt "tests"; Empty ohne Abschnitt.</summary>
    class function TestsOf(ASection: TJSONObject): TAtlasProjectTests; static;
    /// <summary>Abschnitt "tests" zu ATests, mit den unbekannten Feldern aus AOriginal.</summary>
    class function TestsJson(const ATests: TAtlasProjectTests; AOriginal: TJSONObject): TJSONObject; static;
    /// <summary>Abschnitt "release"; Empty ohne Abschnitt.</summary>
    class function ReleaseOf(ASection: TJSONObject): TAtlasProjectRelease; static;
    /// <summary>Abschnitt "release" zu ARelease, mit den unbekannten Feldern aus AOriginal.</summary>
    class function ReleaseJson(const ARelease: TAtlasProjectRelease; AOriginal: TJSONObject): TJSONObject; static;
    /// <summary>Abschnitt "gate" (#2639); Empty ohne Abschnitt. Einträge ohne Grund fallen weg, die Liste ist auf
    /// cMaxOverrides begrenzt.</summary>
    class function GateOf(ASection: TJSONObject): TAtlasProjectGate; static;
    /// <summary>Abschnitt "gate" zu AGate, mit den unbekannten Feldern aus AOriginal.</summary>
    class function GateJson(const AGate: TAtlasProjectGate; AOriginal: TJSONObject): TJSONObject; static;
    /// <summary>Abschnitt "ci"; Empty ohne Abschnitt.</summary>
    class function CiOf(ASection: TJSONObject): TAtlasProjectCi; static;
    /// <summary>Abschnitt "ci" zu ACi, mit den unbekannten Feldern aus AOriginal.</summary>
    class function CiJson(const ACi: TAtlasProjectCi; AOriginal: TJSONObject): TJSONObject; static;
    /// <summary>Liste "references" des Abschnitts "build" (#2637); ASection darf nil sein. Einträge ohne Konfiguration
    /// fallen weg, Stände und Schlüssel über die Grenzen des Vertrags auch.</summary>
    class function ReferencesOf(ASection: TJSONObject): TArray<TAtlasProjectBuildReference>; static;
    /// <summary>Liste für "references"; AOriginal ist der Abschnitt "build" der gelesenen Datei (darf nil sein).
    /// </summary>
    class function ReferencesJson(const AReferences: TArray<TAtlasProjectBuildReference>;
      AOriginal: TJSONObject): TJSONArray; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.Math,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.Text.Json;

const
  cSetupKeys: array[0..2] of string = ('dismissed', 'dismissedAt', 'paths');
  cTestsKeys: array[0..10] of string = ('at', 'project', 'configuration', 'platform', 'passed', 'failed', 'errors',
    'skipped', 'durationMs', 'failures', 'slowest');
  cReleaseKeys: array[0..6] of string = ('checkedAt', 'configuration', 'platform', 'findings', 'blocked', 'rules',
    'builds');
  cGateKeys: array[0..0] of string = ('overrides');
  cOverrideKeys: array[0..5] of string = ('at', 'source', 'branch', 'commit', 'kinds', 'reason');
  cCiKeys: array[0..16] of string = ('provider', 'server', 'job', 'branch', 'attempt', 'error', 'at', 'number',
    'runId', 'workflow', 'result', 'started', 'durationMs', 'passed', 'failed', 'skipped', 'failures');
  cCiFailureKeys: array[0..1] of string = ('test', 'message');
  cReferenceKeys: array[0..7] of string = ('configuration', 'platform', 'kind', 'at', 'durationMs', 'output',
    'outputBytes', 'messages');
  cReleaseBuildKeys: array[0..6] of string = ('configuration', 'platform', 'version', 'at', 'sbomFile',
    'sbomFormat', 'sbomComponents');
  cPathsKeys: array[0..10] of string = ('at', 'files', 'unreadable', 'missingUnits', 'undefinedDefines', 'units',
    'defines', 'uncertainUnits', 'uncertainDefines', 'skippedMacros', 'hints');

/// <summary>Funde aus einem Array [{"name", "file", "line", "count"}]; Einträge ohne Namen fallen weg.</summary>
function SetupFindingsOf(AValue: TJSONValue): TArray<TAtlasSetupFinding>;
var
  mIndex: Integer;
  mItem: TJSONValue;
  mFinding: TAtlasSetupFinding;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mIndex := 0 to TJSONArray(AValue).Count - 1 do
  begin
    mItem := TJSONArray(AValue).Items[mIndex];
    if not (mItem is TJSONObject) then
    begin
      Continue;
    end;
    mFinding.Name := TJsonRead.Text(TJSONObject(mItem), 'name');
    mFinding.FileName := TJsonRead.Text(TJSONObject(mItem), 'file');
    mFinding.Line := TJsonRead.IntOr(TJSONObject(mItem), 'line', 0);
    mFinding.Count := TJsonRead.IntOr(TJSONObject(mItem), 'count', 1);
    mFinding.Uncertain := TJsonRead.Flag(TJSONObject(mItem), 'uncertain');
    mFinding.Note := TJsonRead.Text(TJSONObject(mItem), 'note');
    mFinding.Project := '';
    if (mFinding.Name <> '') and (Length(Result) < TAtlasProjectSetup.cMaxFindings) then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

function SetupFindingsJson(const AFindings: TArray<TAtlasSetupFinding>): TJSONArray;
var
  mIndex: Integer;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to High(AFindings) do
  begin
    if mIndex >= TAtlasProjectSetup.cMaxFindings then
    begin
      Break;
    end;
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('name', AFindings[mIndex].Name);
    if AFindings[mIndex].FileName <> '' then
    begin
      mItem.AddPair('file', AFindings[mIndex].FileName);
    end;
    if AFindings[mIndex].Line > 0 then
    begin
      mItem.AddPair('line', TJSONNumber.Create(AFindings[mIndex].Line));
    end;
    mItem.AddPair('count', TJSONNumber.Create(AFindings[mIndex].Count));
    if AFindings[mIndex].Uncertain then
    begin
      mItem.AddPair('uncertain', TJSONBool.Create(True));
    end;
    if AFindings[mIndex].Note <> '' then
    begin
      mItem.AddPair('note', AFindings[mIndex].Note);
    end;
  end;
end;

{ TAtlasSummarySections }

class function TAtlasSummarySections.SlowestOf(ASection: TJSONObject): TArray<TAtlasProjectSlowTest>;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mSlow: TAtlasProjectSlowTest;
begin
  Result := nil;
  mItems := ASection.GetValue('slowest');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result) >= TAtlasProjectTests.cMaxSlowest) then
    begin
      Continue;
    end;
    mSlow := Default(TAtlasProjectSlowTest);
    mSlow.Test := TJsonRead.Text(TJSONObject(mItem), 'test');
    mSlow.FileName := TJsonRead.Text(TJSONObject(mItem), 'file');
    mSlow.Line := TJsonRead.IntOr(TJSONObject(mItem), 'line', 0);
    mSlow.DurationMs := TJsonRead.IntOr(TJSONObject(mItem), 'durationMs', 0);
    if mSlow.Test <> '' then
    begin
      Result := Result + [mSlow];
    end;
  end;
end;

class function TAtlasSummarySections.SlowestJson(const ASlowest: TArray<TAtlasProjectSlowTest>): TJSONArray;
var
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to Min(High(ASlowest), TAtlasProjectTests.cMaxSlowest - 1) do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('test', ASlowest[mIndex].Test);
    if ASlowest[mIndex].FileName <> '' then
    begin
      mItem.AddPair('file', ASlowest[mIndex].FileName);
    end;
    if ASlowest[mIndex].Line > 0 then
    begin
      mItem.AddPair('line', TJSONNumber.Create(ASlowest[mIndex].Line));
    end;
    mItem.AddPair('durationMs', TJSONNumber.Create(ASlowest[mIndex].DurationMs));
  end;
end;

/// <summary>Abschnitt "setup"; leer ohne Abschnitt.</summary>
class function TAtlasSummarySections.SetupOf(ASection: TJSONObject): TAtlasProjectSetup;
var
  mPaths: TJSONObject;
begin
  Result := TAtlasProjectSetup.Empty;
  if ASection = nil then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.Dismissed := TJsonRead.Flag(ASection, 'dismissed');
  Result.DismissedAt := SummaryTimeOf(TJsonRead.Text(ASection, 'dismissedAt'));
  mPaths := TJsonRead.Obj(ASection, 'paths');
  if mPaths = nil then
  begin
    Exit;
  end;
  Result.Checked := True;
  Result.CheckedAt := SummaryTimeOf(TJsonRead.Text(mPaths, 'at'));
  Result.Files := TJsonRead.IntOr(mPaths, 'files', 0);
  Result.Unreadable := TJsonRead.IntOr(mPaths, 'unreadable', 0);
  Result.MissingUnits := SetupFindingsOf(mPaths.GetValue('units'));
  Result.UndefinedDefines := SetupFindingsOf(mPaths.GetValue('defines'));
  Result.Hints := SetupFindingsOf(mPaths.GetValue('hints'));
  // Die Zähler sind nie kleiner als die gespeicherten Funde.
  Result.MissingUnitCount := TJsonRead.IntOr(mPaths, 'missingUnits', 0);
  if Result.MissingUnitCount < Length(Result.MissingUnits) then
  begin
    Result.MissingUnitCount := Length(Result.MissingUnits);
  end;
  Result.UndefinedDefineCount := TJsonRead.IntOr(mPaths, 'undefinedDefines', 0);
  if Result.UndefinedDefineCount < Length(Result.UndefinedDefines) then
  begin
    Result.UndefinedDefineCount := Length(Result.UndefinedDefines);
  end;
  // Unsichere nie mehr als alle.
  Result.UncertainUnitCount := TJsonRead.IntOr(mPaths, 'uncertainUnits', 0);
  if Result.UncertainUnitCount > Result.MissingUnitCount then
  begin
    Result.UncertainUnitCount := Result.MissingUnitCount;
  end;
  Result.UncertainDefineCount := TJsonRead.IntOr(mPaths, 'uncertainDefines', 0);
  if Result.UncertainDefineCount > Result.UndefinedDefineCount then
  begin
    Result.UncertainDefineCount := Result.UndefinedDefineCount;
  end;
  Result.SkippedMacros := TJsonRead.TrimmedStrings(mPaths.GetValue('skippedMacros'));
end;

class function TAtlasSummarySections.SetupJson(const ASetup: TAtlasProjectSetup; AOriginal: TJSONObject): TJSONObject;
var
  mPaths: TJSONObject;
  mMacros: TJSONArray;
  mMacro: string;
begin
  Result := TJSONObject.Create;
  if ASetup.Dismissed then
  begin
    Result.AddPair('dismissed', TJSONBool.Create(True));
    AddTime(Result, 'dismissedAt', ASetup.DismissedAt);
  end;
  if ASetup.Checked then
  begin
    mPaths := TJSONObject.Create;
    Result.AddPair('paths', mPaths);
    AddTime(mPaths, 'at', ASetup.CheckedAt);
    mPaths.AddPair('files', TJSONNumber.Create(ASetup.Files));
    mPaths.AddPair('unreadable', TJSONNumber.Create(ASetup.Unreadable));
    mPaths.AddPair('missingUnits', TJSONNumber.Create(ASetup.MissingUnitCount));
    mPaths.AddPair('undefinedDefines', TJSONNumber.Create(ASetup.UndefinedDefineCount));
    if ASetup.UncertainUnitCount > 0 then
    begin
      mPaths.AddPair('uncertainUnits', TJSONNumber.Create(ASetup.UncertainUnitCount));
    end;
    if ASetup.UncertainDefineCount > 0 then
    begin
      mPaths.AddPair('uncertainDefines', TJSONNumber.Create(ASetup.UncertainDefineCount));
    end;
    if Length(ASetup.SkippedMacros) > 0 then
    begin
      mMacros := TJSONArray.Create;
      mPaths.AddPair('skippedMacros', mMacros);
      for mMacro in ASetup.SkippedMacros do
      begin
        mMacros.Add(mMacro);
      end;
    end;
    mPaths.AddPair('units', SetupFindingsJson(ASetup.MissingUnits));
    mPaths.AddPair('defines', SetupFindingsJson(ASetup.UndefinedDefines));
    if Length(ASetup.Hints) > 0 then
    begin
      mPaths.AddPair('hints', SetupFindingsJson(ASetup.Hints));
    end;
    KeepUnknown(mPaths, TJsonRead.Obj(AOriginal, 'paths'), cPathsKeys);
  end;
  KeepUnknown(Result, AOriginal, cSetupKeys);
end;

class function TAtlasSummarySections.TestsOf(ASection: TJSONObject): TAtlasProjectTests;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mFailure: TAtlasProjectTestFailure;
begin
  Result := TAtlasProjectTests.Empty;
  if ASection = nil then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.At := SummaryTimeOf(TJsonRead.Text(ASection, 'at'));
  Result.Project := TJsonRead.Text(ASection, 'project');
  Result.Configuration := TJsonRead.Text(ASection, 'configuration');
  Result.Platform := TJsonRead.Text(ASection, 'platform');
  Result.Passed := TJsonRead.IntOr(ASection, 'passed', 0);
  Result.Failed := TJsonRead.IntOr(ASection, 'failed', 0);
  Result.Errors := TJsonRead.IntOr(ASection, 'errors', 0);
  Result.Skipped := TJsonRead.IntOr(ASection, 'skipped', 0);
  Result.DurationMs := TJsonRead.IntOr(ASection, 'durationMs', 0);
  Result.Slowest := SlowestOf(ASection);
  mItems := ASection.GetValue('failures');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result.Failures) >= TAtlasProjectTests.cMaxFailures) then
    begin
      Continue;
    end;
    mFailure := Default(TAtlasProjectTestFailure);
    mFailure.Test := TJsonRead.Text(TJSONObject(mItem), 'test');
    mFailure.Message := TJsonRead.Text(TJSONObject(mItem), 'message');
    mFailure.FileName := TJsonRead.Text(TJSONObject(mItem), 'file');
    mFailure.Line := TJsonRead.IntOr(TJSONObject(mItem), 'line', 0);
    if mFailure.Test <> '' then
    begin
      Result.Failures := Result.Failures + [mFailure];
    end;
  end;
end;

class function TAtlasSummarySections.TestsJson(const ATests: TAtlasProjectTests; AOriginal: TJSONObject): TJSONObject;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := TJSONObject.Create;
  AddTime(Result, 'at', ATests.At);
  Result.AddPair('project', ATests.Project);
  if ATests.Configuration <> '' then
  begin
    Result.AddPair('configuration', ATests.Configuration);
  end;
  if ATests.Platform <> '' then
  begin
    Result.AddPair('platform', ATests.Platform);
  end;
  Result.AddPair('passed', TJSONNumber.Create(ATests.Passed));
  Result.AddPair('failed', TJSONNumber.Create(ATests.Failed));
  Result.AddPair('errors', TJSONNumber.Create(ATests.Errors));
  Result.AddPair('skipped', TJSONNumber.Create(ATests.Skipped));
  Result.AddPair('durationMs', TJSONNumber.Create(ATests.DurationMs));
  mItems := TJSONArray.Create;
  Result.AddPair('failures', mItems);
  for mIndex := 0 to High(ATests.Failures) do
  begin
    if mIndex >= TAtlasProjectTests.cMaxFailures then
    begin
      Break;
    end;
    mItem := TJSONObject.Create;
    mItems.AddElement(mItem);
    mItem.AddPair('test', ATests.Failures[mIndex].Test);
    if ATests.Failures[mIndex].Message <> '' then
    begin
      mItem.AddPair('message', ATests.Failures[mIndex].Message);
    end;
    if ATests.Failures[mIndex].FileName <> '' then
    begin
      mItem.AddPair('file', ATests.Failures[mIndex].FileName);
    end;
    if ATests.Failures[mIndex].Line > 0 then
    begin
      mItem.AddPair('line', TJSONNumber.Create(ATests.Failures[mIndex].Line));
    end;
  end;
  if Length(ATests.Slowest) > 0 then
  begin
    Result.AddPair('slowest', SlowestJson(ATests.Slowest));
  end;
  KeepUnknown(Result, AOriginal, cTestsKeys);
end;

class function TAtlasSummarySections.ReleaseOf(ASection: TJSONObject): TAtlasProjectRelease;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mBuild: TAtlasProjectReleaseBuild;
begin
  Result := TAtlasProjectRelease.Empty;
  if ASection = nil then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.CheckedAt := SummaryTimeOf(TJsonRead.Text(ASection, 'checkedAt'));
  Result.Configuration := TJsonRead.Text(ASection, 'configuration');
  Result.Platform := TJsonRead.Text(ASection, 'platform');
  Result.Findings := TJsonRead.IntOr(ASection, 'findings', 0);
  Result.Blocked := TJsonRead.Flag(ASection, 'blocked');
  mItems := ASection.GetValue('rules');
  if mItems is TJSONArray then
  begin
    for mItem in TJSONArray(mItems) do
    begin
      if (mItem is TJSONString) and (TJSONString(mItem).Value <> '') then
      begin
        Result.Rules := Result.Rules + [TJSONString(mItem).Value];
      end;
    end;
  end;
  mItems := ASection.GetValue('builds');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result.Builds) >= TAtlasProjectRelease.cMaxBuilds) then
    begin
      Continue;
    end;
    mBuild := Default(TAtlasProjectReleaseBuild);
    mBuild.Configuration := TJsonRead.Text(TJSONObject(mItem), 'configuration');
    mBuild.Platform := TJsonRead.Text(TJSONObject(mItem), 'platform');
    mBuild.Version := TJsonRead.Text(TJSONObject(mItem), 'version');
    mBuild.At := SummaryTimeOf(TJsonRead.Text(TJSONObject(mItem), 'at'));
    mBuild.SbomFile := TJsonRead.Text(TJSONObject(mItem), 'sbomFile');
    mBuild.SbomFormat := TJsonRead.Text(TJSONObject(mItem), 'sbomFormat');
    mBuild.SbomComponents := TJsonRead.IntOr(TJSONObject(mItem), 'sbomComponents', 0);
    if mBuild.Configuration <> '' then
    begin
      Result.Builds := Result.Builds + [mBuild];
    end;
  end;
end;

/// <summary>Eintrag in "builds" zu AConfiguration/APlatform aus dem gelesenen Text (für unbekannte Felder).</summary>
function OriginalReleaseBuild(AOriginal: TJSONObject; const AConfiguration, APlatform: string): TJSONObject;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
begin
  Result := nil;
  if AOriginal = nil then
  begin
    Exit;
  end;
  mItems := AOriginal.GetValue('builds');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if (mItem is TJSONObject) and SameText(TJsonRead.Text(TJSONObject(mItem), 'configuration'), AConfiguration) and
      SameText(TJsonRead.Text(TJSONObject(mItem), 'platform'), APlatform) then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

class function TAtlasSummarySections.ReleaseJson(const ARelease: TAtlasProjectRelease;
  AOriginal: TJSONObject): TJSONObject;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mRule: string;
  mBuild: TAtlasProjectReleaseBuild;
begin
  Result := TJSONObject.Create;
  if ARelease.CheckedAt > 0 then
  begin
    AddTime(Result, 'checkedAt', ARelease.CheckedAt);
    Result.AddPair('configuration', ARelease.Configuration);
    Result.AddPair('platform', ARelease.Platform);
    Result.AddPair('findings', TJSONNumber.Create(ARelease.Findings));
    Result.AddPair('blocked', TJSONBool.Create(ARelease.Blocked));
    mItems := TJSONArray.Create;
    Result.AddPair('rules', mItems);
    for mRule in ARelease.Rules do
    begin
      mItems.Add(mRule);
    end;
  end;
  mItems := TJSONArray.Create;
  Result.AddPair('builds', mItems);
  for mBuild in ARelease.Builds do
  begin
    mItem := TJSONObject.Create;
    mItems.AddElement(mItem);
    mItem.AddPair('configuration', mBuild.Configuration);
    mItem.AddPair('platform', mBuild.Platform);
    mItem.AddPair('version', mBuild.Version);
    AddTime(mItem, 'at', mBuild.At);
    if mBuild.SbomFile <> '' then
    begin
      mItem.AddPair('sbomFile', mBuild.SbomFile);
      mItem.AddPair('sbomFormat', mBuild.SbomFormat);
      mItem.AddPair('sbomComponents', TJSONNumber.Create(mBuild.SbomComponents));
    end;
    KeepUnknown(mItem, OriginalReleaseBuild(AOriginal, mBuild.Configuration, mBuild.Platform), cReleaseBuildKeys);
  end;
  KeepUnknown(Result, AOriginal, cReleaseKeys);
end;

/// <summary>Befundarten eines Eintrags in "overrides" (Einträge ohne Regel fallen weg, höchstens cMaxKinds).
/// </summary>
function GateKindsOf(AEntry: TJSONObject): TArray<TAtlasProjectGateKind>;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mKind: TAtlasProjectGateKind;
begin
  Result := nil;
  mItems := AEntry.GetValue('kinds');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result) >= TAtlasProjectGate.cMaxKinds) then
    begin
      Continue;
    end;
    mKind := TAtlasProjectGateKind.Create(TJsonRead.Text(TJSONObject(mItem), 'rule'),
      TJsonRead.IntOr(TJSONObject(mItem), 'count', 0));
    if mKind.Rule <> '' then
    begin
      Result := Result + [mKind];
    end;
  end;
end;

class function TAtlasSummarySections.GateOf(ASection: TJSONObject): TAtlasProjectGate;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mEntry: TAtlasProjectGateOverride;
begin
  Result := TAtlasProjectGate.Empty;
  if ASection = nil then
  begin
    Exit;
  end;
  Result.Known := True;
  mItems := ASection.GetValue('overrides');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result.Overrides) >= TAtlasProjectGate.cMaxOverrides) then
    begin
      Continue;
    end;
    mEntry := Default(TAtlasProjectGateOverride);
    mEntry.At := SummaryTimeOf(TJsonRead.Text(TJSONObject(mItem), 'at'));
    mEntry.Source := TJsonRead.Text(TJSONObject(mItem), 'source');
    mEntry.Branch := TJsonRead.Text(TJSONObject(mItem), 'branch');
    mEntry.Commit := TJsonRead.Text(TJSONObject(mItem), 'commit');
    mEntry.Kinds := GateKindsOf(TJSONObject(mItem));
    mEntry.Reason := TAtlasProjectGate.CleanReason(TJsonRead.Text(TJSONObject(mItem), 'reason'));
    if mEntry.Reason <> '' then
    begin
      Result.Overrides := Result.Overrides + [mEntry];
    end;
  end;
end;

/// <summary>Eintrag in "overrides" zum Zeitpunkt AAt aus dem gelesenen Text (für unbekannte Felder).</summary>
function OriginalOverride(AOriginal: TJSONObject; AAt: TDateTime): TJSONObject;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
begin
  Result := nil;
  if AOriginal = nil then
  begin
    Exit;
  end;
  mItems := AOriginal.GetValue('overrides');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if (mItem is TJSONObject) and (SummaryTimeOf(TJsonRead.Text(TJSONObject(mItem), 'at')) = AAt) then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

function GateKindsJson(const AKinds: TArray<TAtlasProjectGateKind>): TJSONArray;
var
  mKind: TAtlasProjectGateKind;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mKind in AKinds do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('rule', mKind.Rule);
    mItem.AddPair('count', TJSONNumber.Create(mKind.Count));
  end;
end;

class function TAtlasSummarySections.GateJson(const AGate: TAtlasProjectGate; AOriginal: TJSONObject): TJSONObject;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
  mEntry: TAtlasProjectGateOverride;
begin
  Result := TJSONObject.Create;
  mItems := TJSONArray.Create;
  Result.AddPair('overrides', mItems);
  for mEntry in AGate.Overrides do
  begin
    mItem := TJSONObject.Create;
    mItems.AddElement(mItem);
    AddTime(mItem, 'at', mEntry.At);
    TJsonBuild.AddText(mItem, 'source', mEntry.Source);
    TJsonBuild.AddText(mItem, 'branch', mEntry.Branch);
    TJsonBuild.AddText(mItem, 'commit', mEntry.Commit);
    if Length(mEntry.Kinds) > 0 then
    begin
      mItem.AddPair('kinds', GateKindsJson(mEntry.Kinds));
    end;
    mItem.AddPair('reason', mEntry.Reason);
    KeepUnknown(mItem, OriginalOverride(AOriginal, mEntry.At), cOverrideKeys);
  end;
  KeepUnknown(Result, AOriginal, cGateKeys);
end;

class function TAtlasSummarySections.ReferencesOf(ASection: TJSONObject): TArray<TAtlasProjectBuildReference>;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mObject: TJSONObject;
  mReference: TAtlasProjectBuildReference;
  mBytes: Int64;
begin
  Result := nil;
  if ASection = nil then
  begin
    Exit;
  end;
  mItems := ASection.GetValue('references');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result) >= TAtlasProjectBuild.cMaxReferences) then
    begin
      Continue;
    end;
    mObject := TJSONObject(mItem);
    mReference := Default(TAtlasProjectBuildReference);
    mReference.Configuration := TJsonRead.Text(mObject, 'configuration');
    mReference.Platform := TJsonRead.Text(mObject, 'platform');
    mReference.Kind := TJsonRead.Text(mObject, 'kind');
    mReference.At := SummaryTimeOf(TJsonRead.Text(mObject, 'at'));
    mReference.DurationMs := TJsonRead.IntOr(mObject, 'durationMs', 0);
    mReference.OutputName := TJsonRead.Text(mObject, 'output');
    mBytes := TJsonRead.Int64Or(mObject, 'outputBytes', 0);
    if mBytes > 0 then
    begin
      mReference.OutputBytes := mBytes;
    end;
    mReference.Messages := TJsonRead.Strings(mObject, 'messages');
    if Length(mReference.Messages) > TAtlasProjectBuild.cMaxMessages then
    begin
      SetLength(mReference.Messages, TAtlasProjectBuild.cMaxMessages);
    end;
    if mReference.Configuration <> '' then
    begin
      Result := Result + [mReference];
    end;
  end;
end;

/// <summary>Eintrag in "references" zu AReference aus dem gelesenen Text (für unbekannte Felder).</summary>
function OriginalReference(AOriginal: TJSONObject; const AReference: TAtlasProjectBuildReference): TJSONObject;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
begin
  Result := nil;
  if AOriginal = nil then
  begin
    Exit;
  end;
  mItems := AOriginal.GetValue('references');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if (mItem is TJSONObject) and SameText(TJsonRead.Text(TJSONObject(mItem), 'configuration'),
      AReference.Configuration) and SameText(TJsonRead.Text(TJSONObject(mItem), 'platform'), AReference.Platform) and
      SameText(TJsonRead.Text(TJSONObject(mItem), 'kind'), AReference.Kind) then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

class function TAtlasSummarySections.ReferencesJson(const AReferences: TArray<TAtlasProjectBuildReference>;
  AOriginal: TJSONObject): TJSONArray;
var
  mReference: TAtlasProjectBuildReference;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mReference in AReferences do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('configuration', mReference.Configuration);
    mItem.AddPair('platform', mReference.Platform);
    mItem.AddPair('kind', mReference.Kind);
    AddTime(mItem, 'at', mReference.At);
    if mReference.DurationMs > 0 then
    begin
      mItem.AddPair('durationMs', TJSONNumber.Create(mReference.DurationMs));
    end;
    if mReference.OutputName <> '' then
    begin
      mItem.AddPair('output', mReference.OutputName);
    end;
    if mReference.OutputBytes > 0 then
    begin
      mItem.AddPair('outputBytes', TJSONNumber.Create(mReference.OutputBytes));
    end;
    if Length(mReference.Messages) > 0 then
    begin
      mItem.AddPair('messages', TJsonBuild.Strings(mReference.Messages));
    end;
    KeepUnknown(mItem, OriginalReference(AOriginal, mReference), cReferenceKeys);
  end;
end;

class function TAtlasSummarySections.CiOf(ASection: TJSONObject): TAtlasProjectCi;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
  mFailure: TAtlasCiFailure;
begin
  Result := TAtlasProjectCi.Empty;
  if ASection = nil then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.Provider := TJsonRead.Text(ASection, 'provider');
  Result.Server := TJsonRead.Text(ASection, 'server');
  Result.Job := TJsonRead.Text(ASection, 'job');
  Result.Branch := TJsonRead.Text(ASection, 'branch');
  Result.Attempt := SummaryTimeOf(TJsonRead.Text(ASection, 'attempt'));
  Result.Error := TAtlasCiBuild.ErrorOf(TJsonRead.Text(ASection, 'error'));
  Result.At := SummaryTimeOf(TJsonRead.Text(ASection, 'at'));
  Result.Build.Number := TJsonRead.IntOr(ASection, 'number', 0);
  if Result.Build.Number < 0 then
  begin
    Result.Build.Number := 0;
  end;
  Result.Build.RunId := TJsonRead.Int64Or(ASection, 'runId', 0);
  Result.Build.Workflow := TJsonRead.Text(ASection, 'workflow');
  Result.Build.Outcome := TAtlasCiBuild.OutcomeOf(TJsonRead.Text(ASection, 'result'));
  Result.Build.StartedUtc := SummaryTimeOf(TJsonRead.Text(ASection, 'started'));
  Result.Build.DurationMs := TJsonRead.IntOr(ASection, 'durationMs', 0);
  mItems := ASection.GetValue('failures');
  Result.Build.TestsKnown := (ASection.GetValue('passed') is TJSONNumber) or (mItems is TJSONArray);
  Result.Build.Passed := TJsonRead.IntOr(ASection, 'passed', 0);
  Result.Build.Failed := TJsonRead.IntOr(ASection, 'failed', 0);
  Result.Build.Skipped := TJsonRead.IntOr(ASection, 'skipped', 0);
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if not (mItem is TJSONObject) or (Length(Result.Build.Failures) >= TAtlasCiBuild.cMaxFailures) then
    begin
      Continue;
    end;
    mFailure.Test := TJsonRead.Text(TJSONObject(mItem), 'test');
    mFailure.Message := TJsonRead.Text(TJSONObject(mItem), 'message');
    if mFailure.Test <> '' then
    begin
      Result.Build.Failures := Result.Build.Failures + [mFailure];
    end;
  end;
end;

/// <summary>Eintrag in "failures" zu ATest aus dem gelesenen Text (für unbekannte Felder).</summary>
function OriginalCiFailure(AOriginal: TJSONObject; const ATest: string): TJSONObject;
var
  mItems: TJSONValue;
  mItem: TJSONValue;
begin
  Result := nil;
  if AOriginal = nil then
  begin
    Exit;
  end;
  mItems := AOriginal.GetValue('failures');
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if (mItem is TJSONObject) and (TJsonRead.Text(TJSONObject(mItem), 'test') = ATest) then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

/// <summary>Fehlgeschlagene Tests des Builds, höchstens TAtlasCiBuild.cMaxFailures; unbekannte Felder aus
/// AOriginal (Abschnitt "ci", darf nil sein) bleiben erhalten.</summary>
function CiFailuresJson(const AFailures: TArray<TAtlasCiFailure>; AOriginal: TJSONObject): TJSONArray;
var
  mItem: TJSONObject;
  mIndex: Integer;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to Min(High(AFailures), TAtlasCiBuild.cMaxFailures - 1) do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('test', AFailures[mIndex].Test);
    if AFailures[mIndex].Message <> '' then
    begin
      mItem.AddPair('message', AFailures[mIndex].Message);
    end;
    KeepUnknown(mItem, OriginalCiFailure(AOriginal, AFailures[mIndex].Test), cCiFailureKeys);
  end;
end;

class function TAtlasSummarySections.CiJson(const ACi: TAtlasProjectCi; AOriginal: TJSONObject): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('provider', ACi.Provider);
  Result.AddPair('server', ACi.Server);
  Result.AddPair('job', ACi.Job);
  if ACi.Branch <> '' then
  begin
    Result.AddPair('branch', ACi.Branch);
  end;
  AddTime(Result, 'attempt', ACi.Attempt);
  if ACi.Error <> TAtlasCiFetchError.None then
  begin
    Result.AddPair('error', TAtlasCiBuild.ErrorKey(ACi.Error));
  end;
  AddTime(Result, 'at', ACi.At);
  if ACi.Build.Number > 0 then
  begin
    Result.AddPair('number', TJSONNumber.Create(ACi.Build.Number));
    if ACi.Build.RunId > 0 then
    begin
      Result.AddPair('runId', TJSONNumber.Create(ACi.Build.RunId));
    end;
    if ACi.Build.Workflow <> '' then
    begin
      Result.AddPair('workflow', ACi.Build.Workflow);
    end;
    Result.AddPair('result', TAtlasCiBuild.OutcomeKey(ACi.Build.Outcome));
    AddTime(Result, 'started', ACi.Build.StartedUtc);
    if ACi.Build.DurationMs > 0 then
    begin
      Result.AddPair('durationMs', TJSONNumber.Create(ACi.Build.DurationMs));
    end;
    if ACi.Build.TestsKnown then
    begin
      Result.AddPair('passed', TJSONNumber.Create(ACi.Build.Passed));
      Result.AddPair('failed', TJSONNumber.Create(ACi.Build.Failed));
      Result.AddPair('skipped', TJSONNumber.Create(ACi.Build.Skipped));
      Result.AddPair('failures', CiFailuresJson(ACi.Build.Failures, AOriginal));
    end;
  end;
  KeepUnknown(Result, AOriginal, cCiKeys);
end;

end.
