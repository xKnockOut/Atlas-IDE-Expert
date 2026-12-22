/// <summary>Arbeitssitzung je Branch im Editor der IDE: offene Dateien aufnehmen und wieder öffnen.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513), der Teil mit der Open Tools API:
/// - Aufgenommen werden Quelltexte mit Reiter in der Reihenfolge der Reiter, mit Schreibmarke, oberster Zeile und
///   gefalteten Bereichen (Atlas.IDE.VersionControl.Sessions.Hosting.Folds). Als Text gezeigte Formulare und Dateien,
///   die noch nie gespeichert waren, gehören zu keiner Sitzung (Atlas.IDE.VersionControl.Sessions.Hosting.SavedFiles).
/// - Beim Wiederherstellen behalten Dateien, die schon offen sind, ihren Reiter; die übrigen kommen dahinter. Danach
///   schließt es, was nicht zur Sitzung gehört, und zeigt die aktive Datei. Eine Datei, die sich nicht öffnen lässt,
///   hält die übrigen nicht auf; ließ sich keine öffnen, bleibt alles offen.
/// - Der Fokus kann überall liegen: Stelle und aktive Datei kommen vom Modul, nicht von der obersten Ansicht.
/// - Falten kann die IDE nur in der sichtbaren Ansicht und erst, wenn sie deren Bereiche kennt. Deshalb faltet ein
///   Zeitgeber jede Datei, sobald sie einen Takt lang vorn steht. Hat der Benutzer sie vorher geändert, bleibt sie
///   offen: Die gemerkten Zeilen stimmen dann nicht mehr.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.Editor;

interface

uses
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Hosting.Folds,
  Atlas.IDE.VersionControl.Sessions.Hosting.SavedFiles;

type
  /// <summary>Offene Dateien der IDE als Arbeitssitzung.</summary>
  TAtlasBranchSessionEditor = class
  private const
    /// <summary>Takt zum Falten; die IDE kennt die Bereiche erst kurz nach dem Aufbau der Ansicht.</summary>
    cFoldMs = 700;
  private
    FFolds: TAtlasBranchSessionFolds;
    FTimer: TTimer;
    /// <summary>Datei, die beim vorigen Takt vorn stand.</summary>
    FFront: string;
    /// <summary>Dateien, die es schon auf der Platte gab.</summary>
    FSaved: TAtlasBranchSavedFiles;
    /// <summary>Stand der Datei im Editor ASource.</summary>
    function StateOf(const ASource: IOTASourceEditor): TAtlasBranchSessionFile;
    /// <summary>Liest die gefalteten Bereiche der sichtbaren Ansicht.</summary>
    procedure SeeFolds;
    /// <summary>Takt: faltet die Datei, die seit dem vorigen vorn steht.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Faltet die Datei vorn, wenn sie seit einem Takt dort steht und noch wartet; hält den Zeitgeber an,
    /// wenn keine mehr wartet.</summary>
    procedure FoldFront;
    /// <summary>Öffnet AFile an ihrer Stelle und merkt ihre Faltungen vor; False mit einer Zeile im Protokoll, wenn
    /// das scheitert.</summary>
    function TryOpen(const AFile: TAtlasBranchSessionFile): Boolean;
    /// <summary>Schließt die Dateien AObsolete und zeigt danach AActive; scheitert das, steht es im
    /// Protokoll.</summary>
    procedure Finish(const AObsolete: TArray<string>; const AActive: string);
  public
    /// <summary>Noch nichts aufgenommen; der Zeitgeber steht.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Lässt sich AFileName öffnen, ohne ein Projekt zu laden? Quelltexte von Projekten nur, wenn ihr Projekt
    /// in der Projektgruppe ist.</summary>
    class function CanOpen(const AFileName: string): Boolean; static;
    /// <summary>Offene Dateien und die aktive, ohne Projektgruppe und Branch. Dateien, die seit dem letzten Wechsel
    /// verschwunden sind, zählen mit: Sie können gerade einem Checkout weichen.</summary>
    function Capture: TAtlasBranchSession;
    /// <summary>Capture nach einem Branch-Wechsel: ohne die Dateien, die er entfernt hat.</summary>
    function Arrived: TAtlasBranchSession;
    /// <summary>Offene Dateien und was dagegen spricht, sie zu schließen.</summary>
    function OpenFiles: TArray<TAtlasBranchOpenFile>;
    /// <summary>Öffnet die Dateien von ASession an ihren Stellen, schließt danach AObsolete und zeigt die aktive
    /// Datei. Liefert, wie viele Dateien der Sitzung offen sind.</summary>
    function Open(const ASession: TAtlasBranchSession; const AObsolete: TArray<string>): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI.Editor,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Tabs,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Files.Service;

