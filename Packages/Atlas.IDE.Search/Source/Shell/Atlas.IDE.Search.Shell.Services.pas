/// <summary>Setzt die Dienste der Atlas-Suche und von „Units suchen“ zusammen.</summary>
/// <remarks>
/// Setzt die Dienste der Atlas-Suche (#877, #878, Ersetzen #893) und von „Units suchen“ (#777) zusammen: Logik der
/// Features hinter ihren Verträgen und die Änderungen in Puffern bzw. Dateien über TAtlasIdeWorkspaceEdit. Nur die
/// Composition ruft diese Unit; Fenster und Befehle bekommen die Dienste als Record.</remarks>
unit Atlas.IDE.Search.Shell.Services;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions;

/// <summary>Logik und Puffertext für die Atlas-Suche; AValueRequest fragt den laufenden Server nach Werten (#2607),
/// ACommand
/// führt Serverbefehle im Hintergrund aus (Suche im Verlauf, #2289).</summary>
function SearchFindServices(const AValueRequest: TAtlasValueRequest; const ACommand: TAtlasFindServerCommand):
  TAtlasFindServices;
/// <summary>Logik, Sitzung, Meldungen, Serverbefehle, Änderungen und Verlauf (#2288) für „Units suchen“.</summary>
function SearchUnitServices(const ASessionOf: TFunc<TLspSession>; const AMessage: TProc<string>;
  const ARunAsync: TAtlasUnitSearchCommandAsync): TAtlasUnitSearchServices;

implementation

uses
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Contract.FormPlaces,
  Atlas.IDE.Search.Find.Providers.Logic,
  Atlas.IDE.Search.Find.Providers.RegexSnippets,
  Atlas.IDE.Search.Find.Providers.ValueHits,
  Atlas.IDE.Search.Find.Providers.FormPlaces,
  Atlas.IDE.Search.Find.Providers.KeptLists,
  Atlas.IDE.Search.Find.Contract.VcsHistory,
  Atlas.IDE.Search.Find.Providers.VcsHistory,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Base.Foundation.RecentFiles,
  Atlas.IDE.Search.UnitSearch.Contract,
  Atlas.IDE.Search.UnitSearch.Providers.Logic,
  Atlas.IDE.Search.Shell.Settings;

/// <summary>Änderungen der Suche in die Puffer bzw. Dateien (#397, #721); '' oder der Fehler.</summary>
function ApplySearchEdit(const AEdit: TLspWorkspaceEdit; const AAction: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, TAtlasUnopenedPolicies.FromSetting(TAtlasSettings.Current.OpenForEdits),
    AAction).Error;
end;

function CurrentText(AFileName: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
end;

function ApplyWorkspaceEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
end;

/// <summary>Mehrfachmarken eines anderen Moduls (Editor, #2284); nil, solange keins sie anbietet.</summary>
function MultiCaretsOfModules: IAtlasMultiCarets;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasMultiCarets, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Laufendes Modul, das Formular-Treffer zeigt (#2291); nil ohne. Jedes Mal gefragt: Module kommen und
/// gehen (Regel 2).</summary>
function FormLocate: IAtlasFormLocate;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasFormLocate) do
  begin
    if Supports(mItem, IAtlasFormLocate, Result) then
    begin
      Exit;
    end;
  end;
end;

/// <summary>search.valueSystemColors (#2607).</summary>
function ValueSystemColors: Boolean;
begin
  Result := TAtlasSearchShellSettings.Current.SearchValueSystemColors;
end;

function SearchFindServices(const AValueRequest: TAtlasValueRequest; const ACommand: TAtlasFindServerCommand):
  TAtlasFindServices;
var
  mLogic: IAtlasFindLogic;
  mValues: IAtlasValueSearch;
  mPlaces: IAtlasFormPlaces;
  mKept: IAtlasSearchKeptLists;
  mHistory: IAtlasFindVcsHistory;
begin
  mValues := TAtlasValueHits.Create(AValueRequest, ValueSystemColors);
  mLogic := TAtlasFindLogic.Create(ApplySearchEdit, mValues);
  mKept := TAtlasSearchKeptLists.Create;
  Result := Default(TAtlasFindServices);
  Result.Logic := mLogic;
  Result.Values := mValues;
  Result.Snippets := TAtlasRegexSnippets.Create;
  Result.CurrentText := CurrentText;
  mPlaces := TAtlasFormPlacesService.Create;
  Result.FormPlaces := mPlaces;
  Result.FormLocate :=
    function: IAtlasFormLocate
    begin
      Result := FormLocate;
    end;
  Result.KeptLists := mKept;
  Result.MultiCarets := MultiCaretsOfModules;
  mHistory := TAtlasFindVcsHistory.Create;
  Result.VcsHistory := mHistory;
  Result.ServerCommand := ACommand;
end;

/// <summary>Verlauf zuletzt geöffneter Dateien aus Base (#2288); nil, wenn Base ihn nicht anbietet.</summary>
function RecentFilesOfBase: IAtlasRecentFiles;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasRecentFiles, Result) then
  begin
    Result := nil;
  end;
end;

function SearchUnitServices(const ASessionOf: TFunc<TLspSession>; const AMessage: TProc<string>;
  const ARunAsync: TAtlasUnitSearchCommandAsync): TAtlasUnitSearchServices;
var
  mLogic: IAtlasUnitSearchLogic;
begin
  mLogic := TAtlasUnitSearchLogic.Create;
  Result := Default(TAtlasUnitSearchServices);
  Result.SessionOf := ASessionOf;
  Result.Message := AMessage;
  Result.RunAsync := ARunAsync;
  Result.ApplyEdit := ApplyWorkspaceEdit;
  Result.Logic := mLogic;
  Result.Recent := RecentFilesOfBase;
end;

end.
