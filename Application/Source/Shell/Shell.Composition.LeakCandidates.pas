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
  Adapters.Lsp.LeakCandidateFiles,
  Lsp.Adapters.LeakCandidates,
  Lsp.Contract;

{ TShellLeakCandidates }

class function TShellLeakCandidates.NewFeature(const AServices: TShellLeakSetupServices): IServerCommandFeature;
var
  mFiles: ILeakCandidateFiles;
  mServices: TShellLeakSetupServices;
begin
  mServices := AServices;
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben zählt die Referenz nicht.
  mFiles := TLeakCandidateFilesAdapter.Create(
    function(const AFileName: string; out AMainSource: string; out AFiles: TArray<string>): Boolean
    begin
      Result := TShellLeakSetup.ProjectFilesOf(mServices, AFileName, AMainSource, AFiles);
    end, AServices.ReadText);
  Result := TLspLeakCandidates.Create(mFiles);
end;

end.