/// <summary>Schlüssel einer Datei ohne Groß-/Kleinschreibung.</summary>
function KeyOf(const AFileName: string): string;
begin
  Result := AnsiUpperCase(AFileName);
end;

/// <summary>Editor mit Reiter zur Datei AFileName, auch wenn sie nicht vorn liegt; nil ohne.</summary>
function SourceOf(const AFileName: string): IOTASourceEditor;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mSource: IOTASourceEditor;
  mFile: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mModule := mServices.FindModule(AFileName);
  if mModule <> nil then
  begin
    for mFile := 0 to mModule.ModuleFileCount - 1 do
    begin
      if Supports(mModule.ModuleFileEditors[mFile], IOTASourceEditor, mSource) and
        SameText(mSource.FileName, AFileName) and (mSource.EditViewCount > 0) then
      begin
        Result := mSource;
      end;
    end;
  end;
end;

/// <summary>Quelltexte mit Reiter in allen offenen Modulen, jede Datei einmal: ihre Namen, und in ASources der Editor
/// zu KeyOf(Name). Nicht über das Schließen einer Datei hinweg halten: Die IDE gibt die Editoren dabei
/// frei.</summary>
function OpenSources(ASources: TDictionary<string, IOTASourceEditor>): TArray<string>;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mSource: IOTASourceEditor;
  mIndex, mFile: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    for mFile := 0 to mModule.ModuleFileCount - 1 do
    begin
      if Supports(mModule.ModuleFileEditors[mFile], IOTASourceEditor, mSource) and (mSource.EditViewCount > 0) and
        not TAtlasIdeFiles.IsFormFile(mSource.FileName) and not ASources.ContainsKey(KeyOf(mSource.FileName)) then
      begin
        ASources.Add(KeyOf(mSource.FileName), mSource);
        Result := Result + [mSource.FileName];
      end;
    end;
  end;
end;

/// <summary>Datei der aktiven Ansicht, auch wenn der Fokus in einem anderen Fenster liegt; '' ohne.</summary>
function ActiveFile: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

/// <summary>Hat das Modul von ASource ungespeicherte Änderungen, auch im Formular?</summary>
function IsModified(const ASource: IOTASourceEditor): Boolean;
var
  mModule: IOTAModule;
  mFile: Integer;
begin
  mModule := ASource.Module;
  Result := ASource.Modified;
  if mModule <> nil then
  begin
    for mFile := 0 to mModule.ModuleFileCount - 1 do
    begin
      Result := Result or mModule.ModuleFileEditors[mFile].Modified;
    end;
  end;
end;

/// <summary>Was dagegen spricht, die Datei von ASource zu schließen, außer dass sie nie gespeichert war.</summary>
function StatesOf(const ASource: IOTASourceEditor): TAtlasBranchOpenStates;
begin
  Result := [];
  if IsModified(ASource) then
  begin
    Include(Result, TAtlasBranchOpenState.Modified);
  end;
  if TAtlasIdeFiles.IsProjectSource(ASource.FileName) or TAtlasIdeFiles.IsProjectFile(ASource.FileName) then
  begin
    Include(Result, TAtlasBranchOpenState.Project);
  end;
end;

/// <summary>Sichtbare Zeilen der Datei (ab 1) in der vordersten Ansicht, von oben nach unten.</summary>
function VisibleRows: TArray<Integer>;
var
  mServices: INTACodeEditorServices;
  mState: INTACodeEditorState;
  mLine: INTACodeEditorLineState;
  mRow: Integer;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    Exit;
  end;
  mState := mServices.EditorState[TAtlasIdeEditorWindows.TopEditor];
  if mState = nil then
  begin
    Exit;
  end;
  for mRow := mState.TopLine to mState.BottomLine do
  begin
    mLine := mState.LineState[mRow];
    if (mLine <> nil) and (mLine.LogicalLineNum > 0) then
    begin
      Result := Result + [mLine.LogicalLineNum];
    end;
  end;
end;

/// <summary>Zeigt AFileName mit einem Reiter für den Quelltext; eine offene Datei bleibt, wo sie ist.</summary>
function EnsureOpen(const AFileName: string): Boolean;
begin
  Result := SourceOf(AFileName) <> nil;
  if not Result then
  begin
    // Eine Unit mit Formular öffnet die IDE je nach Einstellung nur mit dem Designer: Erst der zweite Aufruf trifft auf
    // ein geladenes Modul und zeigt dessen Quelltext.
    Result := TAtlasIdeNavigation.ShowFile(AFileName) and
      ((SourceOf(AFileName) <> nil) or TAtlasIdeNavigation.ShowFile(AFileName));
  end;
