/// <summary>Teilmessung der Testabdeckung für measure_test_coverage und --measure-coverage.</summary>
/// <remarks>
/// Host-Rolle Core: Teilmessung der Testabdeckung (#4052) für measure_test_coverage und --measure-coverage. Startet
/// Tools/Linux/Measure-Coverage.sh für einen Bereich (--area) oder eine Liste von Testunits (--list) mit dem
/// Ausgabeordner Output/Linux64/Coverage-Teil.
///
/// MCP (Run): Die Messung dauert Minuten bis Stunden (Valgrind); das Werkzeug blockiert deshalb nicht, sondern startet
/// das Skript mit --background und einer Zeitgrenze (--timeout) und kehrt sofort zurück. Den Stand liest es aus den
/// Dateien des Skripts im Ausgabeordner: measure.pid (Prozess), measure.info (Anfrage), measure.exit (Exit-Code am
/// Ende), measure.log (Protokoll). Läuft schon eine Messung, startet es keine zweite (Läufe schließen sich aus, das
/// Skript sperrt mit flock und endet mit Exit-Code 5). Als laufend gilt eine Messung nur, solange sie diese Sperre
/// hält: Nach einem harten Abbruch kann ein fremder Prozess die Nummer aus measure.pid haben (#4322), die Sperre gibt
/// das Betriebssystem mit dem Prozess frei. Nach dem Ende nennt die Antwort den Exit-Code und die
/// Abdeckung des Bereichs wie get_test_coverage, die aber nur, wenn der Lauf durchkam (Exit-Code 0 oder 4). Nach einer
/// Testliste stehen alle Bereiche ohne Untergrenze da: Keiner ist vollständig gemessen.
///
/// Kommandozeile (Foreground): dasselbe Skript im Vordergrund, ohne Zeitgrenze, wenn keine angegeben ist.
///
/// JSON (Format 1): {"format": 1, "state": "started|running|done|aborted|none|busy", "folder": "…", "pid": 4711,
///   "area": "…", "tests": 3, "timeout": "30m", "started": "…", "exitCode": 0, "log": ["…"], "coverage": {…}}
///   (Felder fehlen, wenn sie unbekannt sind; coverage nur bei done mit exitCode 0 oder 4, wie get_test_coverage mit
///   area bzw. nach einer Testliste ohne floor und gap).</remarks>
unit Core.CoverageMeasure;

interface

