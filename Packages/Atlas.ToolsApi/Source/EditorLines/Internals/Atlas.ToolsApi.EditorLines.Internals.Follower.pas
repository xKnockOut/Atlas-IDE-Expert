/// <summary>Anmeldungen bei der Zeilenverfolgung der IDE: ein Beobachter je Tracker, auch nach dem Umbenennen.
/// </summary>
/// <remarks>
/// Ablauf der Zeilenverfolgung (#1818, editor.trackLines); bindet die Open Tools API nicht ein, damit er sich ohne IDE
/// testen lässt. Die IDE hat je Puffer einen Tracker (IAtlasLineTable, umgesetzt in
/// Atlas.ToolsApi.EditorLines.Tracker); TAtlasLineFollower meldet dort die Zeilen eines Kanals und einen Beobachter an
/// und führt ihre Meldungen in TAtlasLineTracking nach.
/// - Eine Anmeldung gehört zum Tracker, nicht zum Dateinamen (#4379): Nach „Speichern unter“ behält der Puffer seinen
///   Tracker. Den neuen Namen bemerkt Follow oder schon die nächste Meldung (Changed); die Zuordnung des bisherigen
///   entfällt dann. Ein Name gehört höchstens einer Anmeldung, der jüngsten. Eine Anmeldung ohne Namen verschiebt
///   nichts, bleibt aber bekannt, damit sich ihr Beobachter abmelden lässt.
/// - Der Beobachter kennt nur seine Seriennummer. Sein Ende (Ended) löscht nur die eigene Anmeldung.
/// - Regeln für die Zeilentabelle der IDE:
///   1. Angemeldet werden nur Zeilen, die der Puffer hat, aufsteigend und jede einmal (TAtlasLineTracking.Trackable):
///      Eine andere gibt es im Editor nicht.
///   2. Solange der Zeichner der Befunde zeichnet (TAtlasLinePainting), ändert Follow die Tabelle nicht (#4380): Der
///      Editor liest sie dann gerade, auch mitten aus WM_PRINTCLIENT beim Hover.
///   3. Angefasst wird nur ein Tracker, den ein geöffneter Puffer gerade liefert: Ein anderer kann schon abgebaut
///      sein. Atlas lässt ihn nur los.
///   Anlass war eine einzelne Zugriffsverletzung in boreditu.dll (Stapel: Zeichnen → Follow → AddLine → Vergrößern der
///   Zeilentabelle). Der Stapel spricht für Regel 2; nachgestellt ist der Absturz nicht, die Ursache also nicht belegt.
/// Alle Zeilen 0-basiert außer in IAtlasLineTable.AddLine. Nur im Hauptthread verwenden.</remarks>
unit Atlas.ToolsApi.EditorLines.Internals.Follower;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Editor.LineTracking;

