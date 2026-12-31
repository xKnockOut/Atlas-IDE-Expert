/// <summary>Oberflächentexte des Pfad-Editors auf Deutsch und Englisch, dazu Texte aus Zeilen und Änderungen.</summary>
/// <remarks>
/// Oberflächentexte des Pfad-Editors (#781) auf Deutsch und Englisch und die Texte, die aus Zeilen und Änderungen
/// entstehen (Zustand eines Eintrags, „steht in“, Zusammenfassung für die Fußzeile). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.PathEditor.Hosting.Texts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.Paths.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasPathEditorTextId = (
    TitleSearch, TitleLibrary, LevelBase, ColumnNumber, ColumnEntry, ColumnResolved, ColumnSources, ColumnBinaries,
    ColumnState, ColumnScope, StatePresent, StateMissing, StateOnlyBinary, StateEmpty, StateUnresolved,
    StateFromParent, StateDuplicate, ScopeAll, ScopeOnlyHere, ScopeSome, Add, Remove, MoveUp, MoveDown, MakeRelative,
    Edit, Paste, Copy, ShareSearch, ShareLibrary, RemoveAllSearch, RemoveAllLibrary, Apply, Cancel, Footer,
    SummaryNone, SummaryAdded, SummaryRemoved, SummaryReordered, SummaryLevels, PickFolder, EditTitle, EditPrompt,
    NoProject, NoLists, StoreFailed, SavedSearch, SavedLibrary, Unchanged, Copied, Pasted, NothingToPaste,
    NotRelative, Shared, RemovedEverywhere, NoPeers);

  TAtlasPathEditorStrings = class
  public const
    /// <summary>Trenner der Teile der Zusammenfassung.</summary>
    cPartSeparator = ', ';
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasPathEditorTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasPathEditorTextId; const AArgs: array of const): string; static;
    /// <summary>Titel des Fensters: beim Suchpfad mit dem Namen des Projekts.</summary>
    class function Title(AKind: TAtlasPathKind; const AProjectName: string): string; static;
    /// <summary>Zustand eines Eintrags für die Liste, bei einem Duplikat mit der Nummer des ersten.</summary>
    class function StateText(const AEntry: TAtlasPathEntry): string; static;
    /// <summary>„steht in“: alle, nur hier, „n von m“ Ebenen; leer ohne Gegenstücke.</summary>
    class function ScopeText(const ARow: TAtlasPathRow): string; static;
    /// <summary>Fußzeile: „2 hinzugefügt, 1 entfernt“; ohne Änderung „Keine Änderung.“.</summary>
    class function SummaryText(const ASummary: TAtlasPathSummary): string; static;
    /// <summary>Knopf „In alle … übernehmen“ je nach Liste.</summary>
    class function ShareText(AKind: TAtlasPathKind): string; static;
    /// <summary>Knopf „Aus allen … entfernen“ je nach Liste.</summary>
    class function RemoveAllText(AKind: TAtlasPathKind): string; static;
    /// <summary>Meldung nach dem Schreiben: nennt die Zusammenfassung.</summary>
    class function SavedText(AKind: TAtlasPathKind; const ASummary: TAtlasPathSummary): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasPathEditorTextId] of string = (
    ('Suchpfad bearbeiten: %s',
     'Bibliothekspfad bearbeiten (alle Plattformen der IDE)',
     'Basis',
     'Nr.',
     'Eintrag (wie gespeichert)',
     'Aufgelöster Pfad',
     '.pas',
     '.dcu/.dcp',
     'Zustand',
     'Steht in',
     'vorhanden',
     'fehlt',
     'nur .dcu/.dcp',
     'leer (keine Units)',
     'Makro unbekannt',
     'geerbt von der Ebene darüber',
     'doppelt (wie Nr. %d)',
     'alle',
     'nur hier',
     '%d von %d',
     'Hinzufügen …',
     'Entfernen',
     'Nach oben',
     'Nach unten',
     'Relativ machen',
     'Bearbeiten …',
     'Einfügen',
     'Kopieren',
     'In alle Konfigurationen übernehmen',
     'In alle Plattformen übernehmen',
     'Aus allen Konfigurationen entfernen',
     'Aus allen Plattformen entfernen',
     'Übernehmen',
     'Abbrechen',
     'Alt+↑/↓: verschieben · Entf: entfernen · F2: bearbeiten · Strg+V: Liste einfügen · Strg+C: kopieren',
     'Keine Änderung.',
     '%d hinzugefügt',
     '%d entfernt',
     'Reihenfolge geändert',
     'Ebenen: %d',
     'Ordner für den Pfad wählen',
     'Eintrag bearbeiten',
     'Pfad',
     'Suchpfad bearbeiten: Es ist kein Projekt geöffnet.',
     'Pfad bearbeiten: Die IDE liefert die Pfadlisten nicht.',
     'Pfad bearbeiten: Die Änderungen ließen sich nicht schreiben.',
     'Suchpfad geändert: %s. Das Projekt ist geändert; Strg+S speichert die .dproj.',
     'Bibliothekspfad geändert: %s. Die IDE merkt sich die Änderung beim Beenden.',
     'Pfad bearbeiten: Nichts geändert.',
     '%d Einträge kopiert.',
     '%d Einträge eingefügt.',
     'Die Zwischenablage enthält keinen Pfad.',
     'Dieser Eintrag lässt sich nicht relativ schreiben (Makro, schon relativ oder anderes Laufwerk).',
     'In %d weitere Ebenen übernommen.',
     'Aus %d Ebenen entfernt.',
     'Diese Ebene hat keine Gegenstücke.'),
    ('Edit search path: %s',
     'Edit library path (all platforms of the IDE)',
     'Base',
     'No.',
     'Entry (as stored)',
     'Resolved path',
     '.pas',
     '.dcu/.dcp',
     'State',
     'Present in',
     'present',
     'missing',
     'only .dcu/.dcp',
     'empty (no units)',
     'macro unknown',
     'inherited from the level above',
     'duplicate (same as no. %d)',
     'all',
     'only here',
     '%d of %d',
     'Add…',
     'Remove',
     'Move up',
     'Move down',
     'Make relative',
     'Edit…',
     'Paste',
     'Copy',
     'Apply to all configurations',
     'Apply to all platforms',
     'Remove from all configurations',
     'Remove from all platforms',
     'Apply',
     'Cancel',
     'Alt+↑/↓: move · Del: remove · F2: edit · Ctrl+V: paste list · Ctrl+C: copy',
     'No changes.',
     '%d added',
     '%d removed',
     'order changed',
     'Levels: %d',
     'Choose a folder for the path',
     'Edit entry',
     'Path',
     'Edit search path: no project is open.',
     'Edit path: the IDE does not provide the path lists.',
     'Edit path: the changes could not be written.',
     'Search path changed: %s. The project is modified; Ctrl+S saves the .dproj.',
     'Library path changed: %s. The IDE keeps the change when it exits.',
     'Edit path: nothing changed.',
     '%d entries copied.',
     '%d entries inserted.',
     'The clipboard holds no path.',
     'This entry cannot be written relative (macro, already relative or another drive).',
     'Applied to %d more levels.',
     'Removed from %d levels.',
     'This level has no counterparts.'));

