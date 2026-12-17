/// <summary>Mitwandernde Haltepunkte in der IDE: Anker je Quelltext-Haltepunkt merken und Haltepunkte nach Änderungen
/// nachziehen.</summary>
/// <remarks>
/// Haltepunkte wandern mit dem Code (#841) im Debugger der IDE:
/// - Ein Zeitgeber (2 s) sieht die Quelltext-Haltepunkte durch. Zu jedem merkt
///   sich Atlas einen Anker (TAtlasBreakpointAnchors, derselbe wie bei den
///   Haltepunkt-Sätzen #586); Texte offener Dateien kommen aus dem Editor.
/// - Ändert sich eine Datei, entscheidet TAtlasBreakpointAnchors.IsExternal:
///   Von außen (in dieser Sitzung neu gesehen, auf der Platte geändert, also
///   neu geladen oder Branchwechsel, oder viele Zeilen auf einmal) zieht Atlas
///   die Haltepunkte nach (TAtlasIdeBreakpoints.MoveTo, mit allen
///   Eigenschaften); nicht zuordenbare bleiben stehen und kommen in die Liste
///   „Verwaiste Haltepunkte“. Sonst bearbeitet der Benutzer die Datei, die IDE
///   nimmt ihre Haltepunkte selbst mit, und Atlas merkt sich nur den neuen
///   Anker.
/// - Eine Zeile in den Meldungen nennt das Ergebnis; „Haltepunkte zurück an
///   alte Zeilen“ nimmt das letzte Nachziehen zurück.
/// - Anker liegen in %LOCALAPPDATA%\Atlas\breakpoint-anchors.json, damit auch
///   ein git pull bei geschlossener IDE nachgezogen wird. Gespeicherte Anker
///   ohne Haltepunkt in dieser Sitzung bleiben, solange ihre Datei besteht.
/// - Haltepunkt-Regeln (#864) ziehen mit jeder Verschiebung mit.
/// Ein Teil der Feature-Tabelle; Release hält den Zeitgeber an und speichert.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchors;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.Plugin.Notifications.MessageSink;

