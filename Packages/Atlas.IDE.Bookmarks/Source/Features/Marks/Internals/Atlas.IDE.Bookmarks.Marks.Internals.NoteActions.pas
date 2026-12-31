/// <summary>Notizen neu anheften und umziehen: Einträge im Kontextmenü der Liste und Befehle der Palette.</summary>
/// <remarks>
/// Ablauf um den Methodenanker der Notizen (#3334), ohne VCL und Open Tools API:
/// - „Zeile bestätigen“ bei „Zeile geändert“: Die Notiz gehört zur Zeile, an der sie jetzt steht.
/// - „An Cursorzeile heften“ für verwaiste Notizen: an die Schreibmarke des aktiven Editors (gleiches Projekt).
/// - „Nach … umziehen“ für verwaiste Notizen, deren Methode in einer anderen Datei des Projekts steht: FindMoves fragt
///   den Server je Methode einmal (TAtlasMarksBase.FindMethod), eine nach der anderen; als Ziel zählt eine Datei nur,
///   wenn der Methodenanker die Methode darin findet (TAtlasNoteBook.MoveTo). Ohne Server fehlt nur dieser Eintrag;
///   der Befehl der Palette sagt dann, dass niemand gesucht hat.
/// Jede Änderung speichert sofort über den Dienst der Notizen (TAtlasNoteActionHooks). Nach Release bleibt eine späte
/// Antwort des Servers ohne Wirkung (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteActions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

