/// <summary>Befehle atlas.server.runtimeReport und atlas.server.runtimeReport.clear (#74) der Komposition.</summary>
/// <remarks>
/// Projekt zur URI aus den Arbeitsbereichen wie bei atlas.server.leakSetup; Map neben der EXE der Konfiguration Debug,
/// wenn weder map noch exe kommen; Dateien im Projekt über die Quelldateien des Projekts (Unitname bzw. Dateiname).
/// Logik in Atlas.Common.Diagnostics.RuntimeReport und Lsp.Adapters.RuntimeReport.</remarks>
unit Shell.Composition.RuntimeReport;

interface

uses
  Lsp.Adapters.RuntimeReport,
  Atlas.Common.Compiler.Results,
  Atlas.Common.JsonRpc.Contract.Commands,
  Shell.Composition.LeakSetup;

type
  /// <summary>Was die Befehle außer den Diensten der Leckprüfung brauchen.</summary>
  TShellRuntimeReportServices = record
    /// <summary>Meldungen des letzten Berichts; gehört der Komposition.</summary>
    Results: TCompilerResults;
    /// <summary>Diagnosen der Dateien neu melden.</summary>
    Publish: TRuntimeReportPublish;
  end;

  TShellRuntimeReport = class
  public
    /// <summary>Beide Befehle zum Anmelden; die Meldungen bleiben in AServices.Results.</summary>
    class function NewFeature(const ALeakServices: TShellLeakSetupServices;
      const AServices: TShellRuntimeReportServices): IServerCommandFeature; static;
  end;

implementation

uses
  Atlas.Common.Leaks.Setup,
  Adapters.Lsp.RuntimeReportFiles,
  Lsp.Contract;

{ TShellRuntimeReport }

class function TShellRuntimeReport.NewFeature(const ALeakServices: TShellLeakSetupServices;
  const AServices: TShellRuntimeReportServices): IServerCommandFeature;
var
  mFiles: IRuntimeReportFiles;
  mServices: TShellLeakSetupServices;
begin
  mServices := ALeakServices;
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben zählt die Referenz nicht.
  mFiles := TRuntimeReportFilesAdapter.Create(
    function(const AUri: string; out AInput: TLeakSetupInput): Boolean
    var
      mReason: string;
    begin
      Result := TShellLeakSetup.InputFor(mServices, AUri, AInput, mReason);
    end,
    function(const AFileName: string; out AMainSource: string; out AFiles: TArray<string>): Boolean
    begin
      Result := TShellLeakSetup.ProjectFilesOf(mServices, AFileName, AMainSource, AFiles);
    end);
  Result := TLspRuntimeReport.Create(mFiles, AServices.Results, AServices.Publish);
end;

end.
