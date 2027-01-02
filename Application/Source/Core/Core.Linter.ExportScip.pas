/// <summary>--export-scip: Symbolindex des Ziels als SCIP-Datei.</summary>
/// <remarks>
/// Host-Rolle Core: --export-scip &lt;Datei&gt; (#3959). Index des Ziels aus --check (sonst des aktuellen Ordners)
/// wie bei --doc-coverage; je Unit des Ziels ein Dokument (TScipExport), danach je Include-Datei mit Deklarationen
/// eines, dazu die Bibliothekssymbole als externe Symbole. Units des Ziels, die in keinem Projekt stehen, kommen für
/// den Export mit in den Index. Pfade relativ zum Ordner des Ziels; Units außerhalb davon (..\Common\X.pas eines
/// Projekts) bekommen kein Dokument, weil SCIP nur relative Pfade ohne „..“ kennt, und eine Meldung nennt ihre Zahl.
/// Geschrieben sind die Pfade wie auf der Platte (TDiskSpelling). memoryBudgetMb gilt nicht: Ein Index, der Units nur
/// mit ihrem interface-Abschnitt hält, ergäbe lokale statt globaler Symbole.
/// Für Sourcegraph den Export im Wurzelordner des Repositorys starten. Wie die Prüfung verteilt der Export die Units auf --threads bzw.
/// checkThreads Arbeitsthreads; jeder rechnet und kodiert Dokumente mit eigener Namensauflösung, geschrieben wird in
/// Dateireihenfolge. Die Datei ist mit jeder Zahl von Threads bytegleich. Wird der Index nicht fertig, bricht der
/// Export mit Meldung ab, statt einen halben Index zu schreiben. Am Ende stehen Zahlen, Größe und Dauer auf stderr.
/// </remarks>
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
  Atlas.Common.Checks.OrderedRun,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Product.Version,
  Atlas.Common.Protobuf.Writer,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Encoder,
  Atlas.Common.Scip.Export,
  Core.DiskSpelling,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.ProjectIndex;

{$SCOPEDENUMS ON}

type
  TLinterExportScipText = (NotReady, Written, Outside);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterExportScipText] of TAtlasText = (
    (De: 'Der Index ist noch nicht fertig; --export-scip schreibt keinen halben Index';
    En: 'The index is not ready yet; --export-scip does not write a partial index'),
    (De: 'SCIP-Index %s: %d Dokumente, %d Vorkommen, %d Symbole, %d externe Symbole, %.1f MB, %.1f s';
    En: 'SCIP index %s: %d documents, %d occurrences, %d symbols, %d external symbols, %.1f MB, %.1f s'),
    (De: 'Ohne Dokument, weil außerhalb von %s: %d Datei(en) des Ziels; ihre Symbole sind extern. Mit einem ' +
    'gemeinsamen Oberordner als Ziel (--check) sind sie dabei';
    En: 'Without a document because outside %s: %d file(s) of the target; their symbols are external. Use a common ' +
    'parent folder as target (--check) to include them'));

