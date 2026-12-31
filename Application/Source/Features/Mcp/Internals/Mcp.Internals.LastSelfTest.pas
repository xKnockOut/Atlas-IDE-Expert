/// <summary>Letzter Selbsttest der IDE für KI-Assistenten (get_last_selftest).</summary>
/// <remarks>
/// Letzter Selbsttest der IDE für KI-Assistenten (MCP-Werkzeug get_last_selftest, #3638): liest, was das Modul
/// Selbsttest nach jedem Lauf ohne Bedienung oder auf „Bericht speichern“ ablegt (Atlas.Text.SelfTest.ResultFile, je
/// Lauf eine Datei unter %LOCALAPPDATA%\Atlas\selftest), ohne etwas auszuführen. Wählt den neuesten Bericht (eines
/// Satzes), filtert nach only (failed, passed, manual, notRun, all), zeigt höchstens max Szenarien und den Rest als Zahl, als
/// Text oder JSON. Die Dateien liest Mcp.Internals.Tools.SelfTest; hier nur Auswahl und Ausgabe, damit es ohne
/// Dateisystem testbar bleibt.</remarks>
unit Mcp.Internals.LastSelfTest;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.SelfTest.ResultFile;

type
{$SCOPEDENUMS ON}
  TMcpLastSelfTestFilter = (Failed, Passed, Manual, NotRun, All);
{$SCOPEDENUMS OFF}

  TMcpLastSelfTestRequest = record
  public const
    cDefaultMax = 20;
    cMaxMax = 500;
  public
    SetId: string;
    Only: TMcpLastSelfTestFilter;
    Max: Integer;
    AsJson: Boolean;
    /// <summary>Argumente von get_last_selftest; EMcpToolError bei ungültigen Werten.</summary>
    class function FromArguments(const AArguments: TJSONObject): TMcpLastSelfTestRequest; static;
  end;

  TMcpLastSelfTest = class
  public
    /// <summary>Neuester Bericht aus AFiles (nach FinishedAtUtc), mit ASetId nur einer dieses Satzes; -1 mit Grund
    /// in AReason, wenn keiner passt.</summary>
    class function Pick(const AFiles: TArray<TSelfTestFile>; const ASetId: string; out AReason: string): Integer;
      static;
    /// <summary>Ergebnis von get_last_selftest.</summary>
    class function Report(const AFile: TSelfTestFile; const ARequest: TMcpLastSelfTestRequest): string; static;
    /// <summary>Antwort, solange unter AFolder kein Bericht liegt.</summary>
    class function NoReports(const AFolder: string): string; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.StrUtils,
  System.DateUtils,
  Atlas.Text.TestResults,
  Atlas.Text.Json,
  Mcp.Contract.Errors,
  Mcp.Internals.Arguments,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TLastSelfTestText = (NoReports, UnknownSet, OnlyInvalid, MaxInvalid, FormatInvalid, Header, NoneMatch, More, Step,
    Probe, Values, Late, Location, LogLine);

const
  cTexts: array[TLastSelfTestText] of TAtlasText = (
    (De: 'Noch kein Selbsttest der IDE abgelegt. Den Satz in der IDE im Fenster „Atlas-Selbsttest“ abspielen und den ' +
      'Bericht speichern oder ohne Bedienung laufen lassen (Tools/Invoke-IdeSelfTest.ps1); die Berichte liegen ' +
      'unter %s.';
     En: 'No self-test of the IDE stored yet. Play the set in the IDE in the window "Atlas Self-test" and save the ' +
      'report, or run it unattended (Tools/Invoke-IdeSelfTest.ps1); the reports are stored under %s.'),
    (De: 'Kein abgelegter Selbsttest für den Satz „%s“. Vorhanden: %s';
     En: 'No stored self-test for the set "%s". Available: %s'),
    (De: '"only" ist failed, passed, manual, notRun oder all';
     En: '"only" is failed, passed, manual, notRun or all'),
    (De: '"max" ist eine ganze Zahl von 1 bis %d'; En: '"max" is a whole number from 1 to %d'),
    (De: '"format" ist text oder json'; En: '"format" is text or json'),
    (De: '%s · Atlas %s · %s · %d Szenarien: %d bestanden, %d fehlgeschlagen, %d ungültig, %d von Hand, ' +
      '%d nicht gelaufen · %s';
     En: '%s · Atlas %s · %s · %d scenarios: %d passed, %d failed, %d invalid, %d manual, %d not run · %s'),
    (De: 'Keine Szenarien für only=%s.'; En: 'No scenarios for only=%s.'),
    (De: '… %d weitere (max)'; En: '… %d more (max)'),
    (De: 'Schritt %d von %d: %s'; En: 'Step %d of %d: %s'),
    (De: 'Prüfpunkt %s (%s)'; En: 'Probe %s (%s)'),
    (De: 'Erwartet %s, erhalten %s'; En: 'Expected %s, actual %s'),
    (De: 'zu langsam: %d ms, erlaubt %d ms'; En: 'too slow: %d ms, allowed %d ms'),
    (De: 'Datei %s'; En: 'File %s'),
    (De: 'Protokoll: %s'; En: 'Log: %s'));

  cFilterNames: array[TMcpLastSelfTestFilter] of string = ('failed', 'passed', 'manual', 'notRun', 'all');

