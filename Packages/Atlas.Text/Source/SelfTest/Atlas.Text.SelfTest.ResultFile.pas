/// <summary>Datei mit dem Ergebnis des letzten Selbsttests der IDE (#3638, get_last_selftest): Format, Schreiben im
/// Plugin, Lesen im Server.</summary>
/// <remarks>
/// Ergebnis eines Selbsttests der IDE (#3638, MCP-Werkzeug get_last_selftest), gemeinsam für Plugin und Server. Nach
/// jedem Lauf schreibt das Modul Selbsttest im Plugin den Bericht, der MCP-Server liest den jüngsten, ohne den Test
/// erneut zu starten:
///   %LOCALAPPDATA%\Atlas\selftest\&lt;jjjjmmtt-hhmmss&gt;.json   (UTF-8, atomar ersetzt; der Name ist die Endzeit in
///   UTC)
///   {"format": 1, "set": Kennung des Satzes, "setTitle": …, "atlasVersion": …, "startedAt"/"finishedAt": ISO 8601 in
///    UTC, "durationMs": …, "summary": {"total", "passed", "failed", "invalid", "manual", "notRun"},
///    "scenarios": [{"id", "title", "area", "outcome": "passed"|"failed"|"invalid"|"manual"|"notRun", "durationMs",
///                   dazu nur, wenn vorhanden: "file"/"line" (Szenariodatei, Zeile 1-basiert), "step":
///                   {"number", "count", "text"} (wo das Szenario stand), "failure": {"kind", "probe", "compare",
///                   "expected", "actual", "elapsedMs", "maxMs", "message", "stepNumber"}, "log": [Zeilen]}]}
/// Die Werte sind Texte und Zahlen, damit der Server die Szenarien des Plugins nicht kennen muss.</remarks>
unit Atlas.Text.SelfTest.ResultFile;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Warum ein Szenario scheiterte (Werte wie TAtlasScenarioFailure im Plugin, als Texte).</summary>
  TSelfTestFailure = record
    Kind: string;
    Probe: string;
    Compare: string;
    Expected: string;
    Actual: string;
    ElapsedMs: Integer;
    MaxMs: Integer;
    Message: string;
    StepNumber: Integer;
    /// <summary>Nichts davon gesetzt: das Szenario scheiterte nicht.</summary>
    function IsEmpty: Boolean;
  end;

  TSelfTestCase = record
    Id: string;
    Title: string;
    Area: string;
    /// <summary>passed, failed, invalid, manual oder notRun (TSelfTestFiles.IsOutcome).</summary>
    Outcome: string;
    DurationMs: Int64;
    /// <summary>Szenariodatei und Zeile der Kennung (1-basiert); '' und 0 ohne.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Wo das Szenario stand (StepCount 0: nicht angegeben).</summary>
    StepNumber: Integer;
    StepCount: Integer;
    StepText: string;
    Failure: TSelfTestFailure;
    /// <summary>Auszug aus atlas.log bei einer Ausnahme im Protokoll.</summary>
    Log: TArray<string>;
    /// <summary>Gilt das Szenario als Fehlschlag (Outcome failed oder invalid)? manual und notRun zählen
    /// nicht.</summary>
    function IsFailure: Boolean;
  end;

  TSelfTestFile = record
    SetId: string;
    SetTitle: string;
    AtlasVersion: string;
    StartedAtUtc: TDateTime;
    FinishedAtUtc: TDateTime;
    /// <summary>Dasselbe in Ortszeit; nur Parse setzt es (ToJson schreibt UTC).</summary>
    FinishedAtLocal: TDateTime;
    DurationMs: Int64;
    Cases: TArray<TSelfTestCase>;
    /// <summary>Zahl der Szenarien mit genau diesem Outcome (TSelfTestFiles.cOutcome…, Groß-/Kleinschreibung
    /// zählt).</summary>
    function Count(const AOutcome: string): Integer;
    /// <summary>Zahl aller Szenarien des Laufs.</summary>
    function Total: Integer;
    /// <summary>Fehlgeschlagene und ungültige Szenarien.</summary>
    function Failed: Integer;
    /// <summary>Index des Szenarios mit der Kennung AId (Groß- und Kleinschreibung egal); -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
  end;

  TSelfTestFiles = class
  public const
    cFormat = 1;
    cFolderName = 'selftest';
    cExtension = '.json';
    cOutcomePassed = 'passed';
    cOutcomeFailed = 'failed';
    cOutcomeInvalid = 'invalid';
    cOutcomeManual = 'manual';
    cOutcomeNotRun = 'notRun';
  public
    /// <summary>Ablage unter ABase (%LOCALAPPDATA%\Atlas).</summary>
    class function Folder(const ABase: string): string; static;
    /// <summary>Dateiname (ohne Ordner) für einen Lauf, der um AFinishedUtc endete: jjjjmmtt-hhmmss.json. Die Namen
    /// sortieren nach der Zeit.</summary>
    class function FileName(AFinishedUtc: TDateTime): string; static;
    /// <summary>Inhalt der Datei (kompaktes JSON).</summary>
    class function ToJson(const AFile: TSelfTestFile): string; static;
    /// <summary>Liest ToJson; False bei kaputtem Inhalt oder höherem Format.</summary>
    class function Parse(const AText: string; out AFile: TSelfTestFile): Boolean; static;
    /// <summary>Ist AOutcome ein bekanntes Ergebnis?</summary>
    class function IsOutcome(const AOutcome: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  System.DateUtils,
  Atlas.Text.Json,
  Atlas.Text.Timestamps;

const
  cOutcomes: array[0..4] of string = (TSelfTestFiles.cOutcomePassed, TSelfTestFiles.cOutcomeFailed,
    TSelfTestFiles.cOutcomeInvalid, TSelfTestFiles.cOutcomeManual, TSelfTestFiles.cOutcomeNotRun);

{ TSelfTestFailure }

function TSelfTestFailure.IsEmpty: Boolean;
begin
  Result := (Kind = '') and (Probe = '') and (Compare = '') and (Expected = '') and (Actual = '') and
    (ElapsedMs = 0) and (MaxMs = 0) and (Message = '') and (StepNumber = 0);
end;

{ TSelfTestCase }

function TSelfTestCase.IsFailure: Boolean;
begin
  Result := (Outcome = TSelfTestFiles.cOutcomeFailed) or (Outcome = TSelfTestFiles.cOutcomeInvalid);
end;

{ TSelfTestFile }

function TSelfTestFile.Count(const AOutcome: string): Integer;
var
  mItem: TSelfTestCase;
begin
  Result := 0;
  for mItem in Cases do
  begin
    if mItem.Outcome = AOutcome then
    begin
      Inc(Result);
    end;
  end;
end;

function TSelfTestFile.Total: Integer;
begin
  Result := Length(Cases);
end;

function TSelfTestFile.Failed: Integer;
begin
  Result := Count(TSelfTestFiles.cOutcomeFailed) + Count(TSelfTestFiles.cOutcomeInvalid);
end;

function TSelfTestFile.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Cases) do
  begin
    if SameText(Cases[mIndex].Id, AId) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

