/// <summary>Verbindet das Fenster „Atlas-Lokaler Verlauf“ (#4005) mit Verlauf, Editor und Code-Änderungen.</summary>
/// <remarks>
/// Den Verlauf liefert der Aufzeichner als IAtlasLocalHistoryAccess; er liest und packt im Hintergrund und meldet neue
/// Stände. Offene Puffer gehen aus dem Hauptthread mit, auch ungespeichert. Zurückgenommen wird über IAtlasCodeEdits
/// (#397) wie bei jedem Umbau: Vorschau, dann ein Schritt im Änderungsprotokoll. Verglichen wird in der
/// Vergleichsansicht von Atlas. Wer den Verlauf anhält, ruft vorher Stop. Nur die Komposition ruft sie. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.LocalHistoryWindow;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places;

type
  /// <summary>Fenster des lokalen Verlaufs: starten, anhalten und Thema.</summary>
  TAtlasVcsShellLocalHistoryWindow = class
  public
    /// <summary>Meldet das Fenster mit dem Verlauf AAccess an; offene Puffer kommen aus AEnvironment. ASetOwnMark:
    /// „Marke setzen …“, derselbe Weg wie der Befehl.</summary>
    class procedure Start(const AAccess: IAtlasLocalHistoryAccess; const AEnvironment: IAtlasLocalHistoryEnvironment;
      const ASetOwnMark: TFunc<TProc<string, TAtlasLocalHistoryOutcome>, Boolean>); static;
    /// <summary>Gibt das Fenster frei, solange der Verlauf noch antwortet.</summary>
    class procedure Stop; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Gibt es das Fenster gerade?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Zeigt das Fenster.</summary>
    class procedure ShowWindow; static;
  end;

implementation

uses
  System.DateUtils,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Settings,
  Atlas.ToolsApi.Forms.FormDesigner,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Flow,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Restore,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Ide;

var
  /// <summary>Fenster; nil, solange der Verlauf steht.</summary>
  GHistory: TAtlasIdeLocalHistory;

function UtcNow: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Texte offener Puffer aus AEnvironment als Methodenreferenz.</summary>
function BuffersOf(AEnvironment: IAtlasLocalHistoryEnvironment): TAtlasLocalHistoryBuffersOf;
begin
  Result :=
    function(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := AEnvironment.Buffers(ARoot, AOnlyUnsaved);
    end;
end;

function CurrentText(AFileName: string): string;
begin
  Result := TAtlasVcsFeatureServices.CodeEdits.CurrentText(AFileName);
end;

function InEditor(AFileName: string): Boolean;
begin
  Result := TAtlasIdeFiles.BufferOf(AFileName) <> nil;
end;

/// <summary>Formular im Designer; als Text gezeigt ist es ein gewöhnlicher Puffer.</summary>
function InDesigner(AFileName: string): Boolean;
begin
  Result := TAtlasIdeFiles.IsFormFile(AFileName) and not InEditor(AFileName) and TAtlasIdeForms.IsOpen(AFileName);
end;

/// <summary>Einstellung „Für Änderungen öffnen“ (editor.openForEdits).</summary>
function Unopened: TAtlasUnopenedPolicy;
begin
  Result := TAtlasUnopenedPolicies.FromSetting(TAtlasIdeSettings.Current.OpenForEdits);
end;

/// <summary>Einstellung undo.multiFile.</summary>
function Journal: Boolean;
begin
  Result := TAtlasIdeSettings.Current.UndoMultiFile;
end;

function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := TAtlasVcsFeatureServices.CodeEdits.Confirm(ATitle, AHint, AApply, AEdit);
end;

function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  Result := TAtlasVcsFeatureServices.CodeEdits.Apply(AEdit, APolicy, AAction);
end;

procedure Compare(const ATitle, AOld, ANew: string);
begin
  TAtlasVcsShellIde.CompareText(ATitle, AOld, ANew);
end;

/// <summary>Ja-Nein-Frage; Vorgabe Nein: Sie kommt erst nach der Antwort des Verlaufs, ein gerade getipptes Enter soll
/// nichts ändern.</summary>
function Ask(AText: string): Boolean;
begin
  Result := MessageDlg(AText, TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0,
    TMsgDlgBtn.mbNo) = mrYes;
end;

/// <summary>Ablauf der Rücknahmen mit der Rechnung APlan im Verlauf AAccess.</summary>
function NewRestore(const AAccess: IAtlasLocalHistoryAccess;
  const APlan: IAtlasLocalHistoryPlan): IAtlasLocalHistoryRestoreFlow;
var
  mServices: TAtlasLocalHistoryRestoreServices;
begin
  mServices := Default(TAtlasLocalHistoryRestoreServices);
  mServices.Access := AAccess;
  mServices.Plan := APlan;
  mServices.CurrentText := CurrentText;
  mServices.InDesigner := InDesigner;
  mServices.InEditor := InEditor;
  mServices.Unopened := Unopened;
  mServices.Journal := Journal;
  mServices.Apply := Apply;
  Result := TAtlasLocalHistoryRestoreFlow.Create(mServices);
end;

{ TAtlasVcsShellLocalHistoryWindow }

class procedure TAtlasVcsShellLocalHistoryWindow.Start(const AAccess: IAtlasLocalHistoryAccess;
  const AEnvironment: IAtlasLocalHistoryEnvironment;
  const ASetOwnMark: TFunc<TProc<string, TAtlasLocalHistoryOutcome>, Boolean>);
var
  mServices: TAtlasLocalHistoryWindowServices;
begin
  mServices := Default(TAtlasLocalHistoryWindowServices);
  mServices.Access := AAccess;
  mServices.Plan := TAtlasLocalHistoryPlanProvider.Create;
  mServices.UtcNow := UtcNow;
  mServices.Buffers := BuffersOf(AEnvironment);
  mServices.CurrentText := CurrentText;
  mServices.Restore := NewRestore(AAccess, mServices.Plan);
  mServices.Confirm := Confirm;
  mServices.Compare := Compare;
  mServices.SetOwnMark := ASetOwnMark;
  mServices.Ask := Ask;
  GHistory := TAtlasIdeLocalHistory.Create(mServices);
end;

class procedure TAtlasVcsShellLocalHistoryWindow.Stop;
begin
  FreeAndNil(GHistory);
end;

class procedure TAtlasVcsShellLocalHistoryWindow.ThemeChanged;
begin
  if GHistory <> nil then
  begin
    GHistory.ThemeChanged;
  end;
end;

class function TAtlasVcsShellLocalHistoryWindow.Enabled: Boolean;
begin
  Result := (GHistory <> nil) and GHistory.Enabled;
end;

class procedure TAtlasVcsShellLocalHistoryWindow.ShowWindow;
begin
  if GHistory <> nil then
  begin
    GHistory.ShowWindow;
  end;
end;

end.