type
  /// <summary>Änderung an einem Notizbuch; False = nichts geändert.</summary>
  TAtlasNoteBookChange = reference to function(var ABook: TAtlasNoteBook): Boolean;
  /// <summary>Führt AChange am Notizbuch von AProject aus, speichert, zeichnet neu und wählt ASelectId in der Liste.
  /// </summary>
  TAtlasNoteBookChanger = reference to function(const AProject: string; const AChange: TAtlasNoteBookChange;
    const ASelectId: string): Boolean;

  /// <summary>Datei und Zeile (0-basiert) für einen Befehl: nach Rechtsklick in die Rinne die angeklickte Zeile, sonst
  /// die der Schreibmarke; False mit Meldung.</summary>
  TAtlasNoteTarget = reference to function(out AFileName: string; out ALine: Integer): Boolean;

  /// <summary>Was die Befehle vom Dienst der Notizen brauchen.</summary>
  TAtlasNoteActionHooks = record
    /// <summary>Notizbuch eines Projekts.</summary>
    Book: TFunc<string, TAtlasNoteBook>;
    /// <summary>Ändert und speichert ein Notizbuch.</summary>
    Change: TAtlasNoteBookChanger;
    /// <summary>Projekt, dessen Notizen die Liste zeigt; '' ohne Liste.</summary>
    ListProject: TFunc<string>;
    /// <summary>Stelle für die Befehle zum Weitergeben (#3336).</summary>
    Target: TAtlasNoteTarget;
  end;

  /// <summary>Mögliches Ziel einer verwaisten Notiz.</summary>
  TAtlasNoteMove = record
    /// <summary>Kennung der verwaisten Notiz.</summary>
    NoteId: string;
    /// <summary>Datei, in der die Methode der Notiz jetzt steht.</summary>
    FileName: string;
    /// <summary>„Nach Runden.pas umziehen (TKunde.Runde)“.</summary>
    Caption: string;
  end;

  /// <summary>Befehle samt dem, was der Dienst der Notizen von ihnen braucht.</summary>
  IAtlasNoteActionService = interface(IAtlasNoteActions)
    ['{66FDD0D0-461D-4E03-9A5A-FD5CA13D51EE}']
    /// <summary>Dienste setzen; frühere Ergebnisse der Suche fallen weg.</summary>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AHooks: TAtlasNoteActionHooks);
    /// <summary>Dienste vergessen; offene Antworten bleiben ohne Wirkung.</summary>
    procedure Release;
    /// <summary>Weitere Einträge im Kontextmenü der Liste für die Notiz AId.</summary>
    function Menu(const AId: string): TArray<TAtlasResultsItemCommand>;
    /// <summary>Sucht zu den verwaisten Notizen von AProject die neuen Dateien ihrer Methoden; ADone (darf nil sein)
    /// nach der letzten Antwort.</summary>
    procedure FindMoves(const AProject: string; const ADone: TProc);
    /// <summary>Änderung „Zeile bestätigen“: Die Notiz AId übernimmt die Zeile, an der sie nach dem aktuellen Text
    /// steht; ohne Text der Datei ändert sie nichts.</summary>
    function ConfirmLine(const AId: string): TAtlasNoteBookChange;
  end;

  /// <summary>Befehle zum Bestätigen, Anheften und Umziehen von Notizen.</summary>
  TAtlasIdeNoteActions = class(TInterfacedObject, IAtlasNoteActions, IAtlasNoteActionService)
  public const
    /// <summary>So viele Methoden fragt FindMoves höchstens beim Server an.</summary>
    cMaxSearches = 50;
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
      /// <summary>Gefundene Ziele der letzten Suche.</summary>
      Moves: TArray<TAtlasNoteMove>;
      /// <summary>Die letzte Suche endete, weil der Server nicht läuft; übrige Methoden sind nicht gefragt.</summary>
      Unasked: Boolean;
    end;
  private
    /// <summary>Dienste und Ergebnisse; leer ohne Start.</summary>
    FState: TState;
    /// <summary>Nummer der letzten Suche; eine Antwort zu einer älteren zählt nicht.</summary>
    FSearch: Integer;
    /// <summary>Zeigt den Text AId mit AArgs in der Meldungsansicht.</summary>
    procedure Say(AId: TAtlasMarksTextId; const AArgs: array of const);
    /// <summary>Zeilen des aktuellen Texts von AFileName; nil ohne Text.</summary>
    function LinesOf(const AFileName: string): TArray<string>;
    /// <summary>Datei und Zeile (0-basiert) der Schreibmarke; False mit Meldung.</summary>
    function CursorPlace(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Projekt der Datei im Editor, sonst das aktive; '' mit Meldung.</summary>
    function CursorProject: string;
    /// <summary>Heftet die Notiz AId an Zeile ALine (0-basiert) von AFileName.</summary>
    function PinChange(const AId, AFileName: string; ALine: Integer): TAtlasNoteBookChange;
    /// <summary>Zieht die Notiz AId zu ihrer Methode in AFileName um.</summary>
    function MoveChange(const AId, AFileName: string): TAtlasNoteBookChange;
    /// <summary>Heftet die Notiz AId von AProject an ALine von AFileName, wenn die Datei zum Projekt gehört.</summary>
    procedure Pin(const AProject, AId, AFileName: string; ALine: Integer);
    /// <summary>Eintrag „Zeile bestätigen“ der Liste.</summary>
    procedure ConfirmListed(const AId: string);
    /// <summary>Eintrag „An Cursorzeile heften“ der Liste.</summary>
    procedure PinListed(const AId: string);
    /// <summary>Eintrag „Nach … umziehen“; eigene Routine, damit er nur sein Ziel festhält.</summary>
    function MoveCommand(const AMove: TAtlasNoteMove): TAtlasResultsItemCommand;
    /// <summary>Findet der Methodenanker der Notiz AId ihre Methode in AFileName? Geprüft an einer Kopie.</summary>
    function Fits(const ABook: TAtlasNoteBook; const AId, AFileName: string): Boolean;
    /// <summary>Ziele unter AFiles für die Notiz ANote von AProject.</summary>
    function TargetsOf(const AProject: string; const ABook: TAtlasNoteBook; const ANote: TAtlasNote;
      const AFiles: TArray<string>): TArray<TAtlasNoteMove>;
    /// <summary>Antwort AFiles zur Methode AMethod: Ziele aller verwaisten Notizen dieser Methode merken.</summary>
    procedure TakeFiles(const AProject, AMethod: string; const AFiles: TArray<string>);
    /// <summary>Methoden der verwaisten Notizen von AProject, jede einmal, höchstens cMaxSearches.</summary>
    function OrphanedMethods(const AProject: string): TArray<string>;
    /// <summary>Fragt den Server nach der ersten Methode aus AMethods; ohne weitere ruft es ADone.</summary>
    procedure AskNext(const AProject: string; const AMethods: TArray<string>; ASearch: Integer; const ADone: TProc);
    /// <summary>Antwort zur ersten Methode aus AMethods, danach die nächste; nichts, wenn inzwischen eine neue Suche
    /// läuft oder das Modul gestoppt ist.</summary>
    function AnswerTo(const AProject: string; const AMethods: TArray<string>; ASearch: Integer;
      const ADone: TProc): TProc<TArray<string>>;
    /// <summary>Suche beendet: Ziele von AProject zur Auswahl zeigen, ohne Ziel eine Meldung (auch, wenn der Server
    /// nicht läuft und deshalb niemand gesucht hat).</summary>
    procedure ChooseMove(const AProject: string);
  public
    /// <inheritdoc/>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AHooks: TAtlasNoteActionHooks);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Menu(const AId: string): TArray<TAtlasResultsItemCommand>;
    /// <inheritdoc/>
    procedure FindMoves(const AProject: string; const ADone: TProc);
    /// <inheritdoc/>
    function ConfirmLine(const AId: string): TAtlasNoteBookChange;
    /// <inheritdoc/>
    procedure ConfirmAtCursor;
    /// <inheritdoc/>
    procedure PinOrphan;
    /// <inheritdoc/>
    procedure MoveOrphan;
  end;

implementation

uses
  Atlas.Text.Anchors.Line,
  Atlas.Text.PathKeys,
  Atlas.Text.PortablePaths,
  Atlas.Text.Uris,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths;

{ TAtlasIdeNoteActions }

procedure TAtlasIdeNoteActions.Say(AId: TAtlasMarksTextId; const AArgs: array of const);
begin
  TAtlasCalls.Send(FState.Base.Message, TAtlasMarksTexts.Fmt(AId, AArgs));
end;

function TAtlasIdeNoteActions.LinesOf(const AFileName: string): TArray<string>;
var
  mText: string;
begin
  Result := nil;
  if Assigned(FState.Base.CurrentText) then
  begin
    mText := FState.Base.CurrentText(AFileName);
    if mText <> '' then
    begin
      Result := TAtlasLineAnchors.Lines(mText);
    end;
  end;
end;

function TAtlasIdeNoteActions.CursorPlace(out AFileName: string; out ALine: Integer): Boolean;
begin
  AFileName := '';
  ALine := -1;
  Result := FState.Running and (FState.Ide <> nil) and
    FState.Ide.ActiveFile(AFileName, ALine) and (AFileName <> '');
  if not Result then
  begin
    Say(TAtlasMarksTextId.NotesNoEditor, []);
  end;
end;

function TAtlasIdeNoteActions.CursorProject: string;
var
  mFileName: string;
  mLine: Integer;
begin
  Result := '';
  if not FState.Running then
  begin
    Exit;
  end;
  mFileName := '';
  if FState.Ide <> nil then
  begin
    FState.Ide.ActiveFile(mFileName, mLine);
  end;
  Result := FState.Base.ProjectOf(mFileName);
  if Result = '' then
  begin
    Say(TAtlasMarksTextId.NotesNoProject, []);
  end;
end;

{ Änderungen }

function TAtlasIdeNoteActions.ConfirmLine(const AId: string): TAtlasNoteBookChange;
begin
  Result :=
    function(var ABook: TAtlasNoteBook): Boolean
    var
      mIndex: Integer;
      mLines: TArray<string>;
    begin
      Result := False;
      mIndex := ABook.IndexOf(AId);
      if mIndex < 0 then
      begin
        Exit;
      end;
      mLines := LinesOf(ABook.Notes[mIndex].FileName);
      if mLines = nil then
      begin
        Exit;
      end;
      Result := ABook.Relocate(ABook.Notes[mIndex].FileName, mLines);
      if ABook.Notes[mIndex].LineChanged and not ABook.Notes[mIndex].Orphaned then
      begin
        Result := ABook.ConfirmLine(AId, mLines);
      end;
    end;
end;

function TAtlasIdeNoteActions.PinChange(const AId, AFileName: string; ALine: Integer): TAtlasNoteBookChange;
begin
  Result :=
    function(var ABook: TAtlasNoteBook): Boolean
    begin
      Result := ABook.PinAt(AId, AFileName, LinesOf(AFileName), ALine);
    end;
end;

function TAtlasIdeNoteActions.MoveChange(const AId, AFileName: string): TAtlasNoteBookChange;
begin
  Result :=
    function(var ABook: TAtlasNoteBook): Boolean
    begin
      Result := ABook.MoveTo(AId, AFileName, LinesOf(AFileName));
    end;
end;

procedure TAtlasIdeNoteActions.Pin(const AProject, AId, AFileName: string; ALine: Integer);
begin
  if not TPathKeys.Same(FState.Base.ProjectOf(AFileName), AProject) then
  begin
    Say(TAtlasMarksTextId.NotesPinOtherProject, [TTextUris.FileNameOf(AProject)]);
    Exit;
  end;
  FState.Hooks.Change(AProject, PinChange(AId, AFileName, ALine), AId);
end;

{ Kontextmenü der Liste }

procedure TAtlasIdeNoteActions.ConfirmListed(const AId: string);
begin
  FState.Hooks.Change(FState.Hooks.ListProject(), ConfirmLine(AId), AId);
end;

procedure TAtlasIdeNoteActions.PinListed(const AId: string);
var
  mFileName: string;
  mLine: Integer;
begin
  if CursorPlace(mFileName, mLine) then
  begin
    Pin(FState.Hooks.ListProject(), AId, mFileName, mLine);
  end;
end;

function TAtlasIdeNoteActions.MoveCommand(const AMove: TAtlasNoteMove): TAtlasResultsItemCommand;
var
  mFileName: string;
begin
  mFileName := AMove.FileName;
  Result := TAtlasResultsItemCommand.Make(AMove.Caption,
    procedure(const AId: string)
    begin
      FState.Hooks.Change(FState.Hooks.ListProject(), MoveChange(AId, mFileName), AId);
    end);
end;

{ Suche nach umgezogenen Methoden }

function TAtlasIdeNoteActions.Fits(const ABook: TAtlasNoteBook; const AId, AFileName: string): Boolean;
var
  mCopy: TAtlasNoteBook;
  mLines: TArray<string>;
begin
  mLines := LinesOf(AFileName);
  mCopy := ABook;
  mCopy.Notes := Copy(ABook.Notes);
  Result := (mLines <> nil) and mCopy.MoveTo(AId, AFileName, mLines);
end;

function TAtlasIdeNoteActions.TargetsOf(const AProject: string; const ABook: TAtlasNoteBook; const ANote: TAtlasNote;
  const AFiles: TArray<string>): TArray<TAtlasNoteMove>;
var
  mFileName: string;
  mMove: TAtlasNoteMove;
  mFiles, mLabels: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mFiles := nil;
  for mFileName in AFiles do
  begin
    if not TPathKeys.Same(mFileName, ANote.FileName) and
      TPathKeys.Same(FState.Base.ProjectOf(mFileName), AProject) and Fits(ABook, ANote.Id, mFileName) then
    begin
      mFiles := mFiles + [mFileName];
    end;
  end;
  mLabels := TPortablePaths.Distinguish(mFiles);
  for mIndex := 0 to High(mFiles) do
  begin
    mMove.NoteId := ANote.Id;
    mMove.FileName := mFiles[mIndex];
    mMove.Caption := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.NotesMoveTo, [mLabels[mIndex], ANote.Method]);
    Result := Result + [mMove];
  end;