{ TSelfTestFiles }

class function TSelfTestFiles.Folder(const ABase: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ABase) + cFolderName;
end;

class function TSelfTestFiles.FileName(AFinishedUtc: TDateTime): string;
begin
  Result := FormatDateTime('yyyymmdd-hhnnss', AFinishedUtc) + cExtension;
end;

class function TSelfTestFiles.IsOutcome(const AOutcome: string): Boolean;
var
  mKnown: string;
begin
  Result := False;
  for mKnown in cOutcomes do
  begin
    if mKnown = AOutcome then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

function FailureJson(const AFailure: TSelfTestFailure): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'kind', AFailure.Kind);
  TJsonBuild.AddText(Result, 'probe', AFailure.Probe);
  TJsonBuild.AddText(Result, 'compare', AFailure.Compare);
  TJsonBuild.AddText(Result, 'expected', AFailure.Expected);
  TJsonBuild.AddText(Result, 'actual', AFailure.Actual);
  TJsonBuild.AddNumber(Result, 'elapsedMs', AFailure.ElapsedMs);
  TJsonBuild.AddNumber(Result, 'maxMs', AFailure.MaxMs);
  TJsonBuild.AddText(Result, 'message', AFailure.Message);
  TJsonBuild.AddNumber(Result, 'stepNumber', AFailure.StepNumber);
end;

function StepJson(const ACase: TSelfTestCase): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('number', TJSONNumber.Create(ACase.StepNumber));
  Result.AddPair('count', TJSONNumber.Create(ACase.StepCount));
  TJsonBuild.AddText(Result, 'text', ACase.StepText);
end;

function CaseJson(const ACase: TSelfTestCase): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ACase.Id);
  TJsonBuild.AddText(Result, 'title', ACase.Title);
  TJsonBuild.AddText(Result, 'area', ACase.Area);
  Result.AddPair('outcome', ACase.Outcome);
  Result.AddPair('durationMs', TJSONNumber.Create(ACase.DurationMs));
  TJsonBuild.AddText(Result, 'file', ACase.FileName);
  TJsonBuild.AddNumber(Result, 'line', ACase.Line);
  if ACase.StepCount > 0 then
  begin
    Result.AddPair('step', StepJson(ACase));
  end;
  if not ACase.Failure.IsEmpty then
  begin
    Result.AddPair('failure', FailureJson(ACase.Failure));
  end;
  if Length(ACase.Log) > 0 then
  begin
    Result.AddPair('log', TJsonBuild.Strings(ACase.Log));
  end;
end;

function SummaryJson(const AFile: TSelfTestFile): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('total', TJSONNumber.Create(AFile.Total));
  Result.AddPair('passed', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomePassed)));
  Result.AddPair('failed', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeFailed)));
  Result.AddPair('invalid', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeInvalid)));
  Result.AddPair('manual', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeManual)));
  Result.AddPair('notRun', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeNotRun)));
