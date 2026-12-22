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
  Atlas.IDE.VersionControl.LocalHistory.Contract;

type
  /// <summary>Fenster des lokalen Verlaufs: starten, anhalten und Thema.</summary>
  TAtlasVcsShellLocalHistoryWindow = class
  public
    /// <summary>Meldet das Fenster mit dem Verlauf AAccess an.</summary>
    class procedure Start(const AAccess: IAtlasLocalHistoryAccess); static;
    /// <summary>Gibt das Fenster frei, solange der Verlauf noch antwortet.</summary>
    class procedure Stop; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Text.Names,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.FormDesigner,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Flow,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Texts,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Ide;

function UtcNow: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Texte der Puffer unter dem Ordner ARoot; AOnlyUnsaved: nur ungespeicherte.</summary>
function Buffers(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>;
var
  mOpen: TArray<IOTAEditBuffer>;
  mBuffer: IOTAEditBuffer;
  mText: TAtlasLocalHistoryBuffer;
begin
  Result := nil;
  if AOnlyUnsaved then
  begin
    mOpen := TAtlasIdeFiles.ModifiedBuffers;
  end
  else
  begin
    mOpen := TAtlasIdeFiles.OpenBuffers;
  end;
  for mBuffer in mOpen do
  begin
    mText.FileName := mBuffer.FileName;
    if TTextNames.RelativeTo(ARoot, mText.FileName) <> mText.FileName then
    begin
      mText.Text := TAtlasEditorBuffer.Text(mBuffer);
      Result := Result + [mText];
    end;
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

function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy; const AAction: string): string;
begin
  Result := TAtlasVcsFeatureServices.CodeEdits.Apply(AEdit, APolicy, AAction).Error;
end;

procedure Compare(const ATitle, AOld, ANew: string);
begin
  TAtlasVcsShellIde.CompareText(ATitle, AOld, ANew);
end;

/// <summary>Fragt nach dem Namen einer Marke; '' = abgebrochen.</summary>
function AskName: string;
begin
  Result := '';
  if not InputQuery(TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.AskTitle),
    TAtlasLocalHistoryTexts.Text(TAtlasLocalHistoryTextId.AskName), Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Ja-Nein-Frage; Vorgabe Nein: Sie kommt erst nach der Antwort des Verlaufs, ein gerade getipptes Enter soll
/// nichts ändern.</summary>
function Ask(AText: string): Boolean;
begin
  Result := MessageDlg(AText, TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0,
    TMsgDlgBtn.mbNo) = mrYes;
end;

{ TAtlasVcsShellLocalHistoryWindow }

class procedure TAtlasVcsShellLocalHistoryWindow.Start(const AAccess: IAtlasLocalHistoryAccess);
var
  mServices: TAtlasLocalHistoryWindowServices;
begin
  mServices := Default(TAtlasLocalHistoryWindowServices);
  mServices.Access := AAccess;
  mServices.Plan := TAtlasLocalHistoryPlanProvider.Create;
  mServices.UtcNow := UtcNow;
  mServices.Buffers := Buffers;
  mServices.CurrentText := CurrentText;
  mServices.InDesigner := InDesigner;
  mServices.InEditor := InEditor;
  mServices.Unopened := Unopened;
  mServices.Journal := Journal;
  mServices.Confirm := Confirm;
  mServices.Apply := Apply;
  mServices.Compare := Compare;
  mServices.AskName := AskName;
  mServices.Ask := Ask;
  TAtlasIdeLocalHistory.Install(mServices);
end;

class procedure TAtlasVcsShellLocalHistoryWindow.Stop;
begin
  TAtlasIdeLocalHistory.Uninstall;
end;

class procedure TAtlasVcsShellLocalHistoryWindow.ThemeChanged;
begin
  TAtlasIdeLocalHistory.ThemeChanged;
end;

end.