class function TAtlasPathEditorStrings.Text(AId: TAtlasPathEditorTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasPathEditorStrings.Fmt(AId: TAtlasPathEditorTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasPathEditorStrings.Title(AKind: TAtlasPathKind; const AProjectName: string): string;
begin
  if AKind = TAtlasPathKind.Search then
  begin
    Result := Fmt(TAtlasPathEditorTextId.TitleSearch, [AProjectName]);
  end
  else
  begin
    Result := Text(TAtlasPathEditorTextId.TitleLibrary);
  end;
end;

class function TAtlasPathEditorStrings.StateText(const AEntry: TAtlasPathEntry): string;
begin
  case AEntry.State of
    TAtlasPathState.Present:
      Result := Text(TAtlasPathEditorTextId.StatePresent);
    TAtlasPathState.Missing:
      Result := Text(TAtlasPathEditorTextId.StateMissing);
    TAtlasPathState.OnlyBinary:
      Result := Text(TAtlasPathEditorTextId.StateOnlyBinary);
    TAtlasPathState.Empty:
      Result := Text(TAtlasPathEditorTextId.StateEmpty);
    TAtlasPathState.Unresolved:
      Result := Text(TAtlasPathEditorTextId.StateUnresolved);
  else
    Result := Text(TAtlasPathEditorTextId.StateFromParent);
  end;
  if AEntry.IsDuplicate then
  begin
    Result := Result + cPartSeparator + Fmt(TAtlasPathEditorTextId.StateDuplicate, [AEntry.DuplicateOf]);
  end;
end;

class function TAtlasPathEditorStrings.ScopeText(const ARow: TAtlasPathRow): string;
begin
  Result := '';
  if ARow.Peers = 0 then
  begin
    Exit;
  end;
  if ARow.InAllPeers then
  begin
    Result := Text(TAtlasPathEditorTextId.ScopeAll);
  end
  else if ARow.OnlyHere then
  begin
    Result := Text(TAtlasPathEditorTextId.ScopeOnlyHere);
  end
  else
  begin
    Result := Fmt(TAtlasPathEditorTextId.ScopeSome, [ARow.Having + 1, ARow.Peers + 1]);
  end;
end;

class function TAtlasPathEditorStrings.SummaryText(const ASummary: TAtlasPathSummary): string;
var
  mParts: TArray<string>;
begin
  if ASummary.IsEmpty then
  begin
    Exit(Text(TAtlasPathEditorTextId.SummaryNone));
  end;
  mParts := nil;
  if ASummary.Added > 0 then
  begin
    mParts := mParts + TArray<string>.Create(Fmt(TAtlasPathEditorTextId.SummaryAdded, [ASummary.Added]));
  end;
  if ASummary.Removed > 0 then
  begin
    mParts := mParts + TArray<string>.Create(Fmt(TAtlasPathEditorTextId.SummaryRemoved, [ASummary.Removed]));
  end;
  if ASummary.Reordered then
  begin
    mParts := mParts + TArray<string>.Create(Text(TAtlasPathEditorTextId.SummaryReordered));
  end;
  if ASummary.Levels > 1 then
  begin
    mParts := mParts + TArray<string>.Create(Fmt(TAtlasPathEditorTextId.SummaryLevels, [ASummary.Levels]));
  end;
  Result := string.Join(cPartSeparator, mParts);
end;

class function TAtlasPathEditorStrings.ShareText(AKind: TAtlasPathKind): string;
begin
  if AKind = TAtlasPathKind.Search then
  begin
    Result := Text(TAtlasPathEditorTextId.ShareSearch);
  end
  else
  begin
    Result := Text(TAtlasPathEditorTextId.ShareLibrary);
  end;
end;

class function TAtlasPathEditorStrings.RemoveAllText(AKind: TAtlasPathKind): string;
begin
  if AKind = TAtlasPathKind.Search then
  begin
    Result := Text(TAtlasPathEditorTextId.RemoveAllSearch);
  end
  else
  begin
    Result := Text(TAtlasPathEditorTextId.RemoveAllLibrary);
  end;
end;

class function TAtlasPathEditorStrings.SavedText(AKind: TAtlasPathKind; const ASummary: TAtlasPathSummary): string;
begin
  if AKind = TAtlasPathKind.Search then
  begin
    Result := Fmt(TAtlasPathEditorTextId.SavedSearch, [SummaryText(ASummary)]);
  end
  else
  begin
    Result := Fmt(TAtlasPathEditorTextId.SavedLibrary, [SummaryText(ASummary)]);
  end;
end;

end.
