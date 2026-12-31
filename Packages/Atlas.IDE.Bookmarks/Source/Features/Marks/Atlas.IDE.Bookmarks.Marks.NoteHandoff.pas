/// <summary>Notizen weitergeben: als TODO in den Code, als neues Issue oder als Kommentar an ein Issue.</summary>
/// <remarks>
/// Ablauf der drei Befehle an einer Notiz (#3336), im Kontextmenü der Liste und für die Notiz an der Cursorzeile (nach
/// Rechtsklick in die Rinne an der angeklickten Zeile), ohne VCL und Open Tools API:
/// - „Als TODO einfügen“: Kommentar im Stil der Datei (Atlas.Text.Notes.Handoff) über der Zeile der Notiz, über den
///   Editor eingefügt (TAtlasMarksBase.InsertLines).
/// - „Issue anlegen …“ und „Als Kommentar an Issue …“: Der Tracker übernimmt (IAtlasIssueHandoff, Vertrag in Base);
///   beide fehlen ohne ihn. Der Kommentar geht an das aktive Issue, sonst an eines aus der Auswahl.
/// Es zählt der aktuelle Text der Datei: Die Notiz wird vorher an einer Kopie neu verankert. Ist sie weitergegeben,
/// wird sie gelöscht oder bleibt an ihrer Zeile (notes.keepAfterHandoff); Abbrechen ändert nichts. Wer sie bis zur
/// Rückmeldung des Trackers noch ändert, behält sie mit dem neuen Text. Release löst die Rückmeldungen beim Tracker,
/// eine spätere bleibt ohne Wirkung (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.NoteHandoff;

interface

uses
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.NoteActions;

type
  /// <summary>Befehle zum Weitergeben einer Notiz.</summary>
  TAtlasIdeNoteHandoff = class
  private type
    /// <summary>Zustand zwischen Start und Release.</summary>
    TState = record
      /// <summary>Dienste von Base.</summary>
      Base: TAtlasMarksBase;
      /// <summary>Editor, Dialoge und Palette.</summary>
      Ide: IAtlasMarksIde;
      /// <summary>Notizbücher und Liste des Dienstes der Notizen.</summary>
      Hooks: TAtlasNoteActionHooks;
      /// <summary>Zwischen Start und Release.</summary>
      Running: Boolean;
    end;
  private class var
    /// <summary>Dienste; leer ohne Start.</summary>
    FState: TState;
  public
    /// <summary>Dienste setzen.</summary>
    class procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
      const AHooks: TAtlasNoteActionHooks); static;
    /// <summary>Dienste vergessen; offene Rückmeldungen des Trackers bleiben ohne Wirkung.</summary>
    class procedure Release; static;
    /// <summary>Weitere Einträge im Kontextmenü der Liste für die Notiz AId.</summary>
    class function Menu(const AId: string): TArray<TAtlasResultsItemCommand>; static;
    /// <summary>Läuft ein Tracker, der für das Projekt im Editor Issues anlegt?</summary>
    class function CanCreateIssue: Boolean; static;
    /// <summary>Läuft ein Tracker, der im Projekt im Editor Issues kommentiert?</summary>
    class function CanComment: Boolean; static;
    /// <summary>Befehl: die Notiz an der Cursorzeile als TODO-Kommentar einfügen.</summary>
    class procedure TodoAtCursor; static;
    /// <summary>Befehl: aus der Notiz an der Cursorzeile ein Issue anlegen.</summary>
    class procedure IssueAtCursor; static;
    /// <summary>Befehl: die Notiz an der Cursorzeile als Kommentarentwurf an ein Issue.</summary>
    class procedure CommentAtCursor; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Text.Notes.Handoff,
  Atlas.Text.Uris,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Bookmarks.Marks.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Settings,
  Atlas.IDE.Bookmarks.Marks.Texts;

const
  /// <summary>Eintrag „Andere Kennung …“ der Auswahl; keine Kennung eines Trackers.</summary>
  cOtherKey = '?';

