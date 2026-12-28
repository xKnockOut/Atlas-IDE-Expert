/// <summary>Anbindung der Zeilenverfolgung der IDE: Marken folgen Bearbeitungen über IOTAEditLineTracker
/// (#1818).</summary>
/// <remarks>
/// Anbindung der Zeilenverfolgung der IDE (#1818, editor.trackLines): je
/// Puffer ein IOTAEditLineTracker mit einem Beobachter (IOTAEditLineNotifier).
/// Ein Kanal (etwa die Befunde) meldet mit Follow die Quellzeilen seiner Marken
/// zu einem Stand an; die IDE verschiebt sie bei jeder Bearbeitung, die sie
/// kennt (Tippen, Einfügen, Rückgängig, Blockoperationen), und meldet jede
/// Verschiebung mit der Kennung der Zeile (TAtlasLineTracking.Encode). Die
/// Zuordnung Quellzeile → aktuelle Zeile hält der Kern
/// (Atlas.Plugin.Editor.LineTracking); der Zeichner fragt sie mit SourceAt.
/// - Neu angemeldet wird nur, wenn der Stand des Kanals wechselt und der Text des
///   Stands dem Puffer entspricht (sonst stünden die Zeilen falsch); bis dahin gilt
///   jede Zeile als sie selbst, wie ohne Verfolgung. Dasselbe gilt nach einem
///   Fehler beim Anmelden (GiveUp): Bis zum nächsten Stand versucht es niemand neu.
/// - Zeilen anderer Kanäle und anderer Experten im selben Tracker bleiben unberührt.
/// - Drei Regeln für den Umgang mit der Zeilentabelle der IDE:
///   1. Angemeldet werden nur Zeilen, die der Puffer hat, aufsteigend und jede
///      einmal (TAtlasLineTracking.Trackable): Eine andere Zeile gibt es im
///      Editor nicht.
///   2. Beim Zeichnen ändert niemand die Tabelle: Der Editor liest sie dann
///      gerade (das Zeichnen kommt auch aus WM_PRINTCLIENT, etwa beim Hover).
///      Der Zeichner fragt nur Current und meldet über einen Zeitgeber danach an;
///      Follow lehnt den Aufruf ab, solange TAtlasLinePainting läuft (#4380).
///   3. Angefasst wird nur ein Tracker, den ein geöffneter Puffer gerade liefert
///      (EnsureBuffer, Uninstall): Ein anderer kann schon abgebaut sein.
///   Anlass war eine einzelne Zugriffsverletzung in boreditu.dll (Stapel: Zeichnen
///   → Follow → AddLine → Vergrößern der Zeilentabelle). Der Stapel spricht für
///   Regel 2; nachgestellt ist der Absturz nicht, die Ursache also nicht belegt.
/// - Eine Anmeldung gehört zum Tracker, nicht zum Dateinamen (#4379): Nach
///   „Speichern unter“ führt FollowName sie unter dem neuen Namen weiter. Der
///   Beobachter kennt nur seine Seriennummer; gehört der Name inzwischen einer
///   anderen Anmeldung, verschiebt er nichts.
/// - Schließt die IDE den Puffer, meldet der Tracker Destroyed: Die Anmeldung
///   dieses Beobachters und die Zuordnung ihrer Datei entfallen. Uninstall meldet
///   die Beobachter an den Trackern aller geöffneten Puffer ab und entfernt die
///   Zeilen von Atlas. Bleibt einer übrig, hält TAtlasUnloadSafety das Package im
///   Speicher, denn die IDE könnte ihn noch rufen.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.ToolsApi.EditorLines.Tracker;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Editor.LineTracking;

