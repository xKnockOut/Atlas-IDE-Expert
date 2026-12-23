/// <summary>Oberflächentexte des Strukturvergleichs auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Betrachters „Atlas (Struktur)“ und seines Fensters (#3954) auf Deutsch und Englisch. Die
/// Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.StructureView.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Ansichtstexte.</summary>
  TAtlasStructureTextId = (
    ViewerName, Caption, TextCompare, SearchHint, Heading, ColElement, ColChange, Changed, Added, Removed, Moved,
    MovedToUnit, MovedToUnitAs, BodySame, BodyChanged, Renamed, OnePlace, ManyPlaces, NoChanges, OneChange, ManyChanges,
    Unchanged, DiffOf, PlacesOf, SameLines, Skipped, Keys, NothingYet, Loading, NoServer, NoAnswer, NotParsed,
    NotUnit, OnlyOther, AlsoOther, NotPascal, NoMatch, NotInNew, NotShown);

  /// <summary>Ansichtstexte des Strukturvergleichs.</summary>
  TAtlasStructureTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasStructureTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasStructureTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasStructureTextId] of string = (
    ('Atlas (Struktur)',
     'Atlas-Strukturvergleich',
     'Zeilenvergleich …',
     'Klasse oder Methode suchen',
     '%s · %s ↔ %s',
     'Element',
     'Änderung',
     'geändert (+%d −%d)',
     'neu',
     'entfernt',
     'in der Datei verschoben',
     'verschoben nach %s, %s',
     'verschoben nach %s als %s, %s',
     'Rumpf gleich',
     'Rumpf geändert',
     'umbenannt (+%d −%d)',
     'nur umbenannt, 1 Stelle',
     'nur umbenannt, %d Stellen',
     'Keine Änderungen an Klassen und Methoden',
     '1 Änderung',
     '%d Änderungen',
     '%d unverändert, ausgeblendet',
     'Zeilenunterschied von %s',
     'Stellen von %s',
     'Die Zeilen sind gleich.',
     '… %d gleiche Zeilen',
     'Enter Stelle im Editor zeigen · Strg+T Zeilenvergleich der ganzen Datei',
     'Wählen Sie im Reiter „Verlauf“ unter „Unterschiede“ den Betrachter „Atlas (Struktur)“.',
     'Beide Stände werden verglichen …',
     'Der Atlas-Server läuft nicht. Unten steht der Zeilenvergleich.',
     'Der Atlas-Server hat nicht geantwortet. Unten steht der Zeilenvergleich.',
     'Ein Stand enthält einen Syntaxfehler. Unten steht der Zeilenvergleich.',
     'Nach Struktur vergleicht Atlas nur Units, keine Projekte und Packages. Unten steht der Zeilenvergleich.',
     'Nur außerhalb von Klassen und Methoden geändert, etwa uses oder Direktiven. Unten steht der Zeilenvergleich.',
     'außerdem außerhalb von Klassen und Methoden geändert (Strg+T)',
     'Nach Struktur vergleicht Atlas nur Delphi-Quelltext. Unten steht der Zeilenvergleich.',
     'Kein Element passt zur Suche.',
     'Im neuen Stand gibt es %s nicht.',
     'Die Stelle ließ sich im Editor nicht zeigen.'),
    ('Atlas (structure)',
     'Atlas structure compare',
     'Line compare …',
     'Search class or method',
     '%s · %s ↔ %s',
     'Element',
     'Change',
     'changed (+%d −%d)',
     'added',
     'removed',
     'moved within the file',
     'moved to %s, %s',
     'moved to %s as %s, %s',
     'body unchanged',
     'body changed',
     'renamed (+%d −%d)',
     'renamed only, 1 place',
     'renamed only, %d places',
     'No changes to classes and methods',
     '1 change',
     '%d changes',
     '%d unchanged, hidden',
     'Line difference of %s',
     'Places of %s',
     'The lines are equal.',
     '… %d equal lines',
     'Enter show the place in the editor · Ctrl+T line compare of the whole file',
     'On the “History” tab, under “Diff”, choose the viewer “Atlas (structure)”.',
     'Comparing both versions …',
     'The Atlas server is not running. The line compare is shown below.',
     'The Atlas server did not answer. The line compare is shown below.',
     'One version contains a syntax error. The line compare is shown below.',
     'Atlas compares only units by structure, not projects and packages. The line compare is shown below.',
     'Changed only outside of classes and methods, such as uses or directives. The line compare is shown below.',
     'also changed outside of classes and methods (Ctrl+T)',
     'Atlas compares only Delphi source by structure. The line compare is shown below.',
     'No element matches the search.',
     'The new version does not contain %s.',
     'The place could not be shown in the editor.'));

{ TAtlasStructureTexts }

class function TAtlasStructureTexts.Text(AId: TAtlasStructureTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasStructureTexts.Fmt(AId: TAtlasStructureTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
