/// <summary>Projektaufgaben ohne VCL und Open Tools API: der Abschnitt „tasks“ aus atlas.json lesen, prüfen und
/// Variablen einsetzen.</summary>
/// <remarks>
/// Projektaufgaben (#900), Teil ohne VCL und Open Tools API: der Abschnitt
/// "tasks" aus atlas.json.
/// - Eine Aufgabe hat name, command, args, cwd, env (Objekt Name → Wert),
///   group (check, build, test, other; Vorgabe other), matcher (Name eines
///   eingebauten Musters oder Objekt mit regex, severityMap und severity), key
///   („Ctrl+Alt+1“, auch Strg/Umschalt), timeoutSec (Vorgabe 600, 0 = ohne
///   Zeitlimit), beforeBuild (off, warn, block; überschreibt
///   tasks.beforeBuild für diese Aufgabe), runOn (manual, save; Vorgabe manual) und files (Masken für runOn
///   "save", #2299; Atlas.IDE.Build.Tasks.Internals.Masks).
/// - Projekt, Gruppe und global (#2297): Merge nimmt erst die Aufgaben des Projekts, dann die der Gruppe (atlas.json
///   neben der .groupproj der geöffneten Projektgruppe), dann die globalen, deren Name (Groß-/Kleinschreibung egal)
///   in einer näheren Quelle nicht vorkommt; die Herkunft bleibt an der Aufgabe (Origin). Doppelte Namen innerhalb
///   einer Datei: die erste gilt.
/// - Ungültige Einträge (ohne name oder command, falscher Typ) fallen weg; der
///   Grund steht in Issues als Art mit Stelle und Wert; den Text in der Sprache
///   der Oberfläche setzt Atlas.IDE.Build.Tasks.Hosting.Texts (#1458). Die genaue Prüfung
///   der Datei macht der Server.
/// - Variablen in command, args, cwd und env: ${projectDir}, ${groupDir},
///   ${file}, ${fileDir}, ${config}, ${platform}, ${BDS}; unbekannte bleiben
///   stehen. Ohne cwd läuft die Aufgabe im Projektordner.</remarks>
unit Atlas.IDE.Build.Tasks.Definitions;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Build.Tasks.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Grund, aus dem ein Eintrag ganz oder teilweise verworfen wurde (#1458: Text erst in der UI).</summary>
  TAtlasTaskIssueKind = (UnknownMatcher, SeverityMapValue, MatcherWithoutRegex, MatcherType, ArgsValue, ArgsType,
    KeyUnreadable, TimeoutValue, UnknownGroup, BeforeBuildValue, MissingName, MissingCommand, TasksType, TaskType,
    DuplicateName, RunOnValue, FilesType, FilesValue);
{$SCOPEDENUMS OFF}

  /// <summary>Ein verworfener Eintrag: Where ist der Name der Aufgabe bzw. „tasks[3]“ ('' bei TasksType), Value
  /// der beanstandete Wert ('' ohne).</summary>
  TAtlasTaskIssue = record
    Kind: TAtlasTaskIssueKind;
    Where: string;
    Value: string;
    /// <summary>Befund der Art AKind an der Stelle AWhere ohne Wert.</summary>
    class function Create(AKind: TAtlasTaskIssueKind; const AWhere: string): TAtlasTaskIssue; overload; static;
    /// <summary>Befund der Art AKind an der Stelle AWhere mit dem Wert AValue.</summary>
    class function Create(AKind: TAtlasTaskIssueKind; const AWhere, AValue: string): TAtlasTaskIssue; overload;
      static;
  end;

  TAtlasTaskIssues = TArray<TAtlasTaskIssue>;

  /// <summary>Werte der Variablen ${…}.</summary>
  TAtlasTaskVariables = record
    ProjectDir: string;
    GroupDir: string;
    FileName: string;
    Config: string;
    Platform: string;
    Bds: string;
    /// <summary>Text mit eingesetzten Variablen; unbekannte bleiben stehen.</summary>
    function Expand(const AText: string): string;
  end;

  TAtlasTasks = class
  public const
    cDefaultTimeoutSec = 600;
    cMaxTimeoutSec = 86400;
    cGroupNames: array[TAtlasTaskGroup] of string = ('check', 'build', 'test', 'other');
    cBeforeBuildNames: array[TAtlasTaskBeforeBuild] of string = ('off', 'warn', 'block');
    cRunOnNames: array[TAtlasTaskRunOn] of string = ('manual', 'save');
    cMatcherNames: array[TAtlasTaskMatcherKind] of string = ('', 'dcc', 'pwsh', 'msbuild', 'generic', '');
    cSeverityNames: array[TAtlasTaskSeverity] of string = ('error', 'warning', 'info');
  public
    /// <summary>Aufgaben aus dem Wurzelobjekt einer atlas.json bzw. settings.json, die ARoot als AOrigin
    /// kennzeichnet; AIssues nennt verworfene Einträge.</summary>
    class function Parse(ARoot: TJSONObject; AOrigin: TAtlasTaskOrigin; var AIssues: TAtlasTaskIssues):
      TAtlasTaskDefinitions; overload; static;
    /// <summary>Wie Parse aus dem Text der Datei (Kommentare erlaubt); leer bei ungültigem Text.</summary>
    class function Parse(const AText: string; AOrigin: TAtlasTaskOrigin; var AIssues: TAtlasTaskIssues):
      TAtlasTaskDefinitions; overload; static;
    /// <summary>Projekt vor Gruppe vor global: Aufgaben der Gruppe bzw. globale nur, wenn ihr Name in keiner
    /// näheren Quelle vorkommt. Die Reihenfolge: erst die des Projekts, dann der Gruppe, dann die globalen.
    /// </summary>
    class function Merge(const AProject, AGroup, AGlobal: TAtlasTaskDefinitions): TAtlasTaskDefinitions; static;
    /// <summary>Index der Aufgabe AName (Groß-/Kleinschreibung egal); -1 ohne.</summary>
    class function IndexOf(const ATasks: TAtlasTaskDefinitions; const AName: string): Integer; static;
    /// <summary>Aufgaben der Gruppe AGroup in ihrer Reihenfolge.</summary>
    class function OfGroup(const ATasks: TAtlasTaskDefinitions; AGroup: TAtlasTaskGroup): TAtlasTaskDefinitions;
      static;
    /// <summary>Aufgaben, die vor dem Build laufen (BeforeBuildFor &lt;&gt; Off).</summary>
    class function BeforeBuild(const ATasks: TAtlasTaskDefinitions;
      AGlobal: TAtlasTaskBeforeBuild): TAtlasTaskDefinitions; static;
    /// <summary>AText als Gruppe; False bei unbekanntem Namen.</summary>
    class function TryGroup(const AText: string; out AGroup: TAtlasTaskGroup): Boolean; static;
    /// <summary>"off", "warn", "block" (Groß-/Kleinschreibung egal); False sonst.</summary>
    class function TryBeforeBuild(const AText: string; out AValue: TAtlasTaskBeforeBuild): Boolean; static;
    /// <summary>"manual", "save" (Groß-/Kleinschreibung egal); False sonst.</summary>
    class function TryRunOn(const AText: string; out AValue: TAtlasTaskRunOn): Boolean; static;
    /// <summary>tasks.beforeBuild: bekannter Wert klein, sonst "off".</summary>
    class function NormalizedBeforeBuild(const AText: string): string; static;
    /// <summary>Schwere zum Text AText (auch information und hint); False bei einem unbekannten Text.</summary>
    class function TrySeverity(const AText: string; out ASeverity: TAtlasTaskSeverity): Boolean; static;
    /// <summary>„Ctrl+Alt+1“, „Strg+Umschalt+F5“ als TShortCut; 0, wenn nicht lesbar.</summary>
    class function ParseKey(const AText: string): Word; static;
    /// <summary>Variablen auf die Aufgabe angewendet: command, args, cwd (leer = ProjectDir) und env.</summary>
    class function Expand(const ATask: TAtlasTaskDefinition; const AVariables: TAtlasTaskVariables):
      TAtlasTaskDefinition; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Text.Json;

{ TAtlasTaskIssue }

class function TAtlasTaskIssue.Create(AKind: TAtlasTaskIssueKind; const AWhere: string): TAtlasTaskIssue;
begin
  Result := Create(AKind, AWhere, '');
end;

class function TAtlasTaskIssue.Create(AKind: TAtlasTaskIssueKind; const AWhere, AValue: string): TAtlasTaskIssue;
begin
  Result := Default(TAtlasTaskIssue);
  Result.Kind := AKind;
  Result.Where := AWhere;
  Result.Value := AValue;
end;

{ TAtlasTaskVariables }

function TAtlasTaskVariables.Expand(const AText: string): string;
begin
  Result := AText;
  if Pos('${', Result) = 0 then
  begin
    Exit;
  end;
  Result := StringReplace(Result, '${projectDir}', ProjectDir, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${groupDir}', GroupDir, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${fileDir}', ExtractFileDir(FileName), [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${file}', FileName, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${config}', Config, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${platform}', Platform, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '${BDS}', Bds, [rfReplaceAll, rfIgnoreCase]);
end;

{ TAtlasTasks }

class function TAtlasTasks.Parse(const AText: string; AOrigin: TAtlasTaskOrigin;
  var AIssues: TAtlasTaskIssues): TAtlasTaskDefinitions;
var
  mRoot: TJSONObject;
begin
  Result := nil;
  if Trim(AText) = '' then
  begin
    Exit;
  end;
  mRoot := TAtlasJsonText.Parse(AText);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    Result := Parse(mRoot, AOrigin, AIssues);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Aufgaben von ASource, deren Name in ATaken noch fehlt, hinter ATaken.</summary>
function AppendNew(const ATaken, ASource: TAtlasTaskDefinitions): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := Copy(ATaken);
  for mTask in ASource do
  begin
    if TAtlasTasks.IndexOf(ATaken, mTask.Name) < 0 then
    begin
      Result := Result + [mTask];
    end;
  end;
end;

class function TAtlasTasks.Merge(const AProject, AGroup, AGlobal: TAtlasTaskDefinitions): TAtlasTaskDefinitions;
begin
  Result := AppendNew(AppendNew(AProject, AGroup), AGlobal);
end;

class function TAtlasTasks.IndexOf(const ATasks: TAtlasTaskDefinitions; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATasks) do
  begin
    if SameText(ATasks[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TAtlasTasks.OfGroup(const ATasks: TAtlasTaskDefinitions;
  AGroup: TAtlasTaskGroup): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := nil;
  for mTask in ATasks do
  begin
    if mTask.Group = AGroup then
    begin
      Result := Result + [mTask];
    end;
  end;
end;

const
  cShiftBit = $2000;
  cCtrlBit = $4000;
  cAltBit = $8000;
  // Funktionstasten F1 bis F24 (VK_F1 = $70).
  cVkF1 = $70;
  cMaxFunctionKey = 24;

/// <summary>Umschalttasten aller Teile außer dem letzten; False bei einem unbekannten Teil.</summary>
function KeyModifiers(const AParts: TArray<string>; out AModifiers: Word): Boolean;
const
  cNames: array[0..5] of string = ('Ctrl', 'Strg', 'Control', 'Shift', 'Umschalt', 'Alt');
  cBits: array[0..5] of Word = (cCtrlBit, cCtrlBit, cCtrlBit, cShiftBit, cShiftBit, cAltBit);
var
  mIndex, mName: Integer;
begin
  AModifiers := 0;
  for mIndex := 0 to High(AParts) - 1 do
  begin
    mName := IndexText(Trim(AParts[mIndex]), cNames);
    if mName < 0 then
    begin
      Exit(False);
    end;
    AModifiers := AModifiers or cBits[mName];
  end;
  Result := True;
end;

/// <summary>Taste A–Z, 0–9 oder F1–F24 (Name groß); 0 bei anderen.</summary>
function KeyCode(const AName: string): Word;
var
  mNumber: Integer;
begin
  Result := 0;
  if (Length(AName) = 1) and CharInSet(AName[1], ['A'..'Z', '0'..'9']) then
  begin
    Result := Ord(AName[1]);
  end
  else if (Length(AName) >= 2) and (AName[1] = 'F') and TryStrToInt(Copy(AName, 2, MaxInt), mNumber) and
    (mNumber >= 1) and (mNumber <= cMaxFunctionKey) then
  begin
    Result := cVkF1 - 1 + mNumber;
  end;
end;

class function TAtlasTasks.BeforeBuild(const ATasks: TAtlasTaskDefinitions;
  AGlobal: TAtlasTaskBeforeBuild): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := nil;
  for mTask in ATasks do
  begin
    if mTask.BeforeBuildFor(AGlobal) <> TAtlasTaskBeforeBuild.Off then
    begin
      Result := Result + [mTask];
    end;
  end;
end;

/// <summary>Eingebautes Muster nach Name; unbekannte (außer leer und none) melden.</summary>
function NamedMatcher(const AText, AName: string; var AIssues: TAtlasTaskIssues): TAtlasTaskMatcher;
var
  mKind: TAtlasTaskMatcherKind;
begin
  for mKind := TAtlasTaskMatcherKind.Dcc to TAtlasTaskMatcherKind.Generic do
  begin
    if SameText(Trim(AText), TAtlasTasks.cMatcherNames[mKind]) then
    begin
      Exit(TAtlasTaskMatcher.Create(mKind));
    end;
  end;
  if (Trim(AText) <> '') and not SameText(Trim(AText), 'none') then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.UnknownMatcher, AName, AText)];
  end;
  Result := TAtlasTaskMatcher.Create(TAtlasTaskMatcherKind.None);
end;

/// <summary>severityMap: eigene Wörter und ihre Schwere; ungültige Einträge melden.</summary>
procedure ReadSeverityMap(AMap: TJSONObject; const AName: string; var AMatcher: TAtlasTaskMatcher;
  var AIssues: TAtlasTaskIssues);
var
  mPair: TJSONPair;
  mSeverity: TAtlasTaskSeverity;
begin
  for mPair in AMap do
  begin
    if (mPair.JsonValue is TJSONString) and TAtlasTasks.TrySeverity(mPair.JsonValue.Value, mSeverity) then
    begin
      AMatcher.SeverityWords := AMatcher.SeverityWords + [AnsiLowerCase(mPair.JsonString.Value)];
      AMatcher.SeverityValues := AMatcher.SeverityValues + [mSeverity];
    end
    else
    begin
      AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.SeverityMapValue, AName,
        mPair.JsonString.Value)];
    end;
  end;
end;

/// <summary>Eigenes Muster aus { regex, severity, severityMap }; ohne regex keins.</summary>
function CustomMatcher(AItem: TJSONObject; const AName: string; var AIssues: TAtlasTaskIssues): TAtlasTaskMatcher;
var
  mMap: TJSONValue;
  mText: string;
  mSeverity: TAtlasTaskSeverity;
begin
  if not TJsonRead.TryText(AItem, 'regex', mText) or (mText = '') then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.MatcherWithoutRegex, AName)];
    Exit(TAtlasTaskMatcher.Create(TAtlasTaskMatcherKind.None));
  end;
  Result := TAtlasTaskMatcher.Create(TAtlasTaskMatcherKind.Custom);
  Result.Regex := mText;
  if TJsonRead.TryText(AItem, 'severity', mText) and TAtlasTasks.TrySeverity(mText, mSeverity) then
  begin
    Result.DefaultSeverity := mSeverity;
  end;
  mMap := AItem.GetValue('severityMap');
  if mMap is TJSONObject then
  begin
    ReadSeverityMap(TJSONObject(mMap), AName, Result, AIssues);
  end;
