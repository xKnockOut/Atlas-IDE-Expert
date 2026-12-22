/// <summary>Fragt den laufenden Atlas-Server für die Features der Versionsverwaltung (#2587, #2589, #2055).</summary>
/// <remarks>
/// Der Befehl läuft nebenläufig zu anderen; die Antwort kommt im Hauptthread und nur, solange der Scope des Moduls
/// offen ist. Nur die Shell ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.ServerAsk;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Anfragen an den laufenden Server.</summary>
  TAtlasVcsServerAsk = class
  public
    /// <summary>Befehl ACommand mit AArguments und dem Zeitlimit ATimeoutMs für AFeature; ADone bekommt die Antwort,
    /// '' ohne. False, wenn der Server nicht läuft.</summary>
    class function Run(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ACommand, AArguments: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Host;

{ TAtlasVcsServerAsk }

class function TAtlasVcsServerAsk.Run(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature; const ACommand,
  AArguments: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(AScope, AFeature, ACommand,
    AArguments, ATimeoutMs, ADone);
end;

end.
