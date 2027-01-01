/// <summary>MCP-Werkzeug get_notes: persönliche Notizen und Lesezeichen des Plugins für den Assistenten.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), get_notes (#3335). Liest nur: die Lesezeichen-Dateien neben den
/// Projektdateien unter --root und, mit mcp.notes, die Notizbücher unter %LOCALAPPDATA%\Atlas\Notes, deren Projekt
/// unter --root liegt (Mcp.Internals.Notes.Files). Ohne mcp.notes liest das Werkzeug die Notizbücher gar nicht. Zeilen
/// werden gegen den Text auf der Platte neu verankert (nur im Speicher, die Ablage bleibt unverändert) und über den
/// Index dem innersten Typ bzw. der Routine um die Zeile zugeordnet. mcp.disabledTools schaltet das ganze Werkzeug
/// ab. Die Lesezeichen-Dateien kommen mit dem Repository, ihre Pfade also von außen: Geöffnet wird nur, was
/// TMcpPathGuard und die Ordner der IDE erlauben, alles andere gilt als nicht gefunden.</remarks>
unit Mcp.Internals.Tools.Notes;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>get_notes (#3335): Notizen und Lesezeichen des Projekts; nur lesend.</summary>
procedure RegisterNotesTool(const AContext: TMcpToolContext);

implementation

uses
  Mcp.Internals.Arguments,
  Mcp.Internals.Settings,
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Mcp.Internals.Paths,
  Mcp.Contract.Errors,
  Atlas.Text.Json,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.EnclosingTypes,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Mcp.Internals.Notes.Types,
  Mcp.Internals.Notes.Files,
  Mcp.Internals.Notes.Report,
  Atlas.Common.Testing.TestProjects,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TMcpNotesText = (Tool, UnitName, FileName, Symbol, Kinds, IncludeOrphaned, Format);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpNotesText] of TAtlasText = (
    (De: 'Persönliche Notizen (#545) und Lesezeichen (#622) des Benutzers aus dem Plugin, nach Datei und Zeile, je ' +
    'mit dem Symbol um die Zeile. Zeilen sind gegen den aktuellen Text neu verankert. Notizen sind nur für den ' +
    'Benutzer und stehen nicht im Quelltext; sie kommen nur mit mcp.notes, sonst nur Lesezeichen. Nur lesend.';
    En: 'Personal notes (#545) and bookmarks (#622) of the user from the plugin, by file and line, each with the ' +
    'symbol around the line. Lines are re-anchored against the current text. Notes are for the user only and are ' +
    'not in the source; they come only with mcp.notes, otherwise bookmarks only. Read-only.'),
    (De: 'Nur diese Unit (Name wie Kunde.Daten oder Pfad der .pas-Datei)';
    En: 'Only this unit (name like Customer.Data or path of the .pas file)'),
    (De: 'Nur diese Datei (Pfad relativ zum Projekt oder absolut)';
    En: 'Only this file (path relative to the project or absolute)'),
    (De: 'Nur innerhalb dieser Routine oder Klasse (TFoo oder TFoo.Bar)';
    En: 'Only within this routine or class (TFoo or TFoo.Bar)'),
    (De: 'Was geliefert wird: notes, bookmarks; Vorgabe beide'; En: 'What is returned: notes, bookmarks; default both'),
    (De: 'Auch verwaiste Notizen und nicht gefundene Lesezeichen; Vorgabe false';
    En: 'Also orphaned notes and bookmarks not found; default false'),
    (De: 'markdown (Vorgabe) oder json'; En: 'markdown (default) or json'));

  /// <summary>Symbole, denen eine Zeile zugeordnet wird: Typen und Routinen, die innerste gewinnt.</summary>
  cSymbolKinds: TIndexSymbolKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType,
    TIndexSymbolKind.RecordType, TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType,
    TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];

/// <summary>Argument kinds; ohne alle Arten, ein unbekannter Wert ist ein Werkzeugfehler.</summary>
function KindsOf(const AArguments: TJSONObject): TCodeMarkKinds;
var
  mValue: TJSONValue;
  mName: string;
begin
  mValue := TJsonRead.Value(AArguments, 'kinds');
  if mValue = nil then
  begin
    Exit([TCodeMarkKind.Note, TCodeMarkKind.Bookmark]);
  end;
  Result := [];
  for mName in TJsonRead.Strings(mValue) do
  begin
    if SameText(mName, 'notes') then
    begin
      Include(Result, TCodeMarkKind.Note);
    end
    else if SameText(mName, 'bookmarks') then
    begin
      Include(Result, TCodeMarkKind.Bookmark);
    end
    else
    begin
      Result := [];
      Break;
    end;
  end;
  if Result = [] then
  begin
    raise EMcpToolError.Create(TRequestTexts.Choice('kinds', ['notes', 'bookmarks']));
  end;
end;

/// <summary>Filter aus den Argumenten; unit mit Pfad (.pas oder Trenner) gilt als Datei.</summary>
function FilterOf(const AContext: TMcpToolContext; const AArguments: TJSONObject): TCodeMarkFilter;
var
  mFile, mUnit: string;
