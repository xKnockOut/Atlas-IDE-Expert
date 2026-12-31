/// <summary>Ausgabedatei und Quelldateien für atlas.server.runtimeReport.</summary>
/// <remarks>
/// Host-Adapter (#74): setzt IRuntimeReportFiles um. Das Projekt kommt über Rückrufe der Shell aus den
/// Arbeitsbereichen; hier entstehen der Name der Ausgabedatei (daneben liegt die Map) und die Zuordnung von Unit bzw.
/// Dateiname zur Quelldatei.</remarks>
unit Adapters.Lsp.RuntimeReportFiles;

interface

uses
  Atlas.Common.Diagnostics.Contract,
  Atlas.Common.Leaks.Setup,
  Lsp.Contract,
  Adapters.Lsp.LeakCandidateFiles;

type
  /// <summary>Projekt und Konfiguration Debug zu AUri; False ohne geladenes Projekt.</summary>
  TRuntimeReportInput = reference to function(const AUri: string; out AInput: TLeakSetupInput): Boolean;

  /// <summary>Projekt und Map aus den Arbeitsbereichen.</summary>
  TRuntimeReportFilesAdapter = class(TInterfacedObject, IRuntimeReportFiles)
  private
    FInputOf: TRuntimeReportInput;
    FProjectFiles: TLeakProjectFiles;
  public
    /// <summary>AInputOf nennt Ausgabeordner und Hauptquelltext, AProjectFiles die Quelldateien des Projekts.</summary>
    constructor Create(const AInputOf: TRuntimeReportInput; const AProjectFiles: TLeakProjectFiles);
    /// <inheritdoc/>
    function ExecutableOf(const AUri: string): string;
    /// <inheritdoc/>
    function UnitFileOf(const AUri: string): TReportUnitFileFunc;
    /// <summary>Datei aus AFiles zu Unit bzw. Dateiname (ohne Ordner, Groß-/Kleinschreibung egal); '' ohne.</summary>
    class function FileOf(const AFiles: TArray<string>; const AUnitName, AFileName: string): string; static;
    /// <summary>Ausgabedatei zum Hauptquelltext: .bpl für Packages, sonst .exe, im Ordner AOutputFolder.</summary>
    class function OutputFileOf(const AOutputFolder, AMainSource: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris;

{ TRuntimeReportFilesAdapter }

constructor TRuntimeReportFilesAdapter.Create(const AInputOf: TRuntimeReportInput;
  const AProjectFiles: TLeakProjectFiles);
begin
  inherited Create;
  FInputOf := AInputOf;
  FProjectFiles := AProjectFiles;
end;

function TRuntimeReportFilesAdapter.ExecutableOf(const AUri: string): string;
var
  mInput: TLeakSetupInput;
begin
  Result := '';
  if FInputOf(AUri, mInput) and (mInput.OutputFolder <> '') then
  begin
    Result := OutputFileOf(mInput.OutputFolder, mInput.MainSource);
  end;
end;

function TRuntimeReportFilesAdapter.UnitFileOf(const AUri: string): TReportUnitFileFunc;
var
  mMainSource: string;
  mFiles: TArray<string>;
begin
  mFiles := nil;
  if not FProjectFiles(TDocumentUris.ToPath(AUri), mMainSource, mFiles) then
  begin
    mFiles := nil;
  end;
  Result :=
    function(const AUnitName, AFileName: string): string
    begin
      Result := FileOf(mFiles, AUnitName, AFileName);
    end;
end;

class function TRuntimeReportFilesAdapter.FileOf(const AFiles: TArray<string>; const AUnitName, AFileName: string): string;
var
  mFile, mName, mBareName: string;
begin
  // Berichte nennen Dateien mit Windows-Trennern, auch unter Linux.
  mBareName := ExtractFileName(StringReplace(AFileName, '\', PathDelim, [rfReplaceAll]));
  for mFile in AFiles do
  begin
    mName := ExtractFileName(mFile);
    if ((mBareName <> '') and SameText(mName, mBareName)) or
      ((AUnitName <> '') and SameText(ChangeFileExt(mName, ''), AUnitName) and
      SameText(ExtractFileExt(mName), '.pas')) then
    begin
      Exit(mFile);
    end;
  end;
  Result := '';
end;

class function TRuntimeReportFilesAdapter.OutputFileOf(const AOutputFolder, AMainSource: string): string;
var
  mExtension: string;
begin
  mExtension := '.exe';
  if SameText(ExtractFileExt(AMainSource), '.dpk') then
  begin
    mExtension := '.bpl';
  end;
  Result := IncludeTrailingPathDelimiter(AOutputFolder) + ChangeFileExt(ExtractFileName(AMainSource), mExtension);
end;

end.