type
  /// <summary>Ergebnis eines Durchlaufs: neue Anker, Verschiebungen, Verwaiste.</summary>
  TAtlasAnchorBatch = record
    Next: TDictionary<string, TAtlasAnchoredBreakpoint>;
    Moves: TAtlasAnchorMoves;
    Orphans: TAtlasAnchorOrphans;
  end;

  TAtlasIdeBreakpointAnchors = class
  private const
    cStateFile = 'breakpoint-anchors.json';
    cTickMs = 2000;
    cSaveMs = 10000;
  private class var
    FStarted: Boolean;
    FTimer: TObject;
    FMessage: TAtlasMessageSink;
    // Anker der Haltepunkte dieser Sitzung, Schlüssel TAtlasBreakpointAnchors.Key.
    FAnchors: TDictionary<string, TAtlasAnchoredBreakpoint>;
    // Gespeicherte Anker, zu denen es in dieser Sitzung (noch) keinen Haltepunkt gab.
    FStored: TDictionary<string, TAtlasAnchoredBreakpoint>;
    FFiles: TDictionary<string, TAtlasAnchorFileSeen>;
    FUndo: TAtlasAnchorMoves;
    FOrphans: TAtlasAnchorOrphans;
    FLoaded: Boolean;
    FBusy: Boolean;
    FDirty: Boolean;
    FSavedAt: UInt64;
    /// <summary>Zeitgeber: lädt beim ersten Mal den gespeicherten Stand und sieht dann die Haltepunkte durch; nicht
    /// verschachtelt.</summary>
    class procedure Tick(Sender: TObject);
    /// <summary>Sieht alle Quelltext-Haltepunkte je Datei durch und übernimmt den neuen Stand der Anker.</summary>
    class procedure Process; static;
    /// <summary>Sieht die Haltepunkte ALines der Datei AFileName durch und sammelt Anker, Verschiebungen und Verwaiste
    /// in ABatch.</summary>
    class procedure ProcessFile(const AFileName: string; const ALines: TArray<Integer>;
      var ABatch: TAtlasAnchorBatch); static;
    /// <summary>Zieht den Haltepunkt in Zeile ALine der Datei AFileName mit dem Text AText nach oder legt seinen Anker
    /// an.</summary>
    class procedure FollowLine(const AFileName: string; ALine: Integer; const AText: IAtlasAnchorText;
      AChanged, AExternal: Boolean; var ABatch: TAtlasAnchorBatch); static;
    /// <summary>Übernimmt die bisherigen Anker der Zeilen ALines unverändert in ABatch, etwa wenn der Text
    /// fehlt.</summary>
    class procedure KeepAnchors(const AFileName: string; const ALines: TArray<Integer>;
      var ABatch: TAtlasAnchorBatch); static;
    /// <summary>Ist für die Datei etwas zu tun: Text geändert (AChanged) oder ein Haltepunkt ohne Anker?</summary>
    class function NeedsWork(const AFileName: string; const ALines: TArray<Integer>; AChanged: Boolean): Boolean;
      static;
    /// <summary>Übernimmt die neuen Anker aus ABatch, verschiebt Haltepunkte und meldet verwaiste.</summary>
    class procedure Finish(const ABatch: TAtlasAnchorBatch); static;
    /// <summary>Verschiebt die Haltepunkte nach AMoves; ARelocate legt dabei auch neue Anker an. Ergebnis: Anzahl
    /// verschobener.</summary>
    class function ApplyMoves(const AMoves: TAtlasAnchorMoves; ARelocate: Boolean): Integer; static;
    /// <summary>Setzt den Anker des Haltepunkts in AFileName von Zeile AFromLine auf AToLine um.</summary>
    class procedure Relocate(const AFileName: string; AFromLine, AToLine: Integer); static;
    /// <summary>Nimmt die neuen Verwaisten ANew auf und behält alte, deren Haltepunkt noch besteht.</summary>
    class procedure MergeOrphans(const ANew: TAtlasAnchorOrphans); static;
    /// <summary>Löscht den verwaisten Haltepunkt AOrphan (ADelete) oder übernimmt den vorgeschlagenen Ort; True, wenn
    /// er nicht mehr besteht.</summary>
    class function OrphanAction(const AOrphan: TAtlasAnchorOrphan; ADelete: Boolean): Boolean; static;
    /// <summary>Datei des gespeicherten Stands unter %LOCALAPPDATA%\Atlas.</summary>
    class function StateFile: string; static;
    /// <summary>Liest die gespeicherten Anker für noch vorhandene Dateien.</summary>
    class procedure Load; static;
    /// <summary>Schreibt alle Anker in die Datei des Stands.</summary>
    class procedure Save; static;
  public
    /// <summary>Teil starten: Zeitgeber. AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Start(const AMessage: TProc<string>); static;
    /// <summary>Hält den Zeitgeber an, speichert geänderte Anker und gibt alles frei.</summary>
    class procedure Release; static;
    /// <summary>Ist das Nachziehen gestartet?</summary>
    class function Started: Boolean; static;
    /// <summary>debug.breakpointAnchors an und Teil gestartet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl „Haltepunkte zurück an alte Zeilen“: das letzte Nachziehen zurücknehmen.</summary>
    class procedure Undo; static;
    /// <summary>Befehl „Verwaiste Haltepunkte …“: Liste mit Übernehmen und Löschen.</summary>
    class procedure ShowOrphans; static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointRules,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchorsView,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts,
  Atlas.ToolsApi.Debugger.Services,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.Text.AppData;

/// <summary>Quelltext-Haltepunkte der IDE je Datei (Schlüssel: Dateiname wie in der IDE), Zeilen ab 0.</summary>
function BreakpointsByFile: TDictionary<string, TArray<Integer>>;
var
  mServices: IOTADebuggerServices;
  mIndex: Integer;
  mBreakpoint: IOTASourceBreakpoint;
  mLines: TArray<Integer>;