begin
  Result := Default(TCodeMarkFilter);
  Result.Kinds := KindsOf(AArguments);
  Result.IncludeOrphaned := TJsonRead.FlagOr(AArguments, 'includeOrphaned', False);
  Result.Symbol := Trim(TMcpArgs.OptionalString(AArguments, 'symbol'));
  mUnit := Trim(TMcpArgs.OptionalString(AArguments, 'unit'));
  mFile := Trim(TMcpArgs.OptionalString(AArguments, 'file'));
  if (mFile = '') and (mUnit.EndsWith('.pas', True) or (mUnit.IndexOfAny(['/', '\']) >= 0)) then
  begin
    mFile := mUnit;
    mUnit := '';
  end;
  Result.UnitName := mUnit;
  if mFile <> '' then
  begin
    Result.FileName := AContext.Guard.Resolve(mFile);
  end;
end;

/// <summary>Ordner, neben denen Lesezeichen-Dateien liegen können: die Wurzel und die Ordner ihrer Projektdateien.
/// </summary>
function BookmarkFolders(const ARoot: string): TArray<string>;
var
  mProject: string;
begin
  Result := [ARoot];
  for mProject in TTestProjects.FilesUnder(ARoot) do
  begin
    Result := Result + [ExtractFilePath(mProject)];
  end;
end;

/// <summary>Liest für Lesezeichen nur Dateien unter dem Arbeitsordner, den Such- und Bibliothekspfaden und den
/// Ordnern AVariables der IDE; jede andere gilt als nicht lesbar und wird nicht geöffnet.</summary>
function GuardedReader(const AContext: TMcpToolContext;
  const AVariables: TArray<TPair<string, string>>): TCodeMarkReadText;
var
  mGuard: TMcpPathGuard;
  mReader: TDocumentReadText;
  mFolders: TArray<string>;
  mVariable: TPair<string, string>;
begin
  mGuard := AContext.Guard;
  mReader := AContext.Reader();
  mFolders := TArray<string>.Create(AContext.Root);
  for mVariable in AVariables do
  begin
    mFolders := mFolders + TArray<string>.Create(mVariable.Value);
  end;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := mGuard.Allows(AFileName, mFolders) and mReader(AFileName, AText);
    end;
end;

/// <summary>Innerster Typ bzw. innerste Routine um die Zeile von AMark aus dem Index, für einen verwaisten Eintrag die
/// Methode aus seinem Anker; '' ohne.</summary>
function SymbolAt(const AIndex: ISymbolIndex; const AMark: TCodeMark): string;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Result := '';
  if AMark.Orphaned then
  begin
    Result := AMark.Anchor.Method;
  end
  else if (AIndex <> nil) and AIndex.FindFile(AMark.FileName, mUnit) and
    EnclosingTypeAt(mUnit, AMark.Line, cSymbolKinds, 0, True, mSymbol) then
  begin
    Result := mSymbol.QualifiedName;
  end;
end;

/// <summary>Notizen (nur mit mcp.notes) und Lesezeichen des Projekts, neu verankert und mit Symbol.</summary>
function CollectMarks(const AContext: TMcpToolContext; AKinds: TCodeMarkKinds;
  out ASources: TCodeMarkSources): TArray<TCodeMark>;
var
  mVariables: TArray<TPair<string, string>>;
  mNotes: TArray<TCodeMark>;
  mBook: TCodeMarkBook;
  mIndex: Integer;
begin
  Result := nil;
  mNotes := nil;
  mVariables := TCodeMarkFiles.IdeVariables;
  ASources := Default(TCodeMarkSources);
  ASources.NotesEnabled := TMcpSettings.From(AContext.Workspace.Settings).Notes;
  if TCodeMarkKind.Bookmark in AKinds then
  begin
    Result := TCodeMarkFiles.ReadBookmarks(BookmarkFolders(AContext.Root), mVariables, ASources.BookmarkFileFound);
    TCodeMarkFiles.Relocate(Result, GuardedReader(AContext, mVariables));
  end;
  // Ohne mcp.notes bleiben die Notizbücher ungelesen.
  if ASources.NotesEnabled and (TCodeMarkKind.Note in AKinds) then
  begin
    for mBook in TCodeMarkFiles.ReadNoteBooks(TCodeMarkFiles.NotesFolder, AContext.Root, mVariables) do
    begin
      ASources.NoteBookFound := True;
      mNotes := mNotes + mBook.Marks;
    end;
    // Die Pfade der Notizen stammen aus dem Notizbuch des Benutzers, nicht aus dem Repository.
    TCodeMarkFiles.Relocate(mNotes, AContext.Reader());
    Result := Result + mNotes;
  end;
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Symbol := SymbolAt(AContext.Workspace.Index, Result[mIndex]);
  end;
end;

function ToolGetNotes(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mFormat: string;
  mFilter: TCodeMarkFilter;
  mSources: TCodeMarkSources;
  mMarks: TArray<TCodeMark>;
begin
  mFormat := TextFormatOf(AArguments);
  mFilter := FilterOf(AContext, AArguments);
  mMarks := TCodeMarkReport.Select(CollectMarks(AContext, mFilter.Kinds, mSources), mFilter);
  if mFormat = 'json' then
  begin
    Result := TCodeMarkReport.Json(mMarks, mSources, mFilter.Kinds, AContext.Root);
  end
  else
  begin
    Result := TCodeMarkReport.Markdown(mMarks, mSources, mFilter.Kinds, AContext.Root);
  end;
end;

procedure RegisterNotesTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('get_notes', cTexts[TMcpNotesText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"unit":{"type":"string","description":%s},' +
      '"file":{"type":"string","description":%s},' +
      '"symbol":{"type":"string","description":%s},' +
      '"kinds":{"type":"array","items":{"type":"string","enum":["notes","bookmarks"]},"description":%s},' +
      '"includeOrphaned":{"type":"boolean","description":%s},' +
      '"format":{"type":"string","enum":["text","markdown","json"],"description":%s}}}',
      [cTexts[TMcpNotesText.UnitName].Text, cTexts[TMcpNotesText.FileName].Text, cTexts[TMcpNotesText.Symbol].Text,
      cTexts[TMcpNotesText.Kinds].Text, cTexts[TMcpNotesText.IncludeOrphaned].Text,
      cTexts[TMcpNotesText.Format].Text]),
    ContextTool(AContext, ToolGetNotes));
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.Notes', cTexts);

end.
