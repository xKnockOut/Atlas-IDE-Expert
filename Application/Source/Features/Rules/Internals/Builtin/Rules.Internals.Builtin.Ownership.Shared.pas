/// <summary>Gemeinsame Teile der Besitzregeln.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Ownership (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Ownership.Shared;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TOwnershipText = (RemoveFree, InsteadOfFree, OwnsElements, OwnsValues, DoubleFree, DoubleFreeList, AssignAndFree,
    Lost, MoveBeforeInherited, InAfterConstruction, InConstructor, SelfInterface, SelfAfterConstruction,
    OwnedFreedTitle, LostTitle, SelfInterfaceTitle, InsteadOfRemove, AssignmentTo);

const
  cTexts: array[TOwnershipText] of TAtlasText = (
    (De: 'Free entfernen'; En: 'Remove Free'),
    (De: '%s statt Free'; En: '%s instead of Free'),
    (De: 'seine Elemente (OwnsObjects)'; En: 'its elements (OwnsObjects)'),
    (De: 'seine Werte (doOwnsValues)'; En: 'its values (doOwnsValues)'),
    (De: '%s besitzt %s; %s gibt das Element ein zweites Mal frei.';
     En: '%s owns %s; %s releases the element a second time.'),
    (De: '%s besitzt %s; die Liste gibt das Element beim Freigeben ein zweites Mal frei.';
     En: '%s owns %s; the list releases the element a second time when it is released.'),
    (De: 'An %s zuweisen und in try/finally freigeben'; En: 'Assign to %s and release in try/finally'),
    (De: 'Das erzeugte %s wird nirgends gespeichert und nie freigegeben (Speicherleck).';
     En: 'The created %s is stored nowhere and never released (memory leak).'),
    (De: 'Vor inherited verschieben'; En: 'Move before inherited'),
    (De: 'in AfterConstruction'; En: 'in AfterConstruction'),
    (De: 'im Konstruktor'; En: 'in the constructor'),
    (De: 'Self wird %s als Interface übergeben; die eigene Referenzzählung von %s gibt das Objekt frei, sobald der ' +
      'Zähler danach auf 0 fällt.';
     En: 'Self is passed as interface %s; the own reference counting of %s releases the object as soon as the ' +
      'counter then drops to 0.'),
    (De: 'Self wird nach inherited AfterConstruction als Interface übergeben; fällt der Zähler danach auf 0, ist das ' +
      'Objekt schon freigegeben.';
     En: 'Self is passed as interface after inherited AfterConstruction; if the counter then drops to 0, the object ' +
      'is already released.'),
    (De: 'Element einer besitzenden Liste zusätzlich freigegeben';
     En: 'Element of an owning list released additionally'),
    (De: 'Objekt erzeugt und sofort verloren'; En: 'Object created and lost immediately'),
    (De: 'Self als Interface im Konstruktor weitergegeben'; En: 'Self passed on as interface in the constructor'),
    (De: '%s statt Remove'; En: '%s instead of Remove'),
    (De: 'die Zuweisung an %s[…]'; En: 'the assignment to %s[…]'));

{$SCOPEDENUMS OFF}

/// <summary>Symbole der Datei (über AAncestry) und des Index mit dem Namen AName.</summary>
function LocalAndIndexSymbols(AAncestry: TAncestry; const AIndex: ISymbolIndex;
  const AName: string): TArray<TIndexSymbol>;

implementation


/// <summary>Symbole der Datei (über AAncestry) und des Index mit dem Namen AName.</summary>
function LocalAndIndexSymbols(AAncestry: TAncestry; const AIndex: ISymbolIndex;
  const AName: string): TArray<TIndexSymbol>;
var
  mSymbol: TIndexSymbol;
  mLocation: TSymbolLocation;
begin
  Result := nil;
  for mSymbol in AAncestry.Local.Symbols do
  begin
    if SameText(mSymbol.Name, AName) then
    begin
      Result := Result + [mSymbol];
    end;
  end;
  if AIndex <> nil then
  begin
    for mLocation in AIndex.FindSymbols(AName) do
    begin
      Result := Result + [mLocation.Symbol];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Ownership.Shared', cTexts);

end.