begin
  Result := TDictionary<string, TArray<Integer>>.Create;
  mServices := TAtlasIdeDebugger.Services;
  if mServices = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if (mBreakpoint = nil) or (mBreakpoint.FileName = '') or (mBreakpoint.LineNumber <= 0) then
    begin
      Continue;
    end;
    if not Result.TryGetValue(mBreakpoint.FileName, mLines) then
    begin
      mLines := nil;
    end;
    Result.AddOrSetValue(mBreakpoint.FileName, mLines + [mBreakpoint.LineNumber - 1]);
  end;
end;

function DiskAge(const AFileName: string): TDateTime;
begin
  if not FileAge(AFileName, Result) then
  begin
    Result := 0;
  end;
end;

{ TAtlasIdeBreakpointAnchors }

class procedure TAtlasIdeBreakpointAnchors.Tick(Sender: TObject);
begin
  if FBusy or not Enabled then
  begin
    Exit;
  end;
  FBusy := True;
  try
    if not FLoaded then
    begin
      Load;
    end;
    Process;
    if TAtlasDebugBreakpointAnchorsSlot.Get.SaveDue(FDirty, TThread.GetTickCount64, FSavedAt, cSaveMs) then
    begin
      Save;
    end;
  finally
    FBusy := False;
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.Process;
var
  mFiles: TDictionary<string, TArray<Integer>>;
  mPair: TPair<string, TArray<Integer>>;
  mBatch: TAtlasAnchorBatch;
begin
  mBatch := Default(TAtlasAnchorBatch);
  mFiles := BreakpointsByFile;
  try
    mBatch.Next := TDictionary<string, TAtlasAnchoredBreakpoint>.Create;
    try
      for mPair in mFiles do
      begin
        ProcessFile(mPair.Key, mPair.Value, mBatch);
      end;
      Finish(mBatch);
    except
      mBatch.Next.Free;
      raise;
    end;
  finally
    mFiles.Free;
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.ProcessFile(const AFileName: string; const ALines: TArray<Integer>;
  var ABatch: TAtlasAnchorBatch);
var
  mSource: string;
  mText: IAtlasAnchorText;
  mSeen, mNow: TAtlasAnchorFileSeen;
  mKnown, mChanged, mExternal: Boolean;
  mLine: Integer;
begin
  mNow := Default(TAtlasAnchorFileSeen);
  // Unlesbar (Datei weg): Anker unverändert behalten.
  if not TAtlasIdeFiles.SourceText(AFileName, mSource) then
  begin
    KeepAnchors(AFileName, ALines, ABatch);
    Exit;
  end;
  mNow.Hash := THashBobJenkins.GetHashValue(mSource);
  mNow.Age := DiskAge(AFileName);
  mKnown := FFiles.TryGetValue(LowerCase(AFileName), mSeen);
  mChanged := TAtlasDebugBreakpointAnchorsSlot.Get.Changed(mKnown, mSeen, mNow.Hash);
  if not NeedsWork(AFileName, ALines, mChanged) then
  begin
    KeepAnchors(AFileName, ALines, ABatch);
    Exit;
  end;
  mText := TAtlasDebugBreakpointAnchorsSlot.Get.NewText(mSource);
  mNow.LineCount := mText.LineCount;
  mExternal := TAtlasDebugBreakpointAnchorsSlot.Get.IsExternal(mKnown, mKnown and (mSeen.Age <> mNow.Age),
    mSeen.LineCount,
    mNow.LineCount);
  for mLine in ALines do
  begin
    FollowLine(AFileName, mLine, mText, mChanged, mExternal, ABatch);
  end;
  FFiles.AddOrSetValue(LowerCase(AFileName), mNow);
  FDirty := True;
end;

