/// <summary>MCP-Modus: Anbindung des Werkzeugs refactor an die Projektgruppe.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), Anbindung des Werkzeugs refactor (#2150) an die Projektgruppe: Dienste
/// des TMcpRefactorActions aus Einstellungen, Projekt und Namensregeln der Arbeitsbereiche.</remarks>
unit Shell.Mcp.RefactorSources;

interface

uses
  Atlas.Common.Logging.Contract,
  Core.WorkspaceGroup,
  Atlas.Common.Index.Contract,
  Mcp.Contract.Refactor;

type
  /// <summary>Legt die Quelle von refactor an.</summary>
  TMcpRefactorSources = class
  public
    /// <summary>Code-Aktionen und Refactorings des Servers über AIndex und AGroup.</summary>
    class function New(const AIndex: ISymbolIndex; AGroup: TCoreWorkspaceGroup; const ALogger: ILogger):
      IMcpRefactorHost; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Shell.Composition.Rules,
  Core.Workspace,
  Shell.Composition.Refactorings.Services,
  Shell.Mcp.RefactorActions,
  Adapters.Mcp.RefactorHost,
  Atlas.Common.Documents.Providers.DocumentStore,
  Adapters.Mcp.RefactorHost,
  Atlas.Common.Documents.Providers.DocumentStore,
  Mcp.Contract.Formatting,
  Shell.Composition.Mcp,
  Core.Bootstrap;

/// <summary>Präfixe neuer Namen wie im Server (TShellFileOptions.NewNamesFor): die der Namensregel des Projekts.
/// </summary>
function NewNamesOf(AGroup: TCoreWorkspaceGroup): TShellNewNamesFunc;
begin
  Result :=
    function(const AUri: string): TPascalNamePrefixes
    var
      mWorkspace: TCoreWorkspace;
      mContext: TRuleContext;
      mFileName: string;
    begin
      mFileName := TDocumentUris.ToPath(AUri);
      mWorkspace := AGroup.WorkspaceOf(mFileName);
      mContext := Default(TRuleContext);
      mContext.RelativePath := ExtractRelativePath(IncludeTrailingPathDelimiter(
        mWorkspace.Configuration.ConfigRoot), mFileName);
      mContext.Naming := mWorkspace.CheckServices.Naming;
      mContext.UnitName := ChangeFileExt(ExtractFileName(mFileName), '');
      Result := TShellRules.Settings.NewNames(mWorkspace.Configuration.Settings, mContext);
    end;
end;

/// <summary>Delphi-Version der Datei: aus dem Projekt, sonst delphiVersion in atlas.json.</summary>
function DelphiVersionOf(AGroup: TCoreWorkspaceGroup): TShellUriTextFunc;
begin
  Result :=
    function(const AUri: string): string
    var
      mWorkspace: TCoreWorkspace;
    begin
      mWorkspace := AGroup.WorkspaceOf(TDocumentUris.ToPath(AUri));
      Result := mWorkspace.State.DelphiVersion;
      if Result = '' then
      begin
        Result := mWorkspace.Configuration.Settings.DelphiVersion;
      end;
    end;
end;

function RefactorSettingsOf(AGroup: TCoreWorkspaceGroup): TMcpRefactorSettingsFunc;
begin
  Result :=
    function(const AFileName: string): TServerSettings
    begin
      Result := AGroup.WorkspaceOf(AFileName).Configuration.Settings;
    end;
end;

function RefactorProjectOf(AGroup: TCoreWorkspaceGroup): TShellProjectFunc;
begin
  Result :=
    function(const AFileName: string; out AProject: TProjectInfo): Boolean
    begin
      Result := AGroup.WorkspaceOf(AFileName).State.Project(AProject);
    end;
end;

/// <summary>Namensräume, Units und Dateien der Gruppe.</summary>
procedure AddGroupAccess(var AServices: TMcpRefactorActionsServices; AGroup: TCoreWorkspaceGroup);
begin
  AServices.EnsureUnit := AGroup.UnitLoader();
  AServices.Namespaces :=
    function: TArray<string>
    begin
      Result := AGroup.Main.State.Namespaces;
    end;
  AServices.ProjectFiles :=
    function: TArray<string>
    begin
      Result := AGroup.AllFiles;
    end;
end;

/// <summary>Formatregeln wie im Editor: format.* über .editorconfig über den Vorgaben.</summary>
function RefactorStyleOf(AGroup: TCoreWorkspaceGroup): TShellFormatStyleFunc;
var
  mFormatting: IMcpFormatting;
begin
  mFormatting := TMcpComposition.Formatting;
  Result :=
    function(const AUri: string): TFormatStyle
    var
      mFileName: string;
    begin
      mFileName := TDocumentUris.ToPath(AUri);
      Result := mFormatting.StyleOf(mFileName, AGroup.WorkspaceOf(mFileName).Configuration.Settings.Formatting);
    end;
end;

function NewHost(const AIndex: ISymbolIndex; AGroup: TCoreWorkspaceGroup; const ALogger: ILogger): IMcpRefactorHost;
var
  mServices: TMcpRefactorActionsServices;
  mActions: IMcpRefactorActions;
begin
  mServices := Default(TMcpRefactorActionsServices);
  mServices.Documents := TDocumentStore.Create;
  mServices.Logger := ALogger;
  mServices.Index := AIndex;
  AddGroupAccess(mServices, AGroup);
  mServices.ReadText := TCoreBootstrap.SourceReader();
  mServices.SettingsFor := RefactorSettingsOf(AGroup);
  mServices.FormatStyleFor := RefactorStyleOf(AGroup);
  mServices.DelphiVersionFor := DelphiVersionOf(AGroup);
  mServices.NewNamesFor := NewNamesOf(AGroup);
  mServices.ProjectFor := RefactorProjectOf(AGroup);
  // Erst in eine Interface-Variable: direkt an den const-Parameter übergeben zählt die Referenz nicht.
  mActions := TMcpRefactorActions.Create(mServices);
  Result := TMcpRefactorHostAdapter.Create(mServices.Documents, mActions);
end;

{ TMcpRefactorSources }

class function TMcpRefactorSources.New(const AIndex: ISymbolIndex; AGroup: TCoreWorkspaceGroup;
  const ALogger: ILogger): IMcpRefactorHost;
begin
  Result := NewHost(AIndex, AGroup, ALogger);
end;

end.
