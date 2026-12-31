/// <summary>Auswahl und Ausgabe von get_notes (#3335) als Markdown und JSON.</summary>
/// <remarks>
/// Framework-Feature Notes: Auswahl nach Unit, Datei, Symbol, Art und verwaisten Einträgen, sortiert nach Datei und
/// Zeile. Notizen tragen den Hinweis „nur für den Benutzer, nicht im Quelltext“; ohne Ablage oder mit
/// abgeschalteten Notizen (mcp.notes) steht ein Satz statt einer leeren Liste.
///
/// JSON (Format 1, Zeilen ab 1, Pfade relativ zur Wurzel, wenn sie darunter liegen):
///   {"format": 1, "notice": "…", "notesEnabled": true,
///    "notes": [{"id": "…", "file": "Source/Kunde.pas", "line": 42, "symbol": "TKunde.Runde",
///               "text": "…", "created": "2026-11-28T09:30:00.000Z", "orphaned": true}],
///    "bookmarks": [{"id": "…", "file": "…", "line": 7, "symbol": "…", "name": "…", "shared": true,
///                   "lost": true}]}
/// "notes" fehlt ohne mcp.notes, beide Listen fehlen, wenn ihre Art nicht verlangt ist; "orphaned", "shared" und
/// "lost" stehen nur, wenn sie zutreffen.</remarks>
unit Atlas.Common.Notes.Report;

interface

uses
  Atlas.Common.Notes.Contract;

type
  TCodeMarkReport = class
  public const
    cFormat = 1;
  public
    /// <summary>Einträge aus AMarks, die AFilter erfüllen, nach Datei und Zeile.</summary>
    class function Select(const AMarks: TArray<TCodeMark>; const AFilter: TCodeMarkFilter): TArray<TCodeMark>;
      static;
    /// <summary>Notizen und Lesezeichen (je nur, wenn in AKinds) als Markdown; Pfade relativ zu ARoot.</summary>
    class function Markdown(const AMarks: TArray<TCodeMark>; const ASources: TCodeMarkSources;
      AKinds: TCodeMarkKinds; const ARoot: string): string; static;
    /// <summary>Wie Markdown als JSON (Aufbau im Kopf der Unit).</summary>
    class function Json(const AMarks: TArray<TCodeMark>; const ASources: TCodeMarkSources; AKinds: TCodeMarkKinds;
      const ARoot: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Notes.Files;

type
{$SCOPEDENUMS ON}
  TNotesText = (Notice, NotesHeader, BookmarksHeader, DateFormat, Orphaned, Lost, Team, NotesOff, NoNoteBook,
    NoNotes, NoBookmarkFile, NoBookmarks);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TNotesText] of TAtlasText = (
    (De: 'nur für den Benutzer, nicht im Quelltext'; En: 'for the user only, not in the source'),
    (De: 'Notizen (%d, %s):'; En: 'Notes (%d, %s):'),
    (De: 'Lesezeichen (%d):'; En: 'Bookmarks (%d):'),
    (De: 'dd.mm.yyyy'; En: 'yyyy-mm-dd'),
    (De: ' (verwaist)'; En: ' (orphaned)'),
    (De: ' (nicht gefunden)'; En: ' (not found)'),
    (De: ' · Team'; En: ' · team'),
    (De: 'Notizen: abgeschaltet. Persönliche Notizen gehen nur mit mcp.notes (atlas.json oder settings.json) an ' +
    'den Assistenten.';
    En: 'Notes: switched off. Personal notes only go to the assistant with mcp.notes (atlas.json or ' +
    'settings.json).'),
    (De: 'Notizen: kein Notizbuch zu einem Projekt unter %s.'; En: 'Notes: no notebook for a project under %s.'),
    (De: 'Notizen: keine.'; En: 'Notes: none.'),
    (De: 'Lesezeichen: keine Lesezeichen-Datei neben den Projektdateien (%s, %s).';
    En: 'Bookmarks: no bookmark file next to the project files (%s, %s).'),
    (De: 'Lesezeichen: keine.'; En: 'Bookmarks: none.'));

/// <summary>Trifft ASymbol (Symbol um die Zeile) den Filter AName: gleich, Mitglied davon oder einfacher Name?
/// </summary>
function SymbolMatches(const ASymbol, AName: string): Boolean;
begin
  Result := (ASymbol <> '') and (SameText(ASymbol, AName) or ASymbol.ToLower.StartsWith(AName.ToLower + '.') or
    ASymbol.ToLower.EndsWith('.' + AName.ToLower));
end;

