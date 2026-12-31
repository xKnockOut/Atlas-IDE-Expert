/// <summary>Dateiübergreifendes Zurücknehmen von Atlas-Änderungen in der IDE mit dem Änderungsprotokoll.</summary>
/// <remarks>
/// Dateiübergreifendes Zurücknehmen von Atlas-Änderungen in der IDE (#721):
/// hält das Änderungsprotokoll (TAtlasUndoJournal) mit dem Ziel der IDE
/// (Atlas.IDE.Base.Adapters.UndoTarget) und führt die Befehle aus. Erzeugt nur die Kompositionswurzel.
/// - Add: TAtlasIdeWorkspaceEdit meldet jede Änderung mehrerer Dateien.
/// - UndoLast/RedoLast: „Letzte Atlas-Änderung zurücknehmen“ (Strg+Alt+Z) und
///   „… wiederherstellen“ (Strg+Alt+Umschalt+Z) aus Tastatur, Menü und Palette.
/// - ShowList: Liste „Atlas-Änderungen“ im Ergebnisfenster (#400); dort
///   Unterschied, Zurücknehmen und Wiederherstellen auch älterer Sätze.
/// - Ergebnis und Konflikte als Zeilen in der Meldungsansicht (OnMessage), nie
///   als Dialog; ins Plugin-Protokoll (OnLog) nur Kennung und Anzahlen.
/// Einstellungen undo.multiFile* (ApplySettings): aus = nichts protokollieren;
/// Sicherung in %LOCALAPPDATA%\Atlas\undo mit Größenbegrenzung; ohne
/// Sicherung werden gesicherte Sätze gelöscht. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Undo.Changes;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Undo.Journal;

type
  TAtlasIdeUndo = class
  private
    FJournal: TAtlasUndoJournal;
    FFolder: string;
    FPersist: Boolean;
    FMaxSizeMb: Integer;
    FOnMessage: TProc<string>;
    FOnLog: TProc<string>;
    FStoreFactory: TAtlasUndoStoreFactory;
    /// <summary>Gibt ALines an das Meldungsziel.</summary>
    procedure Say(const ALines: TArray<string>);
    /// <summary>Meldet den Bericht AReport.</summary>
    procedure Report(const AReport: TAtlasUndoReport);
    /// <summary>Frischt die Liste „Atlas-Änderungen“ auf, wenn sie schon zu sehen ist.</summary>
    procedure Refresh;
    /// <summary>Lädt die gesicherten Sätze; ein Fehler steht nur im Protokoll.</summary>
    procedure Load;
    /// <summary>Löscht gesicherte Änderungen im Profil; ein Fehler steht nur im Protokoll.</summary>
    procedure ClearStore;
    /// <summary>Unterschied eines Satzes (AFileName = '' für alle Dateien).</summary>
    procedure ShowDiff(AId: Integer; const AFileName: string);
  public
    /// <summary>Protokoll anlegen, Einstellungen übernehmen und gesicherte Sätze laden. ATarget: Ziel in der IDE,
    /// AStoreFactory: legt die Sicherung an, AMessage: Zeile der Meldungsansicht, ALog: Zeile des Plugin-Protokolls.
    /// </summary>
    constructor Create(const ATarget: IAtlasUndoTarget; const AStoreFactory: TAtlasUndoStoreFactory;
      const AMessage, ALog: TProc<string>);
    /// <summary>Protokoll freigeben (gesicherte Sätze bleiben) und die Liste im Ergebnisfenster lösen.</summary>
    destructor Destroy; override;
    /// <summary>undo.multiFile* aus den Einstellungen des Plugins übernehmen.</summary>
    procedure ApplySettings;
    /// <summary>Aktion protokollieren; Kennung oder 0.</summary>
    function Add(const AAction: string; const AFiles: TArray<TAtlasFileChange>): Integer;
    /// <summary>Nimmt den letzten Satz zurück.</summary>
    procedure UndoLast;
    /// <summary>Stellt den zuletzt zurückgenommenen Satz wieder her.</summary>
    procedure RedoLast;
    /// <summary>Liste „Atlas-Änderungen“ im Ergebnisfenster.</summary>
    procedure ShowList;
    /// <summary>%LOCALAPPDATA%\Atlas\undo.</summary>
    class function DefaultFolder: string; static;
    /// <summary>Datei in den Papierkorb; EInOutError, wenn das nicht geht.</summary>
    class procedure Recycle(const AFileName: string); static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Undo.Names,
  Atlas.Plugin.Undo.Strings,
  Atlas.Plugin.Undo.Messages,
  Atlas.Vcl.Forms.DiffView,
  Atlas.Vcl.Results.Changes,
  Atlas.Vcl.Results.Frame,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Results.Window,
  Atlas.Text.AppData;

