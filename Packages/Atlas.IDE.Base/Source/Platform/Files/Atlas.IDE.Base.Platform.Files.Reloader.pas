/// <summary>Extern geänderte Dateien ohne Rückfrage neu laden, sofern sie keine ungespeicherten Änderungen
/// haben.</summary>
/// <remarks>
/// Extern geänderte Dateien ohne Rückfrage neu laden (#536).
/// Ein Timer (500 ms, läuft auch, wenn die IDE im Hintergrund ist) meldet die
/// offenen Quelltexte an TAtlasExternalChanges. Ist ein Vorgang fertig, lädt
/// Atlas Dateien ohne ungespeicherte Änderungen über IOTAModule.Refresh neu,
/// bevor die IDE beim Zurückwechseln selbst vergleicht; Cursor und sichtbarer
/// Bereich bleiben. Puffer mit eigenen Änderungen fasst Atlas nie an: Für sie
/// bleibt die Rückfrage der IDE (mit „Alle Ja/Alle Nein“; sie lässt sich nicht
/// unterdrücken); den Unterschied Editor/Platte schreibt Atlas vorher ins
/// Meldungsfenster. Gelöschte Dateien meldet Atlas nur. Hat sich nur der Zeitstempel geändert
/// (z. B. eigenes Speichern), bleibt der Puffer unberührt.
/// Ergebnis im Meldungsfenster, Gruppe „Atlas“.
/// Benachrichtigungszentrale (#601, Quelle reload): Jedes Ergebnis ist auch ein
/// Eintrag („Dateien neu geladen: 3“, „Eigene Änderungen behalten: X“ mit
/// „Vergleichen“, „Datei gelöscht: X“). Die Zeilen im Meldungsfenster samt
/// Unterschied erscheinen nur bei „einblenden“; „Vergleichen“ schreibt den
/// Unterschied auf Abruf dorthin und zeigt das Fenster.
/// Die Platte liest TAtlasTextFile wie beim Speichern (Kodierung mit der
/// Vorgabe aus atlas.json, Lesen teilt Löschen): Ein gleichzeitiges
/// atomares Ersetzen scheitert nicht an diesem Vergleich.
/// Das Protokoll bekommt keine Zeile über seine eigene Datei (AReportFile): Sonst meldet sich ein im Editor
/// offenes Diagnoseprotokoll mit jeder Zeile erneut als extern geändert.</remarks>
unit Atlas.IDE.Base.Platform.Files.Reloader;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Files.ExternalChanges,
  Atlas.Plugin.Notifications.Contract;

type
  TAtlasFileReloader = class
  private
    FTimer: TTimer;
    FChanges: TAtlasExternalChanges;
    FBusy: Boolean;
    FReport: TProc<string>;
    FReportFile: string;
    FOnSaved: TProc<string>;
    /// <summary>Takt des Zeitgebers: meldet die offenen Quelltexte und arbeitet fertige Entscheidungen ab.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Offene Quelltexte der IDE zum Beobachten.</summary>
    class function OpenFiles: TArray<TAtlasObservedFile>; static;
    /// <summary>Setzt die Entscheidungen ADecisions um: neu laden, melden und benachrichtigen.</summary>
    procedure Process(const ADecisions: TArray<TAtlasReloadDecision>);
    /// <summary>Lädt AFileName über das Modul der IDE neu; True, wenn es geklappt hat.</summary>
    function Reload(const AFileName: string): Boolean;
    /// <summary>Unterschied Editor/Platte von AFileName ins Meldungsfenster; AShow zeigt das Fenster.</summary>
    class procedure ShowDiff(const AFileName: string; AShow: Boolean); static;
    /// <summary>Aktion „Vergleichen“ für AFileName (eigene Variable je Datei für die anonyme Methode).</summary>
    class function CompareAction(const AFileName: string): TAtlasNotificationAction; static;
    /// <summary>Quelltext-Editor des Moduls AModule oder nil.</summary>
    class function SourceEditorOf(const AModule: IOTAModule): IOTASourceEditor; static;
    /// <summary>Offenes Modul zu AFileName oder nil.</summary>
    class function FindModule(const AFileName: string): IOTAModule; static;
    /// <summary>Zeitstempel der Datei AFileName auf der Platte; False, wenn er sich nicht lesen lässt.</summary>
    class function DiskStamp(const AFileName: string; out AStamp: Int64): Boolean; static;
    /// <summary>True, wenn der Puffer von AEditor denselben Text hat wie AFileName auf der Platte.</summary>
    class function SameAsDisk(const AEditor: IOTASourceEditor; const AFileName: string): Boolean; static;
  public
    /// <summary>AReport erhält je Vorgang eine Zeile fürs Protokoll (was neu geladen bzw. behalten wurde), nie für
    /// AReportFile, die Datei, in die AReport schreibt.</summary>
    constructor Create(const AReport: TProc<string>; const AReportFile: string);
    destructor Destroy; override;
    /// <summary>Datei wurde gespeichert (neuer Zeitstempel, Inhalt wie im Puffer), z. B. für #548.</summary>
    property OnSaved: TProc<string> read FOnSaved write FOnSaved;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Winapi.Windows,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Files.TextDiff,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.Plugin.Notifications.Strings,
  Atlas.IDE.Base.Platform.Files.Texts;

