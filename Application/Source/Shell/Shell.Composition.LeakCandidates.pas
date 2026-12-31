/// <summary>Befehl atlas.server.leakCandidates der Komposition: Kandidaten für Speicherlecks im Projekt zur
/// URI.</summary>
/// <remarks>
/// Befehl atlas.server.leakCandidates (#1875) der Komposition: Projekt zur URI
/// aus den Arbeitsbereichen wie bei atlas.server.leakSetup, Dateien des
/// Projekts, geöffnete Dokumente vor der Platte. Logik in
/// Atlas.Common.Leaks.Candidates und Lsp.Adapters.LeakCandidates.</remarks>
unit Shell.Composition.LeakCandidates;

interface

uses
  Shell.Composition.LeakSetup,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TShellLeakCandidates = class
  public
    /// <summary>Befehl zum Anmelden.</summary>
    class function NewFeature(const AServices: TShellLeakSetupServices): IServerCommandFeature; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Lsp.Adapters.LeakCandidates,
  Lsp.Contract;

{$SCOPEDENUMS ON}

type
  TShellLeakCandidatesText = (NoProject);

const
  cTexts: array[TShellLeakCandidatesText] of TAtlasText = (
    (De: 'Zu %s ist kein Projekt geladen'; En: 'No project is loaded for %s'));

{$SCOPEDENUMS OFF}

type
  /// <summary>Projekt und Dateien aus den Arbeitsbereichen.</summary>
  TShellLeakCandidateFiles = class(TInterfacedObject, ILeakCandidateFiles)
  private
    FServices: TShellLeakSetupServices;
  public
    constructor Create(const AServices: TShellLeakSetupServices);
    function ProjectOf(const AUri: string; out AMainSource: string; out AFiles: TArray<string>;
      out AReason: string): Boolean;
    function ReadText(const AFileName: string; out AText: string): Boolean;
  end;

{ TShellLeakCandidateFiles }

constructor TShellLeakCandidateFiles.Create(const AServices: TShellLeakSetupServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TShellLeakCandidateFiles.ProjectOf(const AUri: string; out AMainSource: string;
  out AFiles: TArray<string>; out AReason: string): Boolean;
var
  mFileName: string;
begin
  AReason := '';
  mFileName := TDocumentUris.ToPath(AUri);
  Result := TShellLeakSetup.ProjectFilesOf(FServices, mFileName, AMainSource, AFiles);
  if not Result then
  begin
    AReason := cTexts[TShellLeakCandidatesText.NoProject].Fmt([ExtractFileName(mFileName)]);
  end;
end;

function TShellLeakCandidateFiles.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

{ TShellLeakCandidates }

class function TShellLeakCandidates.NewFeature(const AServices: TShellLeakSetupServices): IServerCommandFeature;
var
  mFiles: ILeakCandidateFiles;
begin
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben zählt die Referenz nicht.
  mFiles := TShellLeakCandidateFiles.Create(AServices);
  Result := TLspLeakCandidates.Create(mFiles);
end;

end.