end;

function ParseMatcher(AValue: TJSONValue; const AName: string; var AIssues: TAtlasTaskIssues): TAtlasTaskMatcher;
begin
  if AValue is TJSONString then
  begin
    Result := NamedMatcher(AValue.Value, AName, AIssues);
  end
  else if AValue is TJSONObject then
  begin
    Result := CustomMatcher(TJSONObject(AValue), AName, AIssues);
  end
  else
  begin
    if AValue <> nil then
    begin
      AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.MatcherType, AName)];
    end;
    Result := TAtlasTaskMatcher.Create(TAtlasTaskMatcherKind.None);
  end;
end;

procedure ReadArgs(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
var
  mValue, mElement: TJSONValue;
begin
  mValue := AItem.GetValue('args');
  if mValue is TJSONArray then
  begin
    for mElement in TJSONArray(mValue) do
    begin
      if mElement is TJSONString then
      begin
        ATask.Args := ATask.Args + [mElement.Value];
      end
      else if mElement is TJSONNumber then
      begin
        ATask.Args := ATask.Args + [mElement.ToString];
      end
      else
      begin
        AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.ArgsValue, AWhere)];
      end;
    end;
  end
  else if mValue <> nil then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.ArgsType, AWhere)];
  end;
end;

procedure ReadEnv(AItem: TJSONObject; var ATask: TAtlasTaskDefinition);
var
  mValue: TJSONValue;
  mPair: TJSONPair;
