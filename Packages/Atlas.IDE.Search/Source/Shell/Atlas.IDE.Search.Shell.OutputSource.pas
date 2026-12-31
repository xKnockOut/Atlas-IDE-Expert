/// <summary>Herkunft einer Ausgabe im Modul Suche: Ablauf mit den Diensten von Base.</summary>
/// <remarks>
/// Herkunft einer Ausgabe im Modul Suche (#2613), Teil der Komposition: Der Befehl „Atlas-Suche: Herkunft einer
/// Ausgabe …“ startet den Ablauf (Atlas.IDE.Search.OutputSource.Hosting.Service) mit Server, Ergebnisfenster und
/// Meldungszeile von Base. Befehle laufen über den Scope des Moduls (Regel 3); beim Stopp gibt die Liste ihre Aktionen
/// frei.</remarks>
unit Atlas.IDE.Search.Shell.OutputSource;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasSearchOutput = class
  public
    /// <summary>Dialog zeigen und die Ausgabe über AScope suchen.</summary>
    class procedure Run(const AScope: IAtlasModuleScope); static;
    /// <summary>Befehl sichtbar: search.output an.</summary>
    class function Visible: Boolean; static;
    /// <summary>Liste im Ergebnisfenster vom Modul lösen (Stopp).</summary>
    class procedure Release; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Search.OutputSource.Contract,
  Atlas.IDE.Search.OutputSource.Providers.Answer,
  Atlas.IDE.Search.OutputSource.Hosting.Service,
  Atlas.IDE.Search.Shell.Results,
  Atlas.IDE.Search.Shell.Settings;

function Services(const AScope: IAtlasModuleScope): TAtlasOutputServices;
begin
  Result := Default(TAtlasOutputServices);
  Result.Answers := TAtlasOutputAnswers.Create;
  Result.Command :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasSearchResults.Command(AScope, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
  Result.Hint := TAtlasSearchResults.Hint;
  Result.Results := TAtlasSearchResults.Window;
  Result.Input := TAtlasOutputSearch.InputDialog;
end;

{ TAtlasSearchOutput }

class procedure TAtlasSearchOutput.Run(const AScope: IAtlasModuleScope);
begin
  TAtlasOutputSearch.Run(Services(AScope));
end;

class function TAtlasSearchOutput.Visible: Boolean;
begin
  Result := TAtlasSearchShellSettings.Current.SearchOutput;
end;

class procedure TAtlasSearchOutput.Release;
begin
  TAtlasSearchResults.Release(cAtlasOutputOwner);
end;

end.
