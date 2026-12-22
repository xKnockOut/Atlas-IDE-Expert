/// <summary>Arbeitssitzung je Branch im Editor der IDE: offene Dateien aufnehmen und wieder öffnen.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513), der Teil mit der Open Tools API:
/// - Aufgenommen werden Quelltexte mit Reiter in der Reihenfolge der Reiter, mit Schreibmarke, oberster Zeile und
///   gefalteten Bereichen (Atlas.IDE.VersionControl.Sessions.Hosting.Folds). Als Text gezeigte Formulare und Dateien,
///   die noch nie gespeichert waren, gehören zu keiner Sitzung.
/// - Beim Wiederherstellen behalten Dateien, die schon offen sind, ihren Reiter; die übrigen kommen dahinter. Danach
///   schließt es, was nicht zur Sitzung gehört, und zeigt die aktive Datei.
/// - Falten kann die IDE nur in der sichtbaren Ansicht und erst, wenn sie deren Bereiche kennt. Deshalb faltet ein
///   Zeitgeber jede Datei, sobald sie einen Takt lang vorn steht. Hat der Benutzer sie vorher geändert, bleibt sie
///   offen: Die gemerkten Zeilen stimmen dann nicht mehr.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.Editor;

interface

uses
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Hosting.Folds;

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
    /// <summary>Dateien, die es schon auf der Platte gab: Verschwinden sie, hat der Branch-Wechsel sie
    /// entfernt.</summary>
    FSaved: TDictionary<string, Boolean>;
    /// <summary>Stand der Datei im Editor ASource.</summary>
    function StateOf(const ASource: IOTASourceEditor): TAtlasBranchSessionFile;
    /// <summary>Liest die gefalteten Bereiche der sichtbaren Ansicht.</summary>
    procedure SeeFolds;
    /// <summary>Takt: faltet die Datei, die seit dem vorigen vorn steht.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Faltet die Datei vorn, wenn sie seit einem Takt dort steht und noch wartet; hält den Zeitgeber an,
    /// wenn keine mehr wartet.</summary>
    procedure FoldFront;
  public
    /// <summary>Noch nichts aufgenommen; der Zeitgeber steht.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Offene Dateien und die aktive, ohne Projektgruppe und Branch.</summary>
    function Capture: TAtlasBranchSession;
    /// <summary>Offene Dateien und ob sie beim Wiederherstellen offen bleiben müssen: geändert, nie gespeichert,
    /// Projekt oder Projektgruppe.</summary>
    function OpenFiles: TArray<TAtlasBranchOpenFile>;
    /// <summary>Öffnet die Dateien von ASession an ihren Stellen, schließt danach AObsolete und zeigt die aktive
    /// Datei.</summary>
    procedure Open(const ASession: TAtlasBranchSession; const AObsolete: TArray<string>);
  end;

implementation

uses
  System.SysUtils,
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

/// <summary>Editor in ASources zu AFileName; nil ohne.</summary>
function FindSource(const ASources: TArray<IOTASourceEditor>; const AFileName: string): IOTASourceEditor;
var
  mSource: IOTASourceEditor;
begin
  Result := nil;
  for mSource in ASources do
  begin
    if SameText(mSource.FileName, AFileName) then
    begin
      Result := mSource;
    end;
  end;
end;

/// <summary>Quelltexte mit Reiter in allen offenen Modulen, jede Datei einmal. Nicht über das Schließen einer Datei
/// hinweg halten: Die IDE gibt die Editoren dabei frei.</summary>
function OpenSources: TArray<IOTASourceEditor>;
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
        not TAtlasIdeFiles.IsFormFile(mSource.FileName) and (FindSource(Result, mSource.FileName) = nil) then
      begin
        Result := Result + [mSource];
      end;
    end;
  end;
end;

/// <summary>Dateinamen von ASources.</summary>
function NamesOf(const ASources: TArray<IOTASourceEditor>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(ASources));
  for mIndex := 0 to High(ASources) do
  begin
    Result[mIndex] := ASources[mIndex].FileName;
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

/// <summary>Setzt Schreibmarke und oberste Zeile von AFile in der Ansicht, die sie vorn zeigt.</summary>
procedure Place(const AFile: TAtlasBranchSessionFile);
var
  mView: IOTAEditView;
  mCursor: TOTAEditPos;
begin
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or not SameText(mView.Buffer.FileName, AFile.FileName) or (AFile.Line < 1) then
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

{ TAtlasBranchSessionEditor }

constructor TAtlasBranchSessionEditor.Create;
begin
  inherited Create;
  FFolds := TAtlasBranchSessionFolds.Create;
  FSaved := TDictionary<string, Boolean>.Create;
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

function TAtlasBranchSessionEditor.Capture: TAtlasBranchSession;
var
  mSources: TArray<IOTASourceEditor>;
  mName: string;
begin
  Result := Default(TAtlasBranchSession);
  SeeFolds;
  mSources := OpenSources;
  for mName in TAtlasEditorTabs.Ordered(NamesOf(mSources)) do
  begin
    if FileExists(mName) then
    begin
      FSaved.AddOrSetValue(KeyOf(mName), True);
      Result.Files := Result.Files + [StateOf(FindSource(mSources, mName))];
    end;
  end;
  Result.ActiveFile := TAtlasEditorBuffer.TopFileName;
end;

function TAtlasBranchSessionEditor.OpenFiles: TArray<TAtlasBranchOpenFile>;
var
  mSource: IOTASourceEditor;
  mFile: TAtlasBranchOpenFile;
begin
  Result := nil;
  for mSource in OpenSources do
  begin
    mFile.FileName := mSource.FileName;
    mFile.Keep := IsModified(mSource) or TAtlasIdeFiles.IsProjectSource(mFile.FileName) or
      TAtlasIdeFiles.IsProjectFile(mFile.FileName) or
      not (FileExists(mFile.FileName) or FSaved.ContainsKey(KeyOf(mFile.FileName)));
    Result := Result + [mFile];
  end;
end;

procedure TAtlasBranchSessionEditor.Open(const ASession: TAtlasBranchSession; const AObsolete: TArray<string>);
var
  mFile: TAtlasBranchSessionFile;
  mName: string;
begin
  FFolds.ForgetExpected;
  for mFile in ASession.Files do
  begin
    if TAtlasIdeNavigation.ShowFile(mFile.FileName) then
    begin
      Place(mFile);
      FFolds.Expect(mFile.FileName, mFile.Folds);
    end;
  end;
  for mName in AObsolete do
  begin
    CloseFile(mName);
  end;
  if ASession.ActiveFile <> '' then
  begin
    TAtlasIdeNavigation.ShowFile(ASession.ActiveFile);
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
