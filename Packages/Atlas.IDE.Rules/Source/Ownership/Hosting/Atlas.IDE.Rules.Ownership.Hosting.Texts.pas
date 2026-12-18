/// <summary>Oberflächentexte der Marke „Wer gibt das frei?“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Marke „Wer gibt das frei?“ (#1877).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.Ownership.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesOwnershipTextId = (
    OwnershipDestroy, OwnershipFinally, OwnershipFreed, OwnershipFreedIn, OwnershipOwner, OwnershipOwnedList,
    OwnershipInterface, OwnershipReturned, OwnershipPassed, OwnershipPassedSomewhere, OwnershipUnknown,
    OwnershipNever, OwnershipOwnsElements, OwnershipElementsOwned, OwnershipWhyDestroy, OwnershipWhyFinally,
    OwnershipWhyFreed, OwnershipWhyOwner, OwnershipWhyOwnedList, OwnershipWhyInterface, OwnershipWhyReturned,
    OwnershipWhyPassed, OwnershipWhyUnknown, OwnershipWhyNever, OwnershipWhyOwnsElements, OwnershipWhyElementsOwned,
    OwnershipTipTitle, OwnershipTipJump, OwnershipFreedBy, OwnershipTakenBy, OwnershipLent, OwnershipWhyFreedBy,
    OwnershipWhyTakenBy, OwnershipWhyLent);

  TAtlasRulesOwnershipStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesOwnershipTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesOwnershipTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesOwnershipTextId] of string = (
    ('frei in Destroy, Z. %d',
     'frei in finally, Z. %d',
     'frei, Z. %d',
     'frei in %s, Z. %d',
     'Owner %s',
     'gehört %s',
     'Referenzzählung',
     'an Aufrufer zurückgegeben',
     'weitergegeben an %s',
     'weitergegeben',
     'unklar',
     'nie freigegeben',
     ' · besitzt Elemente',
     ' · Elemente gehören %s',
     'Der Destructor Destroy der Klasse gibt das Feld frei.',
     'Der finally-Block derselben Routine gibt das Objekt frei, auch bei einer Exception.',
     'Freigegeben, aber nicht in Destroy bzw. finally: Bei einer Exception oder auf einem anderen Weg kann ' +
     'die Freigabe ausbleiben.',
     'Der Owner im Konstruktor gibt die Komponente mit sich frei.',
     'Die Liste besitzt ihre Elemente (OwnsObjects) und gibt sie frei.',
     'Über ein Interface gehalten: Die Referenzzählung gibt das Objekt frei.',
     'Das Objekt geht an den Aufrufer (Result, out-Parameter oder Exit); er muss es freigeben.',
     'An einen Aufruf oder ein anderes Ziel weitergegeben; ob dort freigegeben wird, lässt sich nicht sicher ' +
     'sagen (virtuelle Methode, Ziel unbekannt, Methodenzeiger oder Rumpf ohne Quelltext).',
     'In dieser Unit ist keine Freigabe erkennbar, und keine Leck-Regel meldet die Stelle.',
     'Die Leck-Regel %s meldet diese Stelle:',
     'Die Liste gibt ihre Elemente selbst frei (OwnsObjects).',
     'Die Elemente gehören der besitzenden Liste %s; diese Liste gibt sie nicht frei.',
     'Wer gibt %s frei?',
     'Klick springt zur Freigabe in Zeile %d.',
     'frei in %s',
     'übernommen von %s',
     'nur geliehen an %s',
     'Die gerufene Routine gibt das Objekt frei; Atlas hat ihren Rumpf geprüft, auch in einer anderen Unit.',
     'Die gerufene Routine übernimmt das Objekt (Feld, Liste, Rückgabe …); freigeben muss es danach ihr Besitzer.',
     'Die gerufene Routine liest bzw. füllt das Objekt nur und gibt es nicht frei; freigeben muss es weiter ' +
     'diese Routine.'),
    ('freed in Destroy, line %d',
     'freed in finally, line %d',
     'freed, line %d',
     'freed in %s, line %d',
     'owner %s',
     'owned by %s',
     'reference counted',
     'returned to the caller',
     'passed to %s',
     'passed on',
     'unclear',
     'never freed',
     ' · owns its elements',
     ' · elements owned by %s',
     'The destructor Destroy of the class frees the field.',
     'The finally block of the same routine frees the object, even on an exception.',
     'Freed, but not in Destroy or finally: on an exception or another path the release can be skipped.',
     'The owner passed to the constructor frees the component together with itself.',
     'The list owns its elements (OwnsObjects) and frees them.',
     'Held through an interface: reference counting frees the object.',
     'The object goes to the caller (Result, out parameter or Exit); the caller has to free it.',
     'Passed to a call or another target; whether it is freed there cannot be told for sure (virtual method, ' +
     'unknown target, method pointer or body without source).',
     'No release is visible in this unit, and no leak rule reports this place.',
     'The leak rule %s reports this place:',
     'The list frees its elements itself (OwnsObjects).',
     'The elements belong to the owning list %s; this list does not free them.',
     'Who frees %s?',
     'Click jumps to the release in line %d.',
     'freed in %s',
     'taken over by %s',
     'only lent to %s',
     'The called routine frees the object; Atlas checked its body, also in another unit.',
     'The called routine takes over the object (field, list, result …); its owner has to free it afterwards.',
     'The called routine only reads or fills the object and does not free it; this routine still has to free ' +
     'it.'));

{ TAtlasRulesOwnershipStrings }

class function TAtlasRulesOwnershipStrings.Text(AId: TAtlasRulesOwnershipTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesOwnershipStrings.Fmt(AId: TAtlasRulesOwnershipTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