type
  /// <summary>Zugriff der freien Routinen auf den Zustand.</summary>
  TNoteHandoffs = TAtlasIdeNoteHandoff;

  /// <summary>Eine Notiz, verankert im aktuellen Text ihrer Datei.</summary>
  TNotePlace = record
    /// <summary>Projektdatei, zu deren Notizbuch die Notiz gehört.</summary>
    Project: string;
    /// <summary>Kopie der Notiz mit ihrer jetzigen Zeile.</summary>
    Note: TAtlasNote;
    /// <summary>Text der Datei; '' ohne.</summary>
    Source: string;
    /// <summary>Zeilen von Source.</summary>
    Lines: TArray<string>;
    /// <summary>Hat die Notiz eine Zeile im aktuellen Text?</summary>
    function Found: Boolean;
  end;

  /// <summary>Befehl an einer Notiz.</summary>
  TNoteCommand = reference to procedure(const APlace: TNotePlace);

function TNotePlace.Found: Boolean;
begin
  Result := not Note.Orphaned and (Note.Line >= 0) and (Note.Line <= High(Lines));
end;

/// <summary>Zeigt den Text AId mit AArgs in der Meldungsansicht.</summary>
procedure Say(AId: TAtlasMarksTextId; const AArgs: array of const);
begin
  TAtlasCalls.Send(TNoteHandoffs.FState.Base.Message, TAtlasMarksTexts.Fmt(AId, AArgs));
end;

/// <summary>Aktueller Text von AFileName; '' ohne.</summary>
function SourceOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(TNoteHandoffs.FState.Base.CurrentText) then
  begin
    Result := TNoteHandoffs.FState.Base.CurrentText(AFileName);
  end;
end;

/// <summary>Notizbuch von AProject als Kopie, die Notizen von AFileName neu verankert; das Original bleibt.</summary>
function CurrentBook(const AProject, AFileName, ASource: string): TAtlasNoteBook;
begin
  Result := TNoteHandoffs.FState.Hooks.Book(AProject);
  Result.Notes := Copy(Result.Notes);
  if ASource = '' then
  begin
    Result.OrphanFile(AFileName);
  end
  else
  begin
    Result.Relocate(AFileName, TAtlasLineAnchors.Lines(ASource));
  end;
end;

/// <summary>Ort der Notiz ABook.Notes[AIndex] im Text ASource.</summary>
function PlaceIn(const ABook: TAtlasNoteBook; AIndex: Integer; const ASource: string): TNotePlace;
begin
  Result.Project := ABook.Project;
  Result.Note := ABook.Notes[AIndex];
  Result.Source := ASource;
  Result.Lines := TAtlasLineAnchors.Lines(ASource);
end;

/// <summary>Ort der Notiz AId der Liste; False ohne diese Notiz.</summary>
function ListedPlace(const AId: string; out APlace: TNotePlace): Boolean;
var
  mProject, mFileName, mSource: string;
  mIndex: Integer;
begin
  APlace := Default(TNotePlace);
  Result := False;
  if not TNoteHandoffs.FState.Running then
  begin
    Exit;
  end;
  mProject := TNoteHandoffs.FState.Hooks.ListProject();
  if mProject = '' then
  begin
    Exit;
  end;
  mIndex := TNoteHandoffs.FState.Hooks.Book(mProject).IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    mFileName := TNoteHandoffs.FState.Hooks.Book(mProject).Notes[mIndex].FileName;
    mSource := SourceOf(mFileName);
    APlace := PlaceIn(CurrentBook(mProject, mFileName, mSource), mIndex, mSource);
  end;
end;

/// <summary>Tracker für Notizen; nil ohne.</summary>
function Tracker: IAtlasIssueHandoff;
begin
  Result := nil;
  if TNoteHandoffs.FState.Running and Assigned(TNoteHandoffs.FState.Base.Handoff) then
  begin
    Result := TNoteHandoffs.FState.Base.Handoff();
  end;
end;

{ Nach dem Weitergeben }

/// <summary>Löscht die Notiz AId.</summary>
function RemoveChange(const AId: string): TAtlasNoteBookChange;
begin
  Result :=
    function(var ABook: TAtlasNoteBook): Boolean
    begin
      Result := ABook.Remove(AId);
    end;
end;

