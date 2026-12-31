/// <summary>Ansichtstexte des Fensters „Atlas-Beiseitegelegt“ und des Beiseitelegens auf Deutsch und Englisch.
/// </summary>
/// <remarks>
/// Ansichtstexte der Ablage „Beiseitegelegt“ (#898). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf
/// liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Ansichtstexte.</summary>
  TAtlasShelfTextId = (
    Caption, Heading, HeadingNoGroup, ActionApply, ActionShowPlace, ActionRename, ActionDiscard, ActionUndo,
    ActionRefresh, ColMethod, ColPlace, ColTaken, ColName, NoMethod, SearchHint, Empty, NoMatch, SummaryOne, Summary,
    Keys, DetailsBase, DetailsRevision, RenameTitle, RenameLabel, EditAction, Taken, NotStored, NotRemoved, NotRenamed,
    NotUndone, FileMissing, Conflict, ConflictTitle, Applied, NotShown);

  /// <summary>Ansichtstexte der Ablage „Beiseitegelegt“.</summary>
  TAtlasShelfTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasShelfTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasShelfTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasShelfTextId] of string = (
    ('Atlas-Beiseitegelegt',
     'Beiseitegelegte Blöcke: %s',
     'Beiseitegelegte Blöcke ohne Projekt',
     'Wieder anwenden',
     'Stelle zeigen',
     'Umbenennen …',
     'Verwerfen',
     'Zurückholen',
     'Aktualisieren',
     'Methode',
     'Stelle',
     'Beiseitegelegt',
     'Name',
     '(außerhalb einer Methode)',
     'Methode, Datei, Name oder Quelltext suchen',
     'Noch nichts beiseitegelegt. Klicken Sie im Editor auf eine Änderungsmarke und dort auf „Beiseitelegen“.',
     'Kein Block passt zur Suche.',
     '1 Block',
     '%d Blöcke',
     'Enter = Wieder anwenden · Strg+O = Stelle zeigen · F2 = Umbenennen · Entf = Verwerfen · ' +
       'Strg+Z = Zurückholen · F5 = Aktualisieren',
     'Alter Stand: %s',
     'Revision %s',
     'Block umbenennen',
     'Name (leer = ohne):',
     'Block wieder anwenden',
     'Block beiseitegelegt: %s. Er steht unter Atlas › Versionsverwaltung › Beiseitegelegte Blöcke.',
     'Der Block lässt sich nicht speichern und bleibt deshalb im Quelltext. Einzelheiten stehen im Protokoll.',
     'Der Eintrag lässt sich nicht löschen. Einzelheiten stehen im Protokoll.',
     'Der Name lässt sich nicht speichern.',
     'Der Eintrag lässt sich nicht zurückholen. Einzelheiten stehen im Protokoll.',
     '%s gibt es nicht mehr. Der Block bleibt in der Liste.',
     'Die Stelle in %s hat sich geändert. Übernehmen Sie den Block aus dem Vergleich von Hand.',
     '%s: jetzt im Quelltext ↔ beiseitegelegter Block',
     'Wieder angewendet: %s, Zeile %d. „Zurückholen“ legt den Block erneut in die Liste.',
     '%s lässt sich nicht öffnen.'),
    ('Atlas Set Aside',
     'Blocks set aside: %s',
     'Blocks set aside without a project',
     'Apply again',
     'Show place',
     'Rename …',
     'Discard',
     'Bring back',
     'Refresh',
     'Method',
     'Place',
     'Set aside',
     'Name',
     '(outside of a method)',
     'Search method, file, name or source',
     'Nothing set aside yet. Click a change mark in the editor and then "Set aside".',
     'No block matches the search.',
     '1 block',
     '%d blocks',
     'Enter = apply again · Ctrl+O = show place · F2 = rename · Del = discard · Ctrl+Z = bring back · F5 = refresh',
     'Old version: %s',
     'Revision %s',
     'Rename block',
     'Name (empty = none):',
     'Apply block again',
     'Block set aside: %s. Find it under Atlas › Version control › Blocks set aside.',
     'The block cannot be saved and therefore stays in the source. The log has the details.',
     'The entry cannot be deleted. The log has the details.',
     'The name cannot be saved.',
     'The entry cannot be brought back. The log has the details.',
     '%s no longer exists. The block stays in the list.',
     'The place in %s has changed. Take the block over from the comparison by hand.',
     '%s: source now ↔ block set aside',
     'Applied again: %s, line %d. "Bring back" puts the block into the list again.',
     '%s cannot be opened.'));

{ TAtlasShelfTexts }

class function TAtlasShelfTexts.Text(AId: TAtlasShelfTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasShelfTexts.Fmt(AId: TAtlasShelfTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