uses
  System.SysUtils,
  Atlas.Common.Process.Contract,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Startet einen Prozess, wartet auf sein Ende und liefert den Exit-Code; AOnLine erhält die Ausgabe.
  /// </summary>
  TCoverageMeasureRunFunc = reference to function(const ARequest: TProcessRequest;
    const AOnLine: TProcessLineEvent): Integer;

  /// <summary>Was die Teilmessung vom Betriebssystem braucht.</summary>
  TCoverageMeasureHost = record
    Run: TCoverageMeasureRunFunc;
    /// <summary>Läuft der Prozess APid noch?</summary>
    Running: TFunc<Cardinal, Boolean>;
    /// <summary>Hält eine Messung die Sperrdatei (voller Pfad)?</summary>
    Locked: TFunc<string, Boolean>;
    /// <summary>Vorgabe-Kodierungen für die gemessenen Quellen ohne BOM; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
  end;

  TCoverageMeasureRequest = record
    /// <summary>Wurzel des Repositorys (mit Tools/Linux/Measure-Coverage.sh).</summary>
    Root: string;
    /// <summary>Bereich wie in CoverageBaseline.json; '' = Tests.</summary>
    Area: string;
    /// <summary>Testunits (Namen wie in FpcTests.txt), wenn Area leer ist.</summary>
    Tests: TArray<string>;
    /// <summary>Zeitgrenze des Laufs unter Callgrind in Minuten; 0 = keine.</summary>
    TimeoutMinutes: Integer;
    /// <summary>Nur den Stand nennen, nichts starten.</summary>
    StatusOnly: Boolean;
    Json: Boolean;
  end;

  TCoverageMeasure = record
  public const
    /// <summary>Exit-Code von Measure-Coverage.sh, wenn schon eine Messung läuft.</summary>
    cExitBusy = 5;
    cFolder = 'Output' + PathDelim + 'Linux64' + PathDelim + 'Coverage-Teil'; // german-ok: Ordnername wie im Skript
    cScript = 'Tools' + PathDelim + 'Linux' + PathDelim + 'Measure-Coverage.sh';
    /// <summary>Sperrdatei, die Measure-Coverage.sh für die Dauer der Messung mit flock hält.</summary>
    cLock = 'Output' + PathDelim + 'Linux64' + PathDelim + 'Measure-Coverage.lock';
  public
    /// <summary>Ausgabeordner der Teilmessung im Repository ARoot.</summary>
    class function FolderOf(const ARoot: string): string; static;
    /// <summary>Gibt es, was die Messung braucht? Nur unter Linux mit valgrind in den Ordnern ASearchPath (PATH) und
    /// Measure-Coverage.sh unter der Wurzel ARoot: In fremden Projekten scheiterte jeder Aufruf erst in bash.
    /// </summary>
    class function Supported(const ARoot, ASearchPath: string): Boolean; static;
    /// <summary>Host mit AProcess für den Start des Skripts und den Prozessen der Plattform.</summary>
    class function ProcessHost(const AProcess: IProcessRunner): TCoverageMeasureHost; static;
    /// <summary>MCP: startet im Hintergrund oder nennt den Stand (siehe Kopf der Unit). AFailed bei Aufruffehlern
    /// und wenn das Skript nicht starten konnte; die Antwort ist dann die Meldung.</summary>
    class function Run(const ARequest: TCoverageMeasureRequest; const AHost: TCoverageMeasureHost;
      out AFailed: Boolean): string; static;
    /// <summary>Kommandozeile: misst im Vordergrund; Exit-Code des Skripts.</summary>
    class function Foreground(const ARequest: TCoverageMeasureRequest; const ARun: TCoverageMeasureRunFunc;
      const AOnLine: TProcessLineEvent): Integer; static;
    /// <summary>Abdeckung des Bereichs AArea aus dem Ausgabeordner der Teilmessung wie get_test_coverage; '' = alle
    /// Bereiche, ohne Vergleich mit den Untergrenzen, weil die Messung keinen vollständig erfasst hat. Bei unbekanntem
    /// Bereich die Meldung.</summary>
    class function Coverage(const ARoot, AArea: string; AJson: Boolean; const AEncodings: IFileEncodings): string;
      static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Testing.Coverage,
  Atlas.Common.Testing.Coverage.Report,
  Framework.Server;

{$SCOPEDENUMS ON}

type
  TCoverageMeasureText = (Heading, Started, Running, Done, Aborted, None, Busy, Missing, Process, Area, Tests,
    Timeout, StartedAt, Folder, ExitCode, Log, NextStatus, ExitOk, ExitBelowFloor, ExitTimeout, ExitFailed,
    WithoutFloors);

  TMeasureStateKind = (None, Started, Running, Done, Aborted, Busy);

{$SCOPEDENUMS OFF}

type
  /// <summary>Stand aus den Dateien von Measure-Coverage.sh im Ausgabeordner.</summary>
  TMeasureState = record
    Kind: TMeasureStateKind;
    Folder: string;
    Pid: Cardinal;
    ExitCode: Integer;
    Area: string;
    Tests: Integer;
    Timeout: string;
    Started: string;
    Log: TArray<string>;
  end;

