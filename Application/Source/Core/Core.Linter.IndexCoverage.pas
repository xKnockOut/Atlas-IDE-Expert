unit Core.Linter.IndexCoverage;

// Host-Rolle Core: --index-coverage [<Datei>] (#2993). Nach der Prüfung die Lücken im Symbolindex des Laufs: welche
// Units aus uses-Listen fehlen, aus welchem Grund, wer sie einbindet und welche Regeln deshalb schweigen oder nur
// teilweise prüfen. Markdown, mit Endung .json JSON; ohne Datei auf stderr, die Treffer bleiben unverändert auf
// stdout bzw. --output und der Exit-Code ist derselbe wie ohne die Option.

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterIndexCoverage = class
  public
    /// <summary>Bericht zu AIndex: JSON bei einer .json-Datei in AOptions.IndexCoverageFile, sonst Markdown. Ohne
    /// Index (nil) ein Satz, der das sagt.</summary>
    class function ReportText(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
      const ANamespaces: TArray<string>; const ASettings: TServerSettings; const AHost: TCoreLinterHost): string;
      static;
    /// <summary>Schreibt den Bericht in die Datei aus AOptions bzw. auf stderr.</summary>
    class procedure Write(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
      const ANamespaces: TArray<string>; const ASettings: TServerSettings; const AHost: TCoreLinterHost); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Index.Coverage.Report,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output;

{$SCOPEDENUMS ON}

type
  TLinterIndexCoverageText = (NoIndex, Written);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterIndexCoverageText] of TAtlasText = (
    (De: '--index-coverage braucht den Symbolindex (nicht mit --no-index, --metrics oder --todos)';
    En: '--index-coverage needs the symbol index (not with --no-index, --metrics or --todos)'),
    (De: 'Index-Lücken geschrieben: %s'; En: 'Index gaps written: %s'));

function IsJsonFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.json');
end;

class function TLinterIndexCoverage.ReportText(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
  const ANamespaces: TArray<string>; const ASettings: TServerSettings; const AHost: TCoreLinterHost): string;
var
  mCoverage: TIndexCoverageOptions;
  mResult: TIndexCoverage;
begin
  if AIndex = nil then
  begin
    Exit(cTexts[TLinterIndexCoverageText.NoIndex].Text);
  end;
  mCoverage := TIndexCoverageOptions.Default;
  mCoverage.Scope := TIndexCoverageScope.Project;
  mCoverage.Namespaces := ANamespaces;
  mCoverage.LibraryPathsIndexed := ASettings.IndexLibraryPaths;
  if Assigned(AHost.Rules.IndexRules) then
  begin
    mCoverage.Rules := AHost.Rules.IndexRules();
  end;
  mResult := TIndexCoverageAnalysis.Analyze(AIndex, mCoverage);
  if IsJsonFile(AOptions.IndexCoverageFile) then
  begin
    Result := TIndexCoverageReport.Json(mResult, -1);
  end
  else
  begin
    Result := TIndexCoverageReport.Markdown(mResult);
  end;
end;

class procedure TLinterIndexCoverage.Write(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
  const ANamespaces: TArray<string>; const ASettings: TServerSettings; const AHost: TCoreLinterHost);
var
  mText: string;
begin
  mText := ReportText(AOptions, AIndex, ANamespaces, ASettings, AHost);
  if (AOptions.IndexCoverageFile = '') or (AIndex = nil) then
  begin
    TLinterOutput.Error(mText);
    Exit;
  end;
  ForceDirectories(ExtractFileDir(TPath.GetFullPath(AOptions.IndexCoverageFile)));
  TLinterOutput.SaveUtf8(AOptions.IndexCoverageFile, mText);
  TLinterOutput.Error(cTexts[TLinterIndexCoverageText.Written].Fmt([AOptions.IndexCoverageFile]));
end;

initialization
  TAtlasTextTables.Add('Core.Linter.IndexCoverage', cTexts);

end.
