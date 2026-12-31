/// <summary>Quellen aus einer Optionsliste von Prüfregeln: Einträge der Form Typ.Mitglied oder Routinenname.</summary>
/// <remarks>
/// Quellen aus einer Optionsliste von Prüfregeln (nilSources von nil-result-dereferenced #3397, sources von
/// variant-null-to-scalar #3398): Ein Eintrag ist Typ.Mitglied (TJSONObject.GetValue) oder der Name einer freien
/// Routine der Bibliothek (FindControl). Der Vergleich mit der aufgelösten Deklaration nutzt den deklarierenden Typ,
/// eine eigene Methode gleichen Namens trifft also keinen Eintrag.
/// </remarks>
unit Rules.Internals.Builtin.MemberSources;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  /// <summary>Eine Quelle: TypeName.Member, TypeName = '' für eine freie Routine der Bibliothek.</summary>
  TMemberSource = record
    TypeName: string;
    Member: string;
  end;

  TMemberSources = class
  public
    /// <summary>Zerlegt die Einträge Typ.Mitglied bzw. Routine; leere Einträge entfallen.</summary>
    class function Parse(const AEntries: TArray<string>): TArray<TMemberSource>; static;
    /// <summary>Steht ein Eintrag mit dem Mitglied AMember (ohne Beachtung des Typs) in ASources?</summary>
    class function HasMember(const ASources: TArray<TMemberSource>; const AMember: string): Boolean; static;
    /// <summary>Meint die aufgelöste Deklaration ACandidate die Quelle ASource (Typ.Mitglied bzw. freie Routine einer
    /// Bibliotheks-Unit)? AIndex darf nil sein.</summary>
    class function Matches(const ASource: TMemberSource; const ACandidate: TResolvedSymbol;
      const AIndex: ISymbolIndex): Boolean; static;
    /// <summary>Trifft ACandidate irgendeinen Eintrag von ASources?</summary>
    class function MatchesAny(const ASources: TArray<TMemberSource>; const ACandidate: TResolvedSymbol;
      const AIndex: ISymbolIndex): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.LibraryUnits;

class function TMemberSources.Parse(const AEntries: TArray<string>): TArray<TMemberSource>;
var
  mEntry: string;
  mSource: TMemberSource;
  mDot: Integer;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    mDot := LastDelimiter('.', mEntry);
    mSource.TypeName := '';
    mSource.Member := Trim(mEntry);
    if mDot > 0 then
    begin
      mSource.TypeName := Trim(Copy(mEntry, 1, mDot - 1));
      mSource.Member := Trim(Copy(mEntry, mDot + 1, MaxInt));
    end;
    if mSource.Member <> '' then
    begin
      Result := Result + [mSource];
    end;
  end;
end;

class function TMemberSources.HasMember(const ASources: TArray<TMemberSource>; const AMember: string): Boolean;
var
  mSource: TMemberSource;
begin
  Result := False;
  for mSource in ASources do
  begin
    Result := Result or SameText(mSource.Member, AMember);
  end;
end;

class function TMemberSources.Matches(const ASource: TMemberSource; const ACandidate: TResolvedSymbol;
  const AIndex: ISymbolIndex): Boolean;
begin
  if not SameText(ASource.Member, ACandidate.Name) then
  begin
    Exit(False);
  end;
  if ASource.TypeName <> '' then
  begin
    Exit(SameText(ASource.TypeName, ACandidate.Container));
  end;
  Result := (ACandidate.Container = '') and TLibraryUnits.IsLibrary(AIndex, ACandidate.UnitName);
end;

class function TMemberSources.MatchesAny(const ASources: TArray<TMemberSource>; const ACandidate: TResolvedSymbol;
  const AIndex: ISymbolIndex): Boolean;
var
  mSource: TMemberSource;
begin
  Result := False;
  for mSource in ASources do
  begin
    Result := Result or Matches(mSource, ACandidate, AIndex);
  end;
end;

end.