end;

/// <summary>Setzt Schreibmarke und oberste Zeile von AFile in ihrer ersten Ansicht.</summary>
procedure Place(const AFile: TAtlasBranchSessionFile);
var
  mSource: IOTASourceEditor;
  mView: IOTAEditView;
  mCursor: TOTAEditPos;
begin
  mView := nil;
  mSource := SourceOf(AFile.FileName);
  if mSource <> nil then
  begin
    mView := mSource.EditViews[0];
  end;
  if (mView = nil) or (AFile.Line < 1) then
  begin
    Exit;
  end;
  mCursor.Line := AFile.Line;
  mCursor.Col := AFile.Column;
  mView.CursorPos := mCursor;
  mView.SetTopLeft(AFile.TopLine, 1);
  mView.Paint;
end;

/// <summary>Schließt AFileName; hat sie inzwischen Änderungen, fragt die IDE wie sonst.</summary>
procedure CloseFile(const AFileName: string);
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
begin
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    mModule := mServices.FindModule(AFileName);
    if mModule <> nil then
    begin
      mModule.CloseModule(False);
    end;
  end;
end;

/// <summary>Faltet in AView die Bereiche, die in den Zeilen ALines beginnen; Schreibmarke und oberste Zeile
/// bleiben.</summary>
procedure Fold(const AView: IOTAEditView; const ALines: TArray<Integer>);
var
  mElide: IOTAElideActions;
  mSaved, mPlace: TOTAEditPos;
  mTop, mLeft, mLine, mTabWidth: Integer;
  mText: string;
begin
  if not Supports(AView, IOTAElideActions, mElide) then
  begin
    Exit;
  end;
  mSaved := AView.CursorPos;
  mTop := AView.TopRow;
  mLeft := AView.LeftColumn;
  mTabWidth := TAtlasEditorBuffer.TabWidth(AView.Buffer);
  for mLine in ALines do
  begin
    // Die Schreibmarke steht am ersten Zeichen der Zeile: Dort beginnt der Bereich.
    mText := TAtlasEditorBuffer.LineText(AView, mLine);
    mPlace.Line := mLine;
    mPlace.Col := TLspSession.IndexToColumn(mText, Length(mText) - Length(TrimLeft(mText)), mTabWidth);
    AView.CursorPos := mPlace;
    mElide.ElideNearestBlock;
  end;
  AView.CursorPos := mSaved;
  AView.SetTopLeft(mTop, mLeft);
  AView.Paint;
end;