/// <summary>Erfüllt AMark den Filter AFilter?</summary>
function Matches(const AMark: TCodeMark; const AFilter: TCodeMarkFilter): Boolean;
begin
  Result := (AMark.Kind in AFilter.Kinds) and (AFilter.IncludeOrphaned or not AMark.Orphaned) and
    ((AFilter.UnitName = '') or SameText(ChangeFileExt(ExtractFileName(AMark.FileName), ''), AFilter.UnitName)) and
    ((AFilter.FileName = '') or TPathKeys.Same(AMark.FileName, AFilter.FileName)) and
    ((AFilter.Symbol = '') or SymbolMatches(AMark.Symbol, AFilter.Symbol));
end;

class function TCodeMarkReport.Select(const AMarks: TArray<TCodeMark>;
  const AFilter: TCodeMarkFilter): TArray<TCodeMark>;
var
  mMark: TCodeMark;
begin
  Result := nil;
  for mMark in AMarks do
  begin
    if Matches(mMark, AFilter) then
    begin
      Result := Result + [mMark];
    end;
  end;
  TArray.Sort<TCodeMark>(Result, TComparer<TCodeMark>.Construct(
    function(const A, B: TCodeMark): Integer
    begin
      Result := CompareText(A.FileName, B.FileName);
      if Result = 0 then
      begin
        Result := A.Line - B.Line;
      end;
    end));
end;

/// <summary>AFileName relativ zu ARoot, wenn er darunter liegt; sonst unverändert.</summary>
function Shown(const AFileName, ARoot: string): string;
begin
  Result := AFileName;
  if TCodeMarkFiles.IsUnder(AFileName, ARoot) then
  begin
    Result := ExtractRelativePath(IncludeTrailingPathDelimiter(ARoot), AFileName);
  end;
end;

/// <summary>Einträge der Art AKind aus AMarks.</summary>
function OfKind(const AMarks: TArray<TCodeMark>; AKind: TCodeMarkKind): TArray<TCodeMark>;
var
  mMark: TCodeMark;
begin
  Result := nil;
  for mMark in AMarks do
  begin
    if mMark.Kind = AKind then
    begin
      Result := Result + [mMark];
    end;
  end;
end;

/// <summary>Zeile einer Notiz mit Ort, Symbol und Datum (Ortszeit), darunter ihr Text eingerückt.</summary>
function NoteLines(const AMark: TCodeMark; const ARoot: string): string;
var
  mLine: string;
