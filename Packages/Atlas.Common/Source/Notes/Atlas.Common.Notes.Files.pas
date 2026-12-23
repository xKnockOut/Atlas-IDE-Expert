/// <summary>Liest Notizbücher und Lesezeichen-Dateien des Plugins nur lesend und verankert ihre Zeilen im Speicher
/// neu (get_notes, #3335).</summary>
/// <remarks>
/// Hosted-Feature Notes: Die Formate legt das Plugin fest (Atlas.IDE.Bookmarks.Marks.NoteStore, Format 1, und
/// Atlas.IDE.Bookmarks.Marks.Store, Format 2); diese Unit liest davon nur, was get_notes zeigt. Eine Datei mit
/// höherem Format oder kaputtem Inhalt wird übergangen und nie beiseitegelegt oder geändert: Der Server schreibt die
/// Ablage nie. Anker und Neuverankern teilen Plugin und Server (Atlas.Text.Anchors), Pfade mit $(BDS) löst
/// TPortablePaths auf (#3337). Die Lesezeichen-Dateien kommen mit dem Repository: Von den übrigen Umgebungsvariablen
/// gilt deshalb nur eine am Anfang des Pfads, und nur, wenn ihr Wert ein vorhandener Ordner ist; jede andere bliebe
/// sonst mit ihrem Wert (Schlüssel, Kennwort) in der Antwort oder in einem Pfad stehen.</remarks>
unit Atlas.Common.Notes.Files;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Notes.Contract;

type
  /// <summary>Liest den Text einer Datei; False, wenn sie fehlt oder nicht lesbar ist.</summary>
  TCodeMarkReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  TCodeMarkFiles = class
  public const
    /// <summary>Format der Notizbücher, das diese Fassung liest.</summary>
    cNotesFormat = 1;
    /// <summary>Format der Lesezeichen-Dateien, das diese Fassung liest.</summary>
    cBookmarksFormat = 2;
    /// <summary>Lesezeichen nur für den Benutzer neben der Projektdatei.</summary>
    cLocalBookmarks = '.atlas-bookmarks.json';
    /// <summary>Lesezeichen für das Team neben der Projektdatei (eingecheckt).</summary>
    cSharedBookmarks = 'atlas-bookmarks.json';
  public
    /// <summary>%LOCALAPPDATA%\Atlas\Notes wie im Plugin (TAppData.Local, immer absolut).</summary>
    class function NotesFolder: string; static;
    /// <summary>Wurzeln der IDE aus der Umgebung (BDS, BDSCOMMONDIR, BDSUSERDIR) für Pfade wie $(BDS)/….</summary>
    class function IdeVariables: TArray<TPair<string, string>>; static;
    /// <summary>Liegt APath in AFolder oder darunter (ohne Rücksicht auf "/" und "\" und, wie Windows, auf Groß- und
    /// Kleinschreibung)? False bei leerem AFolder.</summary>
    class function IsUnder(const APath, AFolder: string): Boolean; static;
    /// <summary>Liest ein Notizbuch (Format 1). False bei ungültigem Inhalt oder höherem Format; Notizen ohne
    /// Kennung oder Datei fehlen. Pfade mit $(Name) wie bei ParseBookmarks; mit unbekannter Variable ist die Notiz
    /// verwaist.</summary>
    class function ParseNotes(const AJson: string; const AVariables: TArray<TPair<string, string>>;
      out ABook: TCodeMarkBook): Boolean; static;
    /// <summary>Lesezeichen einer Datei (Format 1 und 2) im Ordner AFolder; Pfade relativ zu AFolder, $(Name) aus
    /// AVariables, am Anfang auch ein Ordner aus der Umgebung. Lesezeichen mit unbekannter Variable gelten als nicht
    /// gefunden. nil bei ungültigem Inhalt oder höherem Format.</summary>
    class function ParseBookmarks(const AJson, AFolder: string; const AVariables: TArray<TPair<string, string>>;
      AShared: Boolean): TArray<TCodeMark>; static;
    /// <summary>Alle lesbaren Notizbücher in AFolder, deren Projektdatei unter ARoot liegt; nur lesend.</summary>
    class function ReadNoteBooks(const AFolder, ARoot: string;
      const AVariables: TArray<TPair<string, string>>): TArray<TCodeMarkBook>; static;
    /// <summary>Lesezeichen der Dateien für das Team und der lokalen in AFolders (jeder Ordner und jede Kennung
    /// einmal, die Datei des Teams zuerst). AFound: Es gab mindestens eine Datei.</summary>
    class function ReadBookmarks(const AFolders: TArray<string>; const AVariables: TArray<TPair<string, string>>;
      out AFound: Boolean): TArray<TCodeMark>; static;
    /// <summary>Verankert AMarks gegen den Text ihrer Dateien neu (je Datei einmal gelesen): Notizen über ihre
    /// Methode, sonst über die ganze Datei, Lesezeichen wie im Plugin. Fehlt die Zeile oder die Datei, ist der
    /// Eintrag verwaist; nur im Speicher.</summary>
    class procedure Relocate(var AMarks: TArray<TCodeMark>; const AReadText: TCodeMarkReadText); static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Text.Files,
  Atlas.Text.AppData,
  Atlas.Text.Timestamps,
  Atlas.Text.PortablePaths,
  Atlas.Text.Anchors.Contract,
  Atlas.Text.Anchors.Line,
  Atlas.Text.Anchors.Method;