end;

procedure TAtlasIdeNoteActions.TakeFiles(const AProject, AMethod: string; const AFiles: TArray<string>);
var
  mBook: TAtlasNoteBook;
  mNote: TAtlasNote;
begin
  if Length(AFiles) = 0 then
  begin
    Exit;
  end;
  mBook := FState.Hooks.Book(AProject);
  for mNote in mBook.Notes do
  begin
    if mNote.Orphaned and SameText(mNote.Method, AMethod) then
    begin
      FState.Moves := FState.Moves + TargetsOf(AProject, mBook, mNote, AFiles);
    end;
  end;
end;

function TAtlasIdeNoteActions.OrphanedMethods(const AProject: string): TArray<string>;
var
  mNote: TAtlasNote;
  mMethod: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mNote in FState.Hooks.Book(AProject).Notes do
  begin
    if not mNote.Orphaned or (mNote.Method = '') or (Length(Result) >= cMaxSearches) then
    begin
      Continue;
    end;
    mKnown := False;
    for mMethod in Result do
    begin
      mKnown := mKnown or SameText(mMethod, mNote.Method);
    end;
    if not mKnown then
    begin
      Result := Result + [mNote.Method];
    end;
  end;
end;

function TAtlasIdeNoteActions.AnswerTo(const AProject: string; const AMethods: TArray<string>; ASearch: Integer;
  const ADone: TProc): TProc<TArray<string>>;
