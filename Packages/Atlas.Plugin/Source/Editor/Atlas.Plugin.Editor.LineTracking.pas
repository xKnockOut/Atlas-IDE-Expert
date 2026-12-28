/// <summary>Marken folgen ihrer Zeile sofort: Zuordnung von Quellzeilen zu aktuellen Zeilen über die Zeilenverfolgung
/// der IDE.</summary>
/// <remarks>
/// Marken folgen ihrer Zeile sofort (#1818, editor.trackLines), ohne VCL und
/// Open Tools API. Die IDE verfolgt Zeilen eines Puffers (IOTAEditLineTracker)
/// und meldet jede Verschiebung mit dem Wert, den Atlas beim Anmelden der Zeile
/// mitgab. Dieser Wert ist die Kennung der Marke: Kanal (wer die Marke setzt,
/// etwa die Befunde) und Quellzeile (Zeile im Stand, auf den sich die Daten des
/// Kanals beziehen, z. B. der Text der letzten Serverantwort).
/// - TAtlasTrackedLines hält je Datei und Kanal die Zuordnung Quellzeile →
///   aktuelle Zeile. Reset setzt sie mit einem neuen Stand (Stamp) zurück, Moved
///   führt eine Meldung der IDE nach, ein negatives Ziel heißt „Zeile gelöscht“.
///   SourceAt beantwortet die Frage des Zeichners „welche Quellzeile steht jetzt
///   in Zeile X?“. Ohne Verschiebung seit Reset gilt die Zeile selbst.
/// - Die Umkehrung baut SourceAt erst bei Bedarf neu auf: Zeilen einfügen meldet
///   jede verfolgte Zeile darunter einzeln, das Zeichnen fragt danach.
/// - TAtlasLineTracking verwaltet die Zuordnungen aller Dateien und Kanäle.
///   Trackable wählt aus den Zeilen eines Kanals die aus, die der IDE übergeben
///   werden dürfen: nur Zeilen, die der Puffer hat, jede einmal (ein Befund bis
///   zum Dateiende endet eine Zeile hinter der letzten, und die gibt es im Editor
///   nicht).
///   Untracked setzt einen Stand ohne Verfolgung: jede Zeile ist sie selbst, und
///   bis zum nächsten Stand meldet niemand neu an.
/// - TAtlasLineBuffers führt Buch über die Anmeldungen: Tracker der IDE, Nummer
///   des Beobachters und eine fortlaufende Seriennummer je Anmeldung. Eine
///   Anmeldung gehört zu ihrem Tracker, nicht zum Dateinamen (#4379): Beim
///   Umbenennen behält der Puffer seinen Tracker, der Name zieht mit (Rename).
///   Ein Name gehört höchstens einer Anmeldung, der jüngsten; eine Anmeldung ohne
///   Namen bleibt bekannt, damit ihr Beobachter sich abmelden lässt, verschiebt
///   aber keine Marken mehr. Vergessen wird sie erst mit ihrem Ende (Forget).
/// - TAtlasLinePainting weiß, ob gerade gezeichnet wird: Dann darf niemand die
///   Zeilentabelle der IDE ändern (#4380).
/// Der Server bleibt die Quelle: Die Zuordnung überbrückt nur die Zeit, bis der
/// Kanal einen neuen Stand hat.
/// Alle Zeilen 0-basiert. Nur im Hauptthread verwenden.
/// </remarks>
unit Atlas.Plugin.Editor.LineTracking;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;

