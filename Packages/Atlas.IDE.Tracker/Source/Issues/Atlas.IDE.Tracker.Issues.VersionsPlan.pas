/// <summary>Reine Regeln der Versionen: Versionsfeld wählen, Reihenfolge, Balken, Ziele und Blöcke.</summary>
/// <remarks>
/// Regeln zu den Versionen aus dem Tracker (Atlas.IDE.Tracker.Issues.Contract.Versions), ohne Netz, VCL und Open Tools
/// API:
/// - Versionsfeld: Ein eingestelltes Feld gilt, wenn es das Projekt hat; fehlt es, wird nicht still ein anderes
///   genommen. Ohne Einstellung das Feld „behoben in“, sonst das einzige.
/// - Reihenfolge nach Datum, damit die nächste Version oben steht; ohne Datum zuletzt.</remarks>
unit Atlas.IDE.Tracker.Issues.VersionsPlan;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
  /// <summary>Regeln der Versionen.</summary>
  TAtlasTrackerVersionPlan = class
  public const
    /// <summary>So viele Versionen werden gelesen und gezählt; die übrigen nennt More.</summary>
    cMaxVersions = 8;
    /// <summary>Issues je Block beim Verschieben, wenn der Baustein keine Grenze nennt.</summary>
    cDefaultPerRun = 50;
    /// <summary>Kleinste Breite eines Teils im Balken.</summary>
    cMinShare = 2;
  public
    /// <summary>Feld nach ASetting, sonst Vorgabe; False ohne passendes Versionsfeld.</summary>
    class function ChooseField(const AFields: TArray<TAtlasTrackerVersionField>; const ASetting: string;
      out AField: TAtlasTrackerVersionField): Boolean; static;
    /// <summary>Nicht veröffentlichte, nicht archivierte Versionen: Datum, ohne Datum zuletzt, dann Reihenfolge des
    /// Trackers, Name, Id. AMore zählt, was über cMaxVersions liegt.</summary>
    class function Pending(const AVersions: TArray<TAtlasTrackerVersion>; out AMore: Integer):
      TArray<TAtlasTrackerVersion>; static;
    /// <summary>Breiten von erledigt, offen (ohne blockiert) und blockiert; Summe = AWidth. Alles 0 ohne Zahlen
    /// oder ohne Issues. Teile über 0 sind mindestens cMinShare breit, soweit der Platz reicht.</summary>
    class function Shares(const ACounts: TAtlasTrackerVersionCounts; AWidth: Integer): TArray<Integer>; static;
    /// <summary>Ziele für Issues aus AFrom: alle Versionen außer AFrom, die nächste spätere zuerst.</summary>
    class function Targets(const ASnapshot: TAtlasTrackerVersionSnapshot; const AFrom: string):
      TArray<TAtlasTrackerVersion>; static;
    /// <summary>AKeys in Blöcken zu höchstens AMax (0 = cDefaultPerRun).</summary>
    class function Chunks(const AKeys: TArray<string>; AMax: Integer): TArray<TArray<string>>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults;

const
  // Feldnamen in YouTrack, keine Oberflächentexte.
  cFixWords: array[0..2] of string = ('Fix', 'Beheben', 'Behoben'); // german-ok
  cAffectedWords: array[0..1] of string = ('Affected', 'Betroffen'); // german-ok
  /// <summary>Teile des Balkens: erledigt, offen, blockiert.</summary>
  cShareCount = 3;

/// <summary>Kommt eines der Wörter AWords im Namen oder im übersetzten Namen von AField vor?</summary>
function NamedLike(const AField: TAtlasTrackerVersionField; const AWords: array of string): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in AWords do
  begin
    Result := Result or ContainsText(AField.Name, mWord) or ContainsText(AField.LocalName, mWord);
  end;
end;

/// <summary>Platz des Vorgabefelds: „behoben in“, sonst das einzige, sonst das erste, das nicht die betroffenen
/// Versionen nennt; -1 ohne.</summary>
function DefaultField(const AFields: TArray<TAtlasTrackerVersionField>): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AFields) do
  begin
    if NamedLike(AFields[mIndex], cFixWords) then
    begin
      Exit(mIndex);
    end;
  end;
  if Length(AFields) = 1 then
  begin
    Exit(0);
  end;
  for mIndex := 0 to High(AFields) do
  begin
    if not NamedLike(AFields[mIndex], cAffectedWords) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Vergleich der Tage; ohne Datum (0) kommt zuletzt.</summary>
function CompareDays(ALeft, ARight: TDateTime): Integer;
begin
  Result := CompareValue(Ord(ALeft = 0), Ord(ARight = 0));
  if Result = 0 then
  begin
    Result := CompareValue(Double(ALeft), Double(ARight));
  end;
end;

