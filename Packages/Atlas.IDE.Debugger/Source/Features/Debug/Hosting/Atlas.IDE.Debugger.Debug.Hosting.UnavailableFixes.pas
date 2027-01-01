/// <summary>Korrekturen zu „kein Zugriff auf Wert“ (#840) in der IDE, jede erst nach einer Vorschau mit
/// Bestätigung.</summary>
/// <remarks>TAtlasIdeDebugUnavailable wählt die Korrektur zur letzten Erklärung und reicht deren Tatsachen herein:
///   - ApplyEdit: Einfügungen des Servers über TAtlasDebugHost.ApplyEdit.
///   - PrepareRestart: Konfiguration mit Debug-Informationen wählen („Debug“
///     zuerst); Zurücksetzen (Reset) und Start (Run) über die Aktionen der IDE.
///   - UseDebugDcus: DCC_DebugDCUs in der Konfiguration des Starts auf true.
///   - ShowDirective: springt zur Direktive des Schalters.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.UnavailableFixes;

interface

uses
  System.SysUtils,
  System.Classes,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Contract.Unavailable,
  Atlas.IDE.Debugger.Debug.Hosting.Services,
  Vcl.Menus;

type
  TAtlasIdeDebugUnavailableFixes = class
  private
    FServices: TAtlasDebugServices;
  public const
    /// <summary>Konfiguration, die „Mit Debug neu starten“ zuerst wählt.</summary>
    cDebugConfiguration = 'Debug';
    cDebugDcusOption = TAtlasUnavailableOptions.cDebugDcusOption;
    cDebugInfoOption = TAtlasUnavailableOptions.cDebugInfoOption;
  private
    /// <summary>Hat AProject in der Konfiguration AName Debug-Informationen?</summary>
    function HasDebugInfo(const AProject: IOTAProject; const AName: string): Boolean;
    /// <summary>„Debug“ mit Debug-Informationen, sonst die erste mit (ohne „Base“); '' ohne.</summary>
    function ChooseConfiguration(const AProject: IOTAProject): string;
    /// <summary>Führt die Aktion der IDE mit AName bzw. AShortCut aus; False, wenn sie fehlt oder gesperrt
    /// ist.</summary>
    class function ExecuteAction(const AName: string; AShortCut: TShortCut): Boolean; static;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(AServices: TAtlasDebugServices);
    /// <summary>Ja/Nein-Rückfrage mit AText (auch für Reattach).</summary>
    class function Confirm(const AText: string): Boolean; static;
    /// <summary>Text der Korrektur im Tooltip.</summary>
    class function FixText(AFix: TAtlasUnavailableFix): string; static;
    /// <summary>Einfügung für AFix (Routine oder Unit) aus AFacts nach Vorschau anwenden.</summary>
    procedure ApplyEdit(AFix: TAtlasUnavailableFix; const AFacts: TAtlasUnavailableFacts;
      const ASay: TProc<string>);
    /// <summary>Konfiguration wählen, bestätigen lassen und umstellen; False, wenn nichts zu starten ist.</summary>
    function PrepareRestart(const ASay: TProc<string>): Boolean;
    /// <summary>„Start“ der IDE auslösen; ohne Aktion eine Meldung.</summary>
    class procedure Run(const ASay: TProc<string>); static;
    /// <summary>„Programm zurücksetzen“ auslösen; False ohne Aktion (mit Meldung).</summary>
    class function Reset(const ASay: TProc<string>): Boolean; static;
    /// <summary>DCC_DebugDCUs in AConfiguration ('' = aktuelle) nach Bestätigung einschalten.</summary>
    procedure UseDebugDcus(const AConfiguration: string; const ASay: TProc<string>);
    /// <summary>Zeigt die Direktive des Schalters ASwitch im Editor.</summary>
    class procedure ShowDirective(const ASwitch: TAtlasUnavailableSwitch); static;
  end;

implementation

uses
  System.Actions,
  System.UITypes,
  Winapi.Windows,
  Vcl.ActnList,
  Vcl.Dialogs,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.ToolsApi.Commands.IdeActions,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.ExplainTexts;

const
  cResetAction = 'RunProgramResetCommand';
  cRunAction = 'RunRunCommand';

procedure Say(const ASay: TProc<string>; const AText: string);
begin
  if Assigned(ASay) then
  begin
    ASay(AText);
  end;
end;

{ TAtlasIdeDebugUnavailableFixes }

constructor TAtlasIdeDebugUnavailableFixes.Create(AServices: TAtlasDebugServices);
begin
  inherited Create;
  FServices := AServices;
end;

class function TAtlasIdeDebugUnavailableFixes.Confirm(const AText: string): Boolean;
begin
  Result := MessageDlg(AText, TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbOK, TMsgDlgBtn.mbCancel], 0) = mrOk;
end;

function TAtlasIdeDebugUnavailableFixes.HasDebugInfo(const AProject: IOTAProject;
  const AName: string): Boolean;
begin
  Result := FServices.ValueLogic.Unavailable.OptionOn(
    FServices.Host.ConfigurationValue(AProject, AName, '', cDebugInfoOption), True);
end;

function TAtlasIdeDebugUnavailableFixes.ChooseConfiguration(const AProject: IOTAProject): string;
var
  mName: string;
  mConfigurations: TArray<string>;
begin
  Result := '';
  mConfigurations := FServices.Host.Configurations(AProject);
  for mName in mConfigurations do
  begin
    if SameText(mName, cDebugConfiguration) and HasDebugInfo(AProject, mName) then
    begin
      Result := mName;
    end;
  end;
  for mName in mConfigurations do
  begin
    if (Result = '') and not SameText(mName, 'Base') and HasDebugInfo(AProject, mName) then
    begin
      Result := mName;
    end;
  end;
