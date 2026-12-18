/// <summary>--export-scip: Symbolindex des Ziels als SCIP-Datei.</summary>
/// <remarks>
/// Host-Rolle Core: --export-scip &lt;Datei&gt; (#3959). Index des Ziels aus --check (sonst des aktuellen Ordners)
/// wie bei --doc-coverage; je Unit des Ziels ein Dokument (TScipExport), dazu die Bibliothekssymbole als externe
/// Symbole. Pfade relativ zum Ordner des Ziels; für Sourcegraph den Export im Wurzelordner des Repositorys starten.
/// Wird der Index nicht fertig, bricht der Export mit Meldung ab, statt einen halben Index zu schreiben. Am Ende
/// stehen Zahlen, Größe und Dauer auf stderr.</remarks>
unit Core.Linter.ExportScip;

interface

uses
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterExportScip = class
  public
    /// <summary>Exit-Code 0; 3, wenn der Index nicht fertig wird oder die Datei nicht geschrieben werden kann.
    /// </summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Product.Version,
  Atlas.Common.Protobuf.Writer,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Encoder,
  Atlas.Common.Scip.Export,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.ProjectIndex;

{$SCOPEDENUMS ON}

type
  TLinterExportScipText = (NotReady, Written);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterExportScipText] of TAtlasText = (
    (De: 'Der Index ist noch nicht fertig; --export-scip schreibt keinen halben Index';
    En: 'The index is not ready yet; --export-scip does not write a partial index'),
    (De: 'SCIP-Index %s: %d Dokumente, %d Vorkommen, %d Symbole, %d externe Symbole, %.1f MB, %.1f s';
    En: 'SCIP index %s: %d documents, %d occurrences, %d symbols, %d external symbols, %.1f MB, %.1f s'));

type
  /// <summary>Zahlen des Exports für die Meldung am Ende.</summary>
  TScipCounts = record
    Documents: Integer;
    Occurrences: Integer;
    Symbols: Integer;
    Externals: Integer;
  end;

function ReadScipText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TLinterFiles.ReadText(AFileName, AText);
end;

/// <summary>Units des Ziels nach Dateiname, damit die Datei über Läufe gleich bleibt.</summary>
function SortedUnits(const AUnits: TArray<TUnitIndex>): TArray<TUnitIndex>;
begin
  Result := Copy(AUnits);
  TArray.Sort<TUnitIndex>(Result, TComparer<TUnitIndex>.Construct(
    function(const A, B: TUnitIndex): Integer
    begin
      Result := CompareText(A.FileName, B.FileName);
    end));
end;

/// <summary>Metadaten: Atlas mit Version, Aufruf und Wurzel als file-URI.</summary>
function MetadataOf(const AOptions: TCommandLineOptions; const ARoot: string): TScipMetadata;
begin
  Result := Default(TScipMetadata);
  Result.ToolName := 'Atlas';
  Result.ToolVersion := TProductVersion.cVersion;
  Result.Arguments := ['--export-scip', ExtractFileName(AOptions.ExportScipFile)];
  Result.ProjectRoot := TDocumentUris.FromPath(IncludeTrailingPathDelimiter(ARoot));
end;

/// <summary>Dokumente aller Units von AProject und die externen Symbole an AWriter; zählt in ACounts.</summary>
procedure WriteDocuments(AProject: TLinterProjectIndex; AWriter: TProtobufWriter; var ACounts: TScipCounts);
var
  mSource: TScipExportSource;
  mExport: TScipExport;
  mUnits: TArray<TUnitIndex>;
  mUnit: TUnitIndex;
  mDocument: TScipDocument;
  mInfo: TScipSymbolInformation;
begin
  mUnits := SortedUnits(AProject.TargetUnits);
  mSource := Default(TScipExportSource);
  mSource.Index := AProject.Index;
  mSource.Resolver := AProject.NewResolver;
  mSource.ReadText := ReadScipText;
  mSource.Root := AProject.Root;
  for mUnit in mUnits do
  begin
    mSource.Files := mSource.Files + [mUnit.FileName];
  end;
  mExport := TScipExport.Create(mSource);
  try
    for mUnit in mUnits do
    begin
      if mExport.Document(mUnit, mDocument) then
      begin
        TScipEncoder.AddDocument(AWriter, mDocument);
        Inc(ACounts.Documents);
        Inc(ACounts.Occurrences, Length(mDocument.Occurrences));
        Inc(ACounts.Symbols, Length(mDocument.Symbols));
      end;
    end;
    for mInfo in mExport.ExternalSymbols do
    begin
      TScipEncoder.AddExternalSymbol(AWriter, mInfo);
      Inc(ACounts.Externals);
    end;
  finally
    mExport.Free;
    mSource.Resolver.Free;
  end;
end;

/// <summary>Index laden, exportieren und schreiben; Exit-Code.</summary>
function ExportIndex(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  const AHost: TCoreLinterHost): Integer;
var
  mSettings: TServerSettings;
  mProject: TLinterProjectIndex;
  mWriter: TProtobufWriter;
  mCounts: TScipCounts;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  TFileEncodingDefaults.SetFolder(ATarget.ConfigRoot, mSettings.DefaultEncoding);
  mCounts := Default(TScipCounts);
  mWriter := nil;
  mProject := TLinterProjectIndex.Create(AOptions, ATarget, mSettings, AHost);
  try
    if not mProject.IndexReady then
    begin
      TLinterOutput.Error(cTexts[TLinterExportScipText.NotReady].Text);
      Exit(TFindingsOutput.cExitFailure);
    end;
    mWriter := TProtobufWriter.Create;
    TScipEncoder.AddMetadata(mWriter, MetadataOf(AOptions, mProject.Root));
    WriteDocuments(mProject, mWriter, mCounts);
    ForceDirectories(ExtractFileDir(TPath.GetFullPath(AOptions.ExportScipFile)));
    TAtomicFile.WriteBytes(AOptions.ExportScipFile, mWriter.ToBytes);
    // Anzeige für Menschen auf stderr: Dezimaltrenner des Gebietsschemas.
    TLinterOutput.Error(Format(cTexts[TLinterExportScipText.Written].Text, [AOptions.ExportScipFile,
      mCounts.Documents, mCounts.Occurrences, mCounts.Symbols, mCounts.Externals, mWriter.Size / (1024 * 1024),
      mWatch.ElapsedMilliseconds / 1000], FormatSettings));
    Result := TFindingsOutput.cExitClean;
  finally
    mWriter.Free;
    mProject.Free;
  end;
end;

class function TLinterExportScip.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mTarget: TLinterTarget;
begin
  TLinterOutput.Warnings(AOptions);
  if not TLinterTarget.ResolveOrCurrent(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    Result := ExportIndex(AOptions, mTarget, AHost);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(E.Message);
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.ExportScip', cTexts);

end.
