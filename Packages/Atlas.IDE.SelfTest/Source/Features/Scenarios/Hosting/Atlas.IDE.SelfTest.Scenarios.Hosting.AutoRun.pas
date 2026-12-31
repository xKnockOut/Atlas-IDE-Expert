/// <summary>Lauf ohne Bedienung (ATLAS_SELFTEST): wartet auf die IDE, spielt einen Satz ab, schreibt den Bericht und
/// beendet die IDE.</summary>
/// <remarks>
/// Lauf ohne Bedienung (#3638): Setzt man die Umgebungsvariable ATLAS_SELFTEST auf die Kennung eines Satzes, wartet der
/// Selbsttest nach dem Start der IDE, bis sie ein Hauptfenster hat (und die Wartezeit ATLAS_SELFTEST_DELAY in Sekunden
/// vorbei ist), liest die Szenarien, spielt den Satz ab (das erste Szenario öffnet das Demoprojekt, die Bereitschaft
/// von Atlas wartet der Lauf selbst ab), schreibt den Bericht nach
/// %LOCALAPPDATA%\Atlas\selftest\&lt;Zeitstempel&gt;.json und beendet die IDE regulär. Nach ATLAS_SELFTEST_LIMIT
/// Minuten (Vorgabe 30) hält er den Lauf an und schreibt, was da ist; so bleibt auch eine Nacht ohne Bedienung nicht an
/// einem hängenden Schritt stehen. Fehler beim Start (Satz fehlt, Satz leer, IDE nicht bereit) ergeben einen Bericht
/// mit einem ungültigen Szenario und der Satzkennung. Die Zustände sind eine Zustandsmaschine, die der Zeitgeber der
/// Umgebung alle 100 ms antippt; kein Aufruf blockiert. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun;

interface

uses
  System.SysUtils,
  Atlas.Text.SelfTest.ResultFile,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Session;

type
  /// <summary>Einstellungen des Laufs ohne Bedienung aus der Umgebung der IDE.</summary>
  TAtlasSelfTestAutoRunOptions = record
  public const
    cSetVariable = 'ATLAS_SELFTEST';
    cDelayVariable = 'ATLAS_SELFTEST_DELAY';
    cLimitVariable = 'ATLAS_SELFTEST_LIMIT';
    cDefaultDelaySeconds = 10;
    cDefaultLimitMinutes = 30;
    cMsPerSecond = 1000;
    cMsPerMinute = 60000;
  public
    SetId: string;
    DelayMs: Int64;
    LimitMs: Int64;
    /// <summary>Ist ein Satz genannt?</summary>
    function Enabled: Boolean;
    /// <summary>Liest die Variablen über AGet (Name → Wert, '' ohne); eine Zahl kleiner als 0 oder keine Zahl gilt
    /// als nicht angegeben.</summary>
    class function FromEnvironment(const AGet: TFunc<string, string>): TAtlasSelfTestAutoRunOptions; static;
  end;

  TAtlasSelfTestAutoRun = class
  private type
    TPhase = (Waiting, Running, Done);
  private
    FSession: TAtlasSelfTestSession;
    FEnv: IAtlasSelfTestEnvironment;
    FOptions: TAtlasSelfTestAutoRunOptions;
    FPhase: TPhase;
    FStartedUtc: TDateTime;
    FTimedOut: Boolean;
    FReportFile: string;
    FError: string;
    FSummary: string;
    FOnDone: TProc;
    /// <summary>Lesefunktion von Done: Ist der Lauf beendet?</summary>
    function GetDone: Boolean;
    /// <summary>Millisekunden seit Beginn des Laufs (UTC).</summary>
    function ElapsedMs: Int64;
    /// <summary>Höchstdauer des Laufs in Minuten (für die Meldung bei Zeitüberschreitung).</summary>
    function LimitMinutes: Integer;
    /// <summary>Szenarien neu lesen, den Satz wählen und alle ausführen; ein fehlender oder leerer Satz beendet den
    /// Lauf mit Fehler.</summary>
    procedure BeginRun;
    /// <summary>Die Sitzung ist fertig: Bericht bilden (bei Zeitüberschreitung mit Hinweis) und den Lauf
    /// beenden.</summary>
    procedure SessionFinished;
    procedure CheckLimit;
    procedure Finish(var AReport: TSelfTestFile; const AAbortedText: string);
    procedure FailWith(const AMessage: string);
    /// <summary>Bericht in den Ordner der Berichte schreiben; ReportFile bei Erfolg, sonst Error.</summary>
    procedure WriteReport(const AReport: TSelfTestFile);
  public
    /// <summary>Lauf für ASession mit der Umgebung AEnv und den Vorgaben AOptions; beginnt im Zustand „wartet auf die
    /// IDE“.</summary>
    constructor Create(ASession: TAtlasSelfTestSession; const AEnv: IAtlasSelfTestEnvironment;
      const AOptions: TAtlasSelfTestAutoRunOptions);
    destructor Destroy; override;
    /// <summary>Beginnt zu warten und schaltet den Zeitgeber der Umgebung ein.</summary>
    procedure Start;
    /// <summary>Den Ablauf ein Stück weiterbringen (auch die Sitzung); eine Ausnahme beendet den Lauf mit Bericht.
    /// </summary>
    procedure Tick;
    /// <summary>Ist der Lauf beendet (Bericht geschrieben oder Fehler)?</summary>
    property Done: Boolean read GetDone;
    /// <summary>Datei des Berichts; '' solange keiner geschrieben ist oder das Schreiben scheiterte.</summary>
    property ReportFile: string read FReportFile;
    /// <summary>Was schiefging (Bericht nicht geschrieben, Ausnahme im Ablauf); '' ohne.</summary>
    property Error: string read FError;
    /// <summary>Zählung der Ergebnisse in einer Zeile für das Protokoll.</summary>
    property Summary: string read FSummary;
    /// <summary>Alles ist getan, die IDE wurde zum Beenden aufgefordert.</summary>
    property OnDone: TProc read FOnDone write FOnDone;
  end;

