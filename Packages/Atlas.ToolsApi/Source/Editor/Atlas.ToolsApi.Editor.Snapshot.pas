/// <summary>Gemeinsamer, nur bei Bedarf neu gelesener Stand des Editorpuffers für Probleme und Inlay-Hints.</summary>
/// <remarks>
/// Gemeinsamer Stand des Editorpuffers für Probleme und Inlay-Hints:
/// Statt dass beide Zeitgeber je Takt den ganzen Puffer abfragen und den
/// ganzen Text vergleichen, liest Get nur, wenn ein Ereignis (EditorViewModified,
/// Wechsel des Editors, eigene Schreibvorgänge, Neuladen) den Stand als veraltet
/// markiert hat, Zeilenzahl oder Änderungsstatus abweichen oder das
/// Sicherheitsnetz abgelaufen ist (je Puffer 2 bis 32 s, siehe
/// TAtlasSnapshotPolicy). Version
/// steigt nur, wenn der neu gelesene Text abweicht; Verbraucher vergleichen
/// die Version statt des Textes.</remarks>
unit Atlas.ToolsApi.Editor.Snapshot;

interface

uses
  ToolsAPI,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.EditSurface;

type
  TAtlasEditorSnapshot = record
    FileName: string;
    Text: string;
    /// <summary>Steigt bei jedem neu gelesenen, abweichenden Text (über alle Dateien eindeutig).</summary>
    Version: Cardinal;
    /// <summary>Ist das der Stand AVersion der Datei AFileName?</summary>
    function Matches(const AFileName: string; AVersion: Cardinal): Boolean;
  end;

  TAtlasEditorSnapshots = class
  public
    /// <summary>Stand der Datei von AView; liest den Puffer nur, wenn er als veraltet gilt.</summary>
    class function Get(const AView: IOTAEditView): TAtlasEditorSnapshot; static;
    /// <summary>Markiert AFileName als veraltet.</summary>
    class procedure Invalidate(const AFileName: string); overload; static;
    /// <summary>Markiert alle Dateien als veraltet.</summary>
    class procedure Invalidate; overload; static;
    /// <summary>Ersetzt in ABuffer (Text AText) ab Zeichen AStart AOldLength Zeichen durch AInsert, ein
    /// Rückgängig-Schritt, und markiert die Datei als veraltet (eigener Schreibvorgang).</summary>
    class procedure ReplaceText(const ABuffer: IOTAEditBuffer; const AText: string; AStart, AOldLength: Integer;
      const AInsert: string); static;
    /// <summary>Schreibt AEdits (Zeichenversatz in AText, aufsteigend, ohne Überlappung) als einen
    /// Rückgängig-Schritt in ABuffer und markiert die Datei als veraltet. Der eine Schreibweg für eigene
    /// Änderungen am Puffer: Byte-Versatz im UTF-8-Puffer, Zeilenenden und Rückgängig-Gruppe nur hier.</summary>
    class procedure WriteEdits(const ABuffer: IOTAEditBuffer; const AText: string; const AEdits: TAtlasTextEdits);
      static;
    /// <summary>Wie WriteEdits mit ARanges (Zeichenbereiche in AText, aufsteigend, ohne Überlappung).</summary>
    class procedure WriteRanges(const ABuffer: IOTAEditBuffer; const AText: string;
      const ARanges: TArray<TLspTextRange>); static;
    /// <summary>Schreibt den Unterschied von AOld (Stand des Puffers) zu ANew zeilenweise (TAtlasLineMover.Difference)
    /// als einen Rückgängig-Schritt; False, wenn beide gleich sind.</summary>
    class function WriteDifference(const ABuffer: IOTAEditBuffer; const AOld, ANew: string): Boolean; static;
    /// <summary>Meldet den Beobachter der Editorereignisse an.</summary>
    class procedure Install; static;
    /// <summary>Meldet ab und gibt die gemerkten Stände frei.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DockForm,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.SnapshotPolicy,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Editor.TextOffsets,
  Atlas.Plugin.Editor.LineMove,
  Atlas.Plugin.Diagnostics.Guard;

