/// <summary>Befehl „Leckprüfung einrichten …“: Stand erfragen, Variante wählen und den Plan anwenden.</summary>
/// <remarks>
/// Befehl „Leckprüfung einrichten …“ (#1880) des Moduls Tests: Projekt aus der
/// Auswahl der Projektverwaltung, sonst das aktive. Ablauf:
///   1. atlas.server.leakSetup [uri] → Stand, Dialog (TAtlasTestsHost.Dialogs.LeakSetup)
///   2. mit der gewählten Variante noch einmal → Plan
///   3. Einfügungen in den Hauptquelltext mit Vorschau wie beim Umbenennen
///      (rückgängig im Editor), Symbole über die Projektoptionen der IDE in die
///      Konfiguration Debug (nie in Release), DLL nur nach Rückfrage kopieren.
/// Nur im Hauptthread; die Antworten des Servers kommen über TAtlasTestsHost. Fehler darin meldet die Sicherung
/// wie bei jedem Befehl des Benutzers sofort in der Meldungsansicht (die Antwort läuft als dieser Befehl).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.LeakSetupCommand;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasIdeLeakSetup = class
  public const
    cTimeoutMs = 15000;
  public
    /// <summary>Befehl ausführen; AScope hält die Antworten des Servers (nach dem Abmelden kommen keine).</summary>
    class procedure Run(const AScope: IAtlasModuleScope); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Tests.Testing.Internals.LeakSetup,
  Atlas.IDE.Tests.Testing.Contract.Ide,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Contract.LeakSetup;

/// <summary>Projekt der Auswahl in der Projektverwaltung, sonst das aktive; '' ohne.</summary>
function TargetProject: string;
begin
  Result := TAtlasTestsHost.SelectedProject;
  if Result = '' then
  begin
    Result := TAtlasIdeFiles.ActiveProjectFile;
  end;
end;

procedure Report(AId: TAtlasTestsTextId; const AArgs: array of const);
begin
  TAtlasTestsHost.Message(TAtlasTestsStrings.Fmt(AId, AArgs));
  // Der Befehl hat keinen eigenen Rückkanal: ohne geöffnete Meldungsansicht sah man weder Ergebnis noch Grund.
  TAtlasTestsHost.ShowMessages;
end;

{ Symbole }

procedure WriteDefines(const AProjectFile: string; const ADefines: TArray<string>);
var
  mIde: IAtlasTestsIde;
  mNames, mValue: string;
begin
  if Length(ADefines) = 0 then
  begin
    Exit;
  end;
  mNames := string.Join(', ', ADefines);
  mIde := TAtlasTestsHost.Ide;
  if not mIde.ReadOption(AProjectFile, TAtlasLeakSetup.cDebugConfiguration, TAtlasLeakSetup.cDefineOption,
    mValue) then
  begin
    Report(TAtlasTestsTextId.LeakNoDebugConfig, [ExtractFileName(AProjectFile), mNames]);
    Exit;
  end;
  try
    mIde.WriteOption(AProjectFile, TAtlasLeakSetup.cDebugConfiguration, TAtlasLeakSetup.cDefineOption,
      TAtlasLeakSetup.WithDefines(mValue, ADefines));
    Report(TAtlasTestsTextId.LeakDefinesDone, [mNames, ExtractFileName(AProjectFile)]);
  except
    on E: Exception do
    begin
      Report(TAtlasTestsTextId.LeakDefinesFailed, [E.Message]);
    end;
  end;
end;

{ DLL }

procedure CopyDll(const AInfo: TAtlasLeakSetupInfo);
var
  mTarget: string;
begin
  if not TAtlasTestsHost.Ide.Confirm(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.LeakCopyDllAsk, [AInfo.DllName,
    AInfo.DllTarget, ExtractFileDir(AInfo.DllSource)])) then
  begin
    Exit;
  end;
  mTarget := IncludeTrailingPathDelimiter(AInfo.DllTarget) + AInfo.DllName;
  try
    ForceDirectories(AInfo.DllTarget);
    TFile.Copy(AInfo.DllSource, mTarget, False);
    Report(TAtlasTestsTextId.LeakCopyDllDone, [AInfo.DllName, AInfo.DllTarget]);
  except
    on E: Exception do
    begin
      Report(TAtlasTestsTextId.LeakCopyDllFailed, [AInfo.DllName, E.Message]);
    end;
  end;
end;

{ Plan }

/// <summary>Ergebnis einer Änderung: True ohne Fehler, sonst eine Meldung.</summary>
function Applied(const AOutcome: TAtlasWorkspaceEditResult): Boolean;
begin
  Result := AOutcome.Error = '';
  if not Result then
  begin
    TAtlasTestsHost.Message(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [AOutcome.Error]));
  end;