const
  cBytesPerMb = 1024 * 1024;

{ TAtlasIdeUndo }

procedure TAtlasIdeUndo.Say(const ALines: TArray<string>);
var
  mLine: string;
begin
  if Assigned(FOnMessage) then
  begin
    for mLine in ALines do
    begin
      FOnMessage(mLine);
    end;
  end;
end;

procedure TAtlasIdeUndo.Report(const AReport: TAtlasUndoReport);
begin
  Say(TAtlasUndoMessages.Report(AReport));
end;

procedure TAtlasIdeUndo.Refresh;
var
  mFrame: TAtlasResultsFrame;
begin
  // Nur eine schon sichtbare Liste aktualisieren; nie das Fenster deswegen öffnen.
  mFrame := TAtlasIdeResultsWindow.ExistingFrame;
  if (mFrame <> nil) and mFrame.Changes.Shows then
  begin
    mFrame.Changes.Show(TAtlasUndoStrings.Fmt(TAtlasUndoTextId.UndoListTitle, [FJournal.Count]), FJournal.Sets, Now,
      True);
  end;
end;

procedure TAtlasIdeUndo.ClearStore;
var
  mCleaner: IAtlasUndoStore;
begin
  try
    mCleaner := FStoreFactory(FFolder, 0);
    mCleaner.Clear;
  except
    on E: Exception do
      if Assigned(FOnLog) then
      begin
        FOnLog('Atlas-Änderungsprotokoll nicht gelöscht: ' + E.ClassName);
      end;
  end;
end;

procedure TAtlasIdeUndo.Load;
begin
  try
    FJournal.Load;
  except
    on E: Exception do
      if Assigned(FOnLog) then
      begin
        FOnLog('Atlas-Änderungsprotokoll nicht geladen: ' + E.ClassName);
      end;
  end;
end;

constructor TAtlasIdeUndo.Create(const ATarget: IAtlasUndoTarget; const AStoreFactory: TAtlasUndoStoreFactory;
  const AMessage, ALog: TProc<string>);
begin
  inherited Create;
  FOnMessage := AMessage;
  FOnLog := ALog;
  FStoreFactory := AStoreFactory;
  FFolder := DefaultFolder;
  FJournal := TAtlasUndoJournal.Create(ATarget);
  FJournal.OnLog := ALog;
  FJournal.OnChanged :=
    procedure
    begin
      Refresh;
    end;
  ApplySettings;
  Load;
end;

destructor TAtlasIdeUndo.Destroy;
begin
  TAtlasIdeResultsWindow.ReleaseChanges;
  FJournal.Free;
  inherited Destroy;
end;

procedure TAtlasIdeUndo.ApplySettings;
var
  mSettings: TAtlasPluginSettings;
  mOptions: TAtlasUndoOptions;
  mPersist: Boolean;