var
  mKeep: IInterface;
begin
  // Der Rückruf kann das Abmelden überleben; er hält den Dienst fest und bleibt dann ohne Wirkung.
  mKeep := Self;
  Result :=
    procedure(AFiles: TArray<string>)
    begin
      if (mKeep <> nil) and FState.Running and (ASearch = FSearch) then
      begin
        TakeFiles(AProject, AMethods[0], AFiles);
        AskNext(AProject, Copy(AMethods, 1, MaxInt), ASearch, ADone);
      end;
    end;
end;

procedure TAtlasIdeNoteActions.AskNext(const AProject: string; const AMethods: TArray<string>; ASearch: Integer;
  const ADone: TProc);
begin
  if Length(AMethods) > 0 then
  begin
    if Assigned(FState.Base.FindMethod) and
      FState.Base.FindMethod(AMethods[0], AnswerTo(AProject, AMethods, ASearch, ADone)) then
    begin
      Exit;
    end;
    // Ohne laufenden Server gibt es keine Antwort; dann ist die Suche zu Ende.
    FState.Unasked := True;
  end;
  if Assigned(ADone) then
  begin
    ADone();
  end;
end;

{ Palette }

/// <summary>Verwaiste Notizen von ABook als Einträge der Palette.</summary>
function OrphanPicks(const ABook: TAtlasNoteBook): TArray<TAtlasBookmarkPick>;
var
  mNote: TAtlasNote;
  mPick: TAtlasBookmarkPick;