/// <summary>Die behaltene Notiz AId folgt ihrer Zeile, die das Weitergeben verschoben bzw. geändert hat. ALine ist
/// ihre neue Zeile (0-basiert); -1, wenn nur der Text der Datei sie zeigt.</summary>
function FollowChange(const AId: string; ALine: Integer): TAtlasNoteBookChange;
begin
  Result :=
    function(var ABook: TAtlasNoteBook): Boolean
    var
      mIndex: Integer;
      mFileName, mSource: string;
      mLines: TArray<string>;
    begin
      mIndex := ABook.IndexOf(AId);
      mFileName := '';
      mSource := '';
      if mIndex >= 0 then
      begin
        mFileName := ABook.Notes[mIndex].FileName;
        mSource := SourceOf(mFileName);
      end;
      if mSource = '' then
      begin
        Exit(False);
      end;
      mLines := TAtlasLineAnchors.Lines(mSource);
      Result := ABook.Relocate(mFileName, mLines);
      // Steht derselbe Block mehrmals da, fände Relocate den ohne das neue TODO.
      if (ALine >= 0) and (ALine <= High(mLines)) then
      begin
        Result := ABook.PinAt(AId, mFileName, mLines, ALine);
      end;
    end;
end;

/// <summary>Hat die Notiz AId noch den Text AText? Auch True, wenn es sie nicht mehr gibt.</summary>
function Unchanged(const AProject, AId, AText: string): Boolean;
var
  mBook: TAtlasNoteBook;
  mIndex: Integer;
begin
  mBook := TNoteHandoffs.FState.Hooks.Book(AProject);
  mIndex := mBook.IndexOf(AId);
  Result := (mIndex < 0) or (mBook.Notes[mIndex].Text = AText);
end;

/// <summary>Die Notiz AId ist mit dem Text AText weitergegeben: löschen bzw. nach der Einstellung an ALine (-1 =
/// unbekannt) behalten. Seitdem geändert bleibt sie, denn den neuen Text hat niemand sonst.</summary>
procedure HandedOver(const AProject, AId, AText: string; ALine: Integer);
begin
  if not TNoteHandoffs.FState.Running then
  begin
    Exit;
  end;
  if TAtlasMarksSettings.Current.NotesKeepAfterHandoff then
  begin
    TNoteHandoffs.FState.Hooks.Change(AProject, FollowChange(AId, ALine), AId);
  end
  else if Unchanged(AProject, AId, AText) then
  begin
    TNoteHandoffs.FState.Hooks.Change(AProject, RemoveChange(AId), '');
  end
  else
  begin
    Say(TAtlasMarksTextId.NotesChangedSince, []);
  end;
end;

/// <summary>Rückmeldung des Trackers zur Notiz APlace; hält nur deren Kennung und Text fest.</summary>
function AnswerFor(const APlace: TNotePlace): TProc;
var
  mProject, mId, mText: string;
begin
  mProject := APlace.Project;
  mId := APlace.Note.Id;
  mText := APlace.Note.Text;
  Result :=
    procedure
    begin
      HandedOver(mProject, mId, mText, -1);
    end;
end;

{ Befehle }

/// <summary>Fügt APlace als TODO-Kommentar über ihrer Zeile ein.</summary>
procedure InsertTodo(const APlace: TNotePlace);
var
  mTodo: TNoteTodo;
  mError: string;
  mLine: Integer;
begin
  if not APlace.Found or not Assigned(TNoteHandoffs.FState.Base.InsertLines) then
  begin
    Say(TAtlasMarksTextId.NotesNone, []);
    Exit;
  end;
  mTodo := TNoteHandoff.Todo(APlace.Source, APlace.Note.Line, APlace.Note.Text);
  if Length(mTodo.Lines) = 0 then
  begin
    Exit;
  end;
  mError := TNoteHandoffs.FState.Base.InsertLines(APlace.Note.FileName, mTodo.Line, mTodo.Lines);
  if mError <> '' then
  begin
    Say(TAtlasMarksTextId.NotesTodoFailed, [mError]);
    Exit;
  end;
  mLine := APlace.Note.Line;
  if mTodo.Line <= mLine then
  begin
    Inc(mLine, Length(mTodo.Lines));
  end;
  HandedOver(APlace.Project, APlace.Note.Id, APlace.Note.Text, mLine);
end;

/// <summary>Notiz für den Tracker; ohne Zeile im aktuellen Text ohne Stelle.</summary>
function HandoffNote(const APlace: TNotePlace): TAtlasIssueHandoffNote;
begin
  Result.Project := APlace.Project;
  Result.Text := APlace.Note.Text;
  Result.FileName := APlace.Note.FileName;
  Result.Method := APlace.Note.Method;
  Result.Line := -1;
  Result.LineText := '';
  if APlace.Found then
  begin
    Result.Line := APlace.Note.Line;
    Result.LineText := APlace.Lines[APlace.Note.Line];
  end;