end;

/// <summary>Einfügungen mit Vorschau übernehmen; False, wenn der Benutzer abbricht oder es scheitert.</summary>
function ApplyEdit(const AEditJson: string): Boolean;
var
  mValue: TJSONValue;
  mEdit: TLspWorkspaceEdit;
begin
  mValue := TJSONObject.ParseJSONValue(AEditJson);
  try
    mEdit := TLspWorkspaceEditReader.FromJson(mValue);
  finally
    mValue.Free;
  end;
  if mEdit.IsEmpty then
  begin
    Exit(True);
  end;
  Result := TAtlasTestsHost.ConfirmEdit(TAtlasTestsStrings.Text(TAtlasTestsTextId.LeakPreviewTitle),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.LeakPreviewHint),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.LeakPreviewApply), mEdit) and
    Applied(TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicies.FromSetting(TAtlasSettings.Current.OpenForEdits),
    TAtlasTestsStrings.Text(TAtlasTestsTextId.LeakEditAction)));
end;

procedure ApplyPlan(const AInfo: TAtlasLeakSetupInfo; const APlan: TAtlasLeakSetupPlan);
begin
  if APlan.Empty then
  begin
    Report(TAtlasTestsTextId.LeakNothingToDo, [ExtractFileName(AInfo.Project)]);
    Exit;
  end;
  if not ApplyEdit(APlan.EditJson) then
  begin
    Exit;
  end;
  WriteDefines(AInfo.Project, APlan.Defines);
  if APlan.CopyDll then
  begin
    CopyDll(AInfo);
  end;
  Report(TAtlasTestsTextId.LeakDone, [ExtractFileName(AInfo.Project)]);
end;

/// <summary>Antwort mit Plan (Hauptthread); eigene Routine, damit der Rahmen nur den Stand hält.</summary>
function PlanAnswer(const AInfo: TAtlasLeakSetupInfo): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mPlan: TAtlasLeakSetupPlan;
    begin
      if not TAtlasLeakSetupPlan.FromJson(AAnswer, mPlan) then
      begin
        Report(TAtlasTestsTextId.LeakSetupNoServer, []);
        Exit;
      end;
      ApplyPlan(AInfo, mPlan);
    end;
end;

{ Stand }

procedure RequestPlan(const AScope: IAtlasModuleScope; const AInfo: TAtlasLeakSetupInfo;
  AChoice: TAtlasLeakChoice; AFileReport: Boolean);
begin
  if not TAtlasTestsHost.RunServerCommandAsync(AScope, TAtlasFeature.Build, TAtlasLeakSetup.cCommand,
    TAtlasLeakSetup.ArgumentsJson(AInfo.Project, True, AChoice, AFileReport), TAtlasIdeLeakSetup.cTimeoutMs,
    PlanAnswer(AInfo)) then
  begin
    Report(TAtlasTestsTextId.LeakSetupNoServer, []);
  end;
end;

/// <summary>Antwort mit dem Stand (Hauptthread): Dialog, dann der Plan.</summary>
function StateAnswer(const AScope: IAtlasModuleScope): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mInfo: TAtlasLeakSetupInfo;
      mChoice: TAtlasLeakChoice;
      mFileReport: Boolean;
    begin
      if not TAtlasLeakSetup.InfoFromJson(AAnswer, mInfo) then
      begin
        Report(TAtlasTestsTextId.LeakSetupNoServer, []);
        Exit;
      end;
      if TAtlasTestsHost.Dialogs.LeakSetup(mInfo, mChoice, mFileReport) then
      begin
        RequestPlan(AScope, mInfo, mChoice, mFileReport);
      end;
    end;
end;

{ TAtlasIdeLeakSetup }

class procedure TAtlasIdeLeakSetup.Run(const AScope: IAtlasModuleScope);
var
  mProject: string;
begin
  mProject := TargetProject;
  if mProject = '' then
  begin
    Report(TAtlasTestsTextId.LeakSetupNoProject, []);
    Exit;
  end;
  if (TAtlasTestsHost.ActiveSession = nil) or not TAtlasTestsHost.RunServerCommandAsync(AScope, TAtlasFeature.Build,
    TAtlasLeakSetup.cCommand, TAtlasLeakSetup.ArgumentsJson(mProject, False, TAtlasLeakChoice.Simple, False),
    cTimeoutMs, StateAnswer(AScope)) then
  begin
    Report(TAtlasTestsTextId.LeakSetupNoServer, []);
  end;
end;

end.