end;

class function TSelfTestFiles.ToJson(const AFile: TSelfTestFile): string;
var
  mRoot: TJSONObject;
  mCases: TJSONArray;
  mCase: TSelfTestCase;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('set', AFile.SetId);
    TJsonBuild.AddText(mRoot, 'setTitle', AFile.SetTitle);
    TJsonBuild.AddText(mRoot, 'atlasVersion', AFile.AtlasVersion);
    mRoot.AddPair('startedAt', DateToISO8601(AFile.StartedAtUtc, True));
    mRoot.AddPair('finishedAt', DateToISO8601(AFile.FinishedAtUtc, True));
    mRoot.AddPair('durationMs', TJSONNumber.Create(AFile.DurationMs));
    mRoot.AddPair('summary', SummaryJson(AFile));
    mCases := TJSONArray.Create;
    mRoot.AddPair('scenarios', mCases);
    for mCase in AFile.Cases do
    begin
      mCases.AddElement(CaseJson(mCase));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

function FailureOf(AItem: TJSONObject): TSelfTestFailure;
begin
  Result := Default(TSelfTestFailure);
  if AItem = nil then
  begin
    Exit;
  end;
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Probe := TJsonRead.Text(AItem, 'probe');
  Result.Compare := TJsonRead.Text(AItem, 'compare');
  Result.Expected := TJsonRead.Text(AItem, 'expected');
  Result.Actual := TJsonRead.Text(AItem, 'actual');
  Result.ElapsedMs := TJsonRead.IntOr(AItem, 'elapsedMs', 0);
  Result.MaxMs := TJsonRead.IntOr(AItem, 'maxMs', 0);
  Result.Message := TJsonRead.Text(AItem, 'message');
  Result.StepNumber := TJsonRead.IntOr(AItem, 'stepNumber', 0);
end;

function CaseOf(AItem: TJSONObject): TSelfTestCase;
var
  mStep: TJSONObject;
begin
  Result := Default(TSelfTestCase);
  Result.Id := TJsonRead.Text(AItem, 'id');
  Result.Title := TJsonRead.Text(AItem, 'title');
  Result.Area := TJsonRead.Text(AItem, 'area');
  Result.Outcome := TJsonRead.Text(AItem, 'outcome');
  if not TSelfTestFiles.IsOutcome(Result.Outcome) then
  begin
    Result.Outcome := TSelfTestFiles.cOutcomeNotRun;
  end;
  Result.DurationMs := TJsonRead.Int64Or(AItem, 'durationMs', 0);
  Result.FileName := TJsonRead.Text(AItem, 'file');
  Result.Line := TJsonRead.IntOr(AItem, 'line', 0);
  mStep := TJsonRead.Obj(AItem, 'step');
  if mStep <> nil then
  begin
    Result.StepNumber := TJsonRead.IntOr(mStep, 'number', 0);
    Result.StepCount := TJsonRead.IntOr(mStep, 'count', 0);
    Result.StepText := TJsonRead.Text(mStep, 'text');
  end;
  Result.Failure := FailureOf(TJsonRead.Obj(AItem, 'failure'));
  Result.Log := TJsonRead.Strings(AItem, 'log');
end;

class function TSelfTestFiles.Parse(const AText: string; out AFile: TSelfTestFile): Boolean;
var
  mRoot: TJSONObject;
  mCases: TJSONArray;
  mItem: TJSONValue;
  mFormat: Integer;
begin
  AFile := Default(TSelfTestFile);
  mRoot := TJsonRead.ParseObject(AText);
  if mRoot = nil then
  begin
    Exit(False);
  end;
  try
    mFormat := TJsonRead.IntOr(mRoot, 'format', 0);
    Result := (mFormat >= 1) and (mFormat <= cFormat) and (TJsonRead.Text(mRoot, 'set') <> '');
    if not Result then
    begin
      Exit;
    end;
    AFile.SetId := TJsonRead.Text(mRoot, 'set');
    AFile.SetTitle := TJsonRead.Text(mRoot, 'setTitle');
    AFile.AtlasVersion := TJsonRead.Text(mRoot, 'atlasVersion');
    AFile.StartedAtUtc := TTextTimestamp.IsoOrZero(TJsonRead.Text(mRoot, 'startedAt'), True);
    AFile.FinishedAtUtc := TTextTimestamp.IsoOrZero(TJsonRead.Text(mRoot, 'finishedAt'), True);
    AFile.FinishedAtLocal := TTextTimestamp.IsoOrZero(TJsonRead.Text(mRoot, 'finishedAt'), False);
    AFile.DurationMs := TJsonRead.Int64Or(mRoot, 'durationMs', 0);
    mCases := TJsonRead.Items(mRoot, 'scenarios');
    if mCases = nil then
    begin
      Exit;
    end;
    for mItem in mCases do
    begin
      if mItem is TJSONObject then
      begin
        AFile.Cases := AFile.Cases + [CaseOf(TJSONObject(mItem))];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