end;

/// <summary>Öffnet den Dialog „Issue anlegen“ mit APlace.</summary>
procedure CreateIssue(const APlace: TNotePlace);
var
  mTracker: IAtlasIssueHandoff;
begin
  mTracker := Tracker;
  if (mTracker = nil) or not mTracker.CanCreate(APlace.Project) then
  begin
    Say(TAtlasMarksTextId.NotesNoTracker, [TTextUris.FileNameOf(APlace.Project)]);
    Exit;
  end;
  mTracker.CreateIssue(HandoffNote(APlace), AnswerFor(APlace));
end;

/// <summary>Bekannte Issues als Einträge der Palette, zuletzt „Andere Kennung …“.</summary>
function IssuePicks(const AIssues: TArray<TAtlasIssueHandoffIssue>): TArray<TAtlasBookmarkPick>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AIssues) + 1);
  for mIndex := 0 to High(AIssues) do
  begin
    Result[mIndex] := Default(TAtlasBookmarkPick);
    Result[mIndex].Id := AIssues[mIndex].Key;
    Result[mIndex].Caption := AIssues[mIndex].Key;
    Result[mIndex].Description := AIssues[mIndex].Title;
  end;
  Result[High(Result)] := Default(TAtlasBookmarkPick);
  Result[High(Result)].Id := cOtherKey;
  Result[High(Result)].Caption := TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesOtherKey);
end;

/// <summary>APlace als Kommentarentwurf an das Issue AKey; '' = der Tracker fragt nach der Kennung.</summary>
procedure CommentOn(const AKey: string; const APlace: TNotePlace);
var
  mTracker: IAtlasIssueHandoff;
begin
  mTracker := Tracker;
  if mTracker <> nil then
  begin
    mTracker.CommentIssue(AKey, HandoffNote(APlace), AnswerFor(APlace));
  end;
end;

/// <summary>Issue aus AIssues wählen lassen und APlace daran kommentieren.</summary>
procedure ChooseIssue(const AIssues: TArray<TAtlasIssueHandoffIssue>; const APlace: TNotePlace);
var
  mPlace: TNotePlace;
begin
  mPlace := APlace;
  TNoteHandoffs.FState.Ide.ShowPalette(IssuePicks(AIssues),
    procedure(AId: string)
    begin
      if AId = cOtherKey then
      begin
        CommentOn('', mPlace);
      end
      else
      begin
        CommentOn(AId, mPlace);
      end;
    end);
end;

/// <summary>APlace als Kommentarentwurf an das aktive Issue, ohne aktives an ein gewähltes.</summary>
procedure CommentIssue(const APlace: TNotePlace);
var
  mTracker: IAtlasIssueHandoff;
  mKey: string;
  mIssues: TArray<TAtlasIssueHandoffIssue>;
begin
  mTracker := Tracker;
  if (mTracker = nil) or not mTracker.CanComment(APlace.Project) then
  begin
    Say(TAtlasMarksTextId.NotesNoComment, [TTextUris.FileNameOf(APlace.Project)]);
    Exit;
  end;
  mKey := '';
  if Assigned(TNoteHandoffs.FState.Base.ActiveIssue) then
  begin
    mKey := TNoteHandoffs.FState.Base.ActiveIssue(APlace.Project);
  end;
  mIssues := nil;
  if mKey = '' then
  begin
    mIssues := mTracker.KnownIssues(APlace.Project);
  end;
  if (Length(mIssues) = 0) or (TNoteHandoffs.FState.Ide = nil) then
  begin
    CommentOn(mKey, APlace);
  end
  else
  begin
    ChooseIssue(mIssues, APlace);
  end;
end;

/// <summary>Eintrag ACaption der Liste, der ACommand an der gewählten Notiz ausführt.</summary>
function ListCommand(ACaption: TAtlasMarksTextId; const ACommand: TNoteCommand): TAtlasResultsItemCommand;
begin
  Result := TAtlasResultsItemCommand.Make(TAtlasMarksTexts.Text(ACaption),
    procedure(const AId: string)
    var
      mPlace: TNotePlace;
    begin
      if ListedPlace(AId, mPlace) then
      begin
        ACommand(mPlace);
      end;
    end);
