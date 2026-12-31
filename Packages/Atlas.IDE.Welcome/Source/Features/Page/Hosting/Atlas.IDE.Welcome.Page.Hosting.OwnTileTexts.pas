/// <summary>Texte der Optionsseite „Eigene Kacheln“ und des Dialogs „Kachel bearbeiten“, zweisprachig.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807): Beschriftungen, Spaltentexte der Tabelle, Einträge der Auswahllisten,
/// Vorschau und Hinweise. Die Texte der Kacheln selbst stehen in Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts. Die
/// Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts;

{$SCOPEDENUMS ON}

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Kennung eines Textes; Label… stehen vor einem Feld, Missing… sagt, was für „OK“ noch fehlt.</summary>
  TAtlasOwnTileEditTextId = (
    KindQuery, KindNote, KindLinks, KindNumbers, SectionHint, ColumnShow, ColumnTitle, ColumnType, ColumnSource,
    ColumnRefresh, ColumnSavedIn, ButtonNew, ButtonEdit, ButtonCopy, ButtonRemove, ButtonUp, ButtonDown,
    NoteUnreadable, NoteTooMany, NoteNoRoom, NoteFull, NoteTeam, SourceWith, SourceSaved, SourceNamed, SourceLine,
    SourceLines, SourceEntry, SourceEntries, SourceProject, RefreshMinutes, RefreshNever, RefreshBuild, SavedInMe,
    SavedInProject, SaveInMe, SaveInProject, CopyTitle, NewNumbers, DialogTitle, LabelTitle, LabelType,
    LabelConnection, LabelQuery, LabelRows, LabelRefresh, LabelSaveIn, LabelPreview, LabelText, LabelAddress,
    LabelCommand, LabelCaption,
    QueryHint, QueryLoading, NoTracker, ProjectTracker, WithProvider, QuerySaved, QueryNamed, NoteHint,
    NumbersHint, ColumnCaption, ColumnTarget, ButtonAddUrl, ButtonAddCommand, LinksHint, LinksKeys, LinkUrlTitle,
    LinkCommandTitle, CommandPrompt, CommandTarget, PreviewLoading, PreviewNone, PreviewOne, PreviewMany,
    PreviewMore, PreviewFailed, PreviewError, MissingTitle, MissingQuery, MissingRows, MissingText, MissingLinks,
    MissingAddress, ReadOnly);

  /// <summary>Texte lesen und aus den Angaben einer Kachel zusammensetzen.</summary>
  TAtlasOwnTileEditTexts = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasOwnTileEditTextId): string; static;
    /// <summary>Text AId mit den Werten AArgs.</summary>
    class function Fmt(AId: TAtlasOwnTileEditTextId; const AArgs: array of const): string; static;
    /// <summary>Name der Art AKind.</summary>
    class function Kind(AKind: TAtlasOwnTileKind): string; static;
    /// <summary>Hinweis unter den Knöpfen: was „Neu ▾“ anbietet.</summary>
    class function KindsLine: string; static;
    /// <summary>Hinweis, dass mehr Kacheln eingeschaltet sind, als die Seite zeigt.</summary>
    class function TooManyShown: string; static;
    /// <summary>Meldung, dass für eine weitere Kachel auf der Seite kein Platz ist.</summary>
    class function NoRoom: string; static;
    /// <summary>Titel einer neuen Kachel; '' bei einer Abfrage: Dort gilt der Name der Abfrage.</summary>
    class function NewTitle(AKind: TAtlasOwnTileKind): string; static;
    /// <summary>Spalte „Quelle“: Abfrage samt Verbindung, Zahl der Zeilen bzw. Einträge, aktives Projekt.</summary>
    class function Source(const ATile: TAtlasOwnTile): string; static;
    /// <summary>Spalte „Aktualisierung“.</summary>
    class function Refresh(const ATile: TAtlasOwnTile): string; static;
    /// <summary>Spalte „Gespeichert bei“.</summary>
    class function SavedIn(ASource: TAtlasOwnTileSource): string; static;
    /// <summary>Feld „Speichern bei“ des Dialogs.</summary>
    class function SaveIn(ASource: TAtlasOwnTileSource): string; static;
    /// <summary>Eintrag der Verbindung AConnection; ohne Namen der Tracker des Projekts.</summary>
    class function ConnectionCaption(const AConnection: TAtlasIssueQueryConnection): string; static;
    /// <summary>Eintrag der Abfrage AQuery, bei einer gespeicherten Suche mit Besitzer.</summary>
    class function QueryCaption(const AQuery: TAtlasIssueQueryRef): string; static;
    /// <summary>Spalte „Ziel“ des Knopfs ALink; ACommand ist die Beschriftung seines Befehls, '' = unbekannt.
    /// </summary>
    class function LinkTarget(const ALink: TAtlasOwnTileLink; const ACommand: string): string; static;
    /// <summary>Hinweis zu AMissing; '' bei None.</summary>
    class function Missing(AMissing: TAtlasOwnTileMissing): string; static;
    /// <summary>Vorschau: Zahl der Treffer und der erste, sonst der Grund.</summary>
    class function Preview(const AResult: TAtlasIssueQueryResult): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.OwnTiles.Store;

