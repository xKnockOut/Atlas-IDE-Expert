/// <summary>Veraltete Aufrufe ersetzen in der IDE: setzt die Dienste aus Serverbefehl, Quelltexten, Build-Meldungen und
/// Codeänderungen zusammen.</summary>
/// <remarks>
/// Veraltete Aufrufe ersetzen (#568) in der IDE: setzt die Dienste des Fensters „Veraltete Aufrufe“
/// (Atlas.IDE.Build.DeprecatedUsages.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Serverbefehl im
/// Hintergrund (nebenläufig zu anderen Befehlen, gebunden an den Scope des Moduls), die Quelltexte des aktiven
/// Projekts, die Meldungen des letzten Builds (Hörer auf bewertete Builds über den Scope des Moduls), Vorschau und
/// Anwenden der Änderung über IAtlasCodeEdits von Base (ein Rückgängig-Schritt je Datei), den Sprung zur Stelle und die
/// Meldungsansicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.DeprecatedUsages;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellDeprecatedUsages = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet Antworten und Hörer an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen und Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Veraltete Aufrufe ersetzen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Contract,
  System.SysUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.DeprecatedUsages.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Providers.View,
  Atlas.IDE.Build.DeprecatedUsages.Adapters.Listener,
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Texts,
  Atlas.IDE.Build.DeprecatedUsages.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;
  GStarted: Boolean;
  /// <summary>Meldungen zu veralteten Symbolen des letzten Builds je Projektdatei in Kleinschreibung.</summary>
  GBuilds: TDictionary<string, TArray<TAtlasCompilerMessage>>;

/// <summary>Nebenläufig zu einem Hintergrundbefehl; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Zur Stelle (1-basiert in der Verwendung, 0-basiert für den Editor).</summary>
procedure JumpTo(const AFileName: string; ALine, AColumn: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Max(0, ALine - 1), Max(0, AColumn - 1));
end;

/// <summary>Änderungen von Base zum Übernehmen in Puffer, Designer und Platte; False ohne.</summary>
function CodeEdits(out AEdits: IAtlasCodeEdits): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, AEdits);
end;

/// <summary>Der Server rechnet mit dem Text der Puffer: offene Dateien vorher abgleichen.</summary>
procedure SyncBuffers;
var
  mEdits: IAtlasCodeEdits;
begin
  if CodeEdits(mEdits) then
  begin
    mEdits.SyncOpenBuffers;
  end;
end;

/// <summary>WorkspaceEdit der Gruppe aus dem JSON des Servers.</summary>
function EditOf(const AGroup: TAtlasDeprecatedGroup): TLspWorkspaceEdit;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AGroup.EditJson);
  try
    Result := TLspWorkspaceEditReader.FromJson(mValue);
  finally
    mValue.Free;
  end;
end;

/// <summary>Vorschau (Datei, Zeile, vorher/nachher) und, nach „Alle ersetzen“, die Änderung: ein Rückgängig-Schritt je
/// Datei.</summary>
function ReplaceGroup(const AGroup: TAtlasDeprecatedGroup): TAtlasDeprecatedOutcome;
var
  mEdits: IAtlasCodeEdits;
  mEdit: TLspWorkspaceEdit;
  mDone: TAtlasWorkspaceEditResult;
begin
  Result := TAtlasDeprecatedOutcome.Failed;
  if not (AGroup.Replaceable and CodeEdits(mEdits)) then
  begin
    Exit;
  end;
  mEdit := EditOf(AGroup);
  if not mEdits.Confirm(TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.PreviewTitle),
    TAtlasDeprecatedStrings.Fmt(TAtlasDeprecatedTextId.PreviewHint,
      [AGroup.Symbol, AGroup.Replacement, Length(AGroup.Usages)]),
    TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.PreviewApply), mEdit) then
  begin
    Exit(TAtlasDeprecatedOutcome.Cancelled);
  end;
  mDone := mEdits.Apply(mEdit, TAtlasUnopenedPolicies.FromSetting(TAtlasIdeSettings.Current.OpenForEdits),
    TAtlasDeprecatedStrings.Text(TAtlasDeprecatedTextId.UndoAction));
  if mDone.Error <> '' then
  begin
    HostMessage(mDone.Error);
    Exit;
  end;
  Result := TAtlasDeprecatedOutcome.Applied;