begin
  Result := Format('- %s:%d', [Shown(AMark.FileName, ARoot), AMark.Line + 1]);
  if AMark.Symbol <> '' then
  begin
    Result := Result + ' ' + AMark.Symbol;
  end;
  if AMark.Created > 0 then
  begin
    Result := Result + ' · ' + FormatDateTime(cTexts[TNotesText.DateFormat].Text,
      TTimeZone.Local.ToLocalTime(AMark.Created), TFormatSettings.Invariant);
  end;
  if AMark.Orphaned then
  begin
    Result := Result + cTexts[TNotesText.Orphaned].Text;
  end;
  for mLine in AMark.Text.Replace(#13, '').Split([#10]) do
  begin
    Result := Result + #10'  ' + mLine;
  end;
end;

/// <summary>Zeile eines Lesezeichens mit Ort, Name und Symbol.</summary>
function BookmarkLine(const AMark: TCodeMark; const ARoot: string): string;
begin
  Result := Format('- %s:%d', [Shown(AMark.FileName, ARoot), AMark.Line + 1]);
  if AMark.Text <> '' then
  begin
    Result := Result + ' „' + AMark.Text + '“';
  end;
  if AMark.Symbol <> '' then
  begin
    Result := Result + ' (' + AMark.Symbol + ')';
  end;
  if AMark.Shared then
  begin
    Result := Result + cTexts[TNotesText.Team].Text;
  end;
  if AMark.Orphaned then
  begin
    Result := Result + cTexts[TNotesText.Lost].Text;
  end;
end;

/// <summary>Abschnitt der Notizen oder ein Satz, warum es keine gibt.</summary>
function NotesSection(const ANotes: TArray<TCodeMark>; const ASources: TCodeMarkSources; const ARoot: string): string;
var
  mMark: TCodeMark;
begin
  if not ASources.NotesEnabled then
  begin
    Exit(cTexts[TNotesText.NotesOff].Text);
  end;
  if not ASources.NoteBookFound then
  begin
    Exit(cTexts[TNotesText.NoNoteBook].Fmt([ARoot]));
  end;
  if ANotes = nil then
  begin
    Exit(cTexts[TNotesText.NoNotes].Text);
  end;
  Result := cTexts[TNotesText.NotesHeader].Fmt([Length(ANotes), cTexts[TNotesText.Notice].Text]);
  for mMark in ANotes do
  begin
    Result := Result + #10 + NoteLines(mMark, ARoot);
  end;
end;

/// <summary>Abschnitt der Lesezeichen oder ein Satz, warum es keine gibt.</summary>
function BookmarksSection(const ABookmarks: TArray<TCodeMark>; const ASources: TCodeMarkSources;
  const ARoot: string): string;
var
  mMark: TCodeMark;
begin
  if not ASources.BookmarkFileFound then
  begin
    Exit(cTexts[TNotesText.NoBookmarkFile].Fmt([TCodeMarkFiles.cLocalBookmarks, TCodeMarkFiles.cSharedBookmarks]));
  end;
  if ABookmarks = nil then
  begin
    Exit(cTexts[TNotesText.NoBookmarks].Text);
  end;
  Result := cTexts[TNotesText.BookmarksHeader].Fmt([Length(ABookmarks)]);
  for mMark in ABookmarks do
  begin
    Result := Result + #10 + BookmarkLine(mMark, ARoot);
  end;
end;

class function TCodeMarkReport.Markdown(const AMarks: TArray<TCodeMark>; const ASources: TCodeMarkSources;
  AKinds: TCodeMarkKinds; const ARoot: string): string;
begin
  Result := '';
  if TCodeMarkKind.Note in AKinds then
  begin
    Result := NotesSection(OfKind(AMarks, TCodeMarkKind.Note), ASources, ARoot) + #10;
  end;
  if TCodeMarkKind.Bookmark in AKinds then
  begin
    if Result <> '' then
    begin
      Result := Result + #10;
    end;
    Result := Result + BookmarksSection(OfKind(AMarks, TCodeMarkKind.Bookmark), ASources, ARoot) + #10;
  end;
end;

/// <summary>JSON-Objekt eines Eintrags (Zeile ab 1, Pfad relativ zu ARoot).</summary>
function MarkJson(const AMark: TCodeMark; const ARoot: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'id', AMark.Id);
  TJsonBuild.AddText(Result, 'file', Shown(AMark.FileName, ARoot));
  TJsonBuild.AddNumber(Result, 'line', AMark.Line + 1);
  if AMark.Symbol <> '' then
  begin
    TJsonBuild.AddText(Result, 'symbol', AMark.Symbol);
  end;
  if AMark.Kind = TCodeMarkKind.Note then
  begin
    TJsonBuild.AddText(Result, 'text', AMark.Text);
    if AMark.Created > 0 then
    begin
      TJsonBuild.AddText(Result, 'created', TJsonBuild.IsoTime(AMark.Created));
    end;
    if AMark.Orphaned then
    begin
      TJsonBuild.AddFlag(Result, 'orphaned', True);
    end;
    Exit;
  end;
  TJsonBuild.AddText(Result, 'name', AMark.Text);
  if AMark.Shared then
  begin
    TJsonBuild.AddFlag(Result, 'shared', True);
  end;
  if AMark.Orphaned then
  begin
    TJsonBuild.AddFlag(Result, 'lost', True);
  end;
end;

/// <summary>Liste der Einträge der Art AKind als JSON-Feld AName von ARoot.</summary>
procedure AddList(AObject: TJSONObject; const AName: string; const AMarks: TArray<TCodeMark>; AKind: TCodeMarkKind;
  const ARoot: string);
var
  mList: TJSONArray;
  mMark: TCodeMark;
begin
  mList := TJSONArray.Create;
  AObject.AddPair(AName, mList);
  for mMark in OfKind(AMarks, AKind) do
  begin
    mList.AddElement(MarkJson(mMark, ARoot));
  end;
end;

class function TCodeMarkReport.Json(const AMarks: TArray<TCodeMark>; const ASources: TCodeMarkSources;
  AKinds: TCodeMarkKinds; const ARoot: string): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'format', cFormat);
  TJsonBuild.AddText(mRoot, 'notice', cTexts[TNotesText.Notice].Text);
  TJsonBuild.AddFlag(mRoot, 'notesEnabled', ASources.NotesEnabled);
  if ASources.NotesEnabled and (TCodeMarkKind.Note in AKinds) then
  begin
    AddList(mRoot, 'notes', AMarks, TCodeMarkKind.Note, ARoot);
  end;
  if TCodeMarkKind.Bookmark in AKinds then
  begin
    AddList(mRoot, 'bookmarks', AMarks, TCodeMarkKind.Bookmark, ARoot);
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Notes.Report', cTexts);

end.