begin
  mValue := AItem.GetValue('env');
  if not (mValue is TJSONObject) then
  begin
    Exit;
  end;
  for mPair in TJSONObject(mValue) do
  begin
    if mPair.JsonValue is TJSONString then
    begin
      ATask.EnvNames := ATask.EnvNames + [mPair.JsonString.Value];
      ATask.EnvValues := ATask.EnvValues + [mPair.JsonValue.Value];
    end;
  end;
end;

procedure ReadKey(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
begin
  if TJsonRead.TryText(AItem, 'key', ATask.KeyText) and (Trim(ATask.KeyText) <> '') then
  begin
    ATask.Key := TAtlasTasks.ParseKey(ATask.KeyText);
    if ATask.Key = 0 then
    begin
      AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.KeyUnreadable, AWhere, ATask.KeyText)];
    end;
  end;
end;

procedure ReadTimeout(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
var
  mValue: TJSONValue;
  mNumber: Integer;
begin
  mValue := AItem.GetValue('timeoutSec');
  if (mValue is TJSONNumber) and TryStrToInt(mValue.ToString, mNumber) and (mNumber >= 0) then
  begin
    if mNumber > TAtlasTasks.cMaxTimeoutSec then
    begin
      mNumber := TAtlasTasks.cMaxTimeoutSec;
    end;
    ATask.TimeoutSec := mNumber;
  end
  else if mValue <> nil then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.TimeoutValue, AWhere)];
  end;