const
  cTexts: array[TCoverageMeasureText] of TAtlasText = (
    (De: 'Teilmessung der Testabdeckung'; En: 'Partial test coverage measurement'),
    (De: 'Die Messung läuft im Hintergrund. Sie dauert je nach Zahl der Testunits Minuten bis Stunden.';
     En: 'The measurement runs in the background. Depending on the number of test units it takes minutes to ' +
     'hours.'),
    (De: 'Die Messung läuft noch; eine zweite startet erst danach.';
     En: 'The measurement is still running; a second one starts only afterwards.'),
    (De: 'Die Messung ist beendet.'; En: 'The measurement has finished.'),
    (De: 'Die Messung endete ohne Exit-Code (abgebrochen); Einzelheiten im Protokoll.';
     En: 'The measurement ended without exit code (aborted); details in the log.'),
    (De: 'Keine Teilmessung im Ausgabeordner; starten mit area oder tests.';
     En: 'No partial measurement in the output folder; start one with area or tests.'),
    (De: 'Eine andere Messung läuft bereits (Sperre Output/Linux64/Measure-Coverage.lock); später erneut.';
     En: 'Another measurement is already running (lock Output/Linux64/Measure-Coverage.lock); try again later.'),
    (De: 'Bereich (area) oder Testunits (tests) fehlen'; En: 'Area (area) or test units (tests) missing'),
    (De: 'Prozess'; En: 'Process'),
    (De: 'Bereich'; En: 'Area'),
    (De: 'Testunits'; En: 'Test units'),
    (De: 'Zeitgrenze'; En: 'Time limit'),
    (De: 'Gestartet'; En: 'Started'),
    (De: 'Ausgabeordner'; En: 'Output folder'),
    (De: 'Exit-Code'; En: 'Exit code'),
    (De: 'Letzte Zeilen des Protokolls'; En: 'Last lines of the log'),
    (De: 'Stand mit measure_test_coverage und status true; nach dem Ende das Ergebnis dort oder mit ' +
     'get_test_coverage, folder %s.';
     En: 'Status with measure_test_coverage and status true; after the end the result there or with ' +
     'get_test_coverage, folder %s.'),
    (De: 'Messung fertig.'; En: 'Measurement complete.'),
    (De: 'Ein Bereich liegt unter seiner Untergrenze (Tools/Linux/CoverageBaseline.json).';
     En: 'An area is below its floor (Tools/Linux/CoverageBaseline.json).'),
    (De: 'Zeitgrenze erreicht; die Messung wurde abgebrochen. Kleineren Bereich wählen oder timeoutMinutes erhöhen.';
     En: 'Time limit reached; the measurement was stopped. Choose a smaller area or raise timeoutMinutes.'),
    (De: 'Die Messung ist gescheitert; Einzelheiten im Protokoll.';
     En: 'The measurement failed; details in the log.'),
    (De: 'Nur die genannten Testunits oder Bereiche sind gemessen. Die Zahlen anderer Bereiche sind unvollständig, ' +
     'deshalb ohne Vergleich mit den Untergrenzen.';
     En: 'Only the given test units or areas were measured. The figures of other areas are incomplete, therefore ' +
     'without a comparison with the floors.'));

  cStateNames: array[TMeasureStateKind] of string = ('none', 'started', 'running', 'done', 'aborted', 'busy');
  cLogLines = 10;
  cExitBelowFloor = 4;
  cExitTimeout = 6;

function Txt(AText: TCoverageMeasureText): string;
begin
  Result := cTexts[AText].Text;
end;

/// <summary>Inhalt von AFileName ohne Leerraum am Rand; '' ohne Datei.</summary>
function FileText(const AFileName: string): string;
begin
  Result := '';
  if TFile.Exists(AFileName) then
  begin
    Result := Trim(TFile.ReadAllText(AFileName, TEncoding.UTF8));
  end;
end;

/// <summary>Letzte cLogLines Zeilen von measure.log.</summary>
function LogTail(const AFileName: string): TArray<string>;
var
  mLines: TStringList;
  mIndex: Integer;