implementation

uses
  System.Math,
  System.DateUtils,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Report,
  Atlas.IDE.SelfTest.Scenarios.Hosting.AutoTexts;

type
  TId = TAtlasAutoRunTextId;

const
  cExceptionMark = ': ';

function NonNegative(const AText: string; ADefault: Int64): Int64;
var
  mValue: Integer;
begin
  Result := ADefault;
  if TryStrToInt(Trim(AText), mValue) and (mValue >= 0) then
  begin
    Result := mValue;
  end;
end;

{ TAtlasSelfTestAutoRunOptions }

function TAtlasSelfTestAutoRunOptions.Enabled: Boolean;
begin
  Result := SetId <> '';
end;

class function TAtlasSelfTestAutoRunOptions.FromEnvironment(
  const AGet: TFunc<string, string>): TAtlasSelfTestAutoRunOptions;
begin
  Result := Default(TAtlasSelfTestAutoRunOptions);
  Result.SetId := Trim(AGet(cSetVariable));
  Result.DelayMs := NonNegative(AGet(cDelayVariable), cDefaultDelaySeconds) * cMsPerSecond;
  Result.LimitMs := Max(NonNegative(AGet(cLimitVariable), cDefaultLimitMinutes), 1) * cMsPerMinute;
end;

{ TAtlasSelfTestAutoRun }

constructor TAtlasSelfTestAutoRun.Create(ASession: TAtlasSelfTestSession; const AEnv: IAtlasSelfTestEnvironment;
  const AOptions: TAtlasSelfTestAutoRunOptions);
begin
  inherited Create;
  FSession := ASession;
  FEnv := AEnv;
  FOptions := AOptions;
  FPhase := TPhase.Waiting;
end;

destructor TAtlasSelfTestAutoRun.Destroy;
begin
  // Die Sitzung überlebt den Lauf (der Dienst gibt ihn zuerst frei): kein Zeiger auf ein freigegebenes Objekt.
  FSession.OnFinished := nil;
  FOnDone := nil;
  inherited Destroy;
end;

function TAtlasSelfTestAutoRun.GetDone: Boolean;
begin
  Result := FPhase = TPhase.Done;
end;

function TAtlasSelfTestAutoRun.ElapsedMs: Int64;
begin
  Result := MilliSecondsBetween(FEnv.NowUtc, FStartedUtc);
end;

function TAtlasSelfTestAutoRun.LimitMinutes: Integer;
begin
  Result := FOptions.LimitMs div TAtlasSelfTestAutoRunOptions.cMsPerMinute;
end;

procedure TAtlasSelfTestAutoRun.Start;
begin
  FStartedUtc := FEnv.NowUtc;
  FPhase := TPhase.Waiting;
  FEnv.SetTicking(True);
end;

procedure TAtlasSelfTestAutoRun.Tick;
begin
  if FPhase = TPhase.Done then
  begin
    Exit;
  end;
  try
    if FPhase = TPhase.Running then
    begin
      FSession.Tick;
    end
    else if FEnv.IdeReady and (ElapsedMs >= FOptions.DelayMs) then
    begin
      BeginRun;
    end;
    CheckLimit;
  except
    on E: Exception do
    begin
      FailWith(TAtlasAutoRunStrings.Fmt(TId.Aborted, [E.ClassName + cExceptionMark + E.Message]));
    end;
  end;
end;

/// <summary>Zeitgrenze: Vor dem Lauf Bericht „IDE nicht bereit“; im Lauf anhalten (die Sitzung meldet das Ende, der
/// Bericht nennt die Zeitgrenze beim abgebrochenen Szenario).</summary>
procedure TAtlasSelfTestAutoRun.CheckLimit;
begin
  if (FPhase = TPhase.Done) or (ElapsedMs <= FOptions.LimitMs) then
  begin
    Exit;
  end;
  if FPhase = TPhase.Waiting then
  begin
    FailWith(TAtlasAutoRunStrings.Fmt(TId.NotReady, [LimitMinutes]));
    Exit;
  end;
  FTimedOut := True;
  FSession.Stop;
  if FPhase <> TPhase.Done then
  begin
    FailWith(TAtlasAutoRunStrings.Fmt(TId.Timeout, [LimitMinutes]));
  end;
