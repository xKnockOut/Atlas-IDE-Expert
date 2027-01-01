/// <summary>Herkunft einer Ausgabe im Modul Suche: Ablauf mit den Diensten von Base.</summary>
/// <remarks>
/// Herkunft einer Ausgabe im Modul Suche (#2613), Teil der Komposition: Der Befehl „Atlas-Suche: Herkunft einer
/// Ausgabe …“ startet den Ablauf (TAtlasOutputSearch, gehört der Komposition) mit Server, Ergebnisfenster und
/// Meldungszeile von Base. Befehle laufen über den Scope des Moduls (Regel 3); beim Stopp gibt die Liste ihre Aktionen
/// frei.</remarks>
unit Atlas.IDE.Search.Shell.OutputSource;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Search.OutputSource.Hosting.Service;

type
  /// <summary>Herkunft einer Ausgabe mit den Diensten von Base.</summary>
  TAtlasSearchOutput = class
  public
    /// <summary>Ablauf mit den Diensten von Base, Befehle über AScope; gehört dem Aufrufer.</summary>
    class function NewSearch(const AScope: IAtlasModuleScope): TAtlasOutputSearch; static;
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

class function TAtlasSearchOutput.NewSearch(const AScope: IAtlasModuleScope): TAtlasOutputSearch;
begin
  Result := TAtlasOutputSearch.Create(Services(AScope));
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