type
  TAtlasIdeLineTracker = class
  public
    /// <summary>Quellzeilen ALines des Kanals AChannel für den Puffer von AView zum Stand AStamp verfolgen.
    /// ASourceText liefert den Text des Stands; nur wenn er dem Puffer entspricht, wird neu angemeldet. Liefert die
    /// Zuordnung, eine ohne Verfolgung, wenn der Stand nicht zum Puffer passt, oder nil (kein Puffer, oder Atlas
    /// zeichnet gerade: Dann bleibt die Zeilentabelle unverändert).</summary>
    class function Follow(const AView: IOTAEditView; AChannel, AStamp: Integer; const ALines: TFunc<TArray<Integer>>;
      const ASourceText: TFunc<string>): TAtlasTrackedLines; static;
    /// <summary>Follow für die Datei AFileName im obersten Editorfenster ihres Puffers, auch wenn sie nicht vorn
    /// liegt (weiteres Editorfenster); nil, wenn sie nicht offen ist.</summary>
    class function FollowFile(const AFileName: string; AChannel, AStamp: Integer;
      const ALines: TFunc<TArray<Integer>>; const ASourceText: TFunc<string>): TAtlasTrackedLines; static;
    /// <summary>Stand AStamp des Kanals für AFileName ohne Verfolgung (jede Zeile ist sie selbst), etwa nach einem
    /// Fehler in Follow: Bis zum nächsten Stand meldet niemand neu an. Fasst die IDE nicht an.</summary>
    class procedure GiveUp(const AFileName: string; AChannel, AStamp: Integer); static;
    /// <summary>Zuordnung des Kanals für AFileName, nur wenn sie zum Stand AStamp angemeldet ist (Leser ohne Ansicht,
    /// etwa die Randspalte); sonst nil.</summary>
    class function Current(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines; static;
    /// <summary>Welche Quellzeile des Kanals steht jetzt in Zeile AEditorLine (0-basiert)? Ohne Zuordnung:
    /// AEditorLine selbst.</summary>
    class function SourceAt(ALines: TAtlasTrackedLines; AEditorLine: Integer; out ASource: Integer): Boolean; static;
    /// <summary>Beobachter an allen geöffneten Puffern abmelden, Zeilen von Atlas entfernen, Zuordnungen vergessen.
    /// Bleibt ein Beobachter angemeldet, bleibt das Package bis zum Ende der IDE im Speicher.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.UnloadSafety,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Files.Service;

type
  /// <summary>Beobachter eines Trackers; gehört zu einer Anmeldung (Seriennummer).</summary>
  TLineNotifier = class(TNotifierObject, IOTANotifier, IOTAEditLineNotifier)
  private
    FSerial: Integer;
  public
    constructor Create(ASerial: Integer);
    procedure LineChanged(OldLine, NewLine: Integer; Data: NativeInt);
    procedure Destroyed;
  end;

  // Die Tracker stehen als gezählte Referenz in den Anmeldungen: So verlangt es die Open Tools API für jedes
  // Interface der IDE. Hält die IDE sich daran, bleibt ein veralteter Tracker gültig, bis seine Anmeldung gelöscht
  // wird, und seine Adresse geht nicht an einen neuen Tracker. Eine ungezählte Referenz ließe einen neuen Tracker an
  // der Adresse eines freigegebenen als „derselbe“ erscheinen; Uninstall riefe dann RemoveNotifier mit der Nummer
  // eines fremden Beobachters. Angefasst wird ein gemerkter Tracker trotzdem nur, solange ein geöffneter Puffer ihn
  // liefert; ob die IDE einen veralteten Tracker freigibt, obwohl er noch gezählt wird, ist in der IDE nicht geprüft.
  TBufferEntry = TAtlasLineBuffer<IOTAEditLineTracker>;
  TBuffers = TAtlasLineBuffers<IOTAEditLineTracker>;

const
  /// <summary>Grund für TAtlasUnloadSafety: Ein Beobachter ist noch an einem Tracker der IDE angemeldet.</summary>
  cObserverLeftReason = 'editor line tracking';

var
  GTracking: TAtlasLineTracking;
  GBuffers: TBuffers;
  /// <summary>Follow beim Zeichnen steht einmal im Protokoll, nicht bei jeder Zeile.</summary>
  GPaintingLogged: Boolean;

function Tracking: TAtlasLineTracking;
begin
  if GTracking = nil then
  begin
    GTracking := TAtlasLineTracking.Create;
  end;
  Result := GTracking;
end;

function Buffers: TBuffers;
begin
  if GBuffers = nil then
  begin
    GBuffers := TBuffers.Create;
  end;
  Result := GBuffers;
end;

{ TLineNotifier }

constructor TLineNotifier.Create(ASerial: Integer);
begin
  inherited Create;
  FSerial := ASerial;
end;

procedure TLineNotifier.LineChanged(OldLine, NewLine: Integer; Data: NativeInt);
begin
  try
    // Die IDE zählt ab 1; eine gelöschte Zeile meldet sie mit einer Zeile unter 1. Ohne Namen gehört die Datei
    // einer anderen Anmeldung, und Changed findet nichts.
    if (GTracking <> nil) and (GBuffers <> nil) then
    begin
      GTracking.Changed(GBuffers.FileOf(FSerial), Data, NewLine - 1);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

procedure TLineNotifier.Destroyed;
var
  mFileName: string;
begin
  try
    // Nur die eigene Anmeldung: Unter demselben Dateinamen kann längst ein neuer Puffer angemeldet sein, dessen
    // Anmeldung und Zuordnung bleiben.
    if (GBuffers <> nil) and GBuffers.Forget(FSerial, mFileName) and (GTracking <> nil) then
    begin
      GTracking.Remove(mFileName);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

/// <summary>Heißt der Puffer anders als bei seiner Anmeldung („Speichern unter“), zieht sie auf den neuen Namen um,
/// und die Zuordnung des bisherigen entfällt.</summary>
procedure FollowName(const ABuffer: IOTAEditBuffer);
var
  mEntry: TBufferEntry;
  mTracker: IOTAEditLineTracker;
  mOldName: string;
begin
  mTracker := ABuffer.GetEditLineTracker;
  if (mTracker = nil) or not Buffers.TryFind(mTracker, mEntry) or
    AnsiSameText(mEntry.FileName, ABuffer.FileName) then
  begin
    Exit;
  end;
  mOldName := Buffers.Rename(mEntry.Serial, ABuffer.FileName);
  if mOldName <> '' then
  begin
    Tracking.Remove(mOldName);
  end;
  TAtlasGuard.Log(Format('Line tracking: buffer renamed, same tracker (registration %d)', [mEntry.Serial]));
end;

/// <summary>Anmeldung des Puffers, bei Bedarf mit neuem Beobachter; False, wenn die IDE keinen Tracker liefert.
/// </summary>
function EnsureBuffer(const ABuffer: IOTAEditBuffer; out AEntry: TBufferEntry): Boolean;
var
  mTracker: IOTAEditLineTracker;
begin
  AEntry := Default(TBufferEntry);
  mTracker := ABuffer.GetEditLineTracker;
  if mTracker = nil then
  begin
    Exit(False);
  end;
  // Über den Tracker, nicht über den Namen; den Namen hat FollowName nachgeführt. Trägt eine Anmeldung mit anderem
  // Tracker denselben Namen, verliert sie ihn nur (Put).
  if Buffers.TryFind(mTracker, AEntry) then
  begin
    Exit(True);
  end;
  AEntry := Default(TBufferEntry);
  AEntry.FileName := ABuffer.FileName;
  AEntry.Tracker := mTracker;
  AEntry.Serial := Buffers.NextSerial;
  AEntry.NotifierIndex := mTracker.AddNotifier(TLineNotifier.Create(AEntry.Serial));
  Buffers.Put(AEntry);
  Result := True;
end;

/// <summary>Zeilen des Kanals AChannel (bzw. aller Kanäle bei 0) aus dem Tracker entfernen.</summary>
procedure DropLines(const ATracker: IOTAEditLineTracker; AChannel: Integer);
var
  mIndex, mChannel, mLine: Integer;
begin
  for mIndex := ATracker.GetCount - 1 downto 0 do
  begin
    if TAtlasLineTracking.Decode(ATracker.GetData(mIndex), mChannel, mLine) and
      ((AChannel = 0) or (mChannel = AChannel)) then
    begin
      ATracker.Delete(mIndex);
    end;
  end;
end;

/// <summary>Tracker aller geöffneten Puffer; einer, der sich nicht lesen lässt, fehlt.</summary>
function OpenTrackers: TArray<IOTAEditLineTracker>;
var
  mBuffers: TArray<IOTAEditBuffer>;
  mTracker: IOTAEditLineTracker;
  mIndex: Integer;
begin
  Result := nil;
  mBuffers := TAtlasIdeFiles.OpenBuffers;
  SetLength(Result, Length(mBuffers));
  for mIndex := 0 to High(mBuffers) do
  begin
    try
      mTracker := mBuffers[mIndex].GetEditLineTracker;
      Result[mIndex] := mTracker;
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Problems, E);
    end;
  end;
