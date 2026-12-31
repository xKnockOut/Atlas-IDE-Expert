/// <summary>Liest die Units der Testprojekte im Hintergrund, in Portionen und nur, solange jemand fragt.</summary>
/// <remarks>
/// Lesen für die Testliste (#2644): Beim ersten Mal kosten alle Units der Testprojekte spürbar Zeit, darum liest sie
/// ein Auftrag im Hintergrund, bevor der gemeinsame Stand (Testing.Internals.UnitScans) alle Tests nennt.
/// - Wer alle Tests braucht, fragt Ready im Takt. Jede Frage startet höchstens eine Portion von cPortionMs; fragt
///   niemand mehr, endet das Lesen nach ihr. Mehr braucht ein Abbruch nicht.
/// - Der Hintergrund liest nur den Stand auf der Platte. Dateien mit ungespeichertem Text liest danach der Hauptthread
///   aus dem Editor.
/// - Wurde währenddessen eine Unit gespeichert oder alles neu eingelesen, zählt die Portion nicht.
/// - Ein Durchgang prüft jede Datei einmal (Änderungszeit, dann erst der Text) und gilt cFreshMs lang.
/// Ohne IDE: Auftrag, Platte und Uhr kommen über TAtlasTestReadingHooks. Außer der Portion alles im Hauptthread.
/// </remarks>
unit Atlas.IDE.Tests.Testing.Internals.UnitReading;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  /// <summary>Startet AWork im Hintergrund und danach ADone im Hauptthread; False, wenn nichts gestartet wurde.
  /// </summary>
  TAtlasTestBackground = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was das Lesen von außen braucht.</summary>
  TAtlasTestReadingHooks = record
    Background: TAtlasTestBackground;
    /// <summary>Zeilen einer Datei von der Platte, nie aus dem Editor (läuft im Hintergrund).</summary>
    DiskLines: TTextReadLines;
    /// <summary>Änderungszeit einer Datei; 0 ohne Datei (läuft im Hintergrund).</summary>
    AgeOf: TAtlasTestAgeOf;
    /// <summary>Soll die laufende Portion enden (läuft im Hintergrund)?</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Laufende Uhr in Millisekunden (auch im Hintergrund).</summary>
    Ticks: TFunc<UInt64>;
  end;

  /// <summary>Lesen der Units im Hintergrund.</summary>
  TAtlasTestUnitReading = class
  public const
    /// <summary>So lange liest eine Portion höchstens (eine angefangene Datei liest sie zu Ende), Millisekunden.
    /// </summary>
    cPortionMs = 1000;
    /// <summary>So lange gilt ein Durchgang ohne neue Prüfung, Millisekunden.</summary>
    cFreshMs = 2000;
  private
    FScans: IAtlasTestUnitScans;
    FHooks: TAtlasTestReadingHooks;
    /// <summary>In diesem Durchgang geprüfte Dateien (Schlüssel klein).</summary>
    FChecked: TDictionary<string, Boolean>;
    /// <summary>Letzte Frage bzw. letztes Ende einer Portion; danach zählt cFreshMs.</summary>
    FAskedAt: UInt64;
    /// <summary>Seit wann der Durchgang fertig ist; 0, solange er läuft.</summary>
    FDoneAt: UInt64;
    FRunning: Boolean;
    /// <summary>Durchgang neu beginnen, wenn der alte zu lange her ist.</summary>
    procedure Renew;
    /// <summary>Noch zu prüfende Dateien aus AFiles: ohne ungespeicherte und ohne geprüfte mit gemerktem Stand.
    /// </summary>
    function DueOf(const AFiles: TArray<string>): TArray<string>;
    /// <summary>Eine Portion für ADue im Hintergrund starten; False, wenn sie nicht startet.</summary>
    function Start(const ADue: TArray<string>): Boolean;
  public
    /// <summary>AScans: gemeinsamer Stand, der die gelesenen Units übernimmt.</summary>
    constructor Create(const AScans: IAtlasTestUnitScans; const AHooks: TAtlasTestReadingHooks);
    destructor Destroy; override;
    /// <summary>Sind alle AFiles geprüft und gemerkt? Sonst startet die nächste Portion; dann nach kurzer Zeit wieder
    /// fragen. Lässt sich im Hintergrund nichts starten, gilt True: Der Aufrufer liest dann selbst.</summary>
    function Ready(const AFiles: TArray<string>): Boolean;
    /// <summary>Liest gerade eine Portion?</summary>
    property Running: Boolean read FRunning;
  end;