const
  cTexts: array[TAtlasLanguage, TAtlasOwnTileEditTextId] of string = (
    ('Abfrage',
     'Notiz',
     'Links',
     'Zahlen',
     'Eigene Kacheln stehen unter den eingebauten, bis du sie verschiebst. Globale Einträge gelten nur ' +
       'für dich; Einträge des Projekts (.atlas) sind hier nur lesbar.',
     'Anzeigen',
     'Titel',
     'Art',
     'Quelle',
     'Aktualisierung',
     'Gespeichert bei',
     'Neu ▾',
     'Bearbeiten …',
     'Kopieren',
     'Entfernen',
     'Hoch',
     'Runter',
     'Die gespeicherten Kacheln sind kein gültiges JSON und bleiben, wie sie sind. Neue gehen erst, wenn ' +
       'welcomePage.widgets.items berichtigt oder zurückgesetzt ist.',
     'Mehr als %d eigene Kacheln sind eingeschaltet; die Seite zeigt die ersten %d.',
     'Die Seite zeigt schon %d eigene Kacheln. Blende zuerst eine andere aus.',
     'Höchstens %d persönliche Kacheln. Für eine neue zuerst eine entfernen.',
     'Aus der .atlas des Projekts, nur lesbar. „Kopieren“ legt eine persönliche Kachel zum Ändern an.',
     '%s · %s',
     'Gespeicherte Suche „%s“',
     'Benannte Abfrage „%s“',
     '1 Zeile',
     '%d Zeilen',
     '1 Eintrag',
     '%d Einträge',
     'Aktives Projekt',
     '%d min',
     '–',
     'Beim Bauen',
     'Ich',
     'Projekt',
     'Ich (alle Projekte)',
     'Projekt (.atlas)',
     'Kopie von %s',
     'Atlas-Zahlen',
     'Kachel bearbeiten',
     'Titel',
     'Art',
     'Verbindung',
     'Abfrage',
     'Zeilen',
     'Aktualisieren alle',
     'Speichern bei',
     'Vorschau',
     'Text',
     'Adresse',
     'Befehl',
     'Beschriftung',
     'Zeigt die gespeicherten Suchen aus YouTrack und deine benannten Abfragen.',
     'Gespeicherte Suchen laden …',
     'Gerade ist kein Issue-Tracker eingerichtet. Die Kachel zeigt ihre Treffer, sobald es einen gibt.',
     'Tracker des Projekts',
     '%s (%s)',
     'Gespeicherte Suche: %s',
     'Benannte Abfrage: %s',
     'Markdown: „- [ ] “ am Zeilenanfang ergibt ein Kästchen zum Abhaken.',
     'Zeigt Fehler, Warnungen, Tests und TODOs des aktiven Projekts.',
     'Beschriftung',
     'Ziel',
     'Weblink …',
     'Befehl ▾',
     'Nur Links mit http(s) und Atlas-Befehle. Programme werden nicht gestartet.',
     'Doppelklick oder F2 ändert einen Eintrag.',
     'Weblink',
     'Atlas-Befehl',
     'Befehl suchen:',
     'Atlas-Befehl: %s',
     'Lädt …',
     'Keine Issues',
     '1 Issue · erstes: %s',
     '%d Issues · erstes: %s',
     'Mehr als %d Issues · erstes: %s',
     'Nicht geladen.',
     'Nicht geladen: %s',
     'Titel fehlt.',
     'Abfrage wählen.',
     'Zeilen: %d bis %d.',
     'Text fehlt.',
     'Mindestens einen Weblink oder Befehl aufnehmen.',
     'Adresse mit http:// oder https:// angeben.',
     'Aus der .atlas des Projekts, hier nur lesbar. „Kopieren“ in den Optionen legt eine persönliche ' +
       'Kachel an.'),
    ('Query',
     'Note',
     'Links',
     'Numbers',
     'Own tiles appear below the built-in ones until you drag them. Global entries are saved for you; ' +
       'entries of the project (.atlas) are read-only here.',
     'Show',
     'Title',
     'Type',
     'Source',
     'Refresh',
     'Saved in',
     'New ▾',
     'Edit …',
     'Copy',
     'Remove',
     'Up',
     'Down',
     'The stored tiles are not valid JSON and stay as they are. New tiles need welcomePage.widgets.items ' +
       'to be corrected or reset first.',
     'More than %d own tiles are switched on; the page shows the first %d.',
     'The page already shows %d own tiles. Hide another one first.',
     'At most %d personal tiles. Remove one before adding another.',
     'From the .atlas of the project, read-only. “Copy” creates a personal tile you can edit.',
     '%s · %s',
     'Saved search “%s”',
     'Named query “%s”',
     '1 line',
     '%d lines',
     '1 entry',
     '%d entries',
     'Current project',
     '%d min',
     '–',
     'On build',
     'Me',
     'Project',
     'Me (all projects)',
     'Project (.atlas)',
     'Copy of %s',
     'Atlas numbers',
     'Edit tile',
     'Title',
     'Type',
     'Connection',
     'Query',
     'Rows shown',
     'Refresh every',
     'Save in',
     'Preview',
     'Text',
     'Address',
     'Command',
     'Caption',
     'Lists the saved searches of YouTrack and your named queries.',
     'Loading the saved searches …',
     'No issue tracker is set up at the moment. The tile shows its hits as soon as there is one.',
     'Tracker of the project',
     '%s (%s)',
     'Saved search: %s',
     'Named query: %s',
     'Markdown: “- [ ] ” at the start of a line makes a box you can tick.',
     'Shows errors, warnings, tests and TODOs of the active project.',
     'Caption',
     'Target',
     'Add web link …',
     'Add command ▾',
     'Only http(s) links and Atlas commands. Programs are not started.',
     'Double-click or F2 changes an entry.',
     'Web link',
     'Atlas command',
     'Search for a command:',
     'Atlas command: %s',
     'Loading …',
     'No issues',
     '1 issue · first: %s',
     '%d issues · first: %s',
     'More than %d issues · first: %s',
     'Could not load.',
     'Could not load: %s',
     'Enter a title.',
     'Choose a query.',
     'Rows shown: %d to %d.',
     'Enter a text.',
     'Add at least one web link or command.',
     'Enter an address starting with http:// or https://.',
     'From the .atlas of the project, read-only here. “Copy” in the options creates a personal tile.'));