type
  /// <summary>Zahlen des Exports für die Meldung am Ende.</summary>
  TScipCounts = record
    Documents: Integer;
    Occurrences: Integer;
    Symbols: Integer;
    Externals: Integer;
  end;

  /// <summary>Kodiertes Dokument einer Unit, bis es an der Reihe ist.</summary>
  TScipSlot = record
    /// <summary>Das Dokument als Feld des Index; nil, wenn die Datei nicht lesbar ist.</summary>
    Writer: TProtobufWriter;
    Occurrences: Integer;
    Symbols: Integer;
  end;

  /// <summary>Schreibt die Dokumente eines Ziels mit mehreren Arbeitsthreads.</summary>
  TScipWriteRun = class
  private
    FProject: TLinterProjectIndex;
    FWriter: TProtobufWriter;
    FUnits: TArray<TUnitIndex>;
    FExport: TScipExport;
    /// <summary>Schreibweise der Pfade unter dem Zielordner.</summary>
    FSpelling: TDiskSpelling;
    FSlots: TArray<TScipSlot>;
    /// <summary>Schützt FResolvers und FFree.</summary>
    FLock: TObject;
    /// <summary>Alle Namensauflösungen des Laufs, höchstens eine je Arbeitsthread.</summary>
    FResolvers: TObjectList<TNameResolver>;
    /// <summary>Namensauflösungen, die gerade kein Thread benutzt.</summary>
    FFree: TStack<TNameResolver>;
    FCounts: TScipCounts;
    /// <summary>FSpelling für den Export.</summary>
    function SpellingFunc: TScipSpelling;
    /// <summary>Freie Namensauflösung oder eine neue.</summary>
    function TakeResolver: TNameResolver;
    /// <summary>Gibt AResolver für den nächsten Eintrag frei.</summary>
    procedure ReturnResolver(AResolver: TNameResolver);
    /// <summary>Rechnet und kodiert das Dokument der Unit AIndex; läuft auf einem Arbeitsthread.</summary>
    procedure Encode(AIndex: Integer);
    /// <summary>Kodiert ADocument nach ASlot.</summary>
    procedure Fill(var ASlot: TScipSlot; const ADocument: TScipDocument);
    /// <summary>Hängt das Dokument aus ASlot an die Ausgabe, zählt es und leert ASlot.</summary>
    procedure Append(var ASlot: TScipSlot);
  public
    /// <summary>Lauf über die Units von AProject (nach IncludeTargetUnits); schreibt an AWriter (beide gehören dem
    /// Aufrufer).</summary>
    constructor Create(AProject: TLinterProjectIndex; AWriter: TProtobufWriter);
    destructor Destroy; override;
    /// <summary>Schreibt alle Dokumente mit bis zu AThreads Arbeitsthreads und die externen Symbole.</summary>
    procedure Execute(AThreads: Integer);
    /// <summary>Zahl der Units des Ziels.</summary>
    function UnitCount: Integer;
    /// <summary>Zahl der Units außerhalb des Zielordners; sie bekommen kein Dokument.</summary>
    function OutsideCount: Integer;
    /// <summary>Zahlen des Exports nach Execute.</summary>
    property Counts: TScipCounts read FCounts;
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

{ TScipWriteRun }

constructor TScipWriteRun.Create(AProject: TLinterProjectIndex; AWriter: TProtobufWriter);
var
  mSource: TScipExportSource;
  mIndex: Integer;
begin
  inherited Create;
  FProject := AProject;
  FWriter := AWriter;
  FLock := TObject.Create;
  FResolvers := TObjectList<TNameResolver>.Create;
  FFree := TStack<TNameResolver>.Create;
  FUnits := SortedUnits(AProject.TargetUnits);
  SetLength(FSlots, Length(FUnits));
  mSource := Default(TScipExportSource);
  mSource.Index := AProject.Index;
  mSource.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AProject.ReadText(AFileName, AText);
    end;
  mSource.Root := AProject.Root;
  FSpelling := TDiskSpelling.Create(AProject.Root);
  mSource.Spelling := SpellingFunc();
  mSource.UnitChoice := AProject.UnitChoice();
  SetLength(mSource.Files, Length(FUnits));
  for mIndex := 0 to High(FUnits) do
  begin
    mSource.Files[mIndex] := FUnits[mIndex].FileName;
  end;
  FExport := TScipExport.Create(mSource);
end;

destructor TScipWriteRun.Destroy;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FSlots) do
  begin
    FSlots[mIndex].Writer.Free;
  end;
  FExport.Free;
  FSpelling.Free;
  FFree.Free;
  FResolvers.Free;
  FLock.Free;
  inherited;
end;

function TScipWriteRun.SpellingFunc: TScipSpelling;
begin
  Result :=
    function(const ARelativePath: string): string
    begin
      Result := FSpelling.Spelled(ARelativePath);
    end;
end;

function TScipWriteRun.TakeResolver: TNameResolver;
begin
  System.TMonitor.Enter(FLock);
  try
    if FFree.Count > 0 then
    begin
      Exit(FFree.Pop);
    end;
    Result := FProject.NewResolver;
    FResolvers.Add(Result);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TScipWriteRun.ReturnResolver(AResolver: TNameResolver);
begin
  System.TMonitor.Enter(FLock);
  try
    FFree.Push(AResolver);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TScipWriteRun.Fill(var ASlot: TScipSlot; const ADocument: TScipDocument);