const
  /// <summary>Anfang eines Pfads mit Variable, etwa $(BDS)/source.</summary>
  cVariableStart = '$(';
  /// <summary>Unterordner von %LOCALAPPDATA% wie im Plugin (TAtlasNotes.DefaultFolder).</summary>
  cNotesPath: array[0..1] of string = ('Atlas', 'Notes');
  /// <summary>Wurzeln der IDE wie im Plugin (TAtlasBookmarks.PathVariables).</summary>
  cIdeVariables: array[0..2] of string = ('BDS', 'BDSCOMMONDIR', 'BDSUSERDIR');

/// <summary>Liest das Wurzelobjekt von AJson mit "format" höchstens AMaxFormat (ohne "format" gilt 1); nil sonst.
/// Der Aufrufer gibt es frei.</summary>
function RootOf(const AJson: string; AMaxFormat: Integer): TJSONObject;
begin
  Result := TJsonRead.ParseObject(AJson);
  if (Result <> nil) and (TJsonRead.IntOr(Result, 'format', 1) > AMaxFormat) then
  begin
    FreeAndNil(Result);
  end;
end;

/// <summary>Gemeinsame Felder einer Notiz bzw. eines Lesezeichens: Kennung, Anker und Zeit; False ohne Kennung oder
/// Datei.</summary>
function ReadMark(AObject: TJSONObject; AKind: TCodeMarkKind; out AMark: TCodeMark): Boolean;
begin
  AMark := Default(TCodeMark);
  AMark.Kind := AKind;
  AMark.Id := TJsonRead.Text(AObject, 'id');
  AMark.FileName := TJsonRead.Text(AObject, 'file');
  Result := (AMark.Id <> '') and (AMark.FileName <> '');
  AMark.Anchor := TAtlasMethodAnchors.ReadFrom(AObject);
  AMark.Created := TTextTimestamp.ParseOrZero(TJsonRead.Text(AObject, 'created'));
end;

class function TCodeMarkFiles.NotesFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(TAppData.Local) + cNotesPath[0] + PathDelim + cNotesPath[1];
end;

class function TCodeMarkFiles.IdeVariables: TArray<TPair<string, string>>;
begin
  Result := TPortablePaths.FromEnvironment(cIdeVariables);
end;

/// <summary>Die Umgebungsvariable AName mit ihrem Wert, wenn AStored mit ihr beginnt und sie einen vorhandenen Ordner
/// nennt; sonst nil.</summary>
function FolderVariable(const AStored, AName: string): TArray<TPair<string, string>>;
begin
  Result := nil;
  if AStored.StartsWith(cVariableStart + AName + ')') then
  begin
    Result := TPortablePaths.FromEnvironment([AName]);
  end;
  if (Length(Result) > 0) and
    not (TPortablePaths.IsAbsolute(Result[0].Value) and DirectoryExists(Result[0].Value)) then
  begin
    Result := nil;
  end;
end;

/// <summary>AStored aufgelöst; ein Ordner, den AVariables nicht kennt, gilt aus der Umgebung des Prozesses: Die IDE
/// gibt ihn dem Server mit (#3337). AUnknown wie bei TPortablePaths.Resolve.</summary>
function ResolvedFile(const AStored, AFolder: string; const AVariables: TArray<TPair<string, string>>;
  out AUnknown: Boolean): string;
