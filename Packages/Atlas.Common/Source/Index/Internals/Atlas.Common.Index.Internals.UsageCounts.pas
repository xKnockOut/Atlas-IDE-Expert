/// <summary>Zählt, wie oft ein Name in den Projekt-Units vorkommt (#2109), für die Reihenfolge der
/// Vervollständigung.</summary>
/// <remarks>
/// Wie oft kommt ein Name in den Units des Projekts vor (#2109)? Die Vervollständigung ordnet danach die
/// Mitglieder eines Typs, solange die eigene Gewichtung (#418) leer ist. Die Zählung entsteht aus den Verwendungen
/// des Index (#492) und wird je Unit fortgeschrieben: Der Index ruft Replace bei jeder neuen Fassung einer Datei
/// und Remove beim Entfernen, nie beim Verkleinern. Darum bleibt der Beitrag einer Unit auch dann, wenn ihre
/// Verwendungen später wegen des Budgets ausgelagert werden. Bibliotheken zählen nicht. Nicht threadsicher; der
/// Index ruft unter seiner Sperre.
///
/// Daneben der Wortindex: zu jedem Namen die Dateien, in denen er vorkommt. Projektweite Regeln
/// (unused-public-member) fragten sonst für jedes Symbol jede Datei einzeln (bei 7.000 Dateien und Hunderten
/// Symbolen je Unit Millionen Anfragen) und lasen ausgelagerte Dateien neu.</remarks>
unit Atlas.Common.Index.Internals.UsageCounts;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract;

type
  TIndexUsageCounts = class
  private type
    /// <summary>Beitrag einer Unit: Platz des Namens in FTotals und Zahl der Stellen.</summary>
    TNameCount = record
      Slot: Integer;
      Count: Integer;
    end;
  private
    // Name (groß) → Platz; jeder Name liegt nur hier als String, die Beiträge der Units nennen den Platz.
    FSlots: TDictionary<string, Integer>;
    // Platz → Summe über alle Units.
    FTotals: TList<Integer>;
    // Dateischlüssel → Beitrag der Unit, damit eine neue Fassung den alten Beitrag abziehen kann.
    FFiles: TDictionary<string, TArray<TNameCount>>;
    // Wortindex: Platz → Nummern der Dateien, in denen der Name vorkommt (unsortiert, je Datei einmal). Die
    // Nummer einer Datei bleibt, auch wenn sie wegfällt; FKeys nennt ihren Schlüssel.
    FUsers: TObjectList<TList<Integer>>;
    FIds: TDictionary<string, Integer>;
    FKeys: TList<string>;
    /// <summary>Addiert die Zahlen aus ACounts mit Vorzeichen ASign (1 hinzu, -1 heraus) auf die Summen ihrer
    /// Plätze.</summary>
    procedure Apply(const ACounts: TArray<TNameCount>; ASign: Integer);
    /// <summary>Trägt die Datei AId im Wortindex bei jedem Namen aus ACounts ein (AAdd) oder nimmt sie
    /// heraus.</summary>
    procedure Link(const ACounts: TArray<TNameCount>; AId: Integer; AAdd: Boolean);
    /// <summary>Nummer der Datei AFileKey im Wortindex; vergibt beim ersten Mal eine neue, die bleibt.</summary>
    function IdOf(const AFileKey: string): Integer;
    /// <summary>Stellen je Name aus den Verwendungen von AUnit; legt für neue Namen einen Platz mit Summe 0
    /// an.</summary>
    function CountsOf(const AUnit: TUnitIndex): TArray<TNameCount>;
  public
    /// <summary>Leere Zählung.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Neue Fassung der Datei AFileKey. Ohne Verwendungen (Bibliothek, index.usages aus) fällt ihr
    /// Beitrag weg; sind sie nur ausgelagert, bleibt der bisherige.</summary>
    procedure Replace(const AFileKey: string; const AUnit: TUnitIndex);
    /// <summary>Zieht den Beitrag der Datei AFileKey ab und nimmt sie aus dem Wortindex; ohne Beitrag nichts.</summary>
    procedure Remove(const AFileKey: string);
    /// <summary>Stellen mit dem Namen AName in allen Projekt-Units; 0, wenn keine.</summary>
    function Count(const AName: string): Integer;
    /// <summary>Schlüssel (AnsiUpperCase) der Dateien, deren Verwendungen AName enthalten; leer, wenn keine.
    /// </summary>
    function Files(const AName: string): TArray<string>;
    /// <summary>Liegen die Verwendungen der Datei AFileKey in der Zählung (auch ausgelagert)?</summary>
    function Counted(const AFileKey: string): Boolean;
    /// <summary>Zahl der verschiedenen Namen, die je gezählt wurden.</summary>
    function NameCount: Integer;
    /// <summary>Geschätzter Speicherbedarf in Byte; geteilte Strings zählen je Verwendung.</summary>
    function Bytes: Int64;
  end;

implementation

uses
  System.SysUtils;

{ TIndexUsageCounts }

constructor TIndexUsageCounts.Create;
begin
  inherited Create;
  FSlots := TDictionary<string, Integer>.Create;
  FTotals := TList<Integer>.Create;
  FFiles := TDictionary<string, TArray<TNameCount>>.Create;
  FUsers := TObjectList<TList<Integer>>.Create(True);
  FIds := TDictionary<string, Integer>.Create;
  FKeys := TList<string>.Create;
end;

destructor TIndexUsageCounts.Destroy;
begin
  FKeys.Free;
  FIds.Free;
  FUsers.Free;
  FFiles.Free;
  FTotals.Free;
  FSlots.Free;
  inherited;