{$SCOPEDENUMS OFF}

{ TMcpLastSelfTestRequest }

class function TMcpLastSelfTestRequest.FromArguments(const AArguments: TJSONObject): TMcpLastSelfTestRequest;
var
  mOnly, mFormat: string;
  mMax: Integer;
  mFilter: TMcpLastSelfTestFilter;
  mKnown: Boolean;
begin
  Result := Default(TMcpLastSelfTestRequest);
  Result.Max := cDefaultMax;
  // Über eine eigene Variable: Delphis TryGetValue setzt den out-Wert auch ohne Schlüssel.
  if (AArguments <> nil) and AArguments.TryGetValue<Integer>('max', mMax) then
  begin
    Result.Max := mMax;
  end;
  if (Result.Max < 1) or (Result.Max > cMaxMax) then
  begin
    raise EMcpToolError.Create(cTexts[TLastSelfTestText.MaxInvalid].Fmt([cMaxMax]));
  end;
  Result.SetId := Trim(TMcpArgs.OptionalString(AArguments, 'set'));
  mOnly := Trim(TMcpArgs.OptionalString(AArguments, 'only'));
  Result.Only := TMcpLastSelfTestFilter.Failed;
  mKnown := mOnly = '';
  for mFilter := Low(TMcpLastSelfTestFilter) to High(TMcpLastSelfTestFilter) do
  begin
    if SameText(mOnly, cFilterNames[mFilter]) then
    begin
      Result.Only := mFilter;
      mKnown := True;
    end;
  end;
  if not mKnown then
  begin
    raise EMcpToolError.Create(cTexts[TLastSelfTestText.OnlyInvalid].Text);
  end;
  mFormat := Trim(TMcpArgs.OptionalString(AArguments, 'format'));
  if (mFormat <> '') and not SameText(mFormat, 'text') and not SameText(mFormat, 'json') then
  begin
    raise EMcpToolError.Create(cTexts[TLastSelfTestText.FormatInvalid].Text);
  end;
  Result.AsJson := SameText(mFormat, 'json');
end;

{ TMcpLastSelfTest }

function SetNames(const AFiles: TArray<TSelfTestFile>): string;
var
  mFile: TSelfTestFile;
begin
  Result := '';
  for mFile in AFiles do
  begin
    if Pos(', ' + mFile.SetId + ',', ', ' + Result + ',') = 0 then
    begin
      Result := Result + IfThen(Result = '', '', ', ') + mFile.SetId;
    end;
  end;
end;

class function TMcpLastSelfTest.Pick(const AFiles: TArray<TSelfTestFile>; const ASetId: string;
  out AReason: string): Integer;
var
  mIndex: Integer;
begin
  AReason := '';
  Result := -1;
  for mIndex := 0 to High(AFiles) do
  begin
    if ((ASetId = '') or SameText(AFiles[mIndex].SetId, ASetId)) and
      ((Result < 0) or (AFiles[mIndex].FinishedAtUtc > AFiles[Result].FinishedAtUtc)) then
    begin
      Result := mIndex;
    end;
  end;
  if Result < 0 then
  begin
    AReason := cTexts[TLastSelfTestText.UnknownSet].Fmt([ASetId, SetNames(AFiles)]);
  end;
end;

function Selected(const AFile: TSelfTestFile; AFilter: TMcpLastSelfTestFilter): TArray<Integer>;
var
  mIndex: Integer;
  mOutcome: string;
  mTake: Boolean;