begin
  Result := TPortablePaths.Resolve(AStored, AFolder, AVariables, AUnknown);
  if AUnknown then
  begin
    Result := TPortablePaths.Resolve(AStored, AFolder,
      AVariables + FolderVariable(AStored, TPortablePaths.UnknownVariable(AStored, AVariables)), AUnknown);
  end;
end;

class function TCodeMarkFiles.ParseNotes(const AJson: string; const AVariables: TArray<TPair<string, string>>;
  out ABook: TCodeMarkBook): Boolean;
var
  mRoot, mItem: TJSONObject;
  mMark: TCodeMark;
  mUnknown: Boolean;
begin
  ABook := Default(TCodeMarkBook);
  mRoot := RootOf(AJson, cNotesFormat);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    ABook.Project := TJsonRead.Text(mRoot, 'project');
    for mItem in TJsonRead.Objects(mRoot, 'notes') do
    begin
      if ReadMark(mItem, TCodeMarkKind.Note, mMark) then
      begin
        mUnknown := False;
        // Das Plugin schreibt sonst den vollen Pfad; er bleibt, wie er ist.
        if mMark.FileName.StartsWith(cVariableStart) then
        begin
          mMark.FileName := ResolvedFile(mMark.FileName, '', AVariables, mUnknown);
        end;
        mMark.Text := TJsonRead.Text(mItem, 'text');
        mMark.Orphaned := mUnknown or TJsonRead.Flag(mItem, 'orphaned');
        ABook.Marks := ABook.Marks + [mMark];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TCodeMarkFiles.ParseBookmarks(const AJson, AFolder: string;
  const AVariables: TArray<TPair<string, string>>; AShared: Boolean): TArray<TCodeMark>;
var
  mRoot, mItem: TJSONObject;
  mMark: TCodeMark;
  mUnknown: Boolean;
begin
  Result := nil;
  mRoot := RootOf(AJson, cBookmarksFormat);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    for mItem in TJsonRead.Objects(mRoot, 'bookmarks') do
    begin
      if ReadMark(mItem, TCodeMarkKind.Bookmark, mMark) then
      begin
        mMark.FileName := ResolvedFile(mMark.FileName, AFolder, AVariables, mUnknown);
        mMark.Text := TJsonRead.Text(mItem, 'name');
        mMark.Orphaned := mUnknown or TJsonRead.Flag(mItem, 'lost');
        mMark.Shared := AShared;
        Result := Result + [mMark];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TCodeMarkFiles.IsUnder(const APath, AFolder: string): Boolean;
var
  mFolder: string;