end;

/// <summary>Führt ACommand an der Notiz der Cursorzeile aus; ohne Notiz eine Meldung.</summary>
procedure RunAtCursor(const ACommand: TNoteCommand);
var
  mFileName, mProject, mSource: string;
  mLine, mIndex: Integer;
  mBook: TAtlasNoteBook;
begin
  // Target meldet selbst, wenn es keine Stelle gibt.
  if not TNoteHandoffs.FState.Running or not TNoteHandoffs.FState.Hooks.Target(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := TNoteHandoffs.FState.Base.ProjectOf(mFileName);
  if mProject = '' then
  begin
    Say(TAtlasMarksTextId.NotesNoProject, []);
    Exit;
  end;
  mSource := SourceOf(mFileName);
  mBook := CurrentBook(mProject, mFileName, mSource);
  mIndex := mBook.IndexAt(mFileName, mLine);
  if mIndex < 0 then
  begin
    Say(TAtlasMarksTextId.NotesNone, []);
    Exit;
  end;
  ACommand(PlaceIn(mBook, mIndex, mSource));
end;

/// <summary>Projekt der Datei im Editor, sonst das aktive; '' vor Start.</summary>
function EditorProject: string;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := '';
  if TNoteHandoffs.FState.Running then
  begin
    mFileName := '';
    if TNoteHandoffs.FState.Ide <> nil then
    begin
      TNoteHandoffs.FState.Ide.ActiveFile(mFileName, mLine);
    end;
    Result := TNoteHandoffs.FState.Base.ProjectOf(mFileName);
  end;
end;

{ TAtlasIdeNoteHandoff }

class procedure TAtlasIdeNoteHandoff.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
  const AHooks: TAtlasNoteActionHooks);
begin
  FState.Base := ABase;
  FState.Ide := AIde;
  FState.Hooks := AHooks;
  FState.Running := True;
end;

class procedure TAtlasIdeNoteHandoff.Release;
var
  mTracker: IAtlasIssueHandoff;
begin
  // Der Tracker hält sonst Methodenreferenzen dieses Moduls über dessen Entladen hinaus.
  mTracker := Tracker;
  if mTracker <> nil then
  begin
    mTracker.Forget;
  end;
  FState := Default(TState);
end;

class function TAtlasIdeNoteHandoff.Menu(const AId: string): TArray<TAtlasResultsItemCommand>;
var
  mPlace: TNotePlace;
  mTracker: IAtlasIssueHandoff;
begin
  Result := nil;
  if not ListedPlace(AId, mPlace) then
  begin
    Exit;
  end;
  if mPlace.Found then
  begin
    Result := Result + [ListCommand(TAtlasMarksTextId.NotesTodo, InsertTodo)];
  end;
  mTracker := Tracker;
  if mTracker = nil then
  begin
    Exit;
  end;
  if mTracker.CanCreate(mPlace.Project) then
  begin
    Result := Result + [ListCommand(TAtlasMarksTextId.NotesIssue, CreateIssue)];
  end;
  if mTracker.CanComment(mPlace.Project) then
  begin
    Result := Result + [ListCommand(TAtlasMarksTextId.NotesComment, CommentIssue)];
  end;
end;

class function TAtlasIdeNoteHandoff.CanCreateIssue: Boolean;
var
  mTracker: IAtlasIssueHandoff;
begin
  mTracker := Tracker;
  Result := (mTracker <> nil) and mTracker.CanCreate(EditorProject);
end;

class function TAtlasIdeNoteHandoff.CanComment: Boolean;
var
  mTracker: IAtlasIssueHandoff;
begin
  mTracker := Tracker;
  Result := (mTracker <> nil) and mTracker.CanComment(EditorProject);
end;

class procedure TAtlasIdeNoteHandoff.TodoAtCursor;
begin
  RunAtCursor(InsertTodo);
end;

class procedure TAtlasIdeNoteHandoff.IssueAtCursor;
begin
  RunAtCursor(CreateIssue);
end;

class procedure TAtlasIdeNoteHandoff.CommentAtCursor;
begin
  RunAtCursor(CommentIssue);
end;

end.