/// <summary>Gibt es die Datei AFileName?</summary>
function OnDisk(AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

/// <summary>Zeile im Protokoll zum Fehler AE beim Wiederherstellen. Nicht über die Sicherung: Eine Datei, die sich nicht
/// öffnen lässt, soll nichts abschalten.</summary>
procedure LogFailure(AE: Exception);
const
  cFailed = 'Sitzung je Branch: Datei nicht wiederhergestellt: %s'; // german-ok Protokoll
begin
  TAtlasGuard.Log(Format(cFailed, [TAtlasGuard.ErrorText(AE)]));
end;

{ TAtlasBranchSessionEditor }

constructor TAtlasBranchSessionEditor.Create;
begin
  inherited Create;
  FFolds := TAtlasBranchSessionFolds.Create;
  FSaved := TAtlasBranchSavedFiles.Create(OnDisk);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cFoldMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasBranchSessionEditor.Destroy;
begin
  FTimer.Free;
  FSaved.Free;
  FFolds.Free;
  inherited Destroy;
end;

function TAtlasBranchSessionEditor.StateOf(const ASource: IOTASourceEditor): TAtlasBranchSessionFile;
var
  mView: IOTAEditView;
begin
  Result := Default(TAtlasBranchSessionFile);
  Result.FileName := ASource.FileName;
  mView := ASource.EditViews[0];
  if mView <> nil then
  begin
    Result.Line := mView.CursorPos.Line;
    Result.Column := mView.CursorPos.Col;
    Result.TopLine := mView.TopRow;
    Result.Folds := FFolds.FoldsOf(Result.FileName, mView.Buffer.GetLinesInBuffer);
  end;
end;

procedure TAtlasBranchSessionEditor.SeeFolds;
var
  mView: IOTAEditView;
  mRows: TArray<Integer>;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if mView <> nil then
  begin
    mRows := VisibleRows;
    if mRows <> nil then
    begin
      FFolds.Seen(mView.Buffer.FileName, mView.Buffer.GetLinesInBuffer, mRows);
    end;
  end;
end;

class function TAtlasBranchSessionEditor.CanOpen(const AFileName: string): Boolean;
begin
  // Der Quelltext eines fremden Projekts zöge das Projekt mit und damit eine andere Projektgruppe.
  Result := FileExists(AFileName) and (not TAtlasIdeFiles.IsProjectSource(AFileName) or
    (TAtlasIdeFiles.GroupProject(ChangeFileExt(AFileName, '.dproj')) <> nil));
end;

function TAtlasBranchSessionEditor.Capture: TAtlasBranchSession;
var
  mSources: TDictionary<string, IOTASourceEditor>;
  mNames: TArray<string>;
  mName: string;
begin
  Result := Default(TAtlasBranchSession);
  SeeFolds;
  mSources := TDictionary<string, IOTASourceEditor>.Create;
  try
    mNames := OpenSources(mSources);
    FFolds.KeepExpected(mNames);
    for mName in TAtlasEditorTabs.Ordered(mNames) do
    begin
      if FSaved.Belongs(mName) then
      begin
        Result.Files := Result.Files + [StateOf(mSources[KeyOf(mName)])];
      end;
    end;
  finally
    mSources.Free;
  end;
  Result.ActiveFile := ActiveFile;
end;

function TAtlasBranchSessionEditor.Arrived: TAtlasBranchSession;
var
  mSources: TDictionary<string, IOTASourceEditor>;
begin
  mSources := TDictionary<string, IOTASourceEditor>.Create;
  try
    FSaved.Arrived(OpenSources(mSources));
  finally
    mSources.Free;
  end;
  Result := Capture;
end;

function TAtlasBranchSessionEditor.OpenFiles: TArray<TAtlasBranchOpenFile>;
var
  mSources: TDictionary<string, IOTASourceEditor>;
  mName: string;
  mFile: TAtlasBranchOpenFile;
begin
  Result := nil;
  mSources := TDictionary<string, IOTASourceEditor>.Create;
  try
    for mName in OpenSources(mSources) do
    begin
      mFile.FileName := mName;
      mFile.State := StatesOf(mSources[KeyOf(mName)]);
      if not FSaved.WasSaved(mName) then
      begin
        Include(mFile.State, TAtlasBranchOpenState.NeverSaved);
      end;
      Result := Result + [mFile];
    end;
  finally
    mSources.Free;
  end;
end;

function TAtlasBranchSessionEditor.TryOpen(const AFile: TAtlasBranchSessionFile): Boolean;
begin
  Result := False;
  try
    if EnsureOpen(AFile.FileName) then
    begin
      Result := True;
      Place(AFile);
      FFolds.Expect(AFile.FileName, AFile.Folds);
    end;
  except
    on E: Exception do
    begin
      LogFailure(E);
    end;
  end;
end;

procedure TAtlasBranchSessionEditor.Finish(const AObsolete: TArray<string>; const AActive: string);
var
  mName: string;
begin
  try
    for mName in AObsolete do
    begin
      CloseFile(mName);
    end;
    if AActive <> '' then
    begin
      TAtlasIdeNavigation.ShowFile(AActive);
    end;
  except
    on E: Exception do
    begin
      LogFailure(E);
    end;
  end;
end;

function TAtlasBranchSessionEditor.Open(const ASession: TAtlasBranchSession;
  const AObsolete: TArray<string>): Integer;
var
  mFile: TAtlasBranchSessionFile;
begin
  Result := 0;
  FFolds.ForgetExpected;
  for mFile in ASession.Files do
  begin
    if TryOpen(mFile) then
    begin
      Inc(Result);
    end;
  end;
  if Result > 0 then
  begin
    Finish(AObsolete, ASession.ActiveFile);
  end;
  FFront := '';
  FTimer.Enabled := FFolds.Waiting;
end;

procedure TAtlasBranchSessionEditor.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Files, FoldFront);
end;

procedure TAtlasBranchSessionEditor.FoldFront;
var
  mView: IOTAEditView;
  mName: string;
  mLines: TArray<Integer>;
begin
  mName := '';
  mView := TAtlasEditorBuffer.TopSourceView;
  if mView <> nil then
  begin
    mName := mView.Buffer.FileName;
  end;
  if (mName <> '') and SameText(mName, FFront) then
  begin
    SeeFolds;
    mLines := FFolds.Take(mName, mView.Buffer.GetLinesInBuffer);
    if (mLines <> nil) and not mView.Buffer.Modified then
    begin
      Fold(mView, mLines);
      SeeFolds;
    end;
  end;
  FFront := mName;
  FTimer.Enabled := FFolds.Waiting;
end;

end.
