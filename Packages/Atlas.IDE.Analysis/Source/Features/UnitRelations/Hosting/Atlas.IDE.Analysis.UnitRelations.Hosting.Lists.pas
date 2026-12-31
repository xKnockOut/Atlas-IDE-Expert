/// <summary>Ansichtsmodell der Listen im Fenster „Unit-Beziehungen“ ohne Steuerelemente: filtern und
/// aufteilen.</summary>
/// <remarks>
/// Ansichtsmodell der Listen im Fenster „Unit-Beziehungen“ (#593) ohne Steuerelemente:
/// - Filter behält Einträge, deren Name den Text enthält, und die Vorfahren
///   solcher Einträge (im Baum über alle Ebenen); Groß-/Kleinschreibung zählt
///   nicht.
/// - SplitLibrary trennt „Verwendet“ in Projekt- und Bibliotheks-Units (RTL,
///   VCL, Fremdkomponenten): Das Fenster zeigt die Bibliothek abgeblendet in
///   einer eingeklappten Gruppe.
/// - SplitBySection trennt „Verwendet“ und „Wird verwendet von“ nach dem Abschnitt
///   des Eintrags in der verwendenden Unit (#554): Verwender über interface-uses geben
///   eine Änderung weiter, solche über implementation-uses nicht.
/// - Movable zählt die interface-Einträge, die nur im implementation-Teil
///   gebraucht werden (#554, „ins implementation-uses verschieben“).</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Lists;

interface

uses
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  TAtlasUnitRelationLists = class
  public
    /// <summary>Einträge, deren Name AText enthält, samt ihren Vorfahren; AText = '' gibt alles zurück.</summary>
    class function Filter(const AItems: TAtlasUnitRelationList; const AText: string): TAtlasUnitRelationList;
      static;
    /// <summary>Teilt AItems in Projekt- und Bibliotheks-Units, Reihenfolge bleibt.</summary>
    class procedure SplitLibrary(const AItems: TAtlasUnitRelationList; out AProject,
      ALibrary: TAtlasUnitRelationList); static;
    /// <summary>Teilt AItems nach dem Abschnitt des Eintrags (interface/implementation), Reihenfolge bleibt.
    /// </summary>
    class procedure SplitBySection(const AItems: TAtlasUnitRelationList; out AInterface,
      AImplementation: TAtlasUnitRelationList); static;
    /// <summary>Einträge in AItems (ohne Kinder), die sich ins implementation-uses verschieben lassen.</summary>
    class function Movable(const AItems: TAtlasUnitRelationList): Integer; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasUnitRelationLists }

class function TAtlasUnitRelationLists.Filter(const AItems: TAtlasUnitRelationList;
  const AText: string): TAtlasUnitRelationList;
var
  mIndex: Integer;
  mItem: TAtlasUnitRelation;
  mNeedle: string;
begin
  mNeedle := LowerCase(Trim(AText));
  if mNeedle = '' then
  begin
    Exit(AItems);
  end;
  Result := nil;
  for mIndex := 0 to High(AItems) do
  begin
    mItem := AItems[mIndex];
    mItem.Children := Filter(mItem.Children, mNeedle);
    if (Pos(mNeedle, LowerCase(mItem.Name)) > 0) or (mItem.Children <> nil) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class procedure TAtlasUnitRelationLists.SplitLibrary(const AItems: TAtlasUnitRelationList; out AProject,
  ALibrary: TAtlasUnitRelationList);
var
  mItem: TAtlasUnitRelation;
begin
  AProject := nil;
  ALibrary := nil;
  for mItem in AItems do
  begin
    if mItem.Library_ then
    begin
      ALibrary := ALibrary + [mItem];
    end
    else
    begin
      AProject := AProject + [mItem];
    end;
  end;
end;

class procedure TAtlasUnitRelationLists.SplitBySection(const AItems: TAtlasUnitRelationList; out AInterface,
  AImplementation: TAtlasUnitRelationList);
var
  mItem: TAtlasUnitRelation;
begin
  AInterface := nil;
  AImplementation := nil;
  for mItem in AItems do
  begin
    if mItem.InInterface then
    begin
      AInterface := AInterface + [mItem];
    end
    else
    begin
      AImplementation := AImplementation + [mItem];
    end;
  end;
end;

class function TAtlasUnitRelationLists.Movable(const AItems: TAtlasUnitRelationList): Integer;
var
  mItem: TAtlasUnitRelation;
begin
  Result := 0;
  for mItem in AItems do
  begin
    if mItem.OnlyImplementation and mItem.InInterface then
    begin
      Inc(Result);
    end;
  end;
end;

end.
