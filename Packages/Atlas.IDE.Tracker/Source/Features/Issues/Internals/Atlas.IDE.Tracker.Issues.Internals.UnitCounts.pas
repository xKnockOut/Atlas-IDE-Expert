/// <summary>Ablage „so viele offene Issues erwähnen diese Unit“ und die Entscheidung, wann der Tracker gefragt
/// wird.</summary>
/// <remarks>
/// Für den Hinweis an der unit-Zeile (#2440), ohne Oberfläche und Netz:
/// - Gefragt wird erst, wenn dieselbe Unit cQuietMs sichtbar ist; wer durch
///   Dateien blättert, löst nichts aus.
/// - Eine Antwort gilt cKeepMs, auch null Treffer; eine unbekannte Zahl (der
///   Tracker zählt noch) nur cRetryMs. Abgelaufene Zahlen bleiben stehen, bis die
///   neue da ist, damit der Hinweis nicht flackert.
/// - Nach einem Fehler ruht das Ziel cPauseMs; abgelaufene Zahlen zeigt es dann
///   nicht mehr.
/// - Zwischen zwei Abfragen liegen cSpacingMs: Die Suche von GitHub erlaubt nur
///   wenige Anfragen je Minute.
/// Schlüssel ist TAtlasTrackerTarget.Key (ohne Abfrage) mit dem Namen der Unit.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.UnitCounts;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Tracker.Issues.Contract.Counts;

type
  /// <summary>Zahlen je Ziel und Unit mit Fristen.</summary>
  TAtlasUnitCounts = class
  public const
    /// <summary>So lange gilt eine Antwort.</summary>
    cKeepMs = 10 * 60 * 1000;
    /// <summary>So lange gilt „unbekannt“.</summary>
    cRetryMs = 60 * 1000;
    /// <summary>So lange ruht ein Ziel nach einem Fehler.</summary>
    cPauseMs = 10 * 60 * 1000;
    /// <summary>So lange muss dieselbe Unit sichtbar sein.</summary>
    cQuietMs = 500;
    /// <summary>Abstand zwischen zwei Abfragen.</summary>
    cSpacingMs = 2500;
    /// <summary>Höchstens so viele Zahlen merkt sich die Ablage.</summary>
    cMaxEntries = 200;
  private type
    /// <summary>Antwort zu einer Unit.</summary>
    TEntry = record
      /// <summary>Zahl und Kennungen.</summary>
      Count: TAtlasMentionCount;
      /// <summary>Bis dahin wird nicht neu gefragt.</summary>
      Fresh: TAtlasDeadline;
      /// <summary>Laufende Nummer; die kleinste ist die älteste Antwort.</summary>
      Order: Int64;
    end;
  private
    /// <summary>Antworten nach Ziel und Unit.</summary>
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Ende der Fehlerpause je Ziel.</summary>
    FPauses: TDictionary<string, TAtlasDeadline>;
    /// <summary>Ziel und Unit, deren Ruhezeit läuft; '' ohne.</summary>
    FWatched: string;
    /// <summary>Ende der Ruhezeit von FWatched.</summary>
    FQuiet: TAtlasDeadline;
    /// <summary>Vorher beginnt keine Abfrage.</summary>
    FSpacing: TAtlasDeadline;
    /// <summary>Nummer der letzten Antwort.</summary>
    FOrder: Int64;
    /// <summary>Schlüssel zu Ziel und Unit.</summary>
    class function KeyOf(const ATarget, AUnit: string): string; static;
    /// <summary>Ruht ATarget nach einem Fehler?</summary>
    function Paused(const ATarget: string): Boolean;
    /// <summary>Entfernt die älteste Antwort.</summary>
    procedure DropOldest;
  public
    /// <summary>Leere Ablage.</summary>
    constructor Create;
    /// <summary>Gibt die Ablage frei.</summary>
    destructor Destroy; override;
    /// <summary>AUnit ist jetzt sichtbar: True, wenn der Tracker ATarget zu ihr zu fragen ist.</summary>
    function Due(const ATarget, AUnit: string): Boolean;
    /// <summary>Keine Unit sichtbar oder die IDE im Hintergrund: Die Ruhezeit beginnt danach neu.</summary>
    procedure Rest;
    /// <summary>Eine Abfrage hat begonnen.</summary>
    procedure Asked;
    /// <summary>Antwort ACount von ATarget zu AUnit.</summary>
    procedure Take(const ATarget, AUnit: string; const ACount: TAtlasMentionCount);
    /// <summary>ATarget hat nicht geantwortet.</summary>
    procedure Failed(const ATarget: string);
    /// <summary>Anzuzeigende Zahl zu AUnit; False ohne Treffer, bei unbekannter Zahl und ohne Antwort.</summary>
    function Find(const ATarget, AUnit: string; out ACount: TAtlasMentionCount): Boolean;
    /// <summary>Alles neu fragen; die Zahlen bleiben bis zur neuen Antwort stehen.</summary>
    procedure Expire;
    /// <summary>Alles vergessen.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Antworten.</summary>
    function Size: Integer;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasUnitCounts }

