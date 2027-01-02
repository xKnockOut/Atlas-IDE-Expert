/// <summary>Reine Regeln der Versionen: Versionsfeld wählen, Reihenfolge, Ziele und Blöcke.</summary>
/// <remarks>
/// Regeln zu den Versionen aus dem Tracker (Atlas.IDE.Tracker.Issues.Contract.Versions), ohne Netz, VCL und Open Tools
/// API:
/// - Versionsfeld: Ein eingestelltes Feld gilt, wenn es das Projekt hat; fehlt es, wird nicht still ein anderes
///   genommen. Ohne Einstellung das Feld „behoben in“, sonst das einzige, sonst das erste, das nicht die betroffenen
///   Versionen nennt.
/// - Reihenfolge nach Datum, damit die nächste Version oben steht; ohne Datum zuletzt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionsPlan;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Regeln der Versionen.</summary>
  TAtlasTrackerVersionPlan = class
  public const
    /// <summary>So viele Versionen werden gezeigt und gezählt; die übrigen stehen in Later.</summary>
    cMaxVersions = 8;
  public
    /// <summary>Feld nach ASetting, sonst Vorgabe; False ohne passendes Versionsfeld.</summary>
    class function ChooseField(const AFields: TArray<TAtlasTrackerVersionField>; const ASetting: string;
      out AField: TAtlasTrackerVersionField): Boolean; static;
    /// <summary>Nicht veröffentlichte, nicht archivierte Versionen: Datum, ohne Datum zuletzt, dann Reihenfolge des
    /// Trackers, Name, Id. ALater nimmt auf, was über cMaxVersions liegt.</summary>
    class function Pending(const AVersions: TArray<TAtlasTrackerVersion>; out ALater: TArray<TAtlasTrackerVersion>):
      TArray<TAtlasTrackerVersion>; static;
    /// <summary>Ziele für Issues aus AFrom: alle Versionen außer AFrom, die nächste spätere zuerst. Meilensteine mit
    /// einem Anführungszeichen im Titel fehlen: Der Befehl kann sie nicht nennen.</summary>
    class function Targets(const ASnapshot: TAtlasTrackerVersionSnapshot; const AFrom: string):
      TArray<TAtlasTrackerVersion>; static;
    /// <summary>AKeys in Blöcken zu höchstens AMax, mindestens einem.</summary>
    class function Chunks(const AKeys: TArray<string>; AMax: Integer): TArray<TArray<string>>; static;
    /// <summary>Kennung der Zeile für die Version AId von ATarget. Sie nennt das Projekt: Meilensteine tragen in jedem
    /// Repository dieselben Nummern.</summary>
    class function RowId(const ATarget: TAtlasTrackerTarget; const AId: string): string; static;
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
  out ALater: TArray<TAtlasTrackerVersion>): TArray<TAtlasTrackerVersion>;
var
  mPending: TArray<TAtlasTrackerVersion>;
  mVersion: TAtlasTrackerVersion;
begin
  mPending := nil;
  for mVersion in AVersions do
  begin
    if not mVersion.Released and not mVersion.Archived then
    begin
      mPending := mPending + [mVersion];
    end;
  end;
  TArray.Sort<TAtlasTrackerVersion>(mPending, EarliestFirst());
  ALater := Copy(mPending, cMaxVersions, Length(mPending));
  Result := Copy(mPending, 0, cMaxVersions);
end;

class function TAtlasTrackerVersionPlan.Targets(const ASnapshot: TAtlasTrackerVersionSnapshot;
  const AFrom: string): TArray<TAtlasTrackerVersion>;
var
  mOrdered: TArray<TAtlasTrackerVersion>;
  mVersion: TAtlasTrackerVersion;
  mFrom: Integer;
begin
  Result := nil;
  mFrom := ASnapshot.IndexOf(AFrom);
  mOrdered := Copy(ASnapshot.Versions, mFrom + 1, Length(ASnapshot.Versions)) + ASnapshot.Later;
  mOrdered := mOrdered + Copy(ASnapshot.Versions, 0, Max(0, mFrom));
  for mVersion in mOrdered do
  begin
    if (ASnapshot.Kind <> TAtlasTrackerVersionKind.Milestone) or (Pos('"', mVersion.Name) = 0) then
    begin
      Result := Result + [mVersion];
    end;
  end;
end;

class function TAtlasTrackerVersionPlan.Chunks(const AKeys: TArray<string>; AMax: Integer): TArray<TArray<string>>;
var
  mSize, mIndex: Integer;
begin
  mSize := Max(1, AMax);
  Result := nil;
  SetLength(Result, Length(AKeys) div mSize + Ord(Length(AKeys) mod mSize > 0));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Copy(AKeys, mIndex * mSize, mSize);
  end;
end;

class function TAtlasTrackerVersionPlan.RowId(const ATarget: TAtlasTrackerTarget; const AId: string): string;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := ATarget;
  // Die Abfrage von „Meine Issues“ gehört nicht zum Projekt.
  mTarget.Query := '';
  Result := mTarget.Key + AId;
end;

end.
