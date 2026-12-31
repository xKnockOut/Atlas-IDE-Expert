/// <summary>Zeilen des Fensters „Suchpfad-Doktor“ aus dem Bericht und Beschreibung der Dateien.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624), Anzeige ohne VCL: je Fundort eine Zeile, die erste einer Unit gewinnt; Dateien als
/// „2026-10-02 09:12 · 12 KB“; dazu, was sich mit einem Fundort tun lässt (Knöpfe des Dialogs
/// Atlas.IDE.Build.UnitSources.Hosting.Dialog).</remarks>
unit Atlas.IDE.Build.UnitSources.Hosting.Rows;

interface

uses
  Atlas.IDE.Build.UnitSources.Contract;

type
  /// <summary>Eine Zeile des Fensters: ein Fundort einer Unit.</summary>
  TAtlasUnitRow = record
    EntryIndex: Integer;
    /// <summary>Index in Hits der Unit; -1: die Unit liegt nirgends auf den Pfaden.</summary>
    HitIndex: Integer;
    /// <summary>Erster Fundort der Unit: er gewinnt, und seine Zeile zeigt den Namen und die Auffälligkeiten.
    /// </summary>
    Winner: Boolean;
    /// <summary>Der Fund gewinnt gegen andere Fundorte derselben Unit; nur dann hebt die Liste ihn hervor (fett).
    /// </summary>
    StandsOut: Boolean;
  end;

  /// <summary>Rechnet Zeilen und Zellen aus dem Bericht; ohne eigenen Zustand.</summary>
  TAtlasUnitSourcesRows = class
  public
    /// <summary>Zeilen des Berichts in der Reihenfolge der Einträge.</summary>
    class function Build(const AReport: TAtlasUnitSourcesReport): TArray<TAtlasUnitRow>; static;
    /// <summary>Fundort der Zeile; Default (leerer Ordner), wenn die Unit nirgends liegt.</summary>
    class function HitOf(const AReport: TAtlasUnitSourcesReport; const ARow: TAtlasUnitRow): TAtlasUnitHit; static;
    /// <summary>Datei, Änderungszeit (UTC) und Größe als Text; '' ohne die Datei, „–“ ohne Angaben.</summary>
    class function Describe(const AFile: TAtlasUnitFile): string; static;
    /// <summary>Größe als „123 B“ oder „12 KB“; '' bei unbekannter Größe.</summary>
    class function SizeText(ASize: Int64): string; static;
    /// <summary>Änderungszeit als „2026-10-02 09:12“; '' bei leerer Angabe.</summary>
    class function StampText(const AStamp: string): string; static;
    /// <summary>Kann der Ordner des Fundorts aus dem Suchpfad genommen oder darin verschoben werden? Nur Fundorte, die
    /// über den Suchpfad des Projekts kommen.</summary>
    class function CanChangePath(const AHit: TAtlasUnitHit): Boolean; static;
    /// <summary>Gibt es eine .dcu am Fundort, die gelöscht werden könnte?</summary>
    class function CanDeleteCompiled(const AHit: TAtlasUnitHit): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

const
  cNoFacts = '–';
  cSeparator = ' · ';
  cKilo = 1024;
  /// <summary>Länge von „2026-10-02T09:12“ in der ISO-Zeit des Servers.</summary>
  cStampLength = 16;
  cTimeMarkerPos = 11;

{ TAtlasUnitSourcesRows }

class function TAtlasUnitSourcesRows.Build(const AReport: TAtlasUnitSourcesReport): TArray<TAtlasUnitRow>;
var
  mCount, mEntry, mHit, mAt: Integer;
begin
  mCount := 0;
  for mEntry := 0 to High(AReport.Entries) do
  begin
    Inc(mCount, Length(AReport.Entries[mEntry].Hits));
    if Length(AReport.Entries[mEntry].Hits) = 0 then
    begin
      Inc(mCount);
    end;
  end;
  Result := nil;
  SetLength(Result, mCount);
  mAt := 0;
  for mEntry := 0 to High(AReport.Entries) do
  begin
    for mHit := 0 to Max(High(AReport.Entries[mEntry].Hits), 0) do
    begin
      Result[mAt].EntryIndex := mEntry;
      Result[mAt].HitIndex := mHit;
      if Length(AReport.Entries[mEntry].Hits) = 0 then
      begin
        Result[mAt].HitIndex := -1;
      end;
      Result[mAt].Winner := mHit = 0;
      Result[mAt].StandsOut := (mHit = 0) and (Length(AReport.Entries[mEntry].Hits) > 1);
      Inc(mAt);
    end;
  end;
end;

class function TAtlasUnitSourcesRows.HitOf(const AReport: TAtlasUnitSourcesReport;
  const ARow: TAtlasUnitRow): TAtlasUnitHit;
begin
  Result := Default(TAtlasUnitHit);
  if (ARow.EntryIndex >= 0) and (ARow.EntryIndex <= High(AReport.Entries)) and (ARow.HitIndex >= 0) and
    (ARow.HitIndex <= High(AReport.Entries[ARow.EntryIndex].Hits)) then
  begin
    Result := AReport.Entries[ARow.EntryIndex].Hits[ARow.HitIndex];
  end;
end;

class function TAtlasUnitSourcesRows.SizeText(ASize: Int64): string;
begin
  Result := '';
  if ASize < 0 then
  begin
    Exit;
  end;
  if ASize < cKilo then
  begin
    Result := IntToStr(ASize) + ' B';
  end
  else
  begin
    Result := IntToStr(ASize div cKilo) + ' KB';
  end;
end;

class function TAtlasUnitSourcesRows.StampText(const AStamp: string): string;
begin
  Result := Copy(AStamp, 1, cStampLength);
  if (Length(Result) >= cTimeMarkerPos) and (Result[cTimeMarkerPos] = 'T') then
  begin
    Result[cTimeMarkerPos] := ' ';
  end;
end;

class function TAtlasUnitSourcesRows.Describe(const AFile: TAtlasUnitFile): string;
var
  mStamp, mSize: string;
begin
  Result := '';
  if not AFile.Exists then
  begin
    Exit;
  end;
  mStamp := StampText(AFile.Stamp);
  mSize := SizeText(AFile.Size);
  Result := mStamp;
  if (Result <> '') and (mSize <> '') then
  begin
    Result := Result + cSeparator;
  end;
  Result := Result + mSize;
  if Result = '' then
  begin
    Result := cNoFacts;
  end;
end;

class function TAtlasUnitSourcesRows.CanChangePath(const AHit: TAtlasUnitHit): Boolean;
begin
  Result := (AHit.Origin = TAtlasUnitHitOrigin.SearchPath) and (AHit.Folder <> '');
end;

class function TAtlasUnitSourcesRows.CanDeleteCompiled(const AHit: TAtlasUnitHit): Boolean;
begin
  Result := AHit.Compiled.Exists and (AHit.Compiled.FileName <> '');
end;

end.