end;

procedure ReadGroup(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
var
  mText: string;
begin
  if TJsonRead.TryText(AItem, 'group', mText) and not TAtlasTasks.TryGroup(mText, ATask.Group) then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.UnknownGroup, AWhere, mText)];
  end;
end;

procedure ReadBeforeBuild(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
var
  mText: string;
begin
  if TJsonRead.TryText(AItem, 'beforeBuild', mText) then
  begin
    ATask.HasBeforeBuild := TAtlasTasks.TryBeforeBuild(mText, ATask.BeforeBuild);
    if not ATask.HasBeforeBuild then
    begin
      AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.BeforeBuildValue, AWhere, mText)];
    end;
  end;
end;

procedure ReadRunOn(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
var
  mText: string;
begin
  if TJsonRead.TryText(AItem, 'runOn', mText) and not TAtlasTasks.TryRunOn(mText, ATask.RunOn) then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.RunOnValue, AWhere, mText)];
  end;
end;

/// <summary>files (#2299): Liste von Masken; leere Einträge fallen weg, Einträge, die kein Text sind, werden
/// gemeldet.</summary>
procedure ReadFiles(AItem: TJSONObject; const AWhere: string; var ATask: TAtlasTaskDefinition;
  var AIssues: TAtlasTaskIssues);