type
  /// <summary>Tracker der IDE für einen Puffer: seine Zeilentabelle und seine Beobachter.</summary>
  IAtlasLineTable = interface
    ['{6B0F5E0C-7C0B-4C39-9B65-3E0C1D7A4379}']
    /// <summary>Kennung des Trackers: gleich, wenn es derselbe ist.</summary>
    function Key: Pointer;
    /// <summary>Heutiger Dateiname des Puffers; leer, wenn der Tracker keinen mehr hat.</summary>
    function FileName: string;
    /// <summary>Beobachter mit der Seriennummer ASerial anmelden; höchstens einer je Tabelle.</summary>
    procedure AddObserver(ASerial: Integer);
    /// <summary>Den Beobachter abmelden, den AddObserver an dieser Tabelle angemeldet hat.</summary>
    procedure RemoveObserver;
    /// <summary>Zeile ALine (ab 1) mit der Kennung AData verfolgen.</summary>
    procedure AddLine(ALine: Integer; AData: NativeInt);
    /// <summary>Eintrag AIndex der Tabelle entfernen.</summary>
    procedure DeleteLine(AIndex: Integer);
    /// <summary>Anzahl der Einträge, auch fremder.</summary>
    function Count: Integer;
    /// <summary>Kennung des Eintrags AIndex.</summary>
    function Data(AIndex: Integer): NativeInt;
  end;

  /// <summary>Was Follow anmelden soll: Quellzeilen Lines eines Kanals zum Stand Stamp für den Puffer FileName mit
  /// LineCount Zeilen. Matches: Der Text des Stands entspricht dem Puffer.</summary>
  TAtlasFollowRequest = record
    FileName: string;
    LineCount: Integer;
    Channel: Integer;
    Stamp: Integer;
    Matches: Boolean;
    Lines: TArray<Integer>;
  end;

  /// <summary>Führt Anmeldungen und Zuordnungen aller Dateien.</summary>
  TAtlasLineFollower = class
  private type
    TEntry = record
      FileName: string;
      Table: IAtlasLineTable;
    end;
  private
    FTracking: TAtlasLineTracking;
    // Anmeldungen nach Seriennummer.
    FEntries: TDictionary<Integer, TEntry>;
    FSerial: Integer;
    // Abgelehntes Anmelden steht einmal im Protokoll, nicht bei jeder Zeile.
    FPaintingLogged: Boolean;
    /// <summary>Seriennummern aller Anmeldungen.</summary>
    function Serials: TArray<Integer>;
    /// <summary>Seriennummer der Anmeldung an ATable; 0 ohne.</summary>
    function SerialOf(const ATable: IAtlasLineTable): Integer;
    /// <summary>Seriennummer der Anmeldung mit dem Namen AFileName; 0 ohne.</summary>
    function OwnerOf(const AFileName: string): Integer;
    /// <summary>Der Anmeldung ASerial den Namen AFileName geben; wer ihn trug, verliert ihn. Die Zuordnung ihres
    /// bisherigen Namens entfällt, ebenso eine, die unter dem neuen noch steht: Sie gehört zu einem anderen Text.
    /// </summary>
    procedure GiveName(ASerial: Integer; const AFileName: string);
    /// <summary>Anmeldung an ATable, bei Bedarf mit neuem Beobachter; Ergebnis: ihre Seriennummer.</summary>
    function Register(const ATable: IAtlasLineTable): Integer;
    /// <summary>Zeilen des Kanals AChannel (bei 0: aller Kanäle) aus ATable entfernen.</summary>
    class procedure DropLines(const ATable: IAtlasLineTable; AChannel: Integer); static;
    /// <summary>Beobachter und Zeilen der Anmeldung ASerial aus der IDE entfernen und sie vergessen; nach einem
    /// Fehler beim Abmelden bleibt sie.</summary>
    procedure Unregister(ASerial: Integer);
    /// <summary>Tracker der Anmeldung ASerial loslassen, ohne ihn anzufassen. Hielt ihn nur noch Atlas, meldet er dabei
    /// sein Ende, und die Anmeldung entfällt.</summary>
    procedure LetGo(ASerial: Integer);
    /// <summary>LetGo für ASerial; scheitert es in der IDE, bleibt die Anmeldung und zählt als übrig.</summary>
    procedure Release(ASerial: Integer);
    /// <summary>Steht die Anmeldung ASerial an einem der Tracker AOpen?</summary>
    function IsOpen(ASerial: Integer; const AOpen: TArray<IAtlasLineTable>): Boolean;
  public
    /// <summary>Ohne Anmeldungen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Zeilen von ARequest an ATable anmelden. Passt der Text nicht oder fehlt der Tracker (nil), gilt der
    /// Stand ohne Verfolgung. Liefert die Zuordnung; nil, solange gezeichnet wird (dann ändert sich nichts).</summary>
    function Follow(const ATable: IAtlasLineTable; const ARequest: TAtlasFollowRequest): TAtlasTrackedLines;
    /// <summary>Meldung der IDE an den Beobachter ASerial: Die Zeile mit der Kennung AData steht jetzt in ANewLine,
    /// negativ = gelöscht.</summary>
    procedure Changed(ASerial: Integer; AData: NativeInt; ANewLine: Integer);
    /// <summary>Der Tracker des Beobachters ASerial wird abgebaut: Anmeldung und Zuordnung vergessen.</summary>
    procedure Ended(ASerial: Integer);
    /// <summary>Alle Beobachter an den Trackern AOpen (geöffnete Puffer) abmelden und die Zeilen von Atlas entfernen;
    /// andere Tracker nur loslassen. Ergebnis: wie viele Beobachter die IDE noch rufen könnte.</summary>
    function Stop(const AOpen: TArray<IAtlasLineTable>): Integer;
    /// <summary>Zuordnungen je Datei und Kanal.</summary>
    property Tracking: TAtlasLineTracking read FTracking;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasLineFollower }

