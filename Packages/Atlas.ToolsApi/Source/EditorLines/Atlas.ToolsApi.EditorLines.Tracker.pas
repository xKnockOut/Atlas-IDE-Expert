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
/// - Den Ablauf (Umbenennen, Regeln für die Zeilentabelle der IDE, Abmelden) hält
///   TAtlasLineFollower (Atlas.ToolsApi.EditorLines.Internals.Follower); diese Unit übersetzt
///   nur auf IOTAEditLineTracker und IOTAEditLineNotifier.
/// - Schließt die IDE den Puffer, meldet der Tracker Destroyed. Bleibt bei
///   Uninstall ein Beobachter übrig, hält TAtlasUnloadSafety das Package im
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
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.UnloadSafety,
  Atlas.ToolsApi.EditorLines.Internals.Follower,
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

  /// <summary>Tracker der IDE als Zeilentabelle des Kerns. Er hält ihn als gezählte Referenz: So verlangt es die Open
  /// Tools API für jedes Interface der IDE. Hält sie sich daran, geht die Adresse (Key) nicht an einen neuen Tracker,
  /// solange die Anmeldung besteht.</summary>
  TLineTable = class(TInterfacedObject, IAtlasLineTable)
  private
    FTracker: IOTAEditLineTracker;
    FNotifierIndex: Integer;
  public
    constructor Create(const ATracker: IOTAEditLineTracker);
    function Key: Pointer;
    function FileName: string;
    procedure AddObserver(ASerial: Integer);
    procedure RemoveObserver;
    procedure AddLine(ALine: Integer; AData: NativeInt);
    procedure DeleteLine(AIndex: Integer);
    function Count: Integer;
    function Data(AIndex: Integer): NativeInt;
  end;

const
  /// <summary>Grund für TAtlasUnloadSafety: Ein Beobachter ist noch an einem Tracker der IDE angemeldet.</summary>
  cObserverLeftReason = 'editor line tracking';

var
  GFollower: TAtlasLineFollower;

function Follower: TAtlasLineFollower;
begin
  if GFollower = nil then
  begin
    GFollower := TAtlasLineFollower.Create;
  end;
  Result := GFollower;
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
    // Die IDE zählt ab 1; eine gelöschte Zeile meldet sie mit einer Zeile unter 1.
    if GFollower <> nil then
    begin
      GFollower.Changed(FSerial, Data, NewLine - 1);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

procedure TLineNotifier.Destroyed;
begin
  try
    if GFollower <> nil then
    begin
      GFollower.Ended(FSerial);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

{ TLineTable }

constructor TLineTable.Create(const ATracker: IOTAEditLineTracker);
begin
  inherited Create;
  FTracker := ATracker;
end;

function TLineTable.Key: Pointer;
begin
  Result := Pointer(FTracker);
end;

function TLineTable.FileName: string;
var
  mBuffer: IOTAEditBuffer;
begin
  Result := '';
  mBuffer := FTracker.GetEditBuffer;
  if mBuffer <> nil then
  begin
    Result := mBuffer.FileName;
  end;
end;

procedure TLineTable.AddObserver(ASerial: Integer);
begin
  FNotifierIndex := FTracker.AddNotifier(TLineNotifier.Create(ASerial));
end;

procedure TLineTable.RemoveObserver;
begin
  FTracker.RemoveNotifier(FNotifierIndex);
end;

procedure TLineTable.AddLine(ALine: Integer; AData: NativeInt);
begin
  FTracker.AddLine(ALine, AData);
end;

procedure TLineTable.DeleteLine(AIndex: Integer);
begin
  FTracker.Delete(AIndex);
end;

function TLineTable.Count: Integer;
begin
  Result := FTracker.GetCount;
end;

function TLineTable.Data(AIndex: Integer): NativeInt;
begin
  Result := FTracker.GetData(AIndex);
end;

/// <summary>Zeilentabelle des Puffers; nil, wenn die IDE keinen Tracker liefert.</summary>
function TableOf(const ABuffer: IOTAEditBuffer): IAtlasLineTable;
var
  mTracker: IOTAEditLineTracker;
begin
  Result := nil;
  mTracker := ABuffer.GetEditLineTracker;
  if mTracker <> nil then
  begin
    Result := TLineTable.Create(mTracker);
  end;
end;

/// <summary>Zeilentabellen aller geöffneten Puffer; eine, die sich nicht lesen lässt, fehlt.</summary>
function OpenTables: TArray<IAtlasLineTable>;
var
  mBuffer: IOTAEditBuffer;
  mTable: IAtlasLineTable;
  mTables: TList<IAtlasLineTable>;
begin
  mTables := TList<IAtlasLineTable>.Create;
  try
    try
      for mBuffer in TAtlasIdeFiles.OpenBuffers do
      begin
        mTable := TableOf(mBuffer);
        if mTable <> nil then
        begin
          mTables.Add(mTable);
        end;
      end;
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.Problems, E);
    end;
    Result := mTables.ToArray;
  finally
    mTables.Free;
  end;
end;

{ TAtlasIdeLineTracker }

class function TAtlasIdeLineTracker.Follow(const AView: IOTAEditView; AChannel, AStamp: Integer;
  const ALines: TFunc<TArray<Integer>>; const ASourceText: TFunc<string>): TAtlasTrackedLines;
var
  mRequest: TAtlasFollowRequest;
begin
  Result := nil;
  if (AView = nil) or (AView.Buffer = nil) then
  begin
    Exit;
  end;
  mRequest := Default(TAtlasFollowRequest);
  mRequest.FileName := AView.Buffer.FileName;
  Result := Current(mRequest.FileName, AChannel, AStamp);
  if Result <> nil then
  begin
    Exit;
  end;
  mRequest.Channel := AChannel;
  mRequest.Stamp := AStamp;
  mRequest.LineCount := AView.Buffer.GetLinesInBuffer;
  mRequest.Matches := ASourceText() = TAtlasEditorSnapshots.Get(AView).Text;
  mRequest.Lines := ALines();
  Result := Follower.Follow(TableOf(AView.Buffer), mRequest);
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
  Follower.Tracking.Untracked(AFileName, AChannel, AStamp);
end;

class function TAtlasIdeLineTracker.Current(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines;
begin
  Result := nil;
  if GFollower <> nil then
  begin
    Result := GFollower.Tracking.Current(AFileName, AChannel, AStamp);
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
  mLeft: Integer;
begin
  if GFollower = nil then
  begin
    Exit;
  end;
  // GFollower bleibt bis zum Schluss gesetzt: Ein Tracker, den nur noch Atlas hielt, meldet beim Loslassen Destroyed.
  mLeft := GFollower.Stop(OpenTables);
  FreeAndNil(GFollower);
  TAtlasGuard.Log(Format('Line tracking stopped: %d observers left', [mLeft]));
  if mLeft > 0 then
  begin
    TAtlasUnloadSafety.MarkUnsafe(HInstance, cObserverLeftReason);
  end;
end;

end.
