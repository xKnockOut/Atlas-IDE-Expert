/// <summary>Führt ein DUnitX-Testprogramm aus und liest sein Ergebnis.</summary>
/// <remarks>
/// Hosted-Feature Mcp: Lauf eines DUnitX-Testprogramms, gemeinsam für run_tests (#69) und die Suche nach der Ursache
/// eines roten Tests, die je Stand baut und testet (#3932, Mcp.Internals.TestStates): Testprojekt unter dem Arbeitsordner, Ziel
/// aus der Projektdatei (Konfiguration, Plattform, EXE) und der Lauf mit XML-Bericht, Zeitlimit und Abbruch.</remarks>
unit Mcp.Internals.TestRuns;

interface

uses
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.LimitedRun,
  Atlas.Common.Projects.Contract,
  Atlas.Text.TestResults,
  Mcp.Internals.TestTools,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Was laufen soll.</summary>
  TMcpTestRunRequest = record
    /// <summary>Test-EXE mit Projekt, Konfiguration und Plattform.</summary>
    Target: TMcpTestTarget;
    /// <summary>Namen für --run; nil = alle.</summary>
    Tests: TArray<string>;
    /// <summary>Zeitlimit und Abbruch.</summary>
    Limits: TRunLimits;
  end;

  /// <summary>Was herauskam.</summary>
  TMcpTestRun = record
    /// <summary>Wie der Lauf endete.</summary>
    EndKind: TLimitedRunEnd;
    /// <summary>Ergebnis aus dem XML-Bericht; NoReport, wenn keiner entstand.</summary>
    Results: TTestRunResult;
    /// <summary>Exit-Code und letzte Zeilen der Ausgabe.</summary>
    Process: TMcpTestProcess;
  end;

  /// <summary>Sucht das Testprojekt und startet seine Test-EXE.</summary>
  TMcpTestRuns = class
  public
    /// <summary>Testprojekt zu AWanted: Pfad (relativ zu ARoot) oder Name; '' = das einzige DUnitX-Projekt unter
    /// ARoot. EMcpToolError, wenn keins passt.</summary>
    class function ProjectOf(const ARoot, AWanted: string; const AEncodings: IFileEncodings): string; static;
    /// <summary>Ziel des Testlaufs: Projekt, Plattform aus dem Projekt (#14), Konfiguration und Test-EXE;
    /// AConfiguration und APlatform '' = Vorgaben der Projektdatei. EMcpToolError, wenn die Projektdatei nicht
    /// lesbar oder die Plattform nicht aktiviert ist.</summary>
    class function TargetOf(const AProject, AConfiguration, APlatform: string; const AEncodings: IFileEncodings;
      out AInfo: TProjectInfo): TMcpTestTarget; static;
    /// <summary>Startet die Test-EXE mit dem XML-Logger von DUnitX; AProcess gilt nur für diesen Lauf.</summary>
    class function Run(const AProcess: ICompilerProcess; const ARequest: TMcpTestRunRequest): TMcpTestRun; static;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  // Für das inline-DeleteFile der RTL (H2443).
  Winapi.Windows,
{$ENDIF}
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Paths,
  Atlas.Text.DUnitX.CommandLine,
  Mcp.Contract.Errors,
  Atlas.Common.Testing.TestProjects;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TMcpTestRunsText = (ProjectUnreadable);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte in beiden Sprachen.</summary>
  cTexts: array[TMcpTestRunsText] of TAtlasText = (
    (De: 'Projektdatei nicht lesbar: %s'; En: 'Project file not readable: %s'));

class function TMcpTestRuns.ProjectOf(const ARoot, AWanted: string; const AEncodings: IFileEncodings): string;
var
  mWanted, mReason: string;