constructor TAtlasLineFollower.Create;
begin
  inherited Create;
  FTracking := TAtlasLineTracking.Create;
  FEntries := TDictionary<Integer, TEntry>.Create;
end;

destructor TAtlasLineFollower.Destroy;
var
  mSerial: Integer;
begin
  // Vor dem Freigeben des Verzeichnisses: Ein Tracker, den nur noch Atlas hält, meldet beim Loslassen sein Ende.
  for mSerial in Serials do
  begin
    Release(mSerial);
  end;
  FEntries.Free;
  FTracking.Free;
  inherited Destroy;
end;

function TAtlasLineFollower.Serials: TArray<Integer>;
begin
  Result := FEntries.Keys.ToArray;
end;

function TAtlasLineFollower.SerialOf(const ATable: IAtlasLineTable): Integer;
var
  mPair: TPair<Integer, TEntry>;
begin
  Result := 0;
  for mPair in FEntries do
  begin
    if (mPair.Value.Table <> nil) and (mPair.Value.Table.Key = ATable.Key) then
    begin
      Exit(mPair.Key);
    end;
  end;
end;

function TAtlasLineFollower.OwnerOf(const AFileName: string): Integer;
var
  mPair: TPair<Integer, TEntry>;
begin
  Result := 0;
  for mPair in FEntries do
  begin
    if TPathKeys.Same(mPair.Value.FileName, AFileName) then
    begin
      Exit(mPair.Key);
    end;
  end;
end;

procedure TAtlasLineFollower.GiveName(ASerial: Integer; const AFileName: string);
var
  mEntry, mOther: TEntry;
  mOwner: Integer;
begin
  mEntry := FEntries[ASerial];
  if TPathKeys.Same(mEntry.FileName, AFileName) then
  begin
    Exit;
  end;
  mOwner := OwnerOf(AFileName);
  if mOwner <> 0 then
  begin
    mOther := FEntries[mOwner];
    mOther.FileName := '';
    FEntries[mOwner] := mOther;
  end;
  if mEntry.FileName <> '' then
  begin
    FTracking.Remove(mEntry.FileName);
    FTracking.Remove(AFileName);
    TAtlasGuard.Log(Format('Line tracking: buffer renamed, same tracker (registration %d)', [ASerial]));
  end;
  mEntry.FileName := AFileName;
  FEntries[ASerial] := mEntry;
end;

function TAtlasLineFollower.Register(const ATable: IAtlasLineTable): Integer;
var
  mEntry: TEntry;
begin
  Result := SerialOf(ATable);
  if Result <> 0 then
  begin
    Exit;
  end;
  Inc(FSerial);
  Result := FSerial;
  mEntry := Default(TEntry);
  mEntry.Table := ATable;
  ATable.AddObserver(Result);
  FEntries.Add(Result, mEntry);
end;

class procedure TAtlasLineFollower.DropLines(const ATable: IAtlasLineTable; AChannel: Integer);
var
  mIndex, mChannel, mLine: Integer;
begin
  for mIndex := ATable.Count - 1 downto 0 do
  begin
    if TAtlasLineTracking.Decode(ATable.Data(mIndex), mChannel, mLine) and
      ((AChannel = 0) or (mChannel = AChannel)) then
    begin
      ATable.DeleteLine(mIndex);
    end;
  end;
end;

procedure TAtlasLineFollower.Unregister(ASerial: Integer);
var
  mEntry: TEntry;
begin
  mEntry := FEntries[ASerial];
  try
    // Der Beobachter zuerst: Scheitert das Entfernen der Zeilen, ist er schon abgemeldet.
    mEntry.Table.RemoveObserver;
    FEntries.Remove(ASerial);
    DropLines(mEntry.Table, 0);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

procedure TAtlasLineFollower.LetGo(ASerial: Integer);
var
  mEntry: TEntry;
  mTable: IAtlasLineTable;
