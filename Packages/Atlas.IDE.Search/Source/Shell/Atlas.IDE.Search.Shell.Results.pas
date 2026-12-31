/// <summary>Ergebnisfenster, Serverbefehl und Hinweis von Base für die Listen des Moduls Suche, die der Server
/// füllt.</summary>
/// <remarks>
/// Ergebnisfenster von Base (IAtlasResultsItems) für die Listen des Moduls Suche, die der Server füllt: Suche nach
/// Bedeutung (#2294) und Herkunft einer Ausgabe (#2613). Das Fenster stellt Base über die Registry bereit; ohne es
/// zeigen die Teile einen Hinweis.</remarks>
unit Atlas.IDE.Search.Shell.Results;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Results;

type
  TAtlasSearchResults = class
  public
    /// <summary>Ergebnisfenster; nil, solange Base keins bereitstellt.</summary>
    class function Window: IAtlasResultsItems; static;
    /// <summary>Befehl im Hintergrund über AScope, startet den Server bei Bedarf; ADone läuft im Hauptthread und nur,
    /// solange das Modul angemeldet ist. False = nicht gestartet.</summary>
    class function Command(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean; static;
    /// <summary>Hinweis in der Meldungszeile.</summary>
    class procedure Hint(AText: string); static;
    /// <summary>Liste von AOwner vom Modul lösen (Stopp): Ihre Aktionen erreichen es danach nicht mehr.</summary>
    class procedure Release(const AOwner: string); static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

{ TAtlasSearchResults }

class function TAtlasSearchResults.Window: IAtlasResultsItems;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasResultsItems, Result) then
  begin
    Result := nil;
  end;
end;

class function TAtlasSearchResults.Command(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
  ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Search,
    ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

class procedure TAtlasSearchResults.Hint(AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

class procedure TAtlasSearchResults.Release(const AOwner: string);
var
  mResults: IAtlasResultsItems;
begin
  mResults := Window;
  if mResults <> nil then
  begin
    mResults.ReleaseItems(AOwner);
  end;
end;

end.