begin
  Result := nil;
  for mIndex := 0 to High(AFile.Cases) do
  begin
    mOutcome := AFile.Cases[mIndex].Outcome;
    case AFilter of
      TMcpLastSelfTestFilter.Failed:
        mTake := AFile.Cases[mIndex].IsFailure;
      TMcpLastSelfTestFilter.Passed:
        mTake := mOutcome = TSelfTestFiles.cOutcomePassed;
      TMcpLastSelfTestFilter.Manual:
        mTake := mOutcome = TSelfTestFiles.cOutcomeManual;
      TMcpLastSelfTestFilter.NotRun:
        mTake := mOutcome = TSelfTestFiles.cOutcomeNotRun;
    else
      mTake := True;
    end;
    if mTake then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function Symbol(const AOutcome: string): string;
begin
  if AOutcome = TSelfTestFiles.cOutcomePassed then
  begin
    Result := '✔';
  end
  else if (AOutcome = TSelfTestFiles.cOutcomeNotRun) or (AOutcome = TSelfTestFiles.cOutcomeManual) then
  begin
    Result := '–';
  end
  else
  begin
    Result := '✖';
  end;
end;

function HeaderLine(const AFile: TSelfTestFile): string;
var
  mTitle: string;
begin
  mTitle := AFile.SetTitle;
  if mTitle = '' then
  begin
    mTitle := AFile.SetId;
  end;
  Result := cTexts[TLastSelfTestText.Header].Fmt([mTitle, AFile.AtlasVersion,
    FormatDateTime('dd"."mm"."yyyy hh":"nn', AFile.FinishedAtLocal, TFormatSettings.Invariant), AFile.Total,
    AFile.Count(TSelfTestFiles.cOutcomePassed), AFile.Count(TSelfTestFiles.cOutcomeFailed),
    AFile.Count(TSelfTestFiles.cOutcomeInvalid), AFile.Count(TSelfTestFiles.cOutcomeManual),
    AFile.Count(TSelfTestFiles.cOutcomeNotRun), TTestResults.DurationText(AFile.DurationMs,
    FormatSettings.DecimalSeparator)]);
end;

/// <summary>Zeilen unter dem Szenario: Datei, Schritt, Prüfpunkt, Meldung, Auszug aus dem Protokoll.</summary>
procedure AddDetails(ABuilder: TStringBuilder; const ACase: TSelfTestCase);
var
  mFailure: TSelfTestFailure;
  mLine: string;
begin
  mFailure := ACase.Failure;
  if ACase.FileName <> '' then
  begin
    ABuilder.Append('  ').AppendLine(cTexts[TLastSelfTestText.Location].Fmt([ExtractFileName(
      ACase.FileName.Replace('\', PathDelim).Replace('/', PathDelim)) + IfThen(ACase.Line > 0, ':' +
      IntToStr(ACase.Line), '')]));
  end;
  if ACase.StepCount > 0 then
  begin
    ABuilder.Append('  ').AppendLine(cTexts[TLastSelfTestText.Step].Fmt([ACase.StepNumber, ACase.StepCount,
      ACase.StepText]));
  end;
  if mFailure.Probe <> '' then
  begin
    ABuilder.Append('  ').AppendLine(cTexts[TLastSelfTestText.Probe].Fmt([mFailure.Probe, mFailure.Compare]));
  end;
  if (mFailure.Expected <> '') or (mFailure.Actual <> '') then
  begin
    ABuilder.Append('  ').AppendLine(cTexts[TLastSelfTestText.Values].Fmt([mFailure.Expected, mFailure.Actual]));
  end;
  if mFailure.MaxMs > 0 then
  begin
    ABuilder.Append('  ').AppendLine(cTexts[TLastSelfTestText.Late].Fmt([mFailure.ElapsedMs, mFailure.MaxMs]));
  end;
  if mFailure.Message <> '' then
  begin
    ABuilder.Append('  ').AppendLine(mFailure.Message);
  end;
  for mLine in ACase.Log do
  begin
    ABuilder.Append('  ').AppendLine(cTexts[TLastSelfTestText.LogLine].Fmt([mLine]));
  end;
end;

function TextReport(const AFile: TSelfTestFile; const ARequest: TMcpLastSelfTestRequest): string;
var
  mBuilder: TStringBuilder;
  mIndexes: TArray<Integer>;
  mIndex, mShown: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.AppendLine(HeaderLine(AFile));
    mIndexes := Selected(AFile, ARequest.Only);
    if Length(mIndexes) = 0 then
    begin
      mBuilder.AppendLine(cTexts[TLastSelfTestText.NoneMatch].Fmt([cFilterNames[ARequest.Only]]));
    end;
    mShown := 0;
    for mIndex in mIndexes do
    begin
      if mShown >= ARequest.Max then
      begin
        Break;
      end;
      mBuilder.Append(Symbol(AFile.Cases[mIndex].Outcome)).Append(' ').Append(AFile.Cases[mIndex].Id).Append(' (')
        .Append(AFile.Cases[mIndex].Area).Append(')  ').AppendLine(TTestResults.DurationText(
        AFile.Cases[mIndex].DurationMs, FormatSettings.DecimalSeparator));
      AddDetails(mBuilder, AFile.Cases[mIndex]);
      Inc(mShown);
    end;
    if Length(mIndexes) > mShown then
    begin
      mBuilder.AppendLine(cTexts[TLastSelfTestText.More].Fmt([Length(mIndexes) - mShown]));
    end;
    Result := mBuilder.ToString.TrimRight;
  finally
    mBuilder.Free;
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
  TJsonBuild.AddText(Result, 'message', AFailure.Message);
  Result.AddPair('elapsedMs', TJSONNumber.Create(AFailure.ElapsedMs));
  Result.AddPair('maxMs', TJSONNumber.Create(AFailure.MaxMs));
end;

function CaseJson(const ACase: TSelfTestCase): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ACase.Id);
  TJsonBuild.AddText(Result, 'title', ACase.Title);
  TJsonBuild.AddText(Result, 'area', ACase.Area);
  Result.AddPair('outcome', ACase.Outcome);
  Result.AddPair('durationMs', TJSONNumber.Create(ACase.DurationMs));
  if ACase.FileName <> '' then
  begin
    Result.AddPair('file', ACase.FileName);
    Result.AddPair('line', TJSONNumber.Create(ACase.Line));
  end;
  if ACase.StepCount > 0 then
  begin
    Result.AddPair('step', TJSONNumber.Create(ACase.StepNumber));
    Result.AddPair('stepCount', TJSONNumber.Create(ACase.StepCount));
    TJsonBuild.AddText(Result, 'stepText', ACase.StepText);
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

