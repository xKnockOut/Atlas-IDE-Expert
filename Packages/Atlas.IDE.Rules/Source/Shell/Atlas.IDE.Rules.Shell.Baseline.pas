/// <summary>Baseline im Modul Prüfregeln: Befehle mit den Diensten von Base, Beitrag für die Einrichtung.</summary>
/// <remarks>
/// Teil der Komposition (#97, #530, #759): füllt TAtlasBaselineUpdateServices für
/// Atlas.IDE.Rules.Baseline.Providers.Update. Befehle sind an den Scope des Moduls gebunden: Antworten kommen im
/// Hauptthread und nur, solange das Modul angemeldet ist (Regel 3).</remarks>
unit Atlas.IDE.Rules.Shell.Baseline;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Rules.Baseline.Contract;

type
  TAtlasRulesBaseline = class
  public
    /// <summary>Baseline aktualisieren (#97) und Compilermeldungen aufnehmen (#530); Befehle über AScope.</summary>
    class function Commands(const AScope: IAtlasModuleScope): IAtlasBaselineCommands; static;
    /// <summary>Stellt das Aktualisieren über AScope für die Einrichtung der Willkommensseite bereit (#759).
    /// </summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope; const ACommands: IAtlasBaselineCommands); static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Projects.Baseline,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.BuildMessages,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Rules.Baseline.Adapters.Source,
  Atlas.IDE.Rules.Baseline.Providers.Update,
  Atlas.IDE.Rules.Shell.Settings;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function BaselineAsk(const AScope: IAtlasModuleScope): TAtlasBaselineAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunCommandAsync(mScope, TAtlasFeature.Menu, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

function BaselineAskParallel(const AScope: IAtlasModuleScope): TAtlasBaselineAsk;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunServerCommandAsync(mScope, TAtlasFeature.Menu, ACommand, AArgumentsJson,
        ATimeoutMs, ADone);
    end;
end;

function BaselineEnabled: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.BaselineUpdate;
end;

function BaselineProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

function BaselineServerReady: Boolean;
begin
  Result := TAtlasIdeHost.ActiveSession <> nil;
end;

procedure HostWarning(AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

function BaselineConfirm(AText: string): Boolean;
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

/// <summary>Compilermeldungen des letzten Builds von AProject aus Base; False, wenn Base keine sammelt.</summary>
function BaselineMessages(const AProject: string; out AMessages: TArray<TAtlasCompilerMessage>): Boolean;
var
  mSource: IAtlasLastBuildMessages;
begin
  AMessages := nil;
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasLastBuildMessages, mSource);
  if Result then
  begin
    AMessages := mSource.Baselinable(AProject);
  end;
end;

/// <summary>Neuer Stand der Baseline in die Projekt-Zusammenfassung (Projektverlauf #758).</summary>
procedure BaselineRecorded(const AProject: string; const AState: TAtlasBaselineState;
  const AUpdate: TAtlasBaselineUpdate);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Palette,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordBaseline(AProject, AState, AUpdate,
          TAtlasIdeProjectSummaries.StampUtc);
      end);
  end;
end;

/// <summary>Der Server schrieb außerhalb des Projektordners: nur der Stand im Projektordner.</summary>
procedure BaselineMeasured(const AProject: string; const AState: TAtlasBaselineState);
begin
  if TAtlasIdeProjectSummaries.Current <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Palette,
      procedure
      begin
        TAtlasIdeProjectSummaries.Current.RecordBaseline(AProject, AState, TAtlasIdeProjectSummaries.StampUtc);
      end);
  end;
end;

function Services(const AScope: IAtlasModuleScope): TAtlasBaselineUpdateServices;
begin
  Result := Default(TAtlasBaselineUpdateServices);
  Result.Enabled := BaselineEnabled;
  Result.ActiveProject := BaselineProject;
  Result.ServerReady := BaselineServerReady;
  Result.Ask := BaselineAsk(AScope);
  Result.AskParallel := BaselineAskParallel(AScope);
  Result.Message := HostMessage;
  Result.Warning := HostWarning;
  Result.Confirm := BaselineConfirm;
  Result.Messages := BaselineMessages;
  Result.Recorded := BaselineRecorded;
  Result.Measured := BaselineMeasured;
end;

{ TAtlasRulesBaseline }

class function TAtlasRulesBaseline.Commands(const AScope: IAtlasModuleScope): IAtlasBaselineCommands;
begin
  Result := TAtlasRulesBaselineUpdate.Create(Services(AScope));
end;

class procedure TAtlasRulesBaseline.ProvideIn(const AScope: IAtlasModuleScope;
  const ACommands: IAtlasBaselineCommands);
begin
  AScope.Provide(IAtlasBaselineSource, TAtlasRulesBaselineSource.Create(ACommands) as IAtlasBaselineSource);
end;

end.