begin
  mFolder := IncludeTrailingPathDelimiter(AFolder.Replace('\', PathDelim).Replace('/', PathDelim));
  Result := (AFolder <> '') and SameText(Copy(APath.Replace('\', PathDelim).Replace('/', PathDelim), 1,
    Length(mFolder)), mFolder);
end;

class function TCodeMarkFiles.ReadNoteBooks(const AFolder, ARoot: string;
  const AVariables: TArray<TPair<string, string>>): TArray<TCodeMarkBook>;
var
  mSearch: TSearchRec;
  mBook: TCodeMarkBook;
begin
  Result := nil;
  if (AFolder = '') or not DirectoryExists(AFolder) then
  begin
    Exit;
  end;
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*.json', faAnyFile, mSearch) = 0 then
    try
      repeat
        // Nur lesen: Unbrauchbares übergeht der Server, beiseitegelegt wird es nur im Plugin.
        if ((mSearch.Attr and faDirectory) = 0) and
          ParseNotes(TTextFiles.ReadQuietly(IncludeTrailingPathDelimiter(AFolder) + mSearch.Name), AVariables,
          mBook) and
          IsUnder(mBook.Project, ARoot) then
        begin
          Result := Result + [mBook];
        end;
      until FindNext(mSearch) <> 0;
    finally
      FindClose(mSearch);
    end;
end;

/// <summary>Hängt die Einträge von ANew an AMarks, deren Kennung dort noch fehlt.</summary>
procedure AddNew(var AMarks: TArray<TCodeMark>; const ANew: TArray<TCodeMark>);
var
  mMark, mOld: TCodeMark;
  mKnown: Boolean;
begin
  for mMark in ANew do
  begin
    mKnown := False;
    for mOld in AMarks do
    begin
      mKnown := mKnown or SameText(mOld.Id, mMark.Id);
    end;
    if not mKnown then
    begin
      AMarks := AMarks + [mMark];
    end;
  end;
end;

/// <summary>Lesezeichen der Datei AName in AFolder (AShared: die des Teams); AFound wird True, wenn es sie gibt.
/// </summary>
function BookmarksIn(const AFolder, AName: string; AShared: Boolean; const AVariables: TArray<TPair<string, string>>;
  var AFound: Boolean): TArray<TCodeMark>;
var
  mFileName: string;
begin
  Result := nil;
  mFileName := IncludeTrailingPathDelimiter(AFolder) + AName;
  if FileExists(mFileName) then
  begin
    AFound := True;
    Result := TCodeMarkFiles.ParseBookmarks(TTextFiles.ReadQuietly(mFileName), AFolder, AVariables, AShared);
  end;
end;

class function TCodeMarkFiles.ReadBookmarks(const AFolders: TArray<string>;
  const AVariables: TArray<TPair<string, string>>; out AFound: Boolean): TArray<TCodeMark>;
var
  mFolder: string;
  mDone: TArray<string>;
begin
  Result := nil;
  AFound := False;
  mDone := nil;
  for mFolder in AFolders do
  begin
    if (mFolder = '') or (IndexText(ExcludeTrailingPathDelimiter(mFolder), mDone) >= 0) then
    begin
      Continue;
    end;
    mDone := mDone + [ExcludeTrailingPathDelimiter(mFolder)];
    AddNew(Result, BookmarksIn(mFolder, cSharedBookmarks, True, AVariables, AFound));
    AddNew(Result, BookmarksIn(mFolder, cLocalBookmarks, False, AVariables, AFound));
  end;
end;

/// <summary>Zeile von AMark in AText: Notizen über ihre Methode, sonst (Methode umbenannt) über die ganze Datei
/// wie TAtlasNoteBook.Relocate im Plugin; Lesezeichen wie TAtlasBookmarks.Find. False: verwaist.</summary>
function LineIn(const AText: TAtlasMethodAnchorText; const AMark: TCodeMark; out ALine: Integer): Boolean;
var
  mLineChanged: Boolean;
begin
  if AMark.Kind = TCodeMarkKind.Bookmark then
  begin
    Exit(TAtlasMethodAnchors.Find(AText, AMark.Anchor, ALine) <> TAtlasLineMatch.Orphaned);
  end;
  Result := TAtlasMethodAnchors.Follow(AText, AMark.Anchor, ALine, mLineChanged) or ((AMark.Anchor.Method <> '') and
    (TAtlasLineAnchors.Locate(AText.Lines, AMark.Anchor.Anchor, ALine) <> TAtlasLineMatch.Orphaned));
end;

/// <summary>AMark gegen AText (ohne Text: Datei fehlt) neu verankert.</summary>
procedure Place(var AMark: TCodeMark; AHasText: Boolean; const AText: TAtlasMethodAnchorText);
var
  mLine: Integer;
begin
  if AHasText and LineIn(AText, AMark, mLine) then
  begin
    AMark.Anchor.Anchor.Line := mLine;
    AMark.Orphaned := False;
  end
  else
  begin
    AMark.Orphaned := True;
  end;
end;

class procedure TCodeMarkFiles.Relocate(var AMarks: TArray<TCodeMark>; const AReadText: TCodeMarkReadText);
var
  mIndex, mOther: Integer;
  mDone: TArray<Boolean>;
  mSource: string;
  mHasText: Boolean;
  mText: TAtlasMethodAnchorText;
begin
  SetLength(mDone, Length(AMarks));
  for mIndex := 0 to High(AMarks) do
  begin
    if mDone[mIndex] then
    begin
      Continue;
    end;
    // Jede Datei einmal lesen und zerlegen, dann alle ihre Einträge verankern.
    mHasText := AReadText(AMarks[mIndex].FileName, mSource);
    mText := Default(TAtlasMethodAnchorText);
    if mHasText then
    begin
      mText := TAtlasMethodAnchorText.Create(mSource);
    end;
    for mOther := mIndex to High(AMarks) do
    begin
      if not mDone[mOther] and SameFileName(AMarks[mOther].FileName, AMarks[mIndex].FileName) then
      begin
        mDone[mOther] := True;
        Place(AMarks[mOther], mHasText, mText);
      end;
    end;
  end;
end;

end.