/// <summary>Früheste zuerst, dann Reihenfolge des Trackers; endet immer bei der Id, denn das Sortieren ist nicht
/// stabil.</summary>
function EarliestFirst: IComparer<TAtlasTrackerVersion>;
begin
  Result := TComparer<TAtlasTrackerVersion>.Construct(
    function(const ALeft, ARight: TAtlasTrackerVersion): Integer
    begin
      Result := CompareDays(ALeft.ReleaseDate, ARight.ReleaseDate);
      if Result = 0 then
      begin
        Result := CompareValue(ALeft.Ordinal, ARight.Ordinal);
      end;
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Name, ARight.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Id, ARight.Id);
      end;
    end);
end;

/// <summary>Platz des größten Werts in AParts; bei Gleichstand der erste.</summary>
function LargestOf(const AParts: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to High(AParts) do
  begin
    if AParts[mIndex] > AParts[Result] then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasTrackerVersionPlan }

class function TAtlasTrackerVersionPlan.ChooseField(const AFields: TArray<TAtlasTrackerVersionField>;
  const ASetting: string; out AField: TAtlasTrackerVersionField): Boolean;
var
  mIndex, mFound: Integer;
begin
  AField := Default(TAtlasTrackerVersionField);
  mFound := -1;
  if Trim(ASetting) = '' then
  begin
    mFound := DefaultField(AFields);
  end
  else
  begin
    for mIndex := High(AFields) downto 0 do
    begin
      if AFields[mIndex].Matches(ASetting) then
      begin
        mFound := mIndex;
      end;
    end;
  end;
  Result := mFound >= 0;
  if Result then
  begin
    AField := AFields[mFound];
  end;
end;

class function TAtlasTrackerVersionPlan.Pending(const AVersions: TArray<TAtlasTrackerVersion>;
  out AMore: Integer): TArray<TAtlasTrackerVersion>;
var
  mVersion: TAtlasTrackerVersion;
begin
  Result := nil;
  for mVersion in AVersions do
  begin
    if not mVersion.Released and not mVersion.Archived then
    begin
      Result := Result + [mVersion];
    end;
  end;
  TArray.Sort<TAtlasTrackerVersion>(Result, EarliestFirst());
  AMore := Max(0, Length(Result) - cMaxVersions);
  SetLength(Result, Length(Result) - AMore);
end;

class function TAtlasTrackerVersionPlan.Shares(const ACounts: TAtlasTrackerVersionCounts;
  AWidth: Integer): TArray<Integer>;
var
  mParts: TArray<Integer>;
  mBlocked, mLargest, mIndex, mRest, mMissing: Integer;
begin
  Result := TArray<Integer>.Create(0, 0, 0);
  if (ACounts.Total = 0) or (AWidth <= 0) then
  begin
    Exit;
  end;
  mBlocked := EnsureRange(ACounts.Blocked, 0, ACounts.Open);
  mParts := TArray<Integer>.Create(ACounts.Done, ACounts.Open - mBlocked, mBlocked);
  mLargest := LargestOf(mParts);
  mRest := AWidth;
  for mIndex := 0 to cShareCount - 1 do
  begin
    Result[mIndex] := Integer(Int64(mParts[mIndex]) * AWidth div ACounts.Total);
    Dec(mRest, Result[mIndex]);
  end;
  Inc(Result[mLargest], mRest);
  // Kleine Teile auf Kosten des größten verbreitern, solange auch der sichtbar bleibt.
  for mIndex := 0 to cShareCount - 1 do
  begin
    mMissing := cMinShare - Result[mIndex];
    if (mIndex <> mLargest) and (mParts[mIndex] > 0) and (mMissing > 0) and
      (Result[mLargest] - mMissing >= cMinShare) then
    begin
      Inc(Result[mIndex], mMissing);
      Dec(Result[mLargest], mMissing);
    end;
  end;
end;

class function TAtlasTrackerVersionPlan.Targets(const ASnapshot: TAtlasTrackerVersionSnapshot;
  const AFrom: string): TArray<TAtlasTrackerVersion>;
var
  mFrom, mIndex: Integer;
begin
  Result := nil;
  mFrom := ASnapshot.IndexOf(AFrom);
  for mIndex := mFrom + 1 to High(ASnapshot.Versions) do
  begin
    Result := Result + [ASnapshot.Versions[mIndex]];
  end;
  for mIndex := 0 to mFrom - 1 do
  begin
    Result := Result + [ASnapshot.Versions[mIndex]];
  end;
end;

class function TAtlasTrackerVersionPlan.Chunks(const AKeys: TArray<string>; AMax: Integer): TArray<TArray<string>>;
var
  mSize, mIndex: Integer;
begin
  mSize := AMax;
  if mSize <= 0 then
  begin
    mSize := cDefaultPerRun;
  end;
  Result := nil;
  SetLength(Result, Length(AKeys) div mSize + Ord(Length(AKeys) mod mSize > 0));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Copy(AKeys, mIndex * mSize, mSize);
  end;
end;

end.