end;

procedure TIndexUsageCounts.Apply(const ACounts: TArray<TNameCount>; ASign: Integer);
var
  mEntry: TNameCount;
begin
  for mEntry in ACounts do
  begin
    FTotals[mEntry.Slot] := FTotals[mEntry.Slot] + ASign * mEntry.Count;
  end;
end;

function TIndexUsageCounts.IdOf(const AFileKey: string): Integer;
begin
  if not FIds.TryGetValue(AFileKey, Result) then
  begin
    Result := FKeys.Add(AFileKey);
    FIds.Add(AFileKey, Result);
  end;
end;

procedure TIndexUsageCounts.Link(const ACounts: TArray<TNameCount>; AId: Integer; AAdd: Boolean);
var
  mEntry: TNameCount;
  mUsers: TList<Integer>;
  mAt: Integer;
begin
  for mEntry in ACounts do
  begin
    while FUsers.Count <= mEntry.Slot do
    begin
      FUsers.Add(nil);
    end;
    mUsers := FUsers[mEntry.Slot];
    if AAdd then
    begin
      if mUsers = nil then
      begin
        mUsers := TList<Integer>.Create;
        FUsers[mEntry.Slot] := mUsers;
      end;
      mUsers.Add(AId);
    end
    else if mUsers <> nil then
    begin
      // Reihenfolge zählt nicht: den letzten Eintrag an die frei gewordene Stelle.
      mAt := mUsers.IndexOf(AId);
      if mAt >= 0 then
      begin
        mUsers[mAt] := mUsers[mUsers.Count - 1];
        mUsers.Delete(mUsers.Count - 1);
      end;
    end;
  end;
end;

function TIndexUsageCounts.CountsOf(const AUnit: TUnitIndex): TArray<TNameCount>;
var
  mIndex, mSlot: Integer;
  mName: string;
begin
  SetLength(Result, Length(AUnit.Usages));
  for mIndex := 0 to High(AUnit.Usages) do
  begin
    mName := UpperCase(AUnit.Usages[mIndex].Name);
    if not FSlots.TryGetValue(mName, mSlot) then
    begin
      mSlot := FTotals.Add(0);
      FSlots.Add(mName, mSlot);
    end;
    Result[mIndex].Slot := mSlot;
    Result[mIndex].Count := Length(AUnit.Usages[mIndex].Positions);
  end;
end;

procedure TIndexUsageCounts.Replace(const AFileKey: string; const AUnit: TUnitIndex);
var
  mCounts: TArray<TNameCount>;
begin
  if AUnit.UsagesOffloaded and (Length(AUnit.Usages) = 0) and FFiles.ContainsKey(AFileKey) then
  begin
    Exit;
  end;
  Remove(AFileKey);
  if AUnit.Library_ or not AUnit.UsagesIndexed or (Length(AUnit.Usages) = 0) then
  begin
    Exit;
  end;
  mCounts := CountsOf(AUnit);
  FFiles.Add(AFileKey, mCounts);
  Apply(mCounts, 1);
  Link(mCounts, IdOf(AFileKey), True);
end;

procedure TIndexUsageCounts.Remove(const AFileKey: string);
var
  mCounts: TArray<TNameCount>;
begin
  if FFiles.TryGetValue(AFileKey, mCounts) then
  begin
    Apply(mCounts, -1);
    Link(mCounts, IdOf(AFileKey), False);
    FFiles.Remove(AFileKey);
  end;
end;

function TIndexUsageCounts.Count(const AName: string): Integer;
var
  mSlot: Integer;
begin
  Result := 0;
  if FSlots.TryGetValue(UpperCase(AName), mSlot) then
  begin
    Result := FTotals[mSlot];
  end;
end;

function TIndexUsageCounts.Files(const AName: string): TArray<string>;
var
  mSlot, mIndex: Integer;
  mUsers: TList<Integer>;
begin
  Result := nil;
  if not FSlots.TryGetValue(UpperCase(AName), mSlot) or (mSlot >= FUsers.Count) then
  begin
    Exit;
  end;
  mUsers := FUsers[mSlot];
  if mUsers = nil then
  begin
    Exit;
  end;
  SetLength(Result, mUsers.Count);
  for mIndex := 0 to mUsers.Count - 1 do
  begin
    Result[mIndex] := FKeys[mUsers[mIndex]];
  end;
end;

function TIndexUsageCounts.Counted(const AFileKey: string): Boolean;
begin
  Result := FFiles.ContainsKey(AFileKey);
end;

function TIndexUsageCounts.NameCount: Integer;
begin
  Result := FSlots.Count;
end;

function TIndexUsageCounts.Bytes: Int64;
const
  // Eintrag im Wörterbuch (Hash, Schlüssel, Wert), Kopf eines Strings bzw. eines dynamischen Arrays.
  cEntryBytes = 24;
  cStringHead = 16;
var
  mName: string;
  mCounts: TArray<TNameCount>;
begin
  Result := 0;
  for mName in FSlots.Keys do
  begin
    Inc(Result, cEntryBytes + cStringHead + Length(mName) * SizeOf(Char) + SizeOf(Integer));
  end;
  for mCounts in FFiles.Values do
  begin
    // Beitrag der Unit und ihre Nummer in den Listen des Wortindex.
    Inc(Result, cEntryBytes + cStringHead + Length(mCounts) * (SizeOf(TNameCount) + SizeOf(Integer)));
  end;
  Inc(Result, FUsers.Count * (cEntryBytes + cStringHead) + FKeys.Count * (cEntryBytes + SizeOf(Pointer)));
end;

end.