begin
  ASlot.Writer := TProtobufWriter.Create;
  TScipEncoder.AddDocument(ASlot.Writer, ADocument);
  ASlot.Occurrences := Length(ADocument.Occurrences);
  ASlot.Symbols := Length(ADocument.Symbols);
end;

procedure TScipWriteRun.Append(var ASlot: TScipSlot);
begin
  if ASlot.Writer = nil then
  begin
    Exit;
  end;
  FWriter.WriteFields(ASlot.Writer);
  FreeAndNil(ASlot.Writer);
  Inc(FCounts.Documents);
  Inc(FCounts.Occurrences, ASlot.Occurrences);
  Inc(FCounts.Symbols, ASlot.Symbols);
end;

procedure TScipWriteRun.Encode(AIndex: Integer);
var
  mResolver: TNameResolver;
  mDocument: TScipDocument;
begin
  mResolver := TakeResolver;
  try
    if FExport.Document(mResolver, FUnits[AIndex], mDocument) then
    begin
      Fill(FSlots[AIndex], mDocument);
    end;
  finally
    ReturnResolver(mResolver);
  end;
end;

procedure TScipWriteRun.Execute(AThreads: Integer);
var
  mResolver: TNameResolver;
  mDocument: TScipDocument;
  mSlot: TScipSlot;
  mInfo: TScipSymbolInformation;
begin
  mResolver := TakeResolver;
  FExport.LoadUses(mResolver);
  ReturnResolver(mResolver);
  TOrderedRun.Execute(Length(FUnits), AThreads,
    procedure(AIndex: Integer)
    begin
      Encode(AIndex);
    end,
    procedure(AIndex: Integer)
    begin
      Append(FSlots[AIndex]);
    end);
  for mDocument in FExport.IncludeDocuments do
  begin
    Fill(mSlot, mDocument);
    Append(mSlot);
  end;
  for mInfo in FExport.ExternalSymbols do
  begin
    TScipEncoder.AddExternalSymbol(FWriter, mInfo);
    Inc(FCounts.Externals);
  end;
end;

function TScipWriteRun.UnitCount: Integer;
begin
  Result := Length(FUnits);
end;

function TScipWriteRun.OutsideCount: Integer;
begin
  Result := FExport.OutsideCount;
end;

/// <summary>Index laden, exportieren und schreiben; Exit-Code.</summary>
function ExportIndex(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  const AHost: TCoreLinterHost): Integer;
var
  mSettings: TServerSettings;
  mProject: TLinterProjectIndex;
  mWriter: TProtobufWriter;
  mRun: TScipWriteRun;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  AHost.Encodings.SetFolder(ATarget.ConfigRoot, mSettings.DefaultEncoding);
  mWriter := nil;
  mRun := nil;
  mProject := TLinterProjectIndex.Create(AOptions, ATarget, mSettings, AHost);
  try
    if not mProject.IndexReady then
    begin
      TLinterOutput.Error(cTexts[TLinterExportScipText.NotReady].Text);
      Exit(TFindingsOutput.cExitFailure);
    end;
    mProject.IncludeTargetUnits;
    mWriter := TProtobufWriter.Create;
    TScipEncoder.AddMetadata(mWriter, MetadataOf(AOptions, mProject.Root));
    mRun := TScipWriteRun.Create(mProject, mWriter);
    mRun.Execute(TLinterSettings.ThreadsFor(AOptions, mSettings, mRun.UnitCount));
    ForceDirectories(ExtractFileDir(TPath.GetFullPath(AOptions.ExportScipFile)));
    TAtomicFile.WriteBytes(AOptions.ExportScipFile, mWriter.ToBytes);
    if mRun.OutsideCount > 0 then
    begin
      TLinterOutput.Error(Format(cTexts[TLinterExportScipText.Outside].Text, [mProject.Root, mRun.OutsideCount]));
    end;
    // Anzeige für Menschen auf stderr: Dezimaltrenner des Gebietsschemas.
    TLinterOutput.Error(Format(cTexts[TLinterExportScipText.Written].Text, [AOptions.ExportScipFile,
      mRun.Counts.Documents, mRun.Counts.Occurrences, mRun.Counts.Symbols, mRun.Counts.Externals,
      mWriter.Size / (1024 * 1024),
      mWatch.ElapsedMilliseconds / 1000], FormatSettings));
    Result := TFindingsOutput.cExitClean;
  finally
    mRun.Free;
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