function JsonReport(const AFile: TSelfTestFile; const ARequest: TMcpLastSelfTestRequest): string;
var
  mRoot: TJSONObject;
  mCases: TJSONArray;
  mIndexes: TArray<Integer>;
  mIndex, mShown: Integer;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('set', AFile.SetId);
    TJsonBuild.AddText(mRoot, 'setTitle', AFile.SetTitle);
    TJsonBuild.AddText(mRoot, 'atlasVersion', AFile.AtlasVersion);
    mRoot.AddPair('finishedAt', DateToISO8601(AFile.FinishedAtUtc, True));
    mRoot.AddPair('durationMs', TJSONNumber.Create(AFile.DurationMs));
    mRoot.AddPair('total', TJSONNumber.Create(AFile.Total));
    mRoot.AddPair('passed', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomePassed)));
    mRoot.AddPair('failed', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeFailed)));
    mRoot.AddPair('invalid', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeInvalid)));
    mRoot.AddPair('manual', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeManual)));
    mRoot.AddPair('notRun', TJSONNumber.Create(AFile.Count(TSelfTestFiles.cOutcomeNotRun)));
    mRoot.AddPair('only', cFilterNames[ARequest.Only]);
    mCases := TJSONArray.Create;
    mRoot.AddPair('scenarios', mCases);
    mIndexes := Selected(AFile, ARequest.Only);
    mShown := 0;
    for mIndex in mIndexes do
    begin
      if mShown >= ARequest.Max then
      begin
        Break;
      end;
      mCases.AddElement(CaseJson(AFile.Cases[mIndex]));
      Inc(mShown);
    end;
    mRoot.AddPair('omitted', TJSONNumber.Create(Length(mIndexes) - mShown));
    Result := mRoot.Format(2);
  finally
    mRoot.Free;
  end;
end;

class function TMcpLastSelfTest.Report(const AFile: TSelfTestFile; const ARequest: TMcpLastSelfTestRequest): string;
begin
  if ARequest.AsJson then
  begin
    Result := JsonReport(AFile, ARequest);
  end
  else
  begin
    Result := TextReport(AFile, ARequest);
  end;
end;

class function TMcpLastSelfTest.NoReports(const AFolder: string): string;
begin
  Result := cTexts[TLastSelfTestText.NoReports].Fmt([AFolder]);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.LastSelfTest', cTexts);

end.