class procedure TAtlasIdeBreakpointAnchors.FollowLine(const AFileName: string; ALine: Integer;
  const AText: IAtlasAnchorText; AChanged, AExternal: Boolean; var ABatch: TAtlasAnchorBatch);
var
  mKey: string;
  mItem: TAtlasAnchoredBreakpoint;
  mHasAnchor, mHasStored: Boolean;
  mCase: TAtlasAnchorCase;
  mResult: TAtlasAnchorResult;
  mOrphan: TAtlasAnchorOrphan;
begin
  mKey := TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, ALine);
  mHasAnchor := FAnchors.TryGetValue(mKey, mItem);
  mHasStored := not mHasAnchor and FStored.TryGetValue(mKey, mItem);
  mCase := TAtlasDebugBreakpointAnchorsSlot.Get.CaseOf(mHasAnchor, mHasStored, AChanged);
  if mCase = TAtlasAnchorCase.Added then
  begin
    // Neuer Haltepunkt: Anker merken.
    ABatch.Next.AddOrSetValue(mKey, AText.Capture(AFileName, ALine));
    Exit;
  end;
  if mCase = TAtlasAnchorCase.Unchanged then
  begin
    // Datei unverändert: Anker bleibt (auch der alte eines verwaisten Haltepunkts).
    ABatch.Next.AddOrSetValue(mKey, mItem);
    Exit;
  end;
  if mCase = TAtlasAnchorCase.Stored then
  begin
    // Gespeicherter Anker aus einer früheren Sitzung: immer nachziehen.
    FStored.Remove(mKey);
  end;
  mItem.Line := ALine;
  mResult := AText.Follow(mItem);
  case TAtlasDebugBreakpointAnchorsSlot.Get.OutcomeOf(mResult.Step, AExternal, mCase = TAtlasAnchorCase.Stored) of
    TAtlasAnchorOutcome.Recapture:
      ABatch.Next.AddOrSetValue(mKey, AText.Capture(AFileName, ALine));
    TAtlasAnchorOutcome.Move:
      begin
        ABatch.Moves := ABatch.Moves + [TAtlasAnchorMove.Create(AFileName, ALine, mResult.Line)];
        ABatch.Next.AddOrSetValue(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, mResult.Line),
          AText.Capture(AFileName, mResult.Line));
      end;
    TAtlasAnchorOutcome.Orphan:
      begin
        // Verwaist: alter Anker bleibt, damit ein späterer Stand ihn wiederfinden kann.
        mOrphan.Item := mItem;
        mOrphan.Suggestion := mResult.Line;
        ABatch.Orphans := ABatch.Orphans + [mOrphan];
        ABatch.Next.AddOrSetValue(mKey, mItem);
      end;
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.KeepAnchors(const AFileName: string; const ALines: TArray<Integer>;
  var ABatch: TAtlasAnchorBatch);
var
  mLine: Integer;
  mItem: TAtlasAnchoredBreakpoint;
begin
  for mLine in ALines do
  begin
    if FAnchors.TryGetValue(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, mLine), mItem) then
    begin
      ABatch.Next.AddOrSetValue(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, mLine), mItem);
    end;
  end;
end;

class function TAtlasIdeBreakpointAnchors.NeedsWork(const AFileName: string; const ALines: TArray<Integer>;
  AChanged: Boolean): Boolean;
var
  mLine: Integer;
begin
  Result := AChanged;
  for mLine in ALines do
  begin
    Result := Result or not FAnchors.ContainsKey(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, mLine));
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.Finish(const ABatch: TAtlasAnchorBatch);
var
  mMoved: Integer;
  mMove: TAtlasAnchorMove;
begin
  FAnchors.Free;
  FAnchors := ABatch.Next;
  if (ABatch.Moves = nil) and (ABatch.Orphans = nil) then
  begin
    Exit;
  end;
  mMoved := ApplyMoves(ABatch.Moves, False);
  if ABatch.Moves <> nil then
  begin
    FUndo := ABatch.Moves;
  end;
  MergeOrphans(ABatch.Orphans);
  for mMove in ABatch.Moves do
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsMovedLine,
      [ExtractFileName(mMove.FileName), mMove.FromLine + 1, mMove.ToLine + 1]));
  end;
  FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsSummary, [mMoved,
    Length(ABatch.Orphans)]));
