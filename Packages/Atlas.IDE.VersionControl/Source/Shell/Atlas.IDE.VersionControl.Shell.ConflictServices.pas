/// <summary>Setzt zusammen, was die Merge-Konflikte (#1892) von außen bekommen.</summary>
/// <remarks>
/// Neben Atlas.IDE.VersionControl.Shell.FeatureServices eine eigene Unit, weil die Konflikte als einziges Feature des
/// Moduls Statusfeld, geöffnete Dateien und Compile-Ereignisse brauchen. Nur die Komposition ruft sie. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.ConflictServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Services;

/// <summary>Dienste der Merge-Konflikte über AVcs; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
function ConflictServices(const AVcs: IAtlasVcsService; const AMessage: TProc<string>): TAtlasConflictServices;

implementation

uses
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.VersionControl.Conflicts.Providers.Copies,
  Atlas.IDE.VersionControl.Conflicts.Providers.Plan,
  Atlas.IDE.VersionControl.Conflicts.Providers.Scan;

function ConflictServices(const AVcs: IAtlasVcsService; const AMessage: TProc<string>): TAtlasConflictServices;
var
  mCodeEdits: IAtlasCodeEdits;
begin
  Result := Default(TAtlasConflictServices);
  Result.Plan := TAtlasConflictPlan.Create;
  Result.Scan := TAtlasConflictScan.Create;
  Result.Copies := TAtlasConflictCopies.Create(AVcs, Result.Plan);
  Result.Vcs := AVcs;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mCodeEdits) then
  begin
    Result.CodeEdits := mCodeEdits;
  end;
  Result.Message := AMessage;
  Result.SetStatus :=
    procedure(AExtra: TAtlasStatusExtra)
    begin
      TAtlasIdeHost.SetStatusItem(AExtra);
    end;
  Result.WatchFiles :=
    function(const AOpened, AClosing: TProc<string>): TProc
    begin
      Result := TAtlasHostIdeAccess.WatchFiles(TAtlasFeature.Conflicts, AOpened, AClosing);
    end;
  Result.CompileEvents :=
    function: TAtlasCompileEvents
    begin
      Result := TAtlasIdeHost.CompileEvents;
    end;
end;

end.