constructor TAtlasUnitCounts.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TEntry>.Create;
  FPauses := TDictionary<string, TAtlasDeadline>.Create;
end;

destructor TAtlasUnitCounts.Destroy;
begin
  FPauses.Free;
  FEntries.Free;
  inherited Destroy;
end;

class function TAtlasUnitCounts.KeyOf(const ATarget, AUnit: string): string;
begin
  Result := ATarget + '|' + AUnit.ToLower;
end;

function TAtlasUnitCounts.Paused(const ATarget: string): Boolean;
var
  mUntil: TAtlasDeadline;
begin
  Result := FPauses.TryGetValue(ATarget, mUntil) and not mUntil.Reached;
end;

function TAtlasUnitCounts.Due(const ATarget, AUnit: string): Boolean;
var
  mKey: string;
  mEntry: TEntry;
begin
  mKey := KeyOf(ATarget, AUnit);
  if mKey <> FWatched then
  begin
    FWatched := mKey;
    FQuiet := TAtlasDeadline.After(cQuietMs);
  end;
  Result := FQuiet.Reached and FSpacing.Reached and not Paused(ATarget) and
    not (FEntries.TryGetValue(mKey, mEntry) and not mEntry.Fresh.Reached);
end;

procedure TAtlasUnitCounts.Rest;
begin
  FWatched := '';
end;

procedure TAtlasUnitCounts.Asked;
begin
  FSpacing := TAtlasDeadline.After(cSpacingMs);
end;

procedure TAtlasUnitCounts.Take(const ATarget, AUnit: string; const ACount: TAtlasMentionCount);
var
  mEntry: TEntry;
begin
  mEntry.Count := ACount;
  mEntry.Fresh := TAtlasDeadline.After(cKeepMs);
  if ACount.Count < 0 then
  begin
    mEntry.Fresh := TAtlasDeadline.After(cRetryMs);
  end;
  Inc(FOrder);
  mEntry.Order := FOrder;
  FEntries.AddOrSetValue(KeyOf(ATarget, AUnit), mEntry);
  FPauses.Remove(ATarget);
  if FEntries.Count > cMaxEntries then
  begin
    DropOldest;
  end;
end;

procedure TAtlasUnitCounts.DropOldest;
var
  mPair: TPair<string, TEntry>;
  mOldest: string;
  mOrder: Int64;
begin
  mOldest := '';
  mOrder := High(Int64);
  for mPair in FEntries do
  begin
    if mPair.Value.Order < mOrder then
    begin
      mOrder := mPair.Value.Order;
      mOldest := mPair.Key;
    end;
  end;
  FEntries.Remove(mOldest);
end;

procedure TAtlasUnitCounts.Failed(const ATarget: string);
begin
  FPauses.AddOrSetValue(ATarget, TAtlasDeadline.After(cPauseMs));
end;

function TAtlasUnitCounts.Find(const ATarget, AUnit: string; out ACount: TAtlasMentionCount): Boolean;
var
  mEntry: TEntry;
begin
  ACount := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  Result := FEntries.TryGetValue(KeyOf(ATarget, AUnit), mEntry) and (mEntry.Count.Count > 0) and
    not (mEntry.Fresh.Reached and Paused(ATarget));
  if Result then
  begin
    ACount := mEntry.Count;
  end;
end;

procedure TAtlasUnitCounts.Expire;
var
  mKey: string;
  mEntry: TEntry;
begin
  FPauses.Clear;
  for mKey in FEntries.Keys.ToArray do
  begin
    mEntry := FEntries[mKey];
    mEntry.Fresh := TAtlasDeadline.Passed;
    FEntries[mKey] := mEntry;
  end;
end;

procedure TAtlasUnitCounts.Clear;
begin
  FEntries.Clear;
  FPauses.Clear;
  Rest;
end;

function TAtlasUnitCounts.Size: Integer;
begin
  Result := FEntries.Count;
end;

end.