end;

procedure TAtlasSelfTestAutoRun.BeginRun;
begin
  FSession.Reload;
  if not FSession.SelectSetById(FOptions.SetId) then
  begin
    FailWith(TAtlasAutoRunStrings.Fmt(TId.SetMissing, [FOptions.SetId, FEnv.ScenarioFolder]));
    Exit;
  end;
  FSession.OnFinished := SessionFinished;
  FPhase := TPhase.Running;
  FSession.RunAll;
  if (FPhase = TPhase.Running) and not FSession.Running then
  begin
    FailWith(TAtlasAutoRunStrings.Fmt(TId.SetEmpty, [FOptions.SetId]));
  end;
end;

procedure TAtlasSelfTestAutoRun.SessionFinished;
var
  mReport: TSelfTestFile;
  mText: string;
begin
  mText := '';
  if FTimedOut then
  begin
    mText := TAtlasAutoRunStrings.Fmt(TId.Timeout, [LimitMinutes]);
  end;
  mReport := FSession.BuildReport;
  Finish(mReport, mText);
end;

/// <summary>Bericht mit nur einem ungültigen Szenario, das die Satzkennung trägt (Satz fehlt, IDE nicht bereit,
/// Ausnahme vor dem Lauf) oder, läuft schon etwas, der Bericht der Sitzung mit dem Grund beim abgebrochenen Szenario.
/// </summary>
procedure TAtlasSelfTestAutoRun.FailWith(const AMessage: string);
var
  mReport: TSelfTestFile;
  mCase: TSelfTestCase;
begin
  if FPhase = TPhase.Done then
  begin
    Exit;
  end;
  if FPhase = TPhase.Running then
  begin
    FSession.OnFinished := nil;
    FSession.Stop;
    mReport := FSession.BuildReport;
    Finish(mReport, AMessage);
    Exit;
  end;
  mReport := Default(TSelfTestFile);
  mReport.SetId := FOptions.SetId;
  mReport.AtlasVersion := FEnv.AtlasVersion;
  mReport.StartedAtUtc := FStartedUtc;
  mReport.FinishedAtUtc := FEnv.NowUtc;
  mReport.DurationMs := ElapsedMs;
  mCase := Default(TSelfTestCase);
  mCase.Id := FOptions.SetId;
  mCase.Title := FOptions.SetId;
  mCase.Outcome := TSelfTestFiles.cOutcomeInvalid;
  mCase.Failure.Kind := TSelfTestFiles.cOutcomeInvalid;
  mCase.Failure.Message := AMessage;
  mReport.Cases := [mCase];
  Finish(mReport, '');
end;

/// <summary>Der Lauf ist zu Ende: Grund an die abgebrochenen Szenarien (AAbortedText), Bericht schreiben, IDE
/// beenden. Jeder Schritt allein; scheitert einer, steht der Grund in Error.</summary>
procedure TAtlasSelfTestAutoRun.Finish(var AReport: TSelfTestFile; const AAbortedText: string);
var
  mIndex: Integer;
  mAborted: string;
begin
  FPhase := TPhase.Done;
  FSession.OnFinished := nil;
  mAborted := TAtlasSelfTestReport.FailureKindText(TAtlasScenarioFailureKind.Aborted);
  if AAbortedText <> '' then
  begin
    for mIndex := 0 to High(AReport.Cases) do
    begin
      if AReport.Cases[mIndex].Failure.Kind = mAborted then
      begin
        AReport.Cases[mIndex].Failure.Message := AAbortedText;
      end;
    end;
    FError := AAbortedText;
  end;
  FSummary := TAtlasAutoRunStrings.Fmt(TId.Summary, [AReport.Count(TSelfTestFiles.cOutcomePassed),
    AReport.Count(TSelfTestFiles.cOutcomeFailed), AReport.Count(TSelfTestFiles.cOutcomeInvalid),
    AReport.Count(TSelfTestFiles.cOutcomeManual), AReport.Count(TSelfTestFiles.cOutcomeNotRun)]);
  WriteReport(AReport);
  FEnv.CloseIde;
  TAtlasCalls.Call(FOnDone);
end;

procedure TAtlasSelfTestAutoRun.WriteReport(const AReport: TSelfTestFile);
var
  mFile, mError: string;
begin
  mFile := IncludeTrailingPathDelimiter(FEnv.ReportFolder) + TSelfTestFiles.FileName(AReport.FinishedAtUtc);
  if FEnv.WriteReport(mFile, TSelfTestFiles.ToJson(AReport), mError) then
  begin
    FReportFile := mFile;
  end
  else
  begin
    FError := TAtlasAutoRunStrings.Fmt(TId.ReportFailed, [mError]);
  end;
end;

end.
