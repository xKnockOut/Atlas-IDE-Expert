/// <summary>Oberflächentexte des Fensters „Atlas-Formularvergleich“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Atlas-Formularvergleich“ (#2583) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.FormCompare.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Ansichtstexte.</summary>
  TAtlasFormCompareTextId = (
    Caption, TextCompare, Refresh, BaseWorkingCopy, BaseBranch, BaseRevision, NameHint, SearchHint, Heading,
    HeadingWorkingCopy, HeadingBranch, HeadingRevision, ColComponent, ColChange, ColOld, ColNew, KindAdded,
    KindRemoved, KindRenamed, KindMoved, KindTypeChanged, Positions, DataChanged, DataOnly, NoChanges, OneChange,
    ManyChanges, PositionsJoined, InheritedNote, Before, After, Keys, NoForm, NameMissing, Loading, NoVcs, NoServer,
    NoAnswer, NoVersion, NoMatch, NotSelected, TimedOut, LoginNeeded, Unreadable,
    BaseUnknown, VersionUnread, VersionBroken);

  /// <summary>Ansichtstexte des Formularvergleichs.</summary>
  TAtlasFormCompareTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasFormCompareTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasFormCompareTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasFormCompareTextId] of string = (
    ('Atlas-Formularvergleich',
     'Textvergleich …',
     'Aktualisieren',
     'Letzter Stand (HEAD/BASE)',
     'Branch',
     'Revision',
     'Name des Branchs oder Revision',
     'Komponente, Eigenschaft oder Wert suchen',
     '%s · Arbeitskopie ↔ %s',
     'HEAD/BASE',
     'Branch %s',
     'Revision %s',
     'Komponente',
     'Änderung',
     'Vorher',
     'Nachher',
     'neu',
     'entfernt',
     'umbenannt',
     'verschoben',
     'Klasse geändert',
     '%d Positionen',
     'geändert (%s → %s)',
     'Binärdaten (%s)',
     'Keine Änderungen an Komponenten',
     '1 Änderung',
     '%d Änderungen',
     '%d Positionszeilen zusammengefasst',
     'Geerbte Komponenten (inherited) speichern nur Abweichungen vom Vorfahr: Verglichen werden die gespeicherten ' +
       'Werte.',
     'Vorher:',
     'Nachher:',
     'Enter im Designer zeigen bzw. Positionen aufklappen · Strg+T Textvergleich · F5 aktualisieren',
     'Kein Formular geöffnet. Öffnen Sie eine Unit mit Formular und wählen Sie „Aktualisieren“.',
     'Wählen Sie einen Branch oder geben Sie eine Revision ein.',
     'Das Formular wird verglichen …',
     'Für dieses Formular gibt es keine Arbeitskopie, oder die Versionsverwaltung ist ausgeschaltet.',
     'Der Atlas-Server läuft nicht.',
     'Der Atlas-Server hat nicht geantwortet.',
     'Das Formular gibt es in diesem Stand nicht: %s.',
     'Keine Änderung passt zur Suche.',
     'Die Komponente %s ließ sich im Designer nicht zeigen.',
     'Die Versionsverwaltung hat nicht rechtzeitig geantwortet.',
     'Der Server verlangt Zugangsdaten. Anmelden können Sie sich in den Optionen auf der Seite Versionsverwaltung.',
     'Eine der beiden Fassungen lässt sich nicht als Formular lesen. „Textvergleich …“ zeigt die Unterschiede.',
     'Der Stand wurde nicht gefunden: %s.',
     'Die Versionsverwaltung konnte die Fassung nicht lesen: %s.',
     'Die binäre Fassung (%s) lässt sich nicht in Text umwandeln: %s'),
    ('Atlas form compare',
     'Text compare …',
     'Refresh',
     'Last state (HEAD/BASE)',
     'Branch',
     'Revision',
     'Branch name or revision',
     'Search component, property or value',
     '%s · working copy ↔ %s',
     'HEAD/BASE',
     'branch %s',
     'revision %s',
     'Component',
     'Change',
     'Before',
     'After',
     'added',
     'removed',
     'renamed',
     'moved',
     'class changed',
     '%d positions',
     'changed (%s → %s)',
     'binary data (%s)',
     'No changes to components',
     '1 change',
     '%d changes',
     '%d position lines summarized',
     'Inherited components store only what differs from the ancestor: the stored values are compared.',
     'Before:',
     'After:',
     'Enter show in the designer or expand positions · Ctrl+T text compare · F5 refresh',
     'No form open. Open a unit with a form and choose “Refresh”.',
     'Choose a branch or enter a revision.',
     'Comparing the form …',
     'There is no working copy for this form, or version control is switched off.',
     'The Atlas server is not running.',
     'The Atlas server did not answer.',
     'The form does not exist in this state: %s.',
     'No change matches the search.',
     'The component %s could not be shown in the designer.',
     'Version control did not answer in time.',
     'The server asks for credentials. You can sign in on the Version control page of the options.',
     'One of the two versions cannot be read as a form. “Text compare …” shows the differences.',
     'The state was not found: %s.',
     'Version control could not read the version: %s.',
     'The binary version (%s) cannot be converted to text: %s'));

{ TAtlasFormCompareTexts }

class function TAtlasFormCompareTexts.Text(AId: TAtlasFormCompareTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasFormCompareTexts.Fmt(AId: TAtlasFormCompareTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