end;

/// <summary>Hängt AName an AList, wenn es die Datei gibt.</summary>
procedure AddExisting(var AList: TArray<string>; const AName: string);
begin
  if FileExists(AName) then
  begin
    AList := AList + [AName];
  end;
end;

/// <summary>Quelltexte des aktiven Projekts: .dpr bzw. .dpk und die Units (.pas).</summary>
function ProjectSources: TArray<string>;
var
  mServices: IOTAModuleServices;
  mProject: IOTAProject;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mProject := mServices.GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mProject.GetModuleCount - 1 do
  begin
    mName := mProject.GetModule(mIndex).FileName;
    if SameText(ExtractFileExt(mName), '.pas') then
    begin
      Result := Result + [mName];
    end;
  end;
  // Der Projektquelltext (.dpr, .dpk) liegt neben der .dproj.
  AddExisting(Result, ChangeFileExt(mProject.FileName, '.dpr'));
  AddExisting(Result, ChangeFileExt(mProject.FileName, '.dpk'));
end;

/// <summary>Merkt die Meldungen zu veralteten Symbolen des Builds; ein neuer Build ersetzt die des Projekts.</summary>
procedure RememberBuild(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
var
  mLogic: IAtlasDeprecatedLogic;
  mKept: TArray<TAtlasCompilerMessage>;
  mItem: TAtlasCompilerMessage;
begin
  if (GBuilds = nil) or AProject.Background then
  begin
    Exit;
  end;
  mLogic := TAtlasDeprecatedUsagesReader.Create;
  mKept := nil;
  for mItem in AMessages do
  begin
    if mLogic.IsDeprecatedCode(mItem.Code) then
    begin
      mKept := mKept + [mItem];
    end;
  end;
  GBuilds.AddOrSetValue(TPathKeys.KeyOf(AProject.FileName), mKept);
end;

function LastBuildMessages: TArray<TAtlasCompilerMessage>;
begin
  Result := nil;
  if (GBuilds <> nil) and not GBuilds.TryGetValue(TPathKeys.KeyOf(TAtlasIdeFiles.ActiveProjectFile), Result) then
  begin
    Result := nil;
  end;
end;

{ TAtlasBuildShellDeprecatedUsages }

class procedure TAtlasBuildShellDeprecatedUsages.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasDeprecatedServices;
  mRemember: TAtlasDeprecatedRemember;
  mListener: IAtlasBuildVerdictListener;
begin
  GScope := AScope;
  GBuilds := TDictionary<string, TArray<TAtlasCompilerMessage>>.Create;
  mServices := Default(TAtlasDeprecatedServices);
  mServices.Logic := TAtlasDeprecatedUsagesReader.Create;
  mServices.Run := RunCommand;
  mServices.Prepare := SyncBuffers;
  mServices.Files := ProjectSources;
  mServices.Messages := LastBuildMessages;
  mServices.ProjectName :=
    function: string
    begin
      Result := ChangeFileExt(ExtractFileName(TAtlasIdeFiles.ActiveProjectFile), '');
    end;
  mServices.Replace := ReplaceGroup;
  mServices.Jump := JumpTo;
  mServices.Message := HostMessage;
  TAtlasIdeDeprecatedUsages.Install(mServices);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mRemember := RememberBuild;
  mListener := TAtlasDeprecatedBuildListener.Create(mRemember);
  GRegistration := AScope.Provide(IAtlasBuildVerdictListener, mListener);
  GStarted := True;
end;

class procedure TAtlasBuildShellDeprecatedUsages.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  TAtlasIdeDeprecatedUsages.Uninstall;
  FreeAndNil(GBuilds);
  GScope := nil;
  GStarted := False;
end;

class function TAtlasBuildShellDeprecatedUsages.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasBuildShellDeprecatedUsages.Show;
begin
  TAtlasIdeDeprecatedUsages.Execute;
end;

end.