type
  TEntry = record
    State: TAtlasSnapshotState;
    Text: string;
    Version: Cardinal;
  end;

  TSnapshotNotifier = class(TNotifierObject, INTAEditServicesNotifier)
  public
    procedure WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
    procedure WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
    procedure WindowActivated(const EditWindow: INTAEditWindow);
    procedure WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean);
    procedure EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
  end;

var
  // Nur im Hauptthread benutzt (Zeitgeber, Editorereignisse).
  Entries: TDictionary<string, TEntry>;
  NextVersion: Cardinal;
  NotifierIndex: Integer = -1;

function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

function EnsureEntries: TDictionary<string, TEntry>;
begin
  if Entries = nil then
  begin
    Entries := TDictionary<string, TEntry>.Create;
  end;
  Result := Entries;
end;

// Aus den Notifiern der IDE: keine Exception an die IDE.
procedure InvalidateView(const AView: IOTAEditView);
begin
  try
    if (AView <> nil) and (AView.Buffer <> nil) then
    begin
      TAtlasEditorSnapshots.Invalidate(AView.Buffer.FileName);
    end;
  except
    on E: Exception do
      TAtlasGuard.Log('Editor snapshots: ' + TAtlasGuard.ErrorText(E));
  end;
end;

{ TSnapshotNotifier }

procedure TSnapshotNotifier.WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
begin
end;

procedure TSnapshotNotifier.WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
begin
end;

procedure TSnapshotNotifier.WindowActivated(const EditWindow: INTAEditWindow);
begin
  // Unbekannt, welche Datei: alle neu prüfen.
  try
    TAtlasEditorSnapshots.Invalidate;
  except
    on E: Exception do
      TAtlasGuard.Log('Editor snapshots: ' + TAtlasGuard.ErrorText(E));
  end;
end;

procedure TSnapshotNotifier.WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer;
  var Handled: Boolean);
begin
end;

procedure TSnapshotNotifier.EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  InvalidateView(EditView);
end;

procedure TSnapshotNotifier.EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  InvalidateView(EditView);
end;

procedure TSnapshotNotifier.DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TSnapshotNotifier.DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TSnapshotNotifier.DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

{ TAtlasEditorSnapshot }

function TAtlasEditorSnapshot.Matches(const AFileName: string; AVersion: Cardinal): Boolean;
begin
  Result := (Version = AVersion) and TPathKeys.Same(FileName, AFileName);
end;

{ TAtlasEditorSnapshots }

class function TAtlasEditorSnapshots.Get(const AView: IOTAEditView): TAtlasEditorSnapshot;
var
  mBuffer: IOTAEditBuffer;
  mKey, mText: string;
  mEntry: TEntry;
  mLines: Integer;
  mModified, mChanged: Boolean;
  mStamp: UInt64;
begin
  mBuffer := AView.Buffer;
  Result.FileName := mBuffer.FileName;
  mKey := KeyOf(Result.FileName);
  if not EnsureEntries.TryGetValue(mKey, mEntry) then
  begin
    mEntry := Default(TEntry);
  end;
  mLines := mBuffer.GetLinesInBuffer;
  mModified := mBuffer.GetModified;
  mStamp := TAtlasTicks.Now;
  if TAtlasSnapshotPolicy.MustRead(mEntry.State, mLines, mModified, mStamp) then
  begin
    mText := TAtlasEditorBuffer.Text(mBuffer);
    mChanged := not mEntry.State.Known or (mText <> mEntry.Text);
    if mChanged then
    begin
      mEntry.Text := mText;
      Inc(NextVersion);
      mEntry.Version := NextVersion;
    end;
    TAtlasSnapshotPolicy.Read(mEntry.State, mLines, mModified, mStamp, mChanged);
    Entries.AddOrSetValue(mKey, mEntry);
  end;
  Result.Text := mEntry.Text;
  Result.Version := mEntry.Version;
end;

class procedure TAtlasEditorSnapshots.Invalidate(const AFileName: string);
var
  mKey: string;
  mEntry: TEntry;