end;

class function TAtlasIdeBreakpointAnchors.ApplyMoves(const AMoves: TAtlasAnchorMoves; ARelocate: Boolean): Integer;
var
  mMove: TAtlasAnchorMove;
  mBreakpoint: IOTABreakpoint;
begin
  Result := 0;
  for mMove in TAtlasDebugBreakpointAnchorsSlot.Get.Ordered(AMoves) do
  begin
    mBreakpoint := TAtlasIdeBreakpoints.Find(mMove.FileName, mMove.FromLine);
    if (mBreakpoint = nil) or (TAtlasIdeBreakpoints.MoveTo(mBreakpoint, mMove.ToLine) = nil) then
    begin
      Continue;
    end;
    Inc(Result);
    // Regeln (#864) hängen an der Zeile: mitziehen.
    TAtlasIdeBreakpointRules.Moved(mMove.FileName, mMove.FromLine, mMove.ToLine);
    if ARelocate then
    begin
      Relocate(mMove.FileName, mMove.FromLine, mMove.ToLine);
    end;
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.Relocate(const AFileName: string; AFromLine, AToLine: Integer);
var
  mSource: string;
begin
  FAnchors.Remove(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, AFromLine));
  if TAtlasIdeFiles.SourceText(AFileName, mSource) then
  begin
    FAnchors.AddOrSetValue(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AFileName, AToLine),
      TAtlasDebugBreakpointAnchorsSlot.Get.NewText(mSource).Capture(AFileName, AToLine));
  end;
  FDirty := True;
end;

class procedure TAtlasIdeBreakpointAnchors.MergeOrphans(const ANew: TAtlasAnchorOrphans);
var
  mOld: TAtlasAnchorOrphan;
begin
  for mOld in FOrphans do
  begin
    if TAtlasDebugBreakpointAnchorsSlot.Get.KeepsOrphan(mOld, ANew) and
      (TAtlasIdeBreakpoints.Find(mOld.Item.FileName, mOld.Item.Line) <> nil) then
    begin
      FOrphans := FOrphans + [mOld];
    end;
  end;
  FOrphans := FOrphans + ANew;
end;

class function TAtlasIdeBreakpointAnchors.OrphanAction(const AOrphan: TAtlasAnchorOrphan; ADelete: Boolean): Boolean;
var
  mBreakpoints: TArray<IOTABreakpoint>;
  mBreakpoint: IOTABreakpoint;
begin
  mBreakpoint := TAtlasIdeBreakpoints.Find(AOrphan.Item.FileName, AOrphan.Item.Line);
  // Schon vom Benutzer gelöscht oder verschoben: nichts mehr zu tun.
  Result := mBreakpoint = nil;
  if Result then
  begin
    Exit;
  end;
  if ADelete then
  begin
    mBreakpoints := [mBreakpoint];
    TAtlasIdeBreakpoints.RemoveAll(mBreakpoints);
    FAnchors.Remove(TAtlasDebugBreakpointAnchorsSlot.Get.Key(AOrphan.Item.FileName, AOrphan.Item.Line));
    FDirty := True;
    Exit(True);
  end;
  Result := TAtlasIdeBreakpoints.MoveTo(mBreakpoint, AOrphan.Suggestion) <> nil;
  if Result then
  begin
    TAtlasIdeBreakpointRules.Moved(AOrphan.Item.FileName, AOrphan.Item.Line, AOrphan.Suggestion);
    Relocate(AOrphan.Item.FileName, AOrphan.Item.Line, AOrphan.Suggestion);
  end;
end;

class function TAtlasIdeBreakpointAnchors.StateFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cStateFile);
end;