end;

class function TAtlasIdeDebugUnavailableFixes.ExecuteAction(const AName: string; AShortCut: TShortCut): Boolean;
var
  mFound: TContainedAction;
begin
  Result := False;
  mFound := TAtlasIdeActions.Find(AName, AShortCut);
  if mFound = nil then
  begin
    Exit;
  end;
  mFound.Update;
  if (mFound is TCustomAction) and not TCustomAction(mFound).Enabled then
  begin
    Exit;
  end;
  mFound.Execute;
  Result := True;
end;

class function TAtlasIdeDebugUnavailableFixes.FixText(AFix: TAtlasUnavailableFix): string;
const
  cIds: array[TAtlasUnavailableFix] of TAtlasExplainTextId = (TAtlasExplainTextId.DebugUnavailableFixRestart,
    TAtlasExplainTextId.DebugUnavailableFixRoutine, TAtlasExplainTextId.DebugUnavailableFixUnit,
    TAtlasExplainTextId.DebugUnavailableFixDcus, TAtlasExplainTextId.DebugUnavailableFixDirective);
begin
  Result := TAtlasExplainStrings.Text(cIds[AFix]);
end;

procedure TAtlasIdeDebugUnavailableFixes.ApplyEdit(AFix: TAtlasUnavailableFix;
  const AFacts: TAtlasUnavailableFacts; const ASay: TProc<string>);
var
  mEdit: TLspWorkspaceEdit;
  mOutcome: TAtlasWorkspaceEditResult;
  mTarget: string;
begin
  if AFix = TAtlasUnavailableFix.RoutineOptimization then
  begin
    mEdit := AFacts.RoutineEdit;
  end
  else
  begin
    mEdit := AFacts.UnitEdit;
  end;
  if mEdit.IsEmpty then
  begin
    Exit;
  end;
  mTarget := ExtractFileName(mEdit.Files[0].FileName);
  // Vorschau: die eingefügten Zeilen; erst nach Bestätigung ändern.
  if not Confirm(TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableConfirmEdit, [mTarget,
    sLineBreak + sLineBreak, string.Join(sLineBreak, FServices.ValueLogic.Unavailable.PreviewLines(mEdit)),
    sLineBreak + sLineBreak])) then
  begin
    Exit;
  end;
  mOutcome := FServices.Host.ApplyEdit(mEdit,
    TAtlasUnopenedPolicies.FromSetting(TAtlasSettings.Current.OpenForEdits), FixText(AFix));
  if mOutcome.Error <> '' then
  begin
    Say(ASay, TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mOutcome.Error]));
  end
  else
  begin
    Say(ASay, TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableEditDone, [FixText(AFix), mTarget]));
  end;
end;

function TAtlasIdeDebugUnavailableFixes.PrepareRestart(const ASay: TProc<string>): Boolean;
var
  mProject: IOTAProject;
  mChosen, mPrevious: string;
begin
  Result := False;
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  mChosen := ChooseConfiguration(mProject);
  if mChosen = '' then
  begin
    Say(ASay, TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableNoDebugConfiguration));
    Exit;
  end;
  mPrevious := mProject.CurrentConfiguration;
  if not Confirm(TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableConfirmRestart, [mChosen, mPrevious,
    sLineBreak + sLineBreak])) then
  begin
    Exit;
  end;
  if not SameText(mPrevious, mChosen) then
  begin
    mProject.CurrentConfiguration := mChosen;
  end;
  Result := True;
end;

class procedure TAtlasIdeDebugUnavailableFixes.Run(const ASay: TProc<string>);
begin
  if not ExecuteAction(cRunAction, ShortCut(VK_F9, [])) then
  begin
    Say(ASay, TAtlasStrings.Text(TAtlasTextId.StartProfilesNoRunAction));
  end;
end;

class function TAtlasIdeDebugUnavailableFixes.Reset(const ASay: TProc<string>): Boolean;
begin
  Result := ExecuteAction(cResetAction, ShortCut(VK_F2, [ssCtrl]));
  if not Result then
  begin
    Say(ASay, TAtlasExplainStrings.Text(TAtlasExplainTextId.DebugUnavailableNoResetAction));
  end;
end;

procedure TAtlasIdeDebugUnavailableFixes.UseDebugDcus(const AConfiguration: string;
  const ASay: TProc<string>);
var
  mProject: IOTAProject;
  mBuild: IOTABuildConfiguration;
  mConfiguration, mPrevious: string;
begin
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  mConfiguration := AConfiguration;
  if mConfiguration = '' then
  begin
    mConfiguration := mProject.CurrentConfiguration;
  end;
  mBuild := FServices.Host.BuildConfiguration(mProject, mConfiguration);
  if mBuild = nil then
  begin
    Exit;
  end;
  mPrevious := Trim(mBuild.GetValue(cDebugDcusOption, True));
  if mPrevious = '' then
  begin
    mPrevious := 'false';
  end;
  if not Confirm(TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableConfirmDcus, [mConfiguration,
    ExtractFileName(mProject.FileName), mPrevious, sLineBreak + sLineBreak])) then
  begin
    Exit;
  end;
  mBuild.SetValue(cDebugDcusOption, 'true');
  Say(ASay, TAtlasExplainStrings.Fmt(TAtlasExplainTextId.DebugUnavailableDcusDone, [mConfiguration, mPrevious]));
end;

class procedure TAtlasIdeDebugUnavailableFixes.ShowDirective(const ASwitch: TAtlasUnavailableSwitch);
begin
  if ASwitch.IsDirective then
  begin
    TAtlasIdeNavigation.GoToLocation(ASwitch.FileName, ASwitch.Line, 0);
  end;
end;

end.