begin
  if Entries = nil then
  begin
    Exit;
  end;
  mKey := KeyOf(AFileName);
  if Entries.TryGetValue(mKey, mEntry) then
  begin
    mEntry.State.Dirty := True;
    Entries[mKey] := mEntry;
  end;
end;

class procedure TAtlasEditorSnapshots.Invalidate;
var
  mKeys: TArray<string>;
  mKey: string;
  mEntry: TEntry;
begin
  if Entries = nil then
  begin
    Exit;
  end;
  mKeys := Entries.Keys.ToArray;
  for mKey in mKeys do
  begin
    mEntry := Entries[mKey];
    mEntry.State.Dirty := True;
    Entries[mKey] := mEntry;
  end;
end;

class procedure TAtlasEditorSnapshots.ReplaceText(const ABuffer: IOTAEditBuffer; const AText: string; AStart,
  AOldLength: Integer; const AInsert: string);
var
  mEdits: TAtlasTextEdits;
begin
  mEdits := nil;
  SetLength(mEdits, 1);
  mEdits[0] := TAtlasTextEdit.Create(AStart, AOldLength, AInsert);
  WriteEdits(ABuffer, AText, mEdits);
end;

class procedure TAtlasEditorSnapshots.WriteRanges(const ABuffer: IOTAEditBuffer; const AText: string;
  const ARanges: TArray<TLspTextRange>);
var
  mEdits: TAtlasTextEdits;
  mIndex: Integer;
begin
  mEdits := nil;
  SetLength(mEdits, Length(ARanges));
  for mIndex := 0 to High(ARanges) do
  begin
    mEdits[mIndex] := TAtlasTextEdit.Create(ARanges[mIndex].StartOffset,
      ARanges[mIndex].EndOffset - ARanges[mIndex].StartOffset, ARanges[mIndex].NewText);
  end;
  WriteEdits(ABuffer, AText, mEdits);
end;

class procedure TAtlasEditorSnapshots.WriteEdits(const ABuffer: IOTAEditBuffer; const AText: string;
  const AEdits: TAtlasTextEdits);
var
  mWriter: IOTAEditWriter;
  mEdit: TAtlasTextEdit;
  mUtf8: UTF8String;
begin
  // Ein Schreiber: ein Rückgängig-Schritt. Er schreibt nur vorwärts; der Text zwischen den Ersetzungen bleibt.
  mWriter := ABuffer.CreateUndoableWriter;
  for mEdit in AEdits do
  begin
    mWriter.CopyTo(TAtlasTextOffsets.BytesBefore(AText, mEdit.Start));
    if mEdit.Count > 0 then
    begin
      mWriter.DeleteTo(TAtlasTextOffsets.BytesBefore(AText, mEdit.Start + mEdit.Count));
    end;
    if mEdit.Insert <> '' then
    begin
      mUtf8 := UTF8Encode(mEdit.Insert);
      mWriter.Insert(PAnsiChar(mUtf8));
    end;
  end;
  mWriter := nil;
  // Eigener Schreibvorgang: Probleme und Inlay-Hints lesen den Puffer neu.
  Invalidate(ABuffer.FileName);
end;

class function TAtlasEditorSnapshots.WriteDifference(const ABuffer: IOTAEditBuffer; const AOld, ANew: string): Boolean;
var
  mStart, mOldLength: Integer;
  mInsert: string;
begin
  Result := TAtlasLineMover.Difference(AOld, ANew, mStart, mOldLength, mInsert);
  if Result then
  begin
    ReplaceText(ABuffer, AOld, mStart, mOldLength, mInsert);
  end;
end;

class procedure TAtlasEditorSnapshots.Install;
var
  mEditors: IOTAEditorServices;
begin
  if NotifierIndex >= 0 then
  begin
    Exit;
  end;
  if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    NotifierIndex := mEditors.AddNotifier(TSnapshotNotifier.Create);
  end;
end;

class procedure TAtlasEditorSnapshots.Uninstall;
var
  mEditors: IOTAEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if (NotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mEditors.RemoveNotifier(NotifierIndex);
  end;
  NotifierIndex := -1;
  FreeAndNil(Entries);
end;

end.
