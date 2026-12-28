/// <summary>Die IDE für den Ablauf der Probleme: oberer Editor, offene Module, Dateitexte, Debugger und Fehler der
/// IDE.</summary>
/// <remarks>
/// Die IDE für den Ablauf der Probleme (IAtlasProblemsEditors, #398): oberer
/// Editor mit gemeinsamem Pufferstand (TAtlasEditorSnapshots), geöffnete
/// Module, Text angeforderter Dateien aus Puffer oder Platte (#1817),
/// Debugger (#1241) und Fehler der IDE über das Modul Prüfregeln (#1819);
/// den Hinweis auf deren Pause gibt AReport aus der Shell weiter.
/// Nur die Kompositionswurzel legt den Adapter an
/// (Atlas.IDE.Base.Shell.Composition.IdeAdapters). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Adapters.ProblemsEditors;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Contract.Sync;

type
  TAtlasIdeProblemsEditors = class(TInterfacedObject, IAtlasProblemsEditors)
  private
    FReport: TProc<string>;
  public
    /// <summary>AReport erhält Hinweise für das Meldungsfenster (Pause der Fehler der IDE).</summary>
    constructor Create(const AReport: TProc<string>);
    /// <inheritdoc/>
    function ActiveEditor(out AEditor: TAtlasProblemsEditor): Boolean;
    /// <inheritdoc/>
    function IsOpen(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <inheritdoc/>
    function Debugging: Boolean;
    /// <inheritdoc/>
    function IdeErrorsEnabled: Boolean;
    /// <inheritdoc/>
    function IdeErrors(const AFileName: string; out AErrors: TArray<TAtlasProblem>): Boolean;
    /// <inheritdoc/>
    function RoutineAt(const AFileName, AText: string; ALine: Integer): TAtlasLineRange;
  end;

implementation

uses
  System.Classes,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.CodeView,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.Plugin.Outline.HoldRoutine,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.IDE.Base.Platform.Problems.Controller;

{ TAtlasIdeProblemsEditors }

constructor TAtlasIdeProblemsEditors.Create(const AReport: TProc<string>);
begin
  inherited Create;
  FReport := AReport;
end;

function TAtlasIdeProblemsEditors.ActiveEditor(out AEditor: TAtlasProblemsEditor): Boolean;
var
  mView: IOTAEditView;
  mSnapshot: TAtlasEditorSnapshot;
begin
  AEditor := Default(TAtlasProblemsEditor);
  // Ohne Fokus weder Puffer lesen noch abgleichen.
  mView := nil;
  if Application.Active then
  begin
    mView := TAtlasEditorBuffer.TopSourceView;
  end;
  Result := mView <> nil;
  if not Result then
  begin
    Exit;
  end;
  // Gemeinsamer Pufferstand: gelesen nur nach einer Änderung.
  mSnapshot := TAtlasEditorSnapshots.Get(mView);
  AEditor.FileName := mView.Buffer.FileName;
  AEditor.Text := mSnapshot.Text;
  AEditor.Version := mSnapshot.Version;
  AEditor.Modified := mView.Buffer.IsModified;
  AEditor.CaretLine := mView.CursorPos.Line;
  AEditor.CodeInFront := TAtlasIdeCodeView.InFront;
end;

function TAtlasIdeProblemsEditors.IsOpen(const AFileName: string): Boolean;
var
  mModules: IOTAModuleServices;
begin
  Result := Supports(BorlandIDEServices, IOTAModuleServices, mModules) and (mModules.FindModule(AFileName) <> nil);
end;

function TAtlasIdeProblemsEditors.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
  mBuffer: IOTAEditBuffer;
  mIndex: Integer;
begin
  AText := '';
  mModule := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    mModule := mModules.FindModule(AFileName);
  end;
  if mModule <> nil then
  begin
    for mIndex := 0 to mModule.ModuleFileCount - 1 do
    begin
      if Supports(mModule.ModuleFileEditors[mIndex], IOTAEditBuffer, mBuffer) and
        TPathKeys.Same(mBuffer.FileName, AFileName) then
      begin
        AText := TAtlasEditorBuffer.Text(mBuffer);
        Exit(True);
      end;
    end;
  end;
  try
    AText := TAtlasTextFile.LoadText(AFileName);
    Result := True;
  except
    // Fehlt oder gesperrt: Die Datei bleibt ungeprüft, die übrigen nicht.
    on EStreamError do
      Result := False;
  end;
end;

function TAtlasIdeProblemsEditors.Debugging: Boolean;
begin
  Result := TAtlasProblemsController.Paused;
end;

function TAtlasIdeProblemsEditors.IdeErrorsEnabled: Boolean;
begin
  Result := TAtlasIdeErrorSource.Enabled;
end;

function TAtlasIdeProblemsEditors.IdeErrors(const AFileName: string; out AErrors: TArray<TAtlasProblem>): Boolean;
begin
  Result := TAtlasIdeErrorSource.Query(AFileName, FReport, AErrors);
end;

function TAtlasIdeProblemsEditors.RoutineAt(const AFileName, AText: string; ALine: Integer): TAtlasLineRange;
var
  mView: IOTAEditView;
  mSnapshot: TAtlasOutlineSnapshot;
begin
  Result := TAtlasLineRange.Unknown;
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  // Die Gliederung gehört zu dem Text, den der Server zuletzt ausgewertet hat; Locate rechnet auf AText um.
  mSnapshot := TAtlasIdeOutlineCache.Refresh(mView);
  if (mSnapshot.Status = TAtlasOutlineStatus.Ready) and (Length(mSnapshot.Nodes) > 0) then
  begin
    Result := TAtlasHoldRoutine.Locate(mSnapshot.Nodes, mSnapshot.Text, AText, ALine);
  end;
end;

end.
