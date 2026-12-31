/// <summary>Suchpfad-Doktor (#2624): welche Fassung einer Unit gewinnt und was an ihren Fundorten auffällt.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624): Welche Fassung einer Unit gewinnt, und was daran auffällt. Die Fundorte einer Unit liefert
/// die Suchreihenfolge des Compilers (IUnitHits, TUnitLookup); hier steht, was davon auffällt:
///   - Mehrfach gefunden: Die Unit liegt als .pas oder .dcu in mehr als einem Ordner. Nicht gezählt werden
///     - die .dcu im DCU-Ausgabeordner des Projekts, wenn die .pas anderswo liegt (das Ergebnis des eigenen Baus),
///     - Units, die nur als .dcu in den Bibliothekspfaden liegen (Installation ohne Quelltext).
///   - Nur .dcu: Die Unit gehört zum Projekt oder zur Projektgruppe, aber keine .pas liegt im Pfad (Reste nach
///     Umbenennen oder Verschieben).
///   - .dcu älter: Die gewinnende .dcu steht vor einer .pas, die neuer ist; Änderungen kommen nicht an.
/// Ein Eintrag des Projekts mit Pfad (DCCReference, „in 'Pfad'“) gilt allein und fällt nie auf.
/// Ordner mit offenem Makro lassen sich nicht lesen: Der Bericht nennt sie, ihre Funde fehlen.</remarks>
unit Atlas.Common.Projects.UnitSources;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract.UnitSources;

type
  TUnitSourceAnalysis = class
  public
    /// <summary>Prüft die Units AUnits (Namen wie in uses; Mehrfachnennungen zählen einmal). Units ohne Fundort
    /// (nirgends zu finden) fehlen im Bericht und in Examined. AAll: auch Units ohne Auffälligkeit in Entries.
    /// </summary>
    class function Analyze(const AHits: IUnitHits; const AUnits: TArray<string>; AAll: Boolean = False)
      : TUnitSourceReport; static;
    /// <summary>Was an den Fundorten AHits einer Unit auffällt; AOwnUnit: die Unit gehört zum Projekt oder zur
    /// Projektgruppe.</summary>
    class function IssuesOf(const AHits: TUnitHits; AOwnUnit: Boolean): TUnitSourceIssues; static;
    /// <summary>Hat keiner der Fundorte eine .pas?</summary>
    class function WithoutSource(const AHits: TUnitHits): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults;

/// <summary>Ist der Fund nur das Ergebnis des eigenen Baus: .dcu im DCU-Ausgabeordner, ohne .pas dort?</summary>
function IsBuildProduct(const AHit: TUnitHit): Boolean;
begin
  Result := (AHit.Origin = TUnitHitOrigin.DcuOutput) and AHit.Compiled.Exists and not AHit.Source.Exists;
end;

/// <summary>Zahl der Fundorte, die für „mehrfach gefunden“ zählen; ALibraryCompiledOnly: Alle sind .dcu ohne .pas in
/// Bibliothekspfaden.</summary>
procedure CountRelevant(const AHits: TUnitHits; out ACount: Integer; out ALibraryCompiledOnly: Boolean);
var
  mHit: TUnitHit;
  mAnySource: Boolean;
begin
  ACount := 0;
  mAnySource := not TUnitSourceAnalysis.WithoutSource(AHits);
  ALibraryCompiledOnly := True;
  for mHit in AHits do
  begin
    // Der eigene Bau zählt nur, wenn es keine .pas gibt (dann ist die .dcu der Fund selbst).
    if mAnySource and IsBuildProduct(mHit) then
    begin
      Continue;
    end;
    Inc(ACount);
    if (mHit.Origin <> TUnitHitOrigin.Library_) or mHit.Source.Exists then
    begin
      ALibraryCompiledOnly := False;
    end;
  end;
end;

/// <summary>Gewinnt eine .dcu (ohne .pas im selben Ordner), vor einer .pas, die neuer ist?</summary>
function CompiledOlderThanLater(const AHits: TUnitHits): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if (Length(AHits) < 2) or AHits[0].Source.Exists or not AHits[0].Compiled.Known then
  begin
    Exit;
  end;
  for mIndex := 1 to High(AHits) do
  begin
    if AHits[mIndex].Source.Known and (AHits[mIndex].Source.Stamp > AHits[0].Compiled.Stamp) then
    begin
      Exit(True);
    end;
  end;