begin
  mWanted := AWanted;
  if ((Pos('\', mWanted) > 0) or (Pos('/', mWanted) > 0)) and not TPath.IsPathRooted(mWanted) then
  begin
    mWanted := TPath.GetFullPath(TPath.Combine(ARoot, mWanted));
  end;
  if (mWanted <> '') and TPath.IsPathRooted(mWanted) and FileExists(mWanted) then
  begin
    Exit(mWanted);
  end;
  if not TMcpTestTools.PickProject(TTestProjects.FilesUnder(ARoot), mWanted,
    function(AFileName: string): Boolean
    begin
      Result := TTestProjects.IsTestProject(AFileName, AEncodings);
    end, Result, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
end;

/// <summary>Liest AProject für AConfiguration und APlatform ('' = Vorgaben); EMcpToolError, wenn nicht lesbar.
/// </summary>
procedure ReadProject(const AProject, AConfiguration, APlatform: string; const AEncodings: IFileEncodings;
  out AInfo: TProjectInfo);
begin
  if not TTestProjects.Load(AProject, AConfiguration, APlatform, AEncodings, AInfo) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestRunsText.ProjectUnreadable].Fmt([AProject]));
  end;
end;

class function TMcpTestRuns.TargetOf(const AProject, AConfiguration, APlatform: string;
  const AEncodings: IFileEncodings; out AInfo: TProjectInfo): TMcpTestTarget;
var
  mReason: string;
begin
  Result := Default(TMcpTestTarget);
  Result.Project := AProject;
  // Erst die Vorgaben der Datei lesen, dann für die Wahl der Plattform auswerten.
  ReadProject(AProject, AConfiguration, '', AEncodings, AInfo);
  if not TMcpTestTools.ChoosePlatform(APlatform, AInfo.Platform, AInfo.Platforms, Result.Platform, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
  ReadProject(AProject, AConfiguration, Result.Platform, AEncodings, AInfo);
  Result.Configuration := AInfo.Config;
  Result.Executable := TProjectPaths.ExecutableOf(AInfo);
  Result.WorkingDir := ExtractFileDir(Result.Executable);
end;

class function TMcpTestRuns.Run(const AProcess: ICompilerProcess; const ARequest: TMcpTestRunRequest): TMcpTestRun;
var
  mResultFile, mListFile, mXml: string;
  mProcess: TCompilerRequest;
  mRun: TLimitedRun;
begin
  mResultFile := TPath.Combine(TPath.GetTempPath, Format('atlas-tests-%s.xml',
    [TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '')]));
  mProcess := Default(TCompilerRequest);
  mProcess.Executable := ARequest.Target.Executable;
  mProcess.Arguments := TDUnitXCommandLine.Arguments(mResultFile, ARequest.Tests);
  mProcess.WorkingDir := ARequest.Target.WorkingDir;
  mListFile := '';
  mXml := '';
  try
    if TDUnitXCommandLine.NeedsRunList(ARequest.Tests) then
    begin
      // Ohne Präambel: Sonst begänne der erste Name mit einem BOM.
      mListFile := ChangeFileExt(mResultFile, '.run.txt');
      TAtomicFile.WriteBytes(mListFile, TEncoding.UTF8.GetBytes(TDUnitXCommandLine.RunListText(ARequest.Tests)));
      mProcess.Arguments := TDUnitXCommandLine.ArgumentsWithList(mResultFile, mListFile, ARequest.Tests);
    end;
    mRun := TLimitedRuns.Run(AProcess, mProcess, ARequest.Limits);
    if FileExists(mResultFile) then
    begin
      mXml := TFile.ReadAllText(mResultFile, TEncoding.UTF8);
    end;
  finally
    if FileExists(mResultFile) then
    begin
      System.SysUtils.DeleteFile(mResultFile);
    end;
    if mListFile <> '' then
    begin
      System.SysUtils.DeleteFile(mListFile);
    end;
  end;
  Result.EndKind := mRun.EndKind;
  Result.Results := TTestResults.Parse(mXml);
  Result.Process := TMcpTestProcess.Make(mRun.ExitCode, mRun.Output);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.TestRuns', cTexts);

end.