var
  mValue, mElement: TJSONValue;
begin
  mValue := AItem.GetValue('files');
  if mValue is TJSONArray then
  begin
    for mElement in TJSONArray(mValue) do
    begin
      // TJSONNumber erbt bis Delphi 12 von TJSONString: Zahlen ausdrücklich ausschließen.
      if not (mElement is TJSONString) or (mElement is TJSONNumber) then
      begin
        AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.FilesValue, AWhere)];
      end
      else if Trim(mElement.Value) <> '' then
      begin
        ATask.Files := ATask.Files + [Trim(mElement.Value)];
      end;
    end;
  end
  else if mValue <> nil then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.FilesType, AWhere)];
  end;
end;

function ParseTask(AItem: TJSONObject; AIndex: Integer; AOrigin: TAtlasTaskOrigin;
  out ATask: TAtlasTaskDefinition; var AIssues: TAtlasTaskIssues): Boolean;
var
  mWhere: string;
begin
  ATask := Default(TAtlasTaskDefinition);
  ATask.Group := TAtlasTaskGroup.Other;
  ATask.TimeoutSec := TAtlasTasks.cDefaultTimeoutSec;
  ATask.Origin := AOrigin;
  if not TJsonRead.TryText(AItem, 'name', ATask.Name) or (Trim(ATask.Name) = '') then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.MissingName, Format('tasks[%d]', [AIndex]))];
    Exit(False);
  end;
  ATask.Name := Trim(ATask.Name);
  mWhere := ATask.Name;
  if not TJsonRead.TryText(AItem, 'command', ATask.Command) or (Trim(ATask.Command) = '') then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.MissingCommand, mWhere)];
    Exit(False);
  end;
  ATask.Command := Trim(ATask.Command);
  ReadArgs(AItem, mWhere, ATask, AIssues);
  TJsonRead.TryText(AItem, 'cwd', ATask.Cwd);
  ReadEnv(AItem, ATask);
  ReadGroup(AItem, mWhere, ATask, AIssues);
  ATask.Matcher := ParseMatcher(AItem.GetValue('matcher'), mWhere, AIssues);
  ReadKey(AItem, mWhere, ATask, AIssues);
  ReadTimeout(AItem, mWhere, ATask, AIssues);
  ReadBeforeBuild(AItem, mWhere, ATask, AIssues);
  ReadRunOn(AItem, mWhere, ATask, AIssues);
  ReadFiles(AItem, mWhere, ATask, AIssues);
  Result := True;