implementation

uses
  Atlas.Text.PathKeys;

type
  /// <summary>Eine Datei der Portion.</summary>
  TPortionFile = record
    FileName: string;
    /// <summary>Gibt es einen gemerkten Stand? Known ist dann seine Änderungszeit.</summary>
    HasKnown: Boolean;
    Known: TDateTime;
    /// <summary>Neu gelesen? Sonst gilt der gemerkte Stand weiter.</summary>
    IsRead: Boolean;
    Scan: TAtlasTestUnitScan;
  end;

  /// <summary>Eine Portion: der Hintergrund liest, danach übernimmt der Hauptthread.</summary>
  IPortion = interface
    ['{B0C9E1D4-57F6-4B0A-9C2E-64D1A8F3E705}']
    /// <summary>Im Hintergrund: Dateien der Reihe nach prüfen, bis die Zeit um ist.</summary>
    procedure Read;
    /// <summary>Danach im Hauptthread: Gelesenes merken und die geprüften Dateien in AChecked eintragen; nichts, wenn
    /// der gemeinsame Stand inzwischen verworfen wurde.</summary>
    procedure Deliver(AChecked: TDictionary<string, Boolean>);
  end;

  /// <summary>IPortion über die Haken.</summary>
  TPortion = class(TInterfacedObject, IPortion)
  private
    FScans: IAtlasTestUnitScans;
    FHooks: TAtlasTestReadingHooks;
    FFiles: TArray<TPortionFile>;
    /// <summary>So viele Dateien von vorn sind geprüft.</summary>
    FDone: Integer;
    FRevision: Integer;
    /// <summary>Datei AIndex prüfen und bei anderer Änderungszeit lesen.</summary>
    procedure ReadFile(AIndex: Integer);
  public
    /// <summary>Portion für die Dateien ADue mit ihrem jetzt gemerkten Stand (Hauptthread).</summary>
    constructor Create(const AScans: IAtlasTestUnitScans; const AHooks: TAtlasTestReadingHooks;
      const ADue: TArray<string>);
    /// <inheritdoc/>
    procedure Read;
    /// <inheritdoc/>
    procedure Deliver(AChecked: TDictionary<string, Boolean>);
  end;

/// <summary>Schlüssel von AFileName in den Tabellen.</summary>
function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

/// <summary>Arbeit von APortion im Hintergrund.</summary>
function WorkOf(const APortion: IPortion): TProc;
begin
  Result :=
    procedure
    begin
      APortion.Read;
    end;
end;

{ TPortion }

constructor TPortion.Create(const AScans: IAtlasTestUnitScans; const AHooks: TAtlasTestReadingHooks;
  const ADue: TArray<string>);
var
  mIndex: Integer;
  mScan: TAtlasTestUnitScan;
begin
  inherited Create;
  FScans := AScans;
  FHooks := AHooks;
  FRevision := AScans.Revision;
  SetLength(FFiles, Length(ADue));
  for mIndex := 0 to High(ADue) do
  begin
    FFiles[mIndex].FileName := ADue[mIndex];
    FFiles[mIndex].HasKnown := AScans.TryKnown(ADue[mIndex], mScan);
    if FFiles[mIndex].HasKnown then
    begin
      FFiles[mIndex].Known := mScan.Age;
    end;
  end;
end;

procedure TPortion.ReadFile(AIndex: Integer);
var
  mAge: TDateTime;
  mLines: TArray<string>;