end;

/// <summary>Zeilen von Atlas und den Beobachter der Anmeldung AEntry entfernen; False nach einem Fehler.</summary>
function Unregister(const AEntry: TBufferEntry): Boolean;
begin
  Result := False;
  try
    // Der Beobachter zuerst: Scheitert das Entfernen der Zeilen, ist er schon abgemeldet.
    AEntry.Tracker.RemoveNotifier(AEntry.NotifierIndex);
    Result := True;
    DropLines(AEntry.Tracker, 0);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

/// <summary>Meldet die Anmeldungen ABuffers an den Trackern der geöffneten Puffer ab; Ergebnis: wie viele
/// Beobachter angemeldet bleiben.</summary>
function UnregisterAll(ABuffers: TBuffers): Integer;
var
  mReachable, mLost: TArray<TBufferEntry>;
  mEntry: TBufferEntry;
begin
  ABuffers.Split(OpenTrackers, mReachable, mLost);
  Result := Length(mLost);
  for mEntry in mReachable do
  begin
    if not Unregister(mEntry) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Follow kam beim Zeichnen: einmal je Sitzung ins Protokoll.</summary>
procedure LogPainting;
begin
  if not GPaintingLogged then
  begin
    GPaintingLogged := True;
    TAtlasGuard.Log('Line tracking: registration while painting refused');
  end;