/// <summary>AOne bei genau einem, sonst AMany mit der Zahl ACount.</summary>
function Counted(ACount: Integer; AOne, AMany: TAtlasOwnTileEditTextId): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasOwnTileEditTexts.Text(AOne);
  end
  else
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(AMany, [ACount]);
  end;
end;

/// <summary>Zeilen von AText (mit #10) ohne Umbrüche am Ende.</summary>
function LineCount(const AText: string): Integer;
var
  mText: string;
begin
  Result := 0;
  mText := AText.TrimRight([#10]);
  if mText <> '' then
  begin
    Result := Integer(Length(mText.Split([#10])));
  end;
end;

/// <summary>Abfrage von ATile, mit Verbindung davor.</summary>
function QuerySource(const ATile: TAtlasOwnTile): string;
begin
  if ATile.SavedId <> '' then
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.SourceSaved, [ATile.Query]);
  end
  else
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.SourceNamed, [ATile.Query]);
  end;
  if ATile.Connection <> '' then
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.SourceWith, [ATile.Connection, Result]);
  end;
end;

/// <summary>Zahl der Treffer in AResult und der erste.</summary>
function HitsPreview(const AResult: TAtlasIssueQueryResult): string;
var
  mFirst: string;
begin
  if Length(AResult.Items) = 0 then
  begin
    Exit(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.PreviewNone));
  end;
  mFirst := Trim(AResult.Items[0].Key + ' ' + AResult.Items[0].Title);
  if AResult.More then
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.PreviewMore, [AResult.Total, mFirst]);
  end
  else if AResult.Total = 1 then
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.PreviewOne, [mFirst]);
  end
  else
  begin
    Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.PreviewMany, [AResult.Total, mFirst]);
  end;