begin
  mAge := FHooks.AgeOf(FFiles[AIndex].FileName);
  if FFiles[AIndex].HasKnown and (FFiles[AIndex].Known = mAge) then
  begin
    Exit;
  end;
  // Zuerst ohne Text: Scheitert das Lesen, gilt die Datei als geprüft und hält die übrigen nicht auf.
  FFiles[AIndex].Scan := TAtlasTestUnitScan.Make(mAge, nil);
  FFiles[AIndex].IsRead := True;
  if FHooks.DiskLines(FFiles[AIndex].FileName, mLines) then
  begin
    FFiles[AIndex].Scan := TAtlasTestUnitScan.Make(mAge, mLines);
  end;
end;

procedure TPortion.Read;
var
  mStart: UInt64;
begin
  mStart := FHooks.Ticks();
  repeat
    if FHooks.Cancelled() then
    begin
      Exit;
    end;
    Inc(FDone);
    ReadFile(FDone - 1);
  until (FDone > High(FFiles)) or (FHooks.Ticks() - mStart >= TAtlasTestUnitReading.cPortionMs);
end;

procedure TPortion.Deliver(AChecked: TDictionary<string, Boolean>);
var
  mIndex: Integer;
begin
  if FScans.Revision <> FRevision then
  begin
    Exit;
  end;
  for mIndex := 0 to FDone - 1 do
  begin
    if FFiles[mIndex].IsRead then
    begin
      FScans.Adopt(FFiles[mIndex].FileName, FFiles[mIndex].Scan);
    end;
    AChecked.AddOrSetValue(KeyOf(FFiles[mIndex].FileName), True);
  end;
end;

{ TAtlasTestUnitReading }

constructor TAtlasTestUnitReading.Create(const AScans: IAtlasTestUnitScans; const AHooks: TAtlasTestReadingHooks);
begin
  inherited Create;
  FScans := AScans;
  FHooks := AHooks;
  FChecked := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasTestUnitReading.Destroy;
begin
  FChecked.Free;
  FHooks := Default(TAtlasTestReadingHooks);
  inherited Destroy;
end;

procedure TAtlasTestUnitReading.Renew;
var
  mNow: UInt64;
begin
  mNow := FHooks.Ticks();
  if (mNow - FAskedAt > cFreshMs) or ((FDoneAt <> 0) and (mNow - FDoneAt > cFreshMs)) then
  begin
    FChecked.Clear;
    FDoneAt := 0;
  end;
  FAskedAt := mNow;
end;

function TAtlasTestUnitReading.DueOf(const AFiles: TArray<string>): TArray<string>;
var
  mFileName: string;
  mScan: TAtlasTestUnitScan;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFiles));
  mCount := 0;
  for mFileName in AFiles do
  begin
    if not FScans.IsUnsaved(mFileName) and
      not (FChecked.ContainsKey(KeyOf(mFileName)) and FScans.TryKnown(mFileName, mScan)) then
    begin
      Result[mCount] := mFileName;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

function TAtlasTestUnitReading.Start(const ADue: TArray<string>): Boolean;
var
  mPortion: IPortion;
begin
  mPortion := TPortion.Create(FScans, FHooks, ADue);
  FRunning := True;
  Result := FHooks.Background(WorkOf(mPortion),
    procedure
    begin
      FRunning := False;
      FAskedAt := FHooks.Ticks();
      mPortion.Deliver(FChecked);
    end);
  if not Result then
  begin
    FRunning := False;
  end;
end;

function TAtlasTestUnitReading.Ready(const AFiles: TArray<string>): Boolean;
var
  mDue: TArray<string>;
begin
  Result := False;
  if FRunning then
  begin
    Exit;
  end;
  Renew;
  mDue := DueOf(AFiles);
  if mDue = nil then
  begin
    Result := True;
    if FDoneAt = 0 then
    begin
      FDoneAt := FAskedAt;
    end;
  end
  else
  begin
    Result := not Start(mDue);
  end;
end;

end.
