/// <summary>Führt ein DUnitX-Testprogramm aus und liest sein Ergebnis.</summary>
/// <remarks>
/// Hosted-Feature Mcp: Lauf eines DUnitX-Testprogramms, gemeinsam für run_tests (#69) und die Suche nach der Ursache
/// eines roten Tests, die je Stand baut und testet (#3932, Mcp.Internals.TestStates): Testprojekt unter dem
/// Arbeitsordner, Ziel aus der Projektdatei (Konfiguration, Plattform, EXE) und der Lauf mit XML-Bericht, Zeitlimit und
/// Abbruch.
/// Ein Testlauf startet ein Programm: Ein Projekt außerhalb des Arbeitsordners gilt deshalb nicht, auch nicht in den
/// Bibliothekspfaden, in denen die Werkzeuge lesen dürfen (#4339).</remarks>
unit Mcp.Internals.TestRuns;

interface

uses
  Atlas.Common.Process.Contract,
  Atlas.Common.Process.LimitedRun,
  Atlas.Common.Projects.Contract,
  Atlas.Text.TestResults,
  Mcp.Internals.Paths,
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
    /// ARoot. AGuard: Pfadwächter des Arbeitsordners, prüft einen genannten Pfad. EMcpToolError, wenn keins passt, der
    /// Pfad außerhalb liegt oder das Projekt kein DUnitX-Testprojekt ist.</summary>
    class function ProjectOf(AGuard: TMcpPathGuard; const ARoot, AWanted: string;
      const AEncodings: IFileEncodings): string; static;
    /// <summary>Ziel des Testlaufs: Projekt, Plattform aus dem Projekt (#14), Konfiguration und Test-EXE;
    /// AConfiguration und APlatform '' = Vorgaben der Projektdatei. EMcpToolError, wenn die Projektdatei nicht
    /// lesbar oder die Plattform nicht aktiviert ist.</summary>
    class function TargetOf(const AProject, AConfiguration, APlatform: string; const AEncodings: IFileEncodings;
      out AInfo: TProjectInfo): TMcpTestTarget; static;
    /// <summary>Startet die Test-EXE mit dem XML-Logger von DUnitX; AProcess gilt nur für diesen Lauf.</summary>
    class function Run(const AProcess: IProcessRunner; const ARequest: TMcpTestRunRequest): TMcpTestRun; static;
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
  TMcpTestRunsText = (ProjectUnreadable, ProjectOutside, NoTestProject);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte in beiden Sprachen.</summary>
  cTexts: array[TMcpTestRunsText] of TAtlasText = (
    (De: 'Projektdatei nicht lesbar: %s'; En: 'Project file not readable: %s'),
    (De: 'Das Testprojekt %s liegt nicht im Arbeitsordner %s; Tests laufen nur von dort';
    En: 'The test project %s is not in the working folder %s; tests run only from there'),
    (De: '%s ist kein DUnitX-Testprojekt: Die Hauptdatei muss lesbar sein und DUnitX.TestFramework verwenden';
    En: '%s is not a DUnitX test project: the main file must be readable and use DUnitX.TestFramework'));

/// <summary>Voller Name zum genannten Pfad AWanted (relativ zu ARoot); EMcpToolError, wenn er oder sein Ziel nicht im
/// Arbeitsordner von AGuard liegt.</summary>
function CheckedPath(AGuard: TMcpPathGuard; const ARoot, AWanted: string): string;
begin
  // Resolve lehnt ab, was die Werkzeuge nicht einmal lesen dürfen; die Bibliothekspfade erlaubt es.
  if not TMcpPathGuard.IsInside(AGuard.Root, AGuard.Resolve(AWanted)) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestRunsText.ProjectOutside].Fmt([AWanted, AGuard.Root]));
  end;
  Result := AWanted;
  if not TPath.IsPathRooted(AWanted) then
  begin
    Result := TPath.Combine(ARoot, AWanted);
  end;
  Result := TPath.GetFullPath(Result);
end;

/// <summary>Projekt unter ARoot mit dem Namen oder vollen Pfad AWanted; '' = das einzige DUnitX-Projekt.
/// EMcpToolError, wenn keins passt.</summary>
function ProjectUnder(const ARoot, AWanted: string; const AEncodings: IFileEncodings): string;
var
  mReason: string;
begin
  if not TMcpTestTools.PickProject(TTestProjects.FilesUnder(ARoot), AWanted,
    function(AFileName: string): Boolean
    begin
      Result := TTestProjects.IsTestProject(AFileName, AEncodings);
    end, Result, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
end;

class function TMcpTestRuns.ProjectOf(AGuard: TMcpPathGuard; const ARoot, AWanted: string;
  const AEncodings: IFileEncodings): string;
var
  mWanted: string;
begin
  mWanted := AWanted;
  if (Pos('\', mWanted) > 0) or (Pos('/', mWanted) > 0) or TPath.IsPathRooted(mWanted) then
  begin
    mWanted := CheckedPath(AGuard, ARoot, mWanted);
  end;
  Result := mWanted;
  if (mWanted = '') or not TPath.IsPathRooted(mWanted) or not FileExists(mWanted) then
  begin
    Result := ProjectUnder(ARoot, mWanted, AEncodings);
  end;
  if not TTestProjects.IsTestProject(Result, AEncodings) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestRunsText.NoTestProject].Fmt([Result]));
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

class function TMcpTestRuns.Run(const AProcess: IProcessRunner; const ARequest: TMcpTestRunRequest): TMcpTestRun;
var
  mResultFile, mListFile, mXml: string;
  mProcess: TProcessRequest;
  mRun: TLimitedRun;
begin
  mResultFile := TPath.Combine(TPath.GetTempPath, Format('atlas-tests-%s.xml',
    [TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '')]));
  mProcess := Default(TProcessRequest);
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