end;

{ TAtlasOwnTileEditTexts }

class function TAtlasOwnTileEditTexts.Text(AId: TAtlasOwnTileEditTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOwnTileEditTexts.Fmt(AId: TAtlasOwnTileEditTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasOwnTileEditTexts.Kind(AKind: TAtlasOwnTileKind): string;
const
  cKinds: array[TAtlasOwnTileKind] of TAtlasOwnTileEditTextId = (TAtlasOwnTileEditTextId.KindQuery,
    TAtlasOwnTileEditTextId.KindNote, TAtlasOwnTileEditTextId.KindLinks, TAtlasOwnTileEditTextId.KindNumbers);
begin
  Result := Text(cKinds[AKind]);
end;

class function TAtlasOwnTileEditTexts.KindsLine: string;
var
  mKind: TAtlasOwnTileKind;
begin
  Result := '';
  for mKind := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
  begin
    if Result <> '' then
    begin
      Result := Result + ' · ';
    end;
    Result := Result + Kind(mKind);
  end;
  Result := Text(TAtlasOwnTileEditTextId.ButtonNew) + ': ' + Result;
end;

class function TAtlasOwnTileEditTexts.TooManyShown: string;
begin
  Result := Fmt(TAtlasOwnTileEditTextId.NoteTooMany, [TAtlasOwnTiles.cMaxTiles, TAtlasOwnTiles.cMaxTiles]);
end;

class function TAtlasOwnTileEditTexts.NoRoom: string;
begin
  Result := Fmt(TAtlasOwnTileEditTextId.NoteNoRoom, [TAtlasOwnTiles.cMaxTiles]);
end;

class function TAtlasOwnTileEditTexts.NewTitle(AKind: TAtlasOwnTileKind): string;
begin
  case AKind of
    TAtlasOwnTileKind.Query:
      Result := '';
    TAtlasOwnTileKind.Numbers:
      Result := Text(TAtlasOwnTileEditTextId.NewNumbers);
  else
    Result := Kind(AKind);
  end;
end;

class function TAtlasOwnTileEditTexts.Source(const ATile: TAtlasOwnTile): string;
begin
  case ATile.Kind of
    TAtlasOwnTileKind.Query:
      Result := QuerySource(ATile);
    TAtlasOwnTileKind.Note:
      Result := Counted(LineCount(ATile.Text), TAtlasOwnTileEditTextId.SourceLine,
        TAtlasOwnTileEditTextId.SourceLines);
    TAtlasOwnTileKind.Links:
      Result := Counted(Integer(Length(ATile.Links)), TAtlasOwnTileEditTextId.SourceEntry,
        TAtlasOwnTileEditTextId.SourceEntries);
  else
    Result := Text(TAtlasOwnTileEditTextId.SourceProject);
  end;
end;

class function TAtlasOwnTileEditTexts.Refresh(const ATile: TAtlasOwnTile): string;
begin
  case ATile.Kind of
    TAtlasOwnTileKind.Query:
      Result := Fmt(TAtlasOwnTileEditTextId.RefreshMinutes, [ATile.RefreshMinutes]);
    TAtlasOwnTileKind.Numbers:
      Result := Text(TAtlasOwnTileEditTextId.RefreshBuild);
  else
    Result := Text(TAtlasOwnTileEditTextId.RefreshNever);
  end;
end;

class function TAtlasOwnTileEditTexts.SavedIn(ASource: TAtlasOwnTileSource): string;
begin
  Result := Text(TAtlasOwnTileEditTextId.SavedInMe);
  if ASource = TAtlasOwnTileSource.Team then
  begin
    Result := Text(TAtlasOwnTileEditTextId.SavedInProject);
  end;
end;

class function TAtlasOwnTileEditTexts.SaveIn(ASource: TAtlasOwnTileSource): string;
begin
  Result := Text(TAtlasOwnTileEditTextId.SaveInMe);
  if ASource = TAtlasOwnTileSource.Team then
  begin
    Result := Text(TAtlasOwnTileEditTextId.SaveInProject);
  end;
end;

class function TAtlasOwnTileEditTexts.ConnectionCaption(const AConnection: TAtlasIssueQueryConnection): string;
begin
  Result := AConnection.Name;
  if Result = '' then
  begin
    Result := Text(TAtlasOwnTileEditTextId.ProjectTracker);
  end
  else if AConnection.Provider <> '' then
  begin
    Result := Fmt(TAtlasOwnTileEditTextId.WithProvider, [Result, AConnection.Provider]);
  end;
end;

class function TAtlasOwnTileEditTexts.QueryCaption(const AQuery: TAtlasIssueQueryRef): string;
begin
  if AQuery.Kind = TAtlasIssueQueryKind.Named then
  begin
    Exit(Fmt(TAtlasOwnTileEditTextId.QueryNamed, [AQuery.Name]));
  end;
  Result := Fmt(TAtlasOwnTileEditTextId.QuerySaved, [AQuery.Name]);
  if AQuery.Owner <> '' then
  begin
    Result := Fmt(TAtlasOwnTileEditTextId.WithProvider, [Result, AQuery.Owner]);
  end;
end;

class function TAtlasOwnTileEditTexts.LinkTarget(const ALink: TAtlasOwnTileLink; const ACommand: string): string;
begin
  Result := ALink.Target;
  if ALink.Kind = TAtlasOwnTileLinkKind.Command then
  begin
    if ACommand <> '' then
    begin
      Result := ACommand;
    end;
    Result := Fmt(TAtlasOwnTileEditTextId.CommandTarget, [Result]);
  end;
end;

class function TAtlasOwnTileEditTexts.Missing(AMissing: TAtlasOwnTileMissing): string;
begin
  case AMissing of
    TAtlasOwnTileMissing.Title:
      Result := Text(TAtlasOwnTileEditTextId.MissingTitle);
    TAtlasOwnTileMissing.Query:
      Result := Text(TAtlasOwnTileEditTextId.MissingQuery);
    TAtlasOwnTileMissing.Rows:
      Result := Fmt(TAtlasOwnTileEditTextId.MissingRows,
        [TAtlasOwnTiles.cMinRows, TAtlasOwnTiles.cMaxRows]);
    TAtlasOwnTileMissing.Text:
      Result := Text(TAtlasOwnTileEditTextId.MissingText);
    TAtlasOwnTileMissing.Links:
      Result := Text(TAtlasOwnTileEditTextId.MissingLinks);
  else
    Result := '';
  end;
end;

class function TAtlasOwnTileEditTexts.Preview(const AResult: TAtlasIssueQueryResult): string;
begin
  if AResult.Outcome = TAtlasIssueQueryOutcome.Loaded then
  begin
    Result := HitsPreview(AResult);
  end
  else if AResult.ErrorText = '' then
  begin
    Result := Text(TAtlasOwnTileEditTextId.PreviewFailed);
  end
  else
  begin
    Result := Fmt(TAtlasOwnTileEditTextId.PreviewError, [AResult.ErrorText]);
  end;
end;

end.