/// <summary>Text der Datei auf der Platte in ihrer Kodierung; False, wenn sie fehlt, gesperrt oder nicht lesbar
/// ist.</summary>
function TryDiskText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  try
    AText := TAtlasTextFile.Load(AFileName, TAtlasEncodingDefault.CodePageFor(AFileName)).Text;
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

function NowMs: Int64;
begin
  Result := GetTickCount64;
end;

{ TAtlasFileReloader }

constructor TAtlasFileReloader.Create(const AReport: TProc<string>; const AReportFile: string);
const
  cTickMs = 500;
begin
  inherited Create;
  FReport := AReport;
  FReportFile := AReportFile;
  FChanges := TAtlasExternalChanges.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasFileReloader.Destroy;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
    FTimer.Free;
  end;
  FChanges.Free;
  inherited;
end;

procedure TAtlasFileReloader.Tick(Sender: TObject);
begin
  // Beobachtet wird immer (Speichern erkennen, #548); neu geladen nur mit der Einstellung.
  if FBusy then
  begin
    Exit;
  end;
  FBusy := True;
  try
    try
      FChanges.Observe(OpenFiles, NowMs);
      if FChanges.Due(NowMs) then
      begin
        Process(FChanges.TakeBatch);
      end;
    except
      // Keine Exception an die IDE (#493); im nächsten Takt neu versuchen.
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Reloader, E);
    end;
  finally
    FBusy := False;
  end;
end;

class function TAtlasFileReloader.OpenFiles: TArray<TAtlasObservedFile>;
var
  mServices: IOTAModuleServices;
  mIndex: Integer;
  mModule: IOTAModule;
  mEditor: IOTASourceEditor;
  mStamp: Int64;
  mExists: Boolean;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mIndex];
    // Nur Quelltexte im Editor; Projekte und Gruppen verwaltet die IDE selbst.
    mEditor := SourceEditorOf(mModule);
    if mEditor = nil then
    begin
      Continue;
    end;
    mExists := DiskStamp(mEditor.FileName, mStamp);
    Result := Result + [TAtlasObservedFile.Create(mEditor.FileName, mExists, mStamp, mEditor.Modified)];
  end;
end;

class procedure TAtlasFileReloader.ShowDiff(const AFileName: string; AShow: Boolean);
const
  cMaxDiffLines = 40;
var
  mModule: IOTAModule;
  mEditor: IOTASourceEditor;
  mBuffer: IOTAEditBuffer;
  mDisk: string;
  mLines: TArray<string>;
  mIndex: Integer;
  mMessages: IOTAMessageServices;
begin
  // Die Rückfrage der IDE lässt sich nicht unterdrücken (sie hat „Alle Ja/Alle Nein“); der
  // Unterschied steht im Meldungsfenster, damit man nachsehen kann.
  mModule := FindModule(AFileName);
  mEditor := nil;
  if mModule <> nil then
  begin
    mEditor := SourceEditorOf(mModule);
  end;
  if not Supports(mEditor, IOTAEditBuffer, mBuffer) then
  begin
    Exit;
  end;
  if not TryDiskText(AFileName, mDisk) then
  begin
    Exit;
  end;
  mLines := TAtlasTextDiff.Lines(TAtlasEditorBuffer.Text(mBuffer), mDisk);
  if Length(mLines) = 0 then
  begin
    Exit;
  end;
  TAtlasIdeMessages.Add(TAtlasFilesStrings.Fmt(TAtlasFilesTextId.ReloadDiffTitle,
    [ExtractFileName(AFileName)]));
  for mIndex := 0 to High(mLines) do
  begin
    if mIndex < cMaxDiffLines then
    begin
      TAtlasIdeMessages.Add('    ' + mLines[mIndex]);
    end;
  end;
  if Length(mLines) > cMaxDiffLines then
  begin
    TAtlasIdeMessages.Add('    …');
  end;
  if AShow and Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    mMessages.ShowMessageView(mMessages.GetGroup('Atlas'));
  end;
end;

class function TAtlasFileReloader.CompareAction(const AFileName: string): TAtlasNotificationAction;
begin
  Result := TAtlasNotificationCenter.Action(
    TAtlasNotificationsStrings.Text(TAtlasNotificationsTextId.NotificationsCompare),
    procedure
    begin
      ShowDiff(AFileName, True);
    end);