begin
  mEntry := FEntries[ASerial];
  mTable := mEntry.Table;
  mEntry.Table := nil;
  FEntries[ASerial] := mEntry;
  // Löst die Freigabe am Ende der Routine eine Ausnahme aus, bleiben die übrigen lokalen Werte liegen.
  mEntry.FileName := '';
  // Die letzte Referenz fällt erst mit dem Ende der Routine: Meldet der Tracker dann sein Ende, ändert Ended das
  // Verzeichnis nicht mitten im Schreiben.
end;

procedure TAtlasLineFollower.Release(ASerial: Integer);
begin
  try
    LetGo(ASerial);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

function TAtlasLineFollower.IsOpen(ASerial: Integer; const AOpen: TArray<IAtlasLineTable>): Boolean;
var
  mKey: Pointer;
  mTable: IAtlasLineTable;
begin
  Result := False;
  mKey := FEntries[ASerial].Table.Key;
  for mTable in AOpen do
  begin
    if mTable.Key = mKey then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasLineFollower.Follow(const ATable: IAtlasLineTable;
  const ARequest: TAtlasFollowRequest): TAtlasTrackedLines;
var
  mSerial, mLine: Integer;
  mLines: TArray<Integer>;
begin
  Result := nil;
  if TAtlasLinePainting.Active then
  begin
    if not FPaintingLogged then
    begin
      FPaintingLogged := True;
      TAtlasGuard.Log('Line tracking: registration while painting refused');
    end;
    Exit;
  end;
  mSerial := 0;
  if ATable <> nil then
  begin
    mSerial := SerialOf(ATable);
  end;
  // Den Namen auch dann nachführen, wenn der Text noch nicht passt.
  if mSerial <> 0 then
  begin
    GiveName(mSerial, ARequest.FileName);
  end;
  // Sonst bis zum nächsten Stand ohne Verfolgung (jede Zeile ist sie selbst).
  if (ATable = nil) or not ARequest.Matches then
  begin
    Exit(FTracking.Untracked(ARequest.FileName, ARequest.Channel, ARequest.Stamp));
  end;
  GiveName(Register(ATable), ARequest.FileName);
  DropLines(ATable, ARequest.Channel);
  mLines := TAtlasLineTracking.Trackable(ARequest.Lines, ARequest.LineCount);
  for mLine in mLines do
  begin
    // Die IDE zählt ab 1.
    ATable.AddLine(mLine + 1, TAtlasLineTracking.Encode(ARequest.Channel, mLine));
  end;
  Result := FTracking.Ensure(ARequest.FileName, ARequest.Channel);
  Result.Reset(ARequest.Stamp, mLines);
end;

procedure TAtlasLineFollower.Changed(ASerial: Integer; AData: NativeInt; ANewLine: Integer);
var
  mEntry: TEntry;
  mFileName: string;
begin
  // Ohne Namen gehört die Datei einer jüngeren Anmeldung.
  if not FEntries.TryGetValue(ASerial, mEntry) or (mEntry.Table = nil) or (mEntry.FileName = '') then
  begin
    Exit;
  end;
  // „Speichern unter“, und der Zeichner hat den neuen Namen noch nicht gemeldet.
  mFileName := mEntry.Table.FileName;
  if (mFileName <> '') and not TPathKeys.Same(mFileName, mEntry.FileName) then
  begin
    GiveName(ASerial, mFileName);
    Exit;
  end;
  FTracking.Changed(mEntry.FileName, AData, ANewLine);
end;

procedure TAtlasLineFollower.Ended(ASerial: Integer);
var
  mEntry: TEntry;
begin
  if not FEntries.TryGetValue(ASerial, mEntry) then
  begin
    Exit;
  end;
  FEntries.Remove(ASerial);
  if mEntry.FileName <> '' then
  begin
    FTracking.Remove(mEntry.FileName);
  end;
end;

function TAtlasLineFollower.Stop(const AOpen: TArray<IAtlasLineTable>): Integer;
var
  mSerial: Integer;
begin
  for mSerial in Serials do
  begin
    if IsOpen(mSerial, AOpen) then
    begin
      Unregister(mSerial);
    end;
  end;
  // Erst danach loslassen: Der Rest kann nur noch Tracker treffen, die kein offener Puffer mehr liefert.
  for mSerial in Serials do
  begin
    Release(mSerial);
  end;
  Result := FEntries.Count;
end;

end.