begin
  Result := nil;
  if not TFile.Exists(AFileName) then
  begin
    Exit;
  end;
  mLines := TStringList.Create;
  try
    mLines.LoadFromFile(AFileName, TEncoding.UTF8);
    for mIndex := mLines.Count - cLogLines to mLines.Count - 1 do
    begin
      if mIndex >= 0 then
      begin
        Result := Result + [mLines[mIndex]];
      end;
    end;
  finally
    mLines.Free;
  end;
end;

/// <summary>Anfrage aus measure.info (Zeilen Name=Wert; area mehrfach).</summary>
procedure ReadInfo(const AFileName: string; var AState: TMeasureState);
var
  mLine, mName, mValue: string;
  mSplit: Integer;
begin
  for mLine in FileText(AFileName).Split([#10]) do
  begin
    mSplit := Pos('=', mLine);
    if mSplit = 0 then
    begin
      Continue;
    end;
    mName := Trim(Copy(mLine, 1, mSplit - 1));
    mValue := Trim(Copy(mLine, mSplit + 1, MaxInt));
    if mName = 'area' then
    begin
      AState.Area := string.Join(', ', [AState.Area, mValue]).TrimLeft([',', ' ']);
    end
    else if mName = 'tests' then
    begin
      AState.Tests := StrToIntDef(mValue, 0);
    end
    else if mName = 'timeout' then
    begin
      AState.Timeout := mValue;
    end
    else if mName = 'started' then
    begin
      AState.Started := mValue;
    end;
  end;
end;

/// <summary>Läuft die Messung mit dem Prozess APid noch? Die Nummer allein genügt nicht, sie kann nach einem harten
/// Abbruch wieder vergeben sein.</summary>
function StillRunning(const AHost: TCoverageMeasureHost; const ARoot: string; APid: Cardinal): Boolean;
begin
  Result := Assigned(AHost.Running) and AHost.Running(APid) and Assigned(AHost.Locked) and
    AHost.Locked(TPath.Combine(ARoot, TCoverageMeasure.cLock));
end;

function ReadState(const ARoot: string; const AHost: TCoverageMeasureHost): TMeasureState;
var
  mFolder: string;
  mPid: Int64;
begin
  mFolder := TCoverageMeasure.FolderOf(ARoot);
  Result := Default(TMeasureState);
  Result.Folder := mFolder;
  if not TryStrToInt64(FileText(TPath.Combine(mFolder, 'measure.pid')), mPid) then
  begin
    Exit;
  end;
  Result.Pid := Cardinal(mPid);
  ReadInfo(TPath.Combine(mFolder, 'measure.info'), Result);
  Result.Log := LogTail(TPath.Combine(mFolder, 'measure.log'));
  if TryStrToInt(FileText(TPath.Combine(mFolder, 'measure.exit')), Result.ExitCode) then
  begin
    Result.Kind := TMeasureStateKind.Done;
  end
  else if StillRunning(AHost, ARoot, Result.Pid) then
  begin
    Result.Kind := TMeasureStateKind.Running;
  end
  else
  begin
    Result.Kind := TMeasureStateKind.Aborted;
  end;
end;

/// <summary>Aufruf von Measure-Coverage.sh; mit Tests schreibt es die Liste in den Ausgabeordner.</summary>
function ScriptRequest(const ARequest: TCoverageMeasureRequest; ABackground: Boolean): TProcessRequest;
var
  mFolder, mList: string;
begin
  mFolder := TCoverageMeasure.FolderOf(ARequest.Root);
  Result := Default(TProcessRequest);
  Result.Executable := 'bash';
  Result.WorkingDir := ARequest.Root;
  Result.Arguments := [TPath.Combine(ARequest.Root, TCoverageMeasure.cScript)];
  if ABackground then
  begin
    Result.Arguments := Result.Arguments + ['--background'];
  end;
  if ARequest.TimeoutMinutes > 0 then
  begin
    Result.Arguments := Result.Arguments + ['--timeout', IntToStr(ARequest.TimeoutMinutes) + 'm'];
  end;
  if ARequest.Area <> '' then
  begin
    Result.Arguments := Result.Arguments + ['--area', ARequest.Area];
  end
  else
  begin
    TDirectory.CreateDirectory(mFolder);
    mList := TPath.Combine(mFolder, 'request.txt');
    TAtomicFile.WriteBytes(mList, TEncoding.UTF8.GetBytes(string.Join(#10, ARequest.Tests) + #10));
    Result.Arguments := Result.Arguments + ['--list', mList];
  end;
  Result.Arguments := Result.Arguments + [mFolder];
end;

function ExitText(AExitCode: Integer): string;
begin
  case AExitCode of
    0:
      Result := Txt(TCoverageMeasureText.ExitOk);
    cExitBelowFloor:
      Result := Txt(TCoverageMeasureText.ExitBelowFloor);
    cExitTimeout:
      Result := Txt(TCoverageMeasureText.ExitTimeout);
  else
    Result := Txt(TCoverageMeasureText.ExitFailed);
  end;
end;

/// <summary>Kam der Lauf durch und schrieb einen eigenen Bericht? Nach einem Abbruch läge im Ordner nur einer, der
/// nicht zu dieser Anfrage gehört.</summary>
function HasReport(const AState: TMeasureState): Boolean;
begin
  Result := (AState.Kind = TMeasureStateKind.Done) and ((AState.ExitCode = 0) or
    (AState.ExitCode = cExitBelowFloor));
end;

/// <summary>Einziger Bereich des Laufs für die Abdeckung; '' bei mehreren oder einer Testliste.</summary>
function SingleArea(const AState: TMeasureState): string;
begin
  Result := AState.Area;
  if Result.Contains(',') then
  begin
    Result := '';
  end;
end;

function StateJson(const AState: TMeasureState; const ARoot: string; const AEncodings: IFileEncodings): string;
var
  mJson: TJSONObject;
  mCoverage: TJSONValue;
begin
  mJson := TJSONObject.Create;
  mJson.AddPair('format', TJSONNumber.Create(1));
  mJson.AddPair('state', cStateNames[AState.Kind]);
  mJson.AddPair('folder', AState.Folder);
  if AState.Pid <> 0 then
  begin
    mJson.AddPair('pid', TJSONNumber.Create(Int64(AState.Pid)));
  end;
  if AState.Area <> '' then
  begin
    mJson.AddPair('area', AState.Area);
  end;
  if AState.Tests > 0 then
  begin
    mJson.AddPair('tests', TJSONNumber.Create(AState.Tests));
  end;
  if AState.Timeout <> '' then
  begin
    mJson.AddPair('timeout', AState.Timeout);
  end;
  if AState.Started <> '' then
  begin
    mJson.AddPair('started', AState.Started);
  end;
  if AState.Log <> nil then
  begin
    mJson.AddPair('log', TJsonBuild.Strings(AState.Log));
  end;
  if AState.Kind = TMeasureStateKind.Done then
  begin
    mJson.AddPair('exitCode', TJSONNumber.Create(AState.ExitCode));
  end;
  if HasReport(AState) then
  begin
    mCoverage := TJsonRead.Parse(TCoverageMeasure.Coverage(ARoot, SingleArea(AState), True,
      AEncodings));
    if mCoverage <> nil then
    begin
      mJson.AddPair('coverage', mCoverage);
    end;
  end;
  Result := TJsonBuild.TextAndFree(mJson);
end;

function StateSentence(AKind: TMeasureStateKind): string;
const
  cSentences: array[TMeasureStateKind] of TCoverageMeasureText = (TCoverageMeasureText.None,
    TCoverageMeasureText.Started, TCoverageMeasureText.Running, TCoverageMeasureText.Done,
    TCoverageMeasureText.Aborted, TCoverageMeasureText.Busy);
begin
  Result := Txt(cSentences[AKind]);
end;

procedure AddField(ALines: TStringList; AText: TCoverageMeasureText; const AValue: string);
begin
  if AValue <> '' then
  begin
    ALines.Add('- ' + Txt(AText) + ': ' + AValue);
  end;
end;

procedure AddFields(ALines: TStringList; const AState: TMeasureState);
begin
  if AState.Pid <> 0 then
  begin
    AddField(ALines, TCoverageMeasureText.Process, IntToStr(AState.Pid));
  end;
  AddField(ALines, TCoverageMeasureText.Area, AState.Area);
  if AState.Tests > 0 then
  begin
    AddField(ALines, TCoverageMeasureText.Tests, IntToStr(AState.Tests));
  end;
  AddField(ALines, TCoverageMeasureText.Timeout, AState.Timeout);
  AddField(ALines, TCoverageMeasureText.StartedAt, AState.Started);
  AddField(ALines, TCoverageMeasureText.Folder, AState.Folder);
  if AState.Kind = TMeasureStateKind.Done then
  begin
    AddField(ALines, TCoverageMeasureText.ExitCode, IntToStr(AState.ExitCode) + ' – ' + ExitText(AState.ExitCode));
  end;
end;

procedure AddLog(ALines: TStringList; const ALog: TArray<string>);
var
  mLine: string;
begin
  if ALog = nil then
  begin
    Exit;
  end;
  ALines.Add('');
  ALines.Add(Txt(TCoverageMeasureText.Log) + ':');
  ALines.Add('```');
  for mLine in ALog do
  begin
    ALines.Add(mLine);
  end;
  ALines.Add('```');
end;

/// <summary>Abdeckung eines durchgelaufenen Laufs; ohne einzelnen Bereich der Hinweis davor, warum die Untergrenzen
/// fehlen.</summary>
procedure AddCoverage(ALines: TStringList; const AState: TMeasureState; const ARoot: string;
  const AEncodings: IFileEncodings);
begin
  if not HasReport(AState) then
  begin
    Exit;
  end;
  if SingleArea(AState) = '' then
  begin
    ALines.Add('');
    ALines.Add(Txt(TCoverageMeasureText.WithoutFloors));
  end;
  ALines.Add('');
  ALines.Add(TCoverageMeasure.Coverage(ARoot, SingleArea(AState), False, AEncodings));
end;

function StateMarkdown(const AState: TMeasureState; const ARoot: string; const AEncodings: IFileEncodings): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add('## ' + Txt(TCoverageMeasureText.Heading));
    mLines.Add('');
    mLines.Add(StateSentence(AState.Kind));
    mLines.Add('');
    AddFields(mLines, AState);
    AddLog(mLines, AState.Log);
    if AState.Kind in [TMeasureStateKind.Started, TMeasureStateKind.Running] then
    begin
      mLines.Add('');
      mLines.Add(cTexts[TCoverageMeasureText.NextStatus].Fmt([AState.Folder]));
    end;
    AddCoverage(mLines, AState, ARoot, AEncodings);
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

function Answer(const AState: TMeasureState; const ARequest: TCoverageMeasureRequest;
  const AEncodings: IFileEncodings): string;
begin
  if ARequest.Json then
  begin
    Result := StateJson(AState, ARequest.Root, AEncodings);
  end
  else
  begin
    Result := StateMarkdown(AState, ARequest.Root, AEncodings);
  end;
end;

/// <summary>Hält jemand die Sperrdatei ALock? Fragt mit demselben flock wie das Skript; es legte eine fehlende Datei
/// an, deshalb zuerst der Blick danach.</summary>
function LockHeld(const AProcess: IProcessRunner; const ALock: string): Boolean;
var
  mRequest: TProcessRequest;
begin
  Result := False;
  if TFile.Exists(ALock) then
  begin
    mRequest := Default(TProcessRequest);
    mRequest.Executable := 'flock';
    mRequest.WorkingDir := ExtractFileDir(ALock);
    mRequest.Arguments := ['--shared', '--nonblock', '--conflict-exit-code', IntToStr(TCoverageMeasure.cExitBusy),
      ALock, 'true'];
    Result := AProcess.Run(mRequest, nil) = TCoverageMeasure.cExitBusy;
  end;
end;

{ TCoverageMeasure }

class function TCoverageMeasure.FolderOf(const ARoot: string): string;
begin
  Result := TPath.Combine(ARoot, cFolder);
end;

class function TCoverageMeasure.Supported(const ARoot, ASearchPath: string): Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := False;
{$ELSE}
  Result := TFile.Exists(TPath.Combine(ARoot, cScript)) and (FileSearch('valgrind', ASearchPath) <> '');
{$ENDIF}
end;

class function TCoverageMeasure.ProcessHost(const AProcess: IProcessRunner): TCoverageMeasureHost;
begin
  Result := Default(TCoverageMeasureHost);
  Result.Run :=
    function(const ARequest: TProcessRequest; const AOnLine: TProcessLineEvent): Integer
    begin
      Result := AProcess.Run(ARequest, AOnLine);
    end;
  Result.Running :=
    function(APid: Cardinal): Boolean
    begin
      Result := TProcessInstances.Running(APid);
    end;
  Result.Locked :=
    function(ALock: string): Boolean
    begin
      Result := LockHeld(AProcess, ALock);
    end;
end;

class function TCoverageMeasure.Coverage(const ARoot, AArea: string; AJson: Boolean;
  const AEncodings: IFileEncodings): string;
var
  mQuery: TTestCoverageQuery;
  mHasReport: Boolean;
begin
  mQuery := Default(TTestCoverageQuery);
  mQuery.Root := ARoot;
  mQuery.Folder := FolderOf(ARoot);
  mQuery.Area := AArea;
  mQuery.WithoutFloors := AArea = '';
  mQuery.Json := AJson;
  mQuery.Encodings := AEncodings;
  try
    Result := TTestCoverageReport.Answer(mQuery, mHasReport);
  except
    on E: ETestCoverageError do
    begin
      Result := E.Message;
    end;
  end;
end;

class function TCoverageMeasure.Run(const ARequest: TCoverageMeasureRequest; const AHost: TCoverageMeasureHost;
  out AFailed: Boolean): string;
var
  mState: TMeasureState;
  mOutput: TStringList;
  mExit: Integer;
begin
  AFailed := False;
  mState := ReadState(ARequest.Root, AHost);
  if ARequest.StatusOnly or (mState.Kind = TMeasureStateKind.Running) then
  begin
    Exit(Answer(mState, ARequest, AHost.Encodings));
  end;
  if (ARequest.Area = '') and (ARequest.Tests = nil) then
  begin
    AFailed := True;
    Exit(Txt(TCoverageMeasureText.Missing));
  end;
  mOutput := TStringList.Create;
  try
    mExit := AHost.Run(ScriptRequest(ARequest, True),
      procedure(const ALine: string)
      begin
        mOutput.Add(ALine);
      end);
    if mExit = cExitBusy then
    begin
      mState := Default(TMeasureState);
      mState.Kind := TMeasureStateKind.Busy;
      mState.Folder := FolderOf(ARequest.Root);
      Exit(Answer(mState, ARequest, AHost.Encodings));
    end;
    if mExit <> 0 then
    begin
      AFailed := True;
      Exit(Trim(mOutput.Text));
    end;
  finally
    mOutput.Free;
  end;
  mState := ReadState(ARequest.Root, AHost);
  mState.Kind := TMeasureStateKind.Started;
  Result := Answer(mState, ARequest, AHost.Encodings);
end;

class function TCoverageMeasure.Foreground(const ARequest: TCoverageMeasureRequest;
  const ARun: TCoverageMeasureRunFunc; const AOnLine: TProcessLineEvent): Integer;
begin
  Result := ARun(ScriptRequest(ARequest, False), AOnLine);
end;

initialization
  TAtlasTextTables.Add('Core.CoverageMeasure', cTexts);

end.