begin
  Result := nil;
  for mNote in ABook.Notes do
  begin
    if mNote.Orphaned then
    begin
      mPick := Default(TAtlasBookmarkPick);
      mPick.Id := mNote.Id;
      mPick.Caption := mNote.Title;
      mPick.Path := TAtlasMarkPaths.Place(mNote.FileName, mNote.Line, mNote.Method);
      mPick.Description := mNote.Anchor.Text;
      Result := Result + [mPick];
    end;
  end;
end;

/// <summary>Gefundene Ziele als Einträge der Palette; Id ist der Index in AMoves.</summary>
function MovePicks(const ABook: TAtlasNoteBook; const AMoves: TArray<TAtlasNoteMove>): TArray<TAtlasBookmarkPick>;
var
  mIndex, mNote: Integer;
  mPick: TAtlasBookmarkPick;
begin
  Result := nil;
  for mIndex := 0 to High(AMoves) do
  begin
    mNote := ABook.IndexOf(AMoves[mIndex].NoteId);
    if mNote >= 0 then
    begin
      mPick := Default(TAtlasBookmarkPick);
      mPick.Id := IntToStr(mIndex);
      mPick.Caption := ABook.Notes[mNote].Title;
      mPick.Path := TAtlasMarkPaths.Place(ABook.Notes[mNote].FileName, ABook.Notes[mNote].Line, '');
      mPick.Description := AMoves[mIndex].Caption;
      Result := Result + [mPick];
    end;
  end;
end;

procedure TAtlasIdeNoteActions.ChooseMove(const AProject: string);
var
  mMoves: TArray<TAtlasNoteMove>;