type
  /// <summary>Zuordnung Quellzeile → aktuelle Zeile für eine Datei und einen Kanal.</summary>
  TAtlasTrackedLines = class
  private
    FStamp: Integer;
    FMoved: Boolean;
    FCurrent: TDictionary<Integer, Integer>;
    FSourceAt: TDictionary<Integer, Integer>;
    FSourceAtValid: Boolean;
    /// <summary>Baut die Umkehrung aktuelle Zeile → Quellzeile neu auf; bei zwei Quellzeilen in einer Zeile gilt die
    /// kleinere.</summary>
    procedure BuildSourceAt;
  public
    /// <summary>Leere Zuordnung mit Stand 0.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Neuer Stand AStamp mit den verfolgten Quellzeilen ALines (jede steht an ihrer Zeile).</summary>
    procedure Reset(AStamp: Integer; const ALines: TArray<Integer>);
    /// <summary>Meldung der IDE: Quellzeile ASource steht jetzt in ANewLine; ANewLine &lt; 0 = gelöscht.
    /// Unbekannte Quellzeilen bleiben unbeachtet.</summary>
    procedure Moved(ASource, ANewLine: Integer);
    /// <summary>Welche Quellzeile steht jetzt in Zeile ACurrent? False, wenn dort keine verfolgte Zeile steht
    /// (weggerückt oder gelöscht). Ohne Verschiebung seit Reset: ACurrent selbst.</summary>
    function SourceAt(ACurrent: Integer; out ASource: Integer): Boolean;
    /// <summary>Aktuelle Zeile der Quellzeile ASource; False, wenn gelöscht. Unverfolgte Zeilen: unverändert.</summary>
    function CurrentOf(ASource: Integer; out ACurrent: Integer): Boolean;
    /// <summary>Bereich der Quellzeilen AStart bis AEnd auf den aktuellen Stand abbilden (Code-Aktion an einem
    /// Befund, dessen Marke mitgewandert ist). ALines = nil: unverändert. False, wenn die Startzeile gelöscht
    /// wurde; eine gelöschte Endzeile endet in der Startzeile.</summary>
    class function Remap(ALines: TAtlasTrackedLines; AStart, AEnd: Integer; out ANewStart, ANewEnd: Integer): Boolean;
      static;
    /// <summary>Verfolgte Quellzeilen.</summary>
    function Lines: TArray<Integer>;
    /// <summary>Stand, mit dem Reset zuletzt lief.</summary>
    property Stamp: Integer read FStamp;
    /// <summary>Hat sich seit Reset eine Zeile verschoben oder ist eine gelöscht worden?</summary>
    property HasMoved: Boolean read FMoved;
  end;

  /// <summary>Zuordnungen aller Dateien und Kanäle; Kennungen der IDE-Zeilen (Encode, Decode).</summary>
  TAtlasLineTracking = class
  public const
    /// <summary>Kanal der Befunde (Wellenlinie, Randmarke, Fehlertext am Zeilenende).</summary>
    cProblems = 1;
    /// <summary>Höchster Kanal.</summary>
    cMaxChannel = 31;
    /// <summary>Höchste Quellzeile, die eine Kennung tragen kann.</summary>
    cMaxLine = $3FFFFF;
  private const
    // Bits 27..30 kennzeichnen Atlas, 22..26 den Kanal, 0..21 die Zeile: auch unter Win32 positiv.
    cTag = NativeInt($50000000);
    cTagMask = NativeInt($78000000);
    // Alles über Bit 30 (Win64) muss frei sein.
    cPositive = NativeInt($7FFFFFFF);
    cChannelShift = 22;
  private
    FLines: TObjectDictionary<string, TAtlasTrackedLines>;
    /// <summary>Schlüssel aus Dateiname (ohne Groß-/Kleinschreibung) und Kanal.</summary>
    class function Key(const AFileName: string; AChannel: Integer): string; static;
  public
    /// <summary>Ohne Zuordnungen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Kennung der Quellzeile ALine im Kanal AChannel für die IDE; 0, wenn außerhalb der Grenzen.</summary>
    class function Encode(AChannel, ALine: Integer): NativeInt; static;
    /// <summary>Kanal und Quellzeile aus einer Kennung; False bei fremden Kennungen.</summary>
    class function Decode(AData: NativeInt; out AChannel, ALine: Integer): Boolean; static;
    /// <summary>Zeilen aus ALines, die ein Puffer mit ALineCount Zeilen hat und eine Kennung tragen können;
    /// aufsteigend, jede einmal.</summary>
    class function Trackable(const ALines: TArray<Integer>; ALineCount: Integer): TArray<Integer>; static;
    /// <summary>Zuordnung der Datei im Kanal; nil ohne.</summary>
    function Find(const AFileName: string; AChannel: Integer): TAtlasTrackedLines;
    /// <summary>Zuordnung der Datei im Kanal, bei Bedarf neu (Stand 0, nichts verfolgt).</summary>
    function Ensure(const AFileName: string; AChannel: Integer): TAtlasTrackedLines;
    /// <summary>Zuordnung der Datei im Kanal, nur wenn sie zum Stand AStamp gehört; sonst nil (dann ist neu
    /// anzumelden).</summary>
    function Current(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines;
    /// <summary>Stand AStamp ohne Verfolgung: jede Zeile ist sie selbst, und Current liefert bis zum nächsten
    /// Stand diese Zuordnung (niemand meldet neu an). Für Text, der nicht zum Puffer passt, und nach einem Fehler
    /// beim Anmelden.</summary>
    function Untracked(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines;
    /// <summary>Meldung der IDE für AFileName mit der Kennung AData weiterreichen; fremde Kennungen bleiben
    /// unbeachtet. ANewLine 0-basiert, negativ = gelöscht.</summary>
    procedure Changed(const AFileName: string; AData: NativeInt; ANewLine: Integer);
    /// <summary>Alle Kanäle der Datei vergessen (Puffer geschlossen).</summary>
    procedure Remove(const AFileName: string);
    /// <summary>Vergisst alle Zuordnungen.</summary>
    procedure Clear;
  end;

  /// <summary>Anmeldung eines Puffers bei der Zeilenverfolgung der IDE: Tracker (T), Nummer des Beobachters und
  /// Seriennummer der Anmeldung. FileName ist leer, wenn der Name inzwischen einer jüngeren Anmeldung gehört.</summary>
  TAtlasLineBuffer<T> = record
    FileName: string;
    Tracker: T;
    NotifierIndex: Integer;
    Serial: Integer;
  end;

  /// <summary>Anmeldungen nach Seriennummer. Ein Dateiname (ohne Groß- und Kleinschreibung) gehört höchstens einer
  /// davon.</summary>
  TAtlasLineBuffers<T> = class
  private
    FEntries: TDictionary<Integer, TAtlasLineBuffer<T>>;
    FComparer: IEqualityComparer<T>;
    FSerial: Integer;
    /// <summary>Nimmt AFileName der Anmeldung weg, die ihn bisher trägt.</summary>
    procedure TakeName(const AFileName: string);
    /// <summary>Kommt ATracker in ATrackers vor?</summary>
    function Contains(const ATrackers: TArray<T>; const ATracker: T): Boolean;
  public
    /// <summary>Ohne Anmeldungen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Seriennummer für die nächste Anmeldung (fortlaufend ab 1).</summary>
    function NextSerial: Integer;
    /// <summary>Anmeldung an ATracker, gleich unter welchem Dateinamen; False ohne.</summary>
    function TryFind(const ATracker: T; out AEntry: TAtlasLineBuffer<T>): Boolean;
    /// <summary>Anmeldung AEntry merken. Eine frühere mit demselben Dateinamen verliert den Namen und bleibt.
    /// </summary>
    procedure Put(const AEntry: TAtlasLineBuffer<T>);
    /// <summary>Der Puffer der Anmeldung ASerial heißt jetzt AFileName; eine andere mit diesem Namen verliert ihn.
    /// Liefert den bisherigen Namen, leer ohne Namen oder Anmeldung.</summary>
    function Rename(ASerial: Integer; const AFileName: string): string;
    /// <summary>Dateiname der Anmeldung ASerial; leer ohne Namen oder Anmeldung.</summary>
    function FileOf(ASerial: Integer): string;
    /// <summary>Anmeldung ASerial löschen; True, wenn es sie gab. AFileName ist ihr Name, leer ohne.</summary>
    function Forget(ASerial: Integer; out AFileName: string): Boolean;
    /// <summary>Teilt die Anmeldungen: AReachable an einem der Tracker AOpen, ALost an keinem davon.</summary>
    procedure Split(const AOpen: TArray<T>; out AReachable, ALost: TArray<TAtlasLineBuffer<T>>);
    /// <summary>Anzahl der Anmeldungen.</summary>
    function Count: Integer;
  end;

  /// <summary>Zeichnet Atlas gerade Zeilen des Editors? Der Zeichner klammert jeden Aufruf mit Started und
  /// Finished (try … finally), verschachtelte Aufrufe zählen.</summary>
  TAtlasLinePainting = class
  private class var
    FDepth: Integer;
  public
    /// <summary>Das Zeichnen einer Zeile beginnt.</summary>
    class procedure Started; static;
    /// <summary>Das Zeichnen einer Zeile ist zu Ende; ein überzähliger Aufruf bleibt ohne Wirkung.</summary>
    class procedure Finished; static;
    /// <summary>Läuft mindestens ein Aufruf?</summary>
    class function Active: Boolean; static;
  end;

implementation

{ TAtlasTrackedLines }

constructor TAtlasTrackedLines.Create;
begin
  inherited Create;
  FCurrent := TDictionary<Integer, Integer>.Create;
  FSourceAt := TDictionary<Integer, Integer>.Create;
end;

destructor TAtlasTrackedLines.Destroy;
begin
  FSourceAt.Free;
  FCurrent.Free;
  inherited Destroy;
end;

procedure TAtlasTrackedLines.BuildSourceAt;
var
  mPair: TPair<Integer, Integer>;
  mHeld: Integer;
begin
  FSourceAt.Clear;
  for mPair in FCurrent do
  begin
    if mPair.Value < 0 then
    begin
      Continue;
    end;
    // Zwei Quellzeilen in einer Zeile (Zeilen zusammengeführt): die kleinere gilt, damit das Ergebnis nicht von
    // der Reihenfolge im Wörterbuch abhängt.
    if not FSourceAt.TryGetValue(mPair.Value, mHeld) or (mPair.Key < mHeld) then
    begin
      FSourceAt.AddOrSetValue(mPair.Value, mPair.Key);
    end;
  end;
  FSourceAtValid := True;
end;

procedure TAtlasTrackedLines.Reset(AStamp: Integer; const ALines: TArray<Integer>);
var
  mLine: Integer;
begin
  FStamp := AStamp;
  FMoved := False;
  FCurrent.Clear;
  FSourceAt.Clear;
  FSourceAtValid := False;
  for mLine in ALines do
  begin
    if mLine >= 0 then
    begin
      FCurrent.AddOrSetValue(mLine, mLine);
    end;
  end;
end;

procedure TAtlasTrackedLines.Moved(ASource, ANewLine: Integer);
var
  mOld: Integer;
begin
  if not FCurrent.TryGetValue(ASource, mOld) then
  begin
    Exit;
  end;
  if ANewLine < 0 then
  begin
    ANewLine := -1;
  end;
  if mOld = ANewLine then
  begin
    Exit;
  end;
  FCurrent[ASource] := ANewLine;
  FMoved := True;
  FSourceAtValid := False;
end;

function TAtlasTrackedLines.SourceAt(ACurrent: Integer; out ASource: Integer): Boolean;
begin
  if not FMoved then
  begin
    ASource := ACurrent;
    Exit(True);
  end;
  if not FSourceAtValid then
  begin
    BuildSourceAt;
  end;
  Result := FSourceAt.TryGetValue(ACurrent, ASource);
  if not Result then
  begin
    ASource := -1;
  end;
end;

function TAtlasTrackedLines.CurrentOf(ASource: Integer; out ACurrent: Integer): Boolean;
begin
  if not FCurrent.TryGetValue(ASource, ACurrent) then
  begin
    ACurrent := ASource;
  end;
  Result := ACurrent >= 0;
end;

class function TAtlasTrackedLines.Remap(ALines: TAtlasTrackedLines; AStart, AEnd: Integer;
  out ANewStart, ANewEnd: Integer): Boolean;
begin
  ANewStart := AStart;
  ANewEnd := AEnd;
  if ALines = nil then
  begin
    Exit(True);
  end;
  Result := ALines.CurrentOf(AStart, ANewStart);
  if not Result then
  begin
    Exit;
  end;
  if not ALines.CurrentOf(AEnd, ANewEnd) or (ANewEnd < ANewStart) then
  begin
    ANewEnd := ANewStart;
  end;
end;

function TAtlasTrackedLines.Lines: TArray<Integer>;
begin
  Result := FCurrent.Keys.ToArray;
end;

{ TAtlasLineTracking }

constructor TAtlasLineTracking.Create;
begin
  inherited Create;
  FLines := TObjectDictionary<string, TAtlasTrackedLines>.Create([doOwnsValues]);
end;

destructor TAtlasLineTracking.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

class function TAtlasLineTracking.Key(const AFileName: string; AChannel: Integer): string;
begin
  Result := AnsiUpperCase(AFileName) + '|' + IntToStr(AChannel);
end;

class function TAtlasLineTracking.Encode(AChannel, ALine: Integer): NativeInt;
begin
  Result := 0;
  if (AChannel < 1) or (AChannel > cMaxChannel) or (ALine < 0) or (ALine > cMaxLine) then
  begin
    Exit;
  end;
  Result := cTag or (NativeInt(AChannel) shl cChannelShift) or NativeInt(ALine);
end;

class function TAtlasLineTracking.Decode(AData: NativeInt; out AChannel, ALine: Integer): Boolean;
begin
  AChannel := 0;
  ALine := -1;
  Result := ((AData and not cPositive) = 0) and ((AData and cTagMask) = cTag);
  if not Result then
  begin
    Exit;
  end;
  AChannel := Integer((AData shr cChannelShift) and cMaxChannel);
  ALine := Integer(AData and cMaxLine);
  Result := AChannel >= 1;
end;

class function TAtlasLineTracking.Trackable(const ALines: TArray<Integer>; ALineCount: Integer): TArray<Integer>;
var
  mSorted: TArray<Integer>;
  mLine, mCount: Integer;
begin
  Result := nil;
  mSorted := Copy(ALines);
  TArray.Sort<Integer>(mSorted);
  SetLength(Result, Length(mSorted));
  mCount := 0;
  for mLine in mSorted do
  begin
    if (mLine < 0) or (mLine >= ALineCount) or (mLine > cMaxLine) then
    begin
      Continue;
    end;
    if (mCount > 0) and (Result[mCount - 1] = mLine) then
    begin
      Continue;
    end;
    Result[mCount] := mLine;
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

function TAtlasLineTracking.Find(const AFileName: string; AChannel: Integer): TAtlasTrackedLines;
begin
  if not FLines.TryGetValue(Key(AFileName, AChannel), Result) then
  begin
    Result := nil;
  end;
end;

function TAtlasLineTracking.Ensure(const AFileName: string; AChannel: Integer): TAtlasTrackedLines;
var
  mKey: string;
begin
  mKey := Key(AFileName, AChannel);
  if not FLines.TryGetValue(mKey, Result) then
  begin
    Result := TAtlasTrackedLines.Create;
    FLines.Add(mKey, Result);
  end;
end;

function TAtlasLineTracking.Current(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines;
begin
  Result := Find(AFileName, AChannel);
  if (Result <> nil) and (Result.Stamp <> AStamp) then
  begin
    Result := nil;
  end;
end;

function TAtlasLineTracking.Untracked(const AFileName: string; AChannel, AStamp: Integer): TAtlasTrackedLines;
begin
  Result := Ensure(AFileName, AChannel);
  Result.Reset(AStamp, nil);
end;

procedure TAtlasLineTracking.Changed(const AFileName: string; AData: NativeInt; ANewLine: Integer);
var
  mChannel, mLine: Integer;
  mLines: TAtlasTrackedLines;
begin
  if not Decode(AData, mChannel, mLine) then
  begin
    Exit;
  end;
  mLines := Find(AFileName, mChannel);
  if mLines <> nil then
  begin
    mLines.Moved(mLine, ANewLine);
  end;
end;

procedure TAtlasLineTracking.Remove(const AFileName: string);
var
  mChannel: Integer;
begin
  for mChannel := 1 to cMaxChannel do
  begin
    FLines.Remove(Key(AFileName, mChannel));
  end;
end;

procedure TAtlasLineTracking.Clear;
begin
  FLines.Clear;
end;

{ TAtlasLineBuffers<T> }

constructor TAtlasLineBuffers<T>.Create;
begin
  inherited Create;
  FEntries := TDictionary<Integer, TAtlasLineBuffer<T>>.Create;
  FComparer := TEqualityComparer<T>.Default;
end;

destructor TAtlasLineBuffers<T>.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

procedure TAtlasLineBuffers<T>.TakeName(const AFileName: string);
var
  mEntry: TAtlasLineBuffer<T>;
begin
  for mEntry in FEntries.Values.ToArray do
  begin
    if AnsiSameText(mEntry.FileName, AFileName) then
    begin
      Rename(mEntry.Serial, '');
    end;
  end;
end;

function TAtlasLineBuffers<T>.Contains(const ATrackers: TArray<T>; const ATracker: T): Boolean;
var
  mTracker: T;
begin
  Result := False;
  for mTracker in ATrackers do
  begin
    if FComparer.Equals(mTracker, ATracker) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasLineBuffers<T>.NextSerial: Integer;
begin
  Inc(FSerial);
  Result := FSerial;
end;

function TAtlasLineBuffers<T>.TryFind(const ATracker: T; out AEntry: TAtlasLineBuffer<T>): Boolean;
var
  mEntry: TAtlasLineBuffer<T>;
begin
  AEntry := Default(TAtlasLineBuffer<T>);
  Result := False;
  for mEntry in FEntries.Values do
  begin
    if FComparer.Equals(mEntry.Tracker, ATracker) then
    begin
      AEntry := mEntry;
      Exit(True);
    end;
  end;
end;

procedure TAtlasLineBuffers<T>.Put(const AEntry: TAtlasLineBuffer<T>);
begin
  TakeName(AEntry.FileName);
  FEntries.AddOrSetValue(AEntry.Serial, AEntry);
end;

function TAtlasLineBuffers<T>.Rename(ASerial: Integer; const AFileName: string): string;
var
  mEntry: TAtlasLineBuffer<T>;
begin
  Result := FileOf(ASerial);
  if not FEntries.ContainsKey(ASerial) then
  begin
    Exit;
  end;
  if AFileName <> '' then
  begin
    TakeName(AFileName);
  end;
  mEntry := FEntries[ASerial];
  mEntry.FileName := AFileName;
  FEntries[ASerial] := mEntry;
end;

function TAtlasLineBuffers<T>.FileOf(ASerial: Integer): string;
var
  mEntry: TAtlasLineBuffer<T>;
begin
  Result := '';
  if FEntries.TryGetValue(ASerial, mEntry) then
  begin
    Result := mEntry.FileName;
  end;
end;

function TAtlasLineBuffers<T>.Forget(ASerial: Integer; out AFileName: string): Boolean;
begin
  AFileName := FileOf(ASerial);
  Result := FEntries.ContainsKey(ASerial);
  FEntries.Remove(ASerial);
end;

procedure TAtlasLineBuffers<T>.Split(const AOpen: TArray<T>; out AReachable, ALost: TArray<TAtlasLineBuffer<T>>);
var
  mEntry: TAtlasLineBuffer<T>;
  mReachable, mLost: Integer;
begin
  AReachable := nil;
  ALost := nil;
  SetLength(AReachable, FEntries.Count);
  SetLength(ALost, FEntries.Count);
  mReachable := 0;
  mLost := 0;
  for mEntry in FEntries.Values do
  begin
    if Contains(AOpen, mEntry.Tracker) then
    begin
      AReachable[mReachable] := mEntry;
      Inc(mReachable);
    end
    else
    begin
      ALost[mLost] := mEntry;
      Inc(mLost);
    end;
  end;
  SetLength(AReachable, mReachable);
  SetLength(ALost, mLost);
end;

function TAtlasLineBuffers<T>.Count: Integer;
begin
  Result := FEntries.Count;
end;

{ TAtlasLinePainting }

class procedure TAtlasLinePainting.Started;
begin
  Inc(FDepth);
end;

class procedure TAtlasLinePainting.Finished;
begin
  if FDepth > 0 then
  begin
    Dec(FDepth);
  end;
end;

class function TAtlasLinePainting.Active: Boolean;
begin
  Result := FDepth > 0;
end;

end.