end;

class function TAtlasFileReloader.SourceEditorOf(const AModule: IOTAModule): IOTASourceEditor;
var
  mIndex: Integer;
  mEditor: IOTAEditor;
  mFirst: IOTASourceEditor;
begin
  Result := nil;
  mFirst := nil;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    mEditor := AModule.ModuleFileEditors[mIndex];
    if Supports(mEditor, IOTASourceEditor, Result) then
    begin
      if SameText(mEditor.FileName, AModule.FileName) then
      begin
        Exit;
      end;
      if mFirst = nil then
      begin
        mFirst := Result;
      end;
    end;
    Result := nil;
  end;
  // Projekte (.dproj): ihr Quelltext ist die .dpr bzw. .dpk.
  if Supports(AModule, IOTAProject) then
  begin
    Result := mFirst;
  end;
end;

class function TAtlasFileReloader.FindModule(const AFileName: string): IOTAModule;
var
  mServices: IOTAModuleServices;
  mIndex: Integer;
  mEditor: IOTASourceEditor;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  // Über den Quelltexteditor: Die .dpr gehört zum Projektmodul (.dproj).
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mEditor := SourceEditorOf(mServices.Modules[mIndex]);
    if (mEditor <> nil) and SameText(mEditor.FileName, AFileName) then
    begin
      Exit(mServices.Modules[mIndex]);
    end;
  end;
end;

type
  /// <summary>Stand einer Editoransicht vor dem Neuladen.</summary>
  TViewState = record
    Cursor: TOTAEditPos;
    TopRow: Integer;
    LeftColumn: Integer;
  end;

function SaveViews(const AEditor: IOTASourceEditor): TArray<TViewState>;
var
  mView: IOTAEditView;
  mIndex: Integer;
begin
  SetLength(Result, AEditor.EditViewCount);
  for mIndex := 0 to High(Result) do
  begin
    mView := AEditor.EditViews[mIndex];
    Result[mIndex].Cursor := mView.CursorPos;
    Result[mIndex].TopRow := mView.TopRow;
    Result[mIndex].LeftColumn := mView.LeftColumn;
  end;
end;

procedure RestoreViews(const AEditor: IOTASourceEditor; const AStates: TArray<TViewState>);
var
  mView: IOTAEditView;
  mIndex: Integer;
begin
  if AEditor = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to Min(AEditor.EditViewCount - 1, High(AStates)) do
  begin
    mView := AEditor.EditViews[mIndex];
    mView.SetTopLeft(AStates[mIndex].TopRow, AStates[mIndex].LeftColumn);
    mView.CursorPos := AStates[mIndex].Cursor;
    mView.Paint;
  end;
end;

function TAtlasFileReloader.Reload(const AFileName: string): Boolean;
var
  mModule: IOTAModule;
  mEditor: IOTASourceEditor;
  mStates: TArray<TViewState>;
begin
  Result := False;
  mModule := FindModule(AFileName);
  if mModule = nil then
  begin
    Exit;
  end;
  mEditor := SourceEditorOf(mModule);
  if (mEditor = nil) or mEditor.Modified then
  begin
    Exit;
  end;
  // Nur der Zeitstempel (eigenes Speichern, Touch): nichts neu laden, Rückgängig bleibt.
  if SameAsDisk(mEditor, AFileName) then
  begin
    if Assigned(FOnSaved) then
    begin
      FOnSaved(AFileName);
    end;
    Exit;
  end;
  if not TAtlasSettings.Current.ReloadExternal then
  begin
    Exit;
  end;
  mStates := SaveViews(mEditor);
  mModule.Refresh(True);
  // Neu geladen ohne Editorereignis: gemeinsamen Pufferstand verwerfen.
  TAtlasEditorSnapshots.Invalidate(AFileName);
  RestoreViews(SourceEditorOf(mModule), mStates);
  Result := True;
end;

class function TAtlasFileReloader.DiskStamp(const AFileName: string; out AStamp: Int64): Boolean;
const
  // FILETIME: oberes Doppelwort
  cHighShift = 32;
var
  mData: TWin32FileAttributeData;
begin
  AStamp := 0;
  Result := GetFileAttributesEx(PChar(AFileName), GetFileExInfoStandard, @mData);
  if Result then
  begin
    AStamp := Int64(mData.ftLastWriteTime.dwHighDateTime) shl cHighShift or mData.ftLastWriteTime.dwLowDateTime;
  end;
end;

class function TAtlasFileReloader.SameAsDisk(const AEditor: IOTASourceEditor; const AFileName: string): Boolean;
var
  mBuffer: IOTAEditBuffer;
  mCurrent, mDisk: string;
