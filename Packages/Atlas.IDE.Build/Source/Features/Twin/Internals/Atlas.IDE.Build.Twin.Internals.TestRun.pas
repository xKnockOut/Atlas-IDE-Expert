/// <summary>Bau-Zwilling: führt ein gebautes Testprogramm aus und liest seinen Bericht.</summary>
/// <remarks>
/// Bau-Zwilling (#2303), Tests nach dem Bau, ohne VCL und Open Tools API: startet das Programm mit einem XML-Bericht im
/// Temp-Ordner, wartet höchstens cTimeoutMinutes und macht aus dem Bericht die Zeile des Ergebnisses
/// (Atlas.IDE.Build.Twin.Internals.TestRows). Was dabei schiefgeht, nennt die Zeile als Grund.
/// Nur aus einem Hintergrund-Thread aufrufen (wartet auf den Prozess).</remarks>
unit Atlas.IDE.Build.Twin.Internals.TestRun;

interface

uses
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Führt ein gebautes Testprogramm aus.</summary>
  TAtlasTwinTestProgram = class
  public const
    /// <summary>So lange dürfen die Tests eines Programms laufen.</summary>
    cTimeoutMinutes = 30;
  public
    /// <summary>Führt das Programm der Zeile ABuilt mit ARunner aus und liefert die Zeile des Testlaufs.</summary>
    class function Run(const ARunner: IAtlasVcsRunner; const ABuilt: TAtlasMatrixRow): TAtlasMatrixRow; static;
    /// <summary>Zeile zu ABuilt, wenn der Testlauf nicht anlief oder nicht zu Ende kam.</summary>
    class function Stopped(const ABuilt: TAtlasMatrixRow): TAtlasMatrixRow; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.Files,
  Atlas.Text.TestResults,
  Atlas.IDE.Build.Twin.Internals.TestRows,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Build.Twin.Internals.Texts;

const
  /// <summary>Millisekunden je Minute.</summary>
  cMsPerMinute = 60000;

/// <summary>Grund, warum der Prozess AProgram nicht zu Ende lief; '' wenn sein Bericht zählt.</summary>
function RunError(AOutcome: TAtlasVcsOutcome; const AProgram: string): string;
begin
  case AOutcome of
    // Failed heißt auch: Es lief zu Ende, schrieb aber mehr auf die Konsole, als der Prozessläufer aufhebt. Der
    // Zwilling braucht nur den Bericht; ohne ihn nennt ReadReport den Grund.
    TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Failed:
      Result := '';
    TAtlasVcsOutcome.TimedOut:
      Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.TestsTimeout, [TAtlasTwinTestProgram.cTimeoutMinutes]);
    TAtlasVcsOutcome.Cancelled:
      Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.TestsStopped);
  else
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.TestsMissing, [AProgram]);
  end;
end;

/// <summary>Ergebnis aus dem Bericht AReport des Programms, das mit AExitCode endete.</summary>
function ReadReport(const AReport: string; AExitCode: Integer): TTestRunResult;
begin
  Result := TTestResults.Parse(TTextFiles.ReadQuietly(AReport));
  if not Result.Valid then
  begin
    Result.Error := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.TestsNoReport, [AExitCode]);
  end
  else if Result.Total = 0 then
  begin
    // Ein leerer Bericht wäre sonst grün, obwohl nichts geprüft wurde.
    Result.Valid := False;
    Result.Error := TAtlasTwinStrings.Text(TAtlasTwinTextId.TestsEmpty);
  end;
end;

/// <summary>Startet AProgram mit dem Bericht AReport und liest ihn.</summary>
function RunProgram(const ARunner: IAtlasVcsRunner; const AProgram, AReport: string): TTestRunResult;
var
  mRun: TAtlasVcsRunResult;
begin
  Result := Default(TTestRunResult);
  mRun := ARunner.Run(AProgram, TDUnitXCommandLine.Arguments(AReport, []), ExtractFileDir(AProgram),
    TAtlasTwinTestProgram.cTimeoutMinutes * cMsPerMinute);
  Result.Error := RunError(mRun.Outcome, AProgram);
  if Result.Error = '' then
  begin
    Result := ReadReport(AReport, mRun.ExitCode);
  end;
end;

/// <summary>Quelltext der Unit AFileName; '' ohne lesbare Datei.</summary>
function ReadUnit(const AFileName: string): string;
var
  mBytes: TBytes;
begin
  Result := '';
  // Nicht TTextFiles: Das liest nur UTF-8, und eine Unit in ANSI mit einem Umlaut käme unter Delphi leer zurück.
  if TAtlasTextFile.TryReadAllBytes(AFileName, mBytes) then
  begin
    Result := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

/// <summary>Zeile zu ABuilt ohne Testergebnis mit dem Grund AReason.</summary>
function WithoutResult(const ABuilt: TAtlasMatrixRow; AReason: TAtlasTwinTextId): TAtlasMatrixRow;
var
  mResult: TTestRunResult;
begin
  mResult := Default(TTestRunResult);
  mResult.Error := TAtlasTwinStrings.Text(AReason);
  Result := TAtlasTwinTestRun.RowOf(ABuilt, mResult, ReadUnit);
end;

{ TAtlasTwinTestProgram }

class function TAtlasTwinTestProgram.Stopped(const ABuilt: TAtlasMatrixRow): TAtlasMatrixRow;
begin
  Result := WithoutResult(ABuilt, TAtlasTwinTextId.TestsStopped);
end;

class function TAtlasTwinTestProgram.Run(const ARunner: IAtlasVcsRunner; const ABuilt: TAtlasMatrixRow):
  TAtlasMatrixRow;
var
  mResult: TTestRunResult;
  mReport: string;
begin
  if ABuilt.Output = '' then
  begin
    Result := WithoutResult(ABuilt, TAtlasTwinTextId.TestsNoProgram);
    Exit;
  end;
  mReport := TPath.Combine(TPath.GetTempPath, 'atlas-twin-' +
    TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '') + '.xml');
  try
    mResult := RunProgram(ARunner, ABuilt.Output, mReport);
  finally
    TTextFiles.DeleteQuietly(mReport);
  end;
  Result := TAtlasTwinTestRun.RowOf(ABuilt, mResult, ReadUnit);
end;

end.