end;

class function TAtlasTasks.Parse(ARoot: TJSONObject; AOrigin: TAtlasTaskOrigin;
  var AIssues: TAtlasTaskIssues): TAtlasTaskDefinitions;
var
  mValue: TJSONValue;
  mItems: TJSONArray;
  mIndex: Integer;
  mTask: TAtlasTaskDefinition;
begin
  Result := nil;
  if ARoot = nil then
  begin
    Exit;
  end;
  mValue := ARoot.GetValue('tasks');
  if mValue = nil then
  begin
    Exit;
  end;
  if not (mValue is TJSONArray) then
  begin
    AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.TasksType, '')];
    Exit;
  end;
  mItems := TJSONArray(mValue);
  for mIndex := 0 to mItems.Count - 1 do
  begin
    if not (mItems.Items[mIndex] is TJSONObject) then
    begin
      AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.TaskType, Format('tasks[%d]', [mIndex]))];
      Continue;
    end;
    if not ParseTask(TJSONObject(mItems.Items[mIndex]), mIndex, AOrigin, mTask, AIssues) then
    begin
      Continue;
    end;
    if IndexOf(Result, mTask.Name) >= 0 then
    begin
      AIssues := AIssues + [TAtlasTaskIssue.Create(TAtlasTaskIssueKind.DuplicateName, mTask.Name)];
      Continue;
    end;
    Result := Result + [mTask];
  end;
end;

class function TAtlasTasks.TryGroup(const AText: string; out AGroup: TAtlasTaskGroup): Boolean;
var
  mGroup: TAtlasTaskGroup;
begin
  for mGroup := Low(TAtlasTaskGroup) to High(TAtlasTaskGroup) do
  begin
    if SameText(Trim(AText), cGroupNames[mGroup]) then
    begin
      AGroup := mGroup;
      Exit(True);
    end;
  end;
  AGroup := TAtlasTaskGroup.Other;
  Result := False;
end;

class function TAtlasTasks.TryBeforeBuild(const AText: string; out AValue: TAtlasTaskBeforeBuild): Boolean;
var
  mValue: TAtlasTaskBeforeBuild;
begin
  for mValue := Low(TAtlasTaskBeforeBuild) to High(TAtlasTaskBeforeBuild) do
  begin
    if SameText(Trim(AText), cBeforeBuildNames[mValue]) then
    begin
      AValue := mValue;
      Exit(True);
    end;
  end;
  AValue := TAtlasTaskBeforeBuild.Off;
  Result := False;