end;

{ TUnitSourceAnalysis }

class function TUnitSourceAnalysis.WithoutSource(const AHits: TUnitHits): Boolean;
var
  mHit: TUnitHit;
begin
  Result := True;
  for mHit in AHits do
  begin
    if mHit.Source.Exists then
    begin
      Exit(False);
    end;
  end;
end;

class function TUnitSourceAnalysis.IssuesOf(const AHits: TUnitHits; AOwnUnit: Boolean): TUnitSourceIssues;
var
  mCount: Integer;
  mLibraryCompiledOnly: Boolean;
begin
  Result := [];
  // Ein Eintrag des Projekts mit Pfad gilt allein: Der Compiler sucht nicht weiter.
  if (Length(AHits) = 0) or (AHits[0].Origin = TUnitHitOrigin.ProjectFile) then
  begin
    Exit;
  end;
  CountRelevant(AHits, mCount, mLibraryCompiledOnly);
  if (mCount > 1) and not mLibraryCompiledOnly then
  begin
    Include(Result, TUnitSourceIssue.Multiple);
  end;
  if AOwnUnit and WithoutSource(AHits) and AHits[0].Compiled.Exists then
  begin
    Include(Result, TUnitSourceIssue.CompiledWithoutSource);
  end;
  if CompiledOlderThanLater(AHits) then
  begin
    Include(Result, TUnitSourceIssue.CompiledOlder);
  end;
end;

/// <summary>Trägt AName in ASeen ein; False, wenn er (ohne Beachtung der Schreibweise) schon darin steht.</summary>
function FirstTime(ASeen: TDictionary<string, Boolean>; const AName: string): Boolean;
begin
  Result := (Trim(AName) <> '') and not ASeen.ContainsKey(LowerCase(AName));
  if Result then
  begin
    ASeen.Add(LowerCase(AName), True);
  end;
end;

/// <summary>Fundorte und Auffälligkeiten von AName; False, wenn die Unit nirgends liegt.</summary>
function EntryOf(const AHits: IUnitHits; const AName: string; out AEntry: TUnitSourceEntry): Boolean;
begin
  AEntry := Default(TUnitSourceEntry);
  AEntry.UnitName := AName;
  AEntry.Hits := AHits.Hits(AName);
  Result := Length(AEntry.Hits) > 0;
  if Result then
  begin
    AEntry.Issues := TUnitSourceAnalysis.IssuesOf(AEntry.Hits, TUnitSourceAnalysis.WithoutSource(AEntry.Hits) and
      AHits.IsOwnUnit(AName));
  end;
end;

class function TUnitSourceAnalysis.Analyze(const AHits: IUnitHits; const AUnits: TArray<string>; AAll: Boolean)
  : TUnitSourceReport;
var
  mEntries: TList<TUnitSourceEntry>;
  mSeen: TDictionary<string, Boolean>;
  mEntry: TUnitSourceEntry;
  mName: string;
begin
  Result := Default(TUnitSourceReport);
  Result.ProjectFile := AHits.Project.FileName;
  Result.Config := AHits.Project.Config;
  Result.Platform := AHits.Project.Platform;
  Result.OpenFolders := AHits.OpenFolders;
  mEntries := TList<TUnitSourceEntry>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mName in AUnits do
    begin
      if FirstTime(mSeen, mName) and EntryOf(AHits, mName, mEntry) then
      begin
        Inc(Result.Examined);
        if mEntry.Issues <> [] then
        begin
          Inc(Result.IssueCount);
        end;
        if AAll or (mEntry.Issues <> []) then
        begin
          mEntries.Add(mEntry);
        end;
      end;
    end;
    mEntries.Sort(TComparer<TUnitSourceEntry>.Construct(
      function(const A, B: TUnitSourceEntry): Integer
      begin
        Result := CompareText(A.UnitName, B.UnitName);
      end));
    Result.Entries := mEntries.ToArray;
  finally
    mSeen.Free;
    mEntries.Free;
  end;
end;

end.