begin
  mSettings := TAtlasSettings.Current;
  mOptions.Enabled := mSettings.UndoMultiFile;
  mOptions.Depth := mSettings.UndoMultiFileDepth;
  mOptions.OnConflict := TAtlasUndoNames.ParseConflictMode(mSettings.UndoMultiFileOnConflict);
  mOptions.NewFiles := TAtlasUndoNames.ParseNewFiles(mSettings.UndoMultiFileNewFiles);
  mPersist := mSettings.UndoMultiFile and mSettings.UndoMultiFilePersist;
  if (mPersist <> FPersist) or (mSettings.UndoMultiFileMaxSizeMb <> FMaxSizeMb) then
  begin
    FPersist := mPersist;
    FMaxSizeMb := mSettings.UndoMultiFileMaxSizeMb;
    if mPersist then
    begin
      FJournal.Store := FStoreFactory(FFolder, Int64(FMaxSizeMb) * cBytesPerMb);
    end
    else
    begin
      // Ohne Sicherung bleibt kein Quelltext im Profil liegen.
      ClearStore;
      FJournal.Store := nil;
    end;
  end;
  FJournal.Options := mOptions;
  // Aus: Das Protokoll ist leer, die Aktionen schreiben wie bisher.
  if not mSettings.UndoMultiFile and (FJournal.Count > 0) then
  begin
    FJournal.Clear;
  end;
end;

function TAtlasIdeUndo.Add(const AAction: string; const AFiles: TArray<TAtlasFileChange>): Integer;
begin
  Result := 0;
  try
    Result := FJournal.Add(AAction, AFiles);
  except
    // Eine nicht schreibbare Sicherung darf die Aktion nicht scheitern lassen.
    on E: Exception do
      if Assigned(FOnLog) then
      begin
        FOnLog('Atlas-Änderung nicht gesichert: ' + E.ClassName);
      end;
  end;
end;

procedure TAtlasIdeUndo.UndoLast;
begin
  Report(FJournal.Undo);
end;

procedure TAtlasIdeUndo.RedoLast;
begin
  Report(FJournal.Redo);
end;

procedure TAtlasIdeUndo.ShowList;
var
  mActions: TAtlasChangeActions;
begin
  if not FJournal.Options.Enabled then
  begin
    Say([TAtlasUndoStrings.Text(TAtlasUndoTextId.UndoDisabled)]);
    Exit;
  end;
  mActions.Undo :=
    procedure(ASetId: Integer)
    begin
      Report(FJournal.Undo(ASetId));
    end;
  mActions.Redo :=
    procedure(ASetId: Integer)
    begin
      Report(FJournal.Redo(ASetId));
    end;
  mActions.Diff :=
    procedure(ASetId: Integer; const AFileName: string)
    begin
      ShowDiff(ASetId, AFileName);
    end;
  TAtlasIdeResultsWindow.ShowChanges(TAtlasUndoStrings.Fmt(TAtlasUndoTextId.UndoListTitle, [FJournal.Count]),
    FJournal.Sets, mActions);
end;

procedure TAtlasIdeUndo.ShowDiff(AId: Integer; const AFileName: string);
var
  mChangeSet: TAtlasChangeSet;
begin
  if not FJournal.Find(AId, mChangeSet) then
  begin
    Exit;
  end;
  TAtlasUndoDiffView.Execute(TAtlasUndoStrings.Fmt(TAtlasUndoTextId.UndoDiffTitle, [mChangeSet.Action]),
    TAtlasUndoMessages.DiffLines(mChangeSet, AFileName));
end;

class function TAtlasIdeUndo.DefaultFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'undo');
end;

class procedure TAtlasIdeUndo.Recycle(const AFileName: string);
var
  mOperation: TSHFileOpStruct;
  mFrom: string;
begin
  // Doppelt nullterminiert, wie SHFileOperation es verlangt.
  mFrom := AFileName + #0#0;
  FillChar(mOperation, SizeOf(mOperation), 0);
  mOperation.wFunc := FO_DELETE;
  mOperation.pFrom := PChar(mFrom);
  mOperation.fFlags := FOF_ALLOWUNDO or FOF_NOCONFIRMATION or FOF_SILENT or FOF_NOERRORUI;
  if (SHFileOperation(mOperation) <> 0) or mOperation.fAnyOperationsAborted then
  begin
    raise EInOutError.Create(TAtlasUndoStrings.Text(TAtlasUndoTextId.UndoRecycleBinNotReachable));
  end;
end;

end.
