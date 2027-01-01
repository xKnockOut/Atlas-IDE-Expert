/// <summary>--index-coverage: Lücken im Symbolindex des Laufs mit Grund und betroffenen Regeln.</summary>
/// <remarks>
/// Host-Rolle Core: --index-coverage [&lt;Datei&gt;] (#2993). Nach der Prüfung die Lücken im Symbolindex des Laufs:
/// welche
/// Units aus uses-Listen fehlen, aus welchem Grund, wer sie einbindet und welche Regeln deshalb schweigen oder nur
/// teilweise prüfen. Markdown, mit Endung .json JSON; ohne Datei auf stderr, die Treffer bleiben unverändert auf
/// stdout bzw. --output und der Exit-Code ist derselbe wie ohne die Option. Mit --section resolution (#3958) statt der
/// Lücken die Auflösungsgüte je Projekt-Unit; die Units werden dafür von der Platte gelesen.</remarks>
unit Core.Linter.IndexCoverage;

interface

uses
  Atlas.Common.Pascal.Contract,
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
      const ANamespaces: TArray<string>; const ASourceOf: TPascalSourceFunc; const ASettings: TServerSettings;
      const AHost: TCoreLinterHost): string;
      static;
    /// <summary>Schreibt den Bericht in die Datei aus AOptions bzw. auf stderr.</summary>
    class procedure Write(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
      const ANamespaces: TArray<string>; const ASourceOf: TPascalSourceFunc; const ASettings: TServerSettings;
      const AHost: TCoreLinterHost); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Coverage,
  Atlas.Common.Index.Coverage.Report,
  Atlas.Common.Semantics.ResolutionCoverage,
  Atlas.Common.Semantics.ResolutionCoverage.Report,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.FileEncoding,
  Core.Linter.Output,
  Atlas.Common.Documents.Contract;

{$SCOPEDENUMS ON}

type
  TLinterIndexCoverageText = (NoIndex, Written, UnknownSection);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterIndexCoverageText] of TAtlasText = (
    (De: '--index-coverage braucht den Symbolindex (nicht mit --no-index, --metrics oder --todos)';
    En: '--index-coverage needs the symbol index (not with --no-index, --metrics or --todos)'),
    (De: 'Index-Lücken geschrieben: %s'; En: 'Index gaps written: %s'),
    (De: '--section kennt gaps und resolution, nicht "%s"'; En: '--section knows gaps and resolution, not "%s"'));

function IsJsonFile(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.json');
end;

function FileReader(const AEncodings: IFileEncodings): TDocumentReadText;
var
  mEncodings: IFileEncodings;
begin
  mEncodings := AEncodings;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TFileEncoding.TryLoadText(AFileName, mEncodings, AText);
    end;
end;

/// <summary>--section resolution (#3958): Auflösungsgüte der Projekt-Units.</summary>
function ResolutionText(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
  const ANamespaces: TArray<string>; const ASourceOf: TPascalSourceFunc;
  const AEncodings: IFileEncodings): string;
var
  mOptions: TResolutionCoverageOptions;
  mResult: TResolutionCoverage;
begin
  mOptions := TResolutionCoverageOptions.Default;
  mOptions.Namespaces := ANamespaces;
  mOptions.ReadText := FileReader(AEncodings);
  mOptions.SourceOf := ASourceOf;
  mResult := TResolutionCoverageAnalysis.Analyze(AIndex, mOptions);
  if IsJsonFile(AOptions.IndexCoverageFile) then
  begin
    Result := TResolutionCoverageReport.Json(mResult, -1);
  end
  else
  begin
    Result := TResolutionCoverageReport.Markdown(mResult, -1);
  end;
end;

class function TLinterIndexCoverage.ReportText(const AOptions: TCommandLineOptions; const AIndex: ISymbolIndex;
  const ANamespaces: TArray<string>; const ASourceOf: TPascalSourceFunc; const ASettings: TServerSettings;
  const AHost: TCoreLinterHost): string;
var
  mCoverage: TIndexCoverageOptions;
  mResult: TIndexCoverage;
begin
  if AIndex = nil then
  begin
    Exit(cTexts[TLinterIndexCoverageText.NoIndex].Text);
  end;
  if SameText(AOptions.IndexCoverageSection, 'resolution') then
  begin
    Exit(ResolutionText(AOptions, AIndex, ANamespaces, ASourceOf, AHost.Encodings));
  end;
  if (AOptions.IndexCoverageSection <> '') and not SameText(AOptions.IndexCoverageSection, 'gaps') then
  begin
    Exit(cTexts[TLinterIndexCoverageText.UnknownSection].Fmt([AOptions.IndexCoverageSection]));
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
  const ANamespaces: TArray<string>; const ASourceOf: TPascalSourceFunc; const ASettings: TServerSettings;
  const AHost: TCoreLinterHost);
var
  mText: string;
begin
  mText := ReportText(AOptions, AIndex, ANamespaces, ASourceOf, ASettings, AHost);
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