end;

{ TAtlasIdeLineTracker }

class function TAtlasIdeLineTracker.Follow(const AView: IOTAEditView; AChannel, AStamp: Integer;
  const ALines: TFunc<TArray<Integer>>; const ASourceText: TFunc<string>): TAtlasTrackedLines;
var
  mEntry: TBufferEntry;
  mLines: TArray<Integer>;
  mLine: Integer;
begin
  Result := nil;
  if (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  Result := Tracking.Current(AView.Buffer.FileName, AChannel, AStamp);
  if Result <> nil then
  begin
    Exit;
  end;
  if TAtlasLinePainting.Active then
  begin
    LogPainting;
    Exit;
  end;
  // Vor dem Vergleich: Auch wenn der Text noch nicht passt, dürfen die Meldungen dieses Puffers nicht mehr die
  // Marken unter seinem früheren Namen verschieben.
  FollowName(AView.Buffer);
  // Neuer Stand: nur anmelden, wenn seine Zeilen zum Puffer passen. Sonst bis zum nächsten Stand ohne Verfolgung
  // (jede Zeile ist sie selbst), ohne den Text bei jeder Zeile erneut zu vergleichen.
  if (ASourceText() <> TAtlasEditorSnapshots.Get(AView).Text) or not EnsureBuffer(AView.Buffer, mEntry) then
  begin
    Exit(Tracking.Untracked(AView.Buffer.FileName, AChannel, AStamp));
  end;
  DropLines(mEntry.Tracker, AChannel);
  mLines := TAtlasLineTracking.Trackable(ALines(), AView.Buffer.GetLinesInBuffer);
  for mLine in mLines do
  begin
    if TAtlasLineTracking.Encode(AChannel, mLine) <> 0 then
    begin
      mEntry.Tracker.AddLine(mLine + 1, TAtlasLineTracking.Encode(AChannel, mLine));
    end;
  end;
  Result := Tracking.Ensure(AView.Buffer.FileName, AChannel);
  Result.Reset(AStamp, mLines);
end;

class function TAtlasIdeLineTracker.FollowFile(const AFileName: string; AChannel, AStamp: Integer;
  const ALines: TFunc<TArray<Integer>>; const ASourceText: TFunc<string>): TAtlasTrackedLines;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := nil;
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if mBuffer <> nil then
  begin
    Result := Follow(mBuffer.TopView, AChannel, AStamp, ALines, ASourceText);
  end;
end;

class procedure TAtlasIdeLineTracker.GiveUp(const AFileName: string; AChannel, AStamp: Integer);
begin
  Tracking.Untracked(AFileName, AChannel, AStamp);
end;

class function TAtlasIdeLineTracker.Current(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines;
begin
  Result := nil;
  if GTracking <> nil then
  begin
    Result := GTracking.Current(AFileName, AChannel, AStamp);
  end;
end;

class function TAtlasIdeLineTracker.SourceAt(ALines: TAtlasTrackedLines; AEditorLine: Integer;
  out ASource: Integer): Boolean;
begin
  if ALines = nil then
  begin
    ASource := AEditorLine;
    Exit(True);
  end;
  Result := ALines.SourceAt(AEditorLine, ASource);
end;

class procedure TAtlasIdeLineTracker.Uninstall;
var
  mBuffers: TBuffers;
  mCount, mLeft: Integer;
begin
  // Erst aus den globalen Variablen lösen: Meldet die IDE beim Abmelden Destroyed, findet der Beobachter nichts mehr.
  mBuffers := GBuffers;
  GBuffers := nil;
  FreeAndNil(GTracking);
  if mBuffers = nil then
  begin
    Exit;
  end;
  mCount := mBuffers.Count;
  mLeft := mCount;
  try
    try
      mLeft := UnregisterAll(mBuffers);
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Problems, E);
    end;
  finally
    mBuffers.Free;
  end;
  if mCount > 0 then
  begin
    TAtlasGuard.Log(Format('Line tracking stopped: %d observers removed, %d left', [mCount - mLeft, mLeft]));
  end;
  if mLeft > 0 then
  begin
    TAtlasUnloadSafety.MarkUnsafe(HInstance, cObserverLeftReason);
  end;
end;

end.