begin
  mMoves := FState.Moves;
  if (Length(mMoves) = 0) and FState.Unasked then
  begin
    Say(TAtlasMarksTextId.NotesNotSearched, []);
    Exit;
  end;
  if (Length(mMoves) = 0) or (FState.Ide = nil) then
  begin
    Say(TAtlasMarksTextId.NotesNoMoves, [TTextUris.FileNameOf(AProject)]);
    Exit;
  end;
  FState.Ide.ShowPalette(MovePicks(FState.Hooks.Book(AProject), mMoves),
    procedure(AId: string)
    var
      mMove: TAtlasNoteMove;
    begin
      if FState.Running then
      begin
        mMove := mMoves[StrToInt(AId)];
        FState.Hooks.Change(AProject, MoveChange(mMove.NoteId, mMove.FileName), mMove.NoteId);
      end;
    end);
end;

procedure TAtlasIdeNoteActions.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
  const AHooks: TAtlasNoteActionHooks);
begin
  FState := Default(TState);
  FState.Base := ABase;
  FState.Ide := AIde;
  FState.Hooks := AHooks;
  FState.Running := True;
  Inc(FSearch);
end;

procedure TAtlasIdeNoteActions.Release;
begin
  FState := Default(TState);
  Inc(FSearch);
end;

function TAtlasIdeNoteActions.Menu(const AId: string): TArray<TAtlasResultsItemCommand>;
var
  mBook: TAtlasNoteBook;
  mIndex: Integer;
  mMove: TAtlasNoteMove;
begin
  Result := nil;
  if not FState.Running or (FState.Hooks.ListProject() = '') then
  begin
    Exit;
  end;
  mBook := FState.Hooks.Book(FState.Hooks.ListProject());
  mIndex := mBook.IndexOf(AId);
  if mIndex < 0 then
  begin
    Exit;
  end;
  if mBook.Notes[mIndex].Orphaned then
  begin
    for mMove in FState.Moves do
    begin
      if SameText(mMove.NoteId, AId) then
      begin
        Result := Result + [MoveCommand(mMove)];
      end;
    end;
    Result := Result + [TAtlasResultsItemCommand.Make(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesPin), PinListed)];
  end
  else if mBook.Notes[mIndex].LineChanged then
  begin
    Result := [TAtlasResultsItemCommand.Make(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesConfirmLine),
      ConfirmListed)];
  end;
end;

procedure TAtlasIdeNoteActions.FindMoves(const AProject: string; const ADone: TProc);
begin
  if not FState.Running or (AProject = '') then
  begin
    Exit;
  end;
  Inc(FSearch);
  FState.Moves := nil;
  FState.Unasked := False;
  AskNext(AProject, OrphanedMethods(AProject), FSearch, ADone);
end;

procedure TAtlasIdeNoteActions.ConfirmAtCursor;
var
  mFileName, mProject: string;
  mLine, mIndex: Integer;
  mBook: TAtlasNoteBook;
begin
  if not CursorPlace(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := FState.Base.ProjectOf(mFileName);
  mBook := FState.Hooks.Book(mProject);
  mIndex := mBook.IndexAt(mFileName, mLine);
  if (mIndex < 0) or not mBook.Notes[mIndex].LineChanged then
  begin
    Say(TAtlasMarksTextId.NotesNoChangedLine, []);
    Exit;
  end;
  FState.Hooks.Change(mProject, ConfirmLine(mBook.Notes[mIndex].Id), mBook.Notes[mIndex].Id);
end;

procedure TAtlasIdeNoteActions.PinOrphan;
var
  mFileName, mProject: string;
  mLine: Integer;
  mPicks: TArray<TAtlasBookmarkPick>;
begin
  if not CursorPlace(mFileName, mLine) then
  begin
    Exit;
  end;
  mProject := FState.Base.ProjectOf(mFileName);
  mPicks := OrphanPicks(FState.Hooks.Book(mProject));
  if Length(mPicks) = 0 then
  begin
    Say(TAtlasMarksTextId.NotesNoOrphans, [TTextUris.FileNameOf(mProject)]);
    Exit;
  end;
  FState.Ide.ShowPalette(mPicks,
    procedure(AId: string)
    begin
      if FState.Running then
      begin
        Pin(mProject, AId, mFileName, mLine);
      end;
    end);
end;

procedure TAtlasIdeNoteActions.MoveOrphan;
var
  mProject: string;
begin
  mProject := CursorProject;
  if mProject <> '' then
  begin
    FindMoves(mProject,
      procedure
      begin
        ChooseMove(mProject);
      end);
  end;
end;

end.