begin
  Result := False;
  if not Supports(AEditor, IOTAEditBuffer, mBuffer) then
  begin
    Exit;
  end;
  mCurrent := TAtlasEditorBuffer.Text(mBuffer).Replace(#13, '');
  if not TryDiskText(AFileName, mDisk) then
  begin
    Exit;
  end;
  Result := mCurrent = mDisk.Replace(#13, '');
end;

/// <summary>Eigene Änderungen behalten: Hinweis mit „Vergleichen“, bei „einblenden“ der Unterschied (#536).</summary>
procedure NotifyKept(const ACenter: IAtlasNotificationCenter; const AFileName: string);
var
  mName: string;
begin
  mName := ExtractFileName(AFileName);
  if ACenter.Notify(TAtlasNotificationSources.cReload, TAtlasNotificationSeverity.Warning,
    TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsReloadKept, [mName]),
    TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsReloadKeptText, [mName]),
    [TAtlasFileReloader.CompareAction(AFileName)]) = TAtlasNotificationMode.Show then
  begin
    TAtlasIdeMessages.Add(TAtlasFilesStrings.Fmt(TAtlasFilesTextId.ReloadKeptModified, [mName]));
    TAtlasFileReloader.ShowDiff(AFileName, False);
  end;
end;

procedure NotifyDeleted(const ACenter: IAtlasNotificationCenter; const AFileName: string);
var
  mName: string;
begin
  mName := ExtractFileName(AFileName);
  if ACenter.Notify(TAtlasNotificationSources.cReload, TAtlasNotificationSeverity.Warning,
    TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsReloadDeleted, [mName]), AFileName) =
    TAtlasNotificationMode.Show then
  begin
    TAtlasIdeMessages.Add(TAtlasFilesStrings.Fmt(TAtlasFilesTextId.ReloadDeleted, [mName]));
  end;
end;

/// <summary>Ein Hinweis für alle neu geladenen Dateien; bei „einblenden“ auch im Meldungsfenster.</summary>
procedure NotifyReloaded(const ACenter: IAtlasNotificationCenter; const AReloaded: TArray<string>);
var
  mName, mNames: string;
  mShort: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mShort, Length(AReloaded));
  for mIndex := 0 to High(AReloaded) do
  begin
    mShort[mIndex] := ExtractFileName(AReloaded[mIndex]);
  end;
  mNames := string.Join(', ', mShort);
  if ACenter.Notify(TAtlasNotificationSources.cReload, TAtlasNotificationSeverity.Info,
    TAtlasNotificationsStrings.Fmt(TAtlasNotificationsTextId.NotificationsReloaded, [Length(AReloaded)]), mNames) =
    TAtlasNotificationMode.Show then
  begin
    TAtlasIdeMessages.Add(TAtlasFilesStrings.Fmt(TAtlasFilesTextId.ReloadDone, [Length(AReloaded)]));
    for mName in AReloaded do
    begin
      TAtlasIdeMessages.Add('    ' + mName);
    end;
  end;
end;

procedure TAtlasFileReloader.Process(const ADecisions: TArray<TAtlasReloadDecision>);
const
  // Tätigkeit und Protokollzeile.
  cActivity = 'Dateien neu laden';
  cChanged = 'Extern geändert: %s (%s)';
var
  mDecision: TAtlasReloadDecision;
  mReloaded: TArray<string>;
  mActivity: IInterface;
  mCenter: IAtlasNotificationCenter;
  mActive: Boolean;
begin
  mActivity := TAtlasActivity.Scope(cActivity);
  mCenter := TAtlasNotificationCenter.Default;
  mReloaded := nil;
  mActive := TAtlasSettings.Current.ReloadExternal;
  if Assigned(FReport) and mActive then
  begin
    for mDecision in TAtlasExternalChanges.Reportable(ADecisions, FReportFile) do
    begin
      FReport(Format(cChanged, [mDecision.FileName, TAtlasExternalChanges.ActionText(mDecision.Action)]));
    end;
  end;
  for mDecision in ADecisions do
  begin
    if mDecision.Action = TAtlasReloadAction.Reload then
    begin
      if Reload(mDecision.FileName) then
      begin
        mReloaded := mReloaded + [mDecision.FileName];
      end;
    end
    else if mActive and (mDecision.Action = TAtlasReloadAction.KeepModified) then
    begin
      NotifyKept(mCenter, mDecision.FileName);
    end
    else if mActive and (mDecision.Action = TAtlasReloadAction.Deleted) then
    begin
      NotifyDeleted(mCenter, mDecision.FileName);
    end;
  end;
  if Length(mReloaded) > 0 then
  begin
    NotifyReloaded(mCenter, mReloaded);
  end;
end;

end.