class procedure TAtlasIdeBreakpointAnchors.Load;
var
  mText: string;
  mItems: TAtlasAnchoredBreakpoints;
  mItem: TAtlasAnchoredBreakpoint;
begin
  FLoaded := True;
  if not (TAtlasDataFile.TryRead(StateFile, mText) and TAtlasDebugBreakpointAnchorsSlot.Get.Parse(mText, mItems)) then
  begin
    Exit;
  end;
  for mItem in mItems do
  begin
    // Anker gelöschter Dateien fallen weg.
    if TFile.Exists(mItem.FileName) then
    begin
      FStored.AddOrSetValue(TAtlasDebugBreakpointAnchorsSlot.Get.Key(mItem.FileName, mItem.Line), mItem);
    end;
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.Save;
var
  mItems: TAtlasAnchoredBreakpoints;
begin
  FDirty := False;
  FSavedAt := TThread.GetTickCount64;
  mItems := FAnchors.Values.ToArray + FStored.Values.ToArray;
  try
    ForceDirectories(ExtractFileDir(StateFile));
    TAtlasDataFile.Write(StateFile, TAtlasDebugBreakpointAnchorsSlot.Get.ToJson(mItems));
  except
    // Ohne Datei geht nur das Nachziehen nach einem Neustart verloren.
    on E: Exception do
      FMessage.Say(E.Message);
  end;
end;

class procedure TAtlasIdeBreakpointAnchors.Start(const AMessage: TProc<string>);
var
  mTimer: TTimer;
begin
  FMessage := TAtlasMessageSink.Create(AMessage);
  FAnchors := TDictionary<string, TAtlasAnchoredBreakpoint>.Create;
  FStored := TDictionary<string, TAtlasAnchoredBreakpoint>.Create;
  FFiles := TDictionary<string, TAtlasAnchorFileSeen>.Create;
  FLoaded := False;
  FStarted := True;
  mTimer := TTimer.Create(nil);
  mTimer.Interval := cTickMs;
  mTimer.OnTimer := Tick;
  FTimer := mTimer;
end;

class procedure TAtlasIdeBreakpointAnchors.Release;
begin
  FreeAndNil(FTimer);
  if FStarted and FDirty then
  begin
    Save;
  end;
  FStarted := False;
  FreeAndNil(FAnchors);
  FreeAndNil(FStored);
  FreeAndNil(FFiles);
  FUndo := nil;
  FOrphans := nil;
  FMessage.Clear;
  FBusy := False;
  FDirty := False;
end;

class function TAtlasIdeBreakpointAnchors.Started: Boolean;
begin
  Result := FStarted;
end;

class function TAtlasIdeBreakpointAnchors.Enabled: Boolean;
begin
  Result := Started and TAtlasSettings.Current.Enabled and TAtlasSettings.Current.DebugBreakpointAnchors;
end;

class procedure TAtlasIdeBreakpointAnchors.Undo;
var
  mMoved: Integer;
begin
  if FUndo = nil then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsNothingToUndo));
    Exit;
  end;
  mMoved := ApplyMoves(TAtlasDebugBreakpointAnchorsSlot.Get.Reversed(FUndo), True);
  FUndo := nil;
  FMessage.Say(TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsUndone, [mMoved]));
end;

class procedure TAtlasIdeBreakpointAnchors.ShowOrphans;
var
  mOrphans: TAtlasAnchorOrphans;
  mOrphan: TAtlasAnchorOrphan;
begin
  mOrphans := nil;
  for mOrphan in FOrphans do
  begin
    if TAtlasIdeBreakpoints.Find(mOrphan.Item.FileName, mOrphan.Item.Line) <> nil then
    begin
      mOrphans := mOrphans + [mOrphan];
    end;
  end;
  FOrphans := mOrphans;
  if FOrphans = nil then
  begin
    FMessage.Say(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsNoOrphans));
    Exit;
  end;
  FOrphans := TAtlasBreakpointOrphanDialog.Execute(FOrphans, OrphanAction);
end;

end.
