/// <summary>Projekt und Dateien für atlas.server.leakCandidates.</summary>
/// <remarks>
/// Host-Adapter (#1875): setzt ILeakCandidateFiles um. Projekt und Quelltexte kommen über Rückrufe der Shell aus den
/// Arbeitsbereichen; hier entstehen Pfad und Grund.</remarks>
unit Adapters.Lsp.LeakCandidateFiles;

interface

uses
  Lsp.Contract,
  Adapters.Lsp.LeakSetupFiles;

type
  /// <summary>Hauptquelltext und Quelldateien des Projekts zu AFileName; False ohne geladenes Projekt.</summary>
  TLeakProjectFiles = reference to function(const AFileName: string; out AMainSource: string;
    out AFiles: TArray<string>): Boolean;

  /// <summary>Projekt und Dateien aus den Arbeitsbereichen.</summary>
  TLeakCandidateFilesAdapter = class(TInterfacedObject, ILeakCandidateFiles)
  private
    FProjectFiles: TLeakProjectFiles;
    FReadText: TLeakFilesReadText;
  public
    /// <summary>AProjectFiles findet das Projekt, AReadText liest Quelltexte.</summary>
    constructor Create(const AProjectFiles: TLeakProjectFiles; const AReadText: TLeakFilesReadText);
    /// <inheritdoc/>
    function ProjectOf(const AUri: string; out AMainSource: string; out AFiles: TArray<string>;
      out AReason: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TLeakCandidateFilesText = (NoProject);

const
  cTexts: array[TLeakCandidateFilesText] of TAtlasText = (
    (De: 'Zu %s ist kein Projekt geladen'; En: 'No project is loaded for %s'));

{$SCOPEDENUMS OFF}

{ TLeakCandidateFilesAdapter }

constructor TLeakCandidateFilesAdapter.Create(const AProjectFiles: TLeakProjectFiles;
  const AReadText: TLeakFilesReadText);
begin
  inherited Create;
  FProjectFiles := AProjectFiles;
  FReadText := AReadText;
end;

function TLeakCandidateFilesAdapter.ProjectOf(const AUri: string; out AMainSource: string;
  out AFiles: TArray<string>; out AReason: string): Boolean;
var
  mFileName: string;
begin
  AReason := '';
  mFileName := TDocumentUris.ToPath(AUri);
  Result := FProjectFiles(mFileName, AMainSource, AFiles);
  if not Result then
  begin
    AReason := cTexts[TLeakCandidateFilesText.NoProject].Fmt([ExtractFileName(mFileName)]);
  end;
end;

function TLeakCandidateFilesAdapter.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FReadText(AFileName, AText);
end;

initialization
  TAtlasTextTables.Add('Adapters.Lsp.LeakCandidateFiles', cTexts);

end.