end;

class function TAtlasTasks.TryRunOn(const AText: string; out AValue: TAtlasTaskRunOn): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexText(Trim(AText), cRunOnNames);
  Result := mIndex >= 0;
  AValue := TAtlasTaskRunOn.Manual;
  if Result then
  begin
    AValue := TAtlasTaskRunOn(mIndex);
  end;
end;

class function TAtlasTasks.NormalizedBeforeBuild(const AText: string): string;
var
  mValue: TAtlasTaskBeforeBuild;
begin
  TryBeforeBuild(AText, mValue);
  Result := cBeforeBuildNames[mValue];
end;

class function TAtlasTasks.TrySeverity(const AText: string; out ASeverity: TAtlasTaskSeverity): Boolean;
var
  mSeverity: TAtlasTaskSeverity;
begin
  for mSeverity := Low(TAtlasTaskSeverity) to High(TAtlasTaskSeverity) do
  begin
    if SameText(Trim(AText), cSeverityNames[mSeverity]) then
    begin
      ASeverity := mSeverity;
      Exit(True);
    end;
  end;
  // Übliche andere Schreibweisen.
  Result := True;
  if SameText(Trim(AText), 'information') or SameText(Trim(AText), 'hint') then
  begin
    ASeverity := TAtlasTaskSeverity.Info;
  end
  else
  begin
    ASeverity := TAtlasTaskSeverity.Error;
    Result := False;
  end;
end;

class function TAtlasTasks.ParseKey(const AText: string): Word;
var
  mParts: TArray<string>;
  mModifiers, mKey: Word;
begin
  Result := 0;
  mParts := Trim(AText).Split(['+']);
  if (Length(mParts) = 0) or not KeyModifiers(mParts, mModifiers) then
  begin
    Exit;
  end;
  mKey := KeyCode(UpperCase(Trim(mParts[High(mParts)])));
  // Eine Taste ohne Strg oder Alt würde das Tippen stören (nur Funktionstasten dürfen allein stehen).
  if (mKey = 0) or ((mModifiers and (cCtrlBit or cAltBit) = 0) and (mKey < cVkF1)) then
  begin
    Exit;
  end;
  Result := mModifiers or mKey;
end;

/// <summary>Absoluter Pfad: Laufwerk („C:“), UNC oder mit Trenner vorn.</summary>
function IsRooted(const APath: string): Boolean;
begin
  Result := ((Length(APath) >= 2) and (APath[2] = ':')) or ((APath <> '') and CharInSet(APath[1], ['\', '/']));
end;

class function TAtlasTasks.Expand(const ATask: TAtlasTaskDefinition;
  const AVariables: TAtlasTaskVariables): TAtlasTaskDefinition;
var
  mIndex: Integer;
begin
  Result := ATask;
  Result.Command := AVariables.Expand(ATask.Command);
  Result.Args := Copy(ATask.Args);
  Result.WrittenArgs := Copy(ATask.Args);
  for mIndex := 0 to High(Result.Args) do
  begin
    Result.Args[mIndex] := AVariables.Expand(Result.Args[mIndex]);
  end;
  Result.Cwd := Trim(AVariables.Expand(ATask.Cwd));
  if Result.Cwd = '' then
  begin
    Result.Cwd := AVariables.ProjectDir;
  end
  else if not IsRooted(Result.Cwd) and (AVariables.ProjectDir <> '') then
  begin
    // Das Plugin läuft unter Windows: immer „\“.
    if CharInSet(AVariables.ProjectDir[Length(AVariables.ProjectDir)], ['\', '/']) then
    begin
      Result.Cwd := AVariables.ProjectDir + Result.Cwd;
    end
    else
    begin
      Result.Cwd := AVariables.ProjectDir + '\' + Result.Cwd;
    end;
  end;
  Result.EnvValues := Copy(ATask.EnvValues);
  for mIndex := 0 to High(Result.EnvValues) do
  begin
    Result.EnvValues[mIndex] := AVariables.Expand(Result.EnvValues[mIndex]);
  end;
end;

end.
