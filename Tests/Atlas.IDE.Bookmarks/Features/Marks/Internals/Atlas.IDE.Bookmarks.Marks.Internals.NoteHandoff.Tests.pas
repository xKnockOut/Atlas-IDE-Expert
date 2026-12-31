unit Atlas.IDE.Bookmarks.Marks.Internals.NoteHandoff.Tests;

// Notizen weitergeben (#3336): als TODO in den Code, als neues Issue und als Kommentar an ein Issue; Einträge in der
// Liste und Befehle für die Notiz an der Cursorzeile. Notizbuch, Editor und Tracker sind Ersatz im Speicher.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.IssueHandoff,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteActions,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteHandoff,
  Atlas.Tests.MarksIde;

type
  /// <summary>Tracker im Speicher: merkt sich die Aufrufe und die Rückmeldungen.</summary>
  TTestIssueHandoff = class(TInterfacedObject, IAtlasIssueHandoff)
  public
    /// <summary>Ein Tracker ist eingerichtet.</summary>
    Ready: Boolean;
    /// <summary>Atlas darf im Tracker schreiben.</summary>
    Writable: Boolean;
    Issues: TArray<TAtlasIssueHandoffIssue>;
    /// <summary>Zuletzt übergebene Notiz.</summary>
    Note: TAtlasIssueHandoffNote;
    /// <summary>„create“ bzw. „comment <Kennung>“ des letzten Aufrufs.</summary>
    Asked: string;
    /// <summary>Rückmeldung des letzten Aufrufs.</summary>
    Done: TProc;
    Forgotten: Integer;
    function CanCreate(const AProject: string): Boolean;
    function CanComment(const AProject: string): Boolean;
    procedure CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
    function KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
    procedure CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote; const ASent: TProc);
    procedure Forget;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteHandoffTests = class
  private
    /// <summary>Geprüfter Dienst.</summary>
    FService: TAtlasIdeNoteHandoff;
    /// <summary>Hält FService am Leben.</summary>
    FKeep: IInterface;
    FLanguage: TAtlasLanguage;
    FSource: TAtlasSettingsSource;
    FBook: TAtlasNoteBook;
    FTexts: TDictionary<string, string>;
    FFake: TTestMarksIde;
    FIde: IAtlasMarksIde;
    FTracker: TTestIssueHandoff;
    FHandoff: IAtlasIssueHandoff;
    FActiveIssue: string;
    /// <summary>Fehler, den der Editor beim Einfügen meldet; '' = Einfügen gelingt.</summary>
    FInsertError: string;
    FMessage: string;
    /// <summary>Notizen nach dem Weitergeben behalten (notes.keepAfterHandoff).</summary>
    procedure Keep(AOn: Boolean);
    function Base: TAtlasMarksBase;
    function Hooks: TAtlasNoteActionHooks;
    /// <summary>Fügt ALines vor ALine in den Text von AFileName ein, wie der Editor.</summary>
    function Insert(const AFileName: string; ALine: Integer; const ALines: TArray<string>;
      const ATitle: string): string;
    /// <summary>Notiz AText an der Zeile „Result“.</summary>
    function AddNote(const AText: string): string;
    /// <summary>Beschriftungen der Einträge zur Notiz AId, mit „|“ getrennt.</summary>
    function Captions(const AId: string): string;
    /// <summary>Führt den Eintrag AIndex des Kontextmenüs zur Notiz AId aus.</summary>
    procedure Run(const AId: string; AIndex: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>TODO eingerückt über der Zeile, die Notiz ist danach gelöscht.</summary>
    [Test]
    procedure TodoIsInsertedAndNoteRemoved;
    /// <summary>Mit notes.keepAfterHandoff bleibt die Notiz an ihrer Zeile.</summary>
    [Test]
    procedure KeptNoteFollowsItsLine;
    /// <summary>Behalten, und derselbe Block steht davor schon einmal: Die Notiz bleibt an ihrem.</summary>
    [Test]
    procedure KeptNoteStaysAtItsOfTwoEqualBlocks;
    /// <summary>Der Editor lehnt ab: Notiz bleibt, Meldung mit Grund.</summary>
    [Test]
    procedure FailedInsertKeepsNote;
    /// <summary>Über der Notiz getippt, noch nicht neu verankert: Es zählt der aktuelle Text.</summary>
    [Test]
    procedure TodoUsesCurrentText;
    /// <summary>Ohne Tracker, ohne eingerichteten Tracker und ohne Schreibrecht fehlen die Befehle dazu.</summary>
    [Test]
    procedure EntriesFollowTracker;
    /// <summary>Die Notiz geht mit Stelle und Codezeile zum Tracker; erst die Rückmeldung löscht sie.</summary>
    [Test]
    procedure CreatedIssueRemovesNote;
    /// <summary>Seit dem Weitergeben geändert: Den neuen Text hat der Tracker nicht, die Notiz bleibt.</summary>
    [Test]
    procedure ChangedNoteIsNotRemoved;
    /// <summary>Seit dem Weitergeben gelöscht: nichts mehr zu tun, keine Meldung.</summary>
    [Test]
    procedure DeletedNoteNeedsNoMessage;
    /// <summary>Die Kennung kam in die Zeile der behaltenen Notiz: kein „Zeile geändert“.</summary>
    [Test]
    procedure KeptNoteTakesLineWithKey;
    [Test]
    procedure CommentGoesToActiveIssue;
    /// <summary>Ohne aktives Issue: Auswahl aus den bekannten, zuletzt „Andere Kennung …“.</summary>
    [Test]
    procedure CommentAsksWithoutActiveIssue;
    /// <summary>Kein Issue bekannt: Der Tracker fragt gleich nach der Kennung.</summary>
    [Test]
    procedure CommentWithoutKnownIssuesAsksKey;
    /// <summary>Verwaiste Notiz: kein TODO, Issue und Kommentar ohne Zeile.</summary>
    [Test]
    procedure OrphanGoesWithoutLine;
    [Test]
    procedure CommandsUseNoteAtCursor;
    [Test]
    procedure CommandsReportMissingNote;
    /// <summary>Nach dem Abmelden bleibt eine späte Rückmeldung ohne Wirkung (Regel 3).</summary>
    [Test]
    procedure ReleaseForgetsAnswers;
  end;

implementation

uses
  Atlas.Text.Anchors.Line,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.Tests.FixedSettings;

const
  cProject = 'C:\Projekte\Demo.dproj';
  cFile = 'C:\Projekte\Kunde.pas';
  cCode = '  Result := Round(X * 100) / 100;';
  cTodo = '  // TODO: Rundung prüfen';
  /// <summary>Zeile (0-basiert) von cCode.</summary>
  cCodeLine = 9;

/// <summary>Unit mit TKunde.Runde; ABody ersetzt deren einzige Anweisung.</summary>
function UnitText(const ABody: string): string;
begin
  Result := string.Join(#10, TArray<string>.Create('unit Kunde;', 'interface', 'type', '  TKunde = class',
    '    function Runde(X: Double): Double;', '  end;', 'implementation', 'function TKunde.Runde(X: Double): Double;',
    'begin', ABody, 'end;', 'end.')) + #10;
end;

{ TTestIssueHandoff }

function TTestIssueHandoff.CanCreate(const AProject: string): Boolean;
begin
  Result := Ready and (AProject = cProject);
end;

function TTestIssueHandoff.CanComment(const AProject: string): Boolean;
begin
  Result := Writable and (AProject = cProject);
end;

procedure TTestIssueHandoff.CreateIssue(const ANote: TAtlasIssueHandoffNote; const ACreated: TProc);
begin
  Asked := 'create';
  Note := ANote;
  Done := ACreated;
end;

function TTestIssueHandoff.KnownIssues(const AProject: string): TArray<TAtlasIssueHandoffIssue>;
begin
  Result := Issues;
end;

procedure TTestIssueHandoff.CommentIssue(const AKey: string; const ANote: TAtlasIssueHandoffNote;
  const ASent: TProc);
begin
  Asked := 'comment ' + AKey;
  Note := ANote;
  Done := ASent;
end;

procedure TTestIssueHandoff.Forget;
begin
  Inc(Forgotten);
end;

{ TAtlasNoteHandoffTests }

procedure TAtlasNoteHandoffTests.Setup;
begin
  FService := TAtlasIdeNoteHandoff.Create;
  FKeep := FService;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TAtlasSettings.Source;
  Keep(False);
  FTexts := TDictionary<string, string>.Create;
  FTexts.Add(cFile, UnitText(cCode));
  FBook := TAtlasNoteBook.Create(cProject);
  FActiveIssue := '';
  FInsertError := '';
  FMessage := '';
  FFake := TTestMarksIde.Create;
  FIde := FFake;
  FTracker := TTestIssueHandoff.Create;
  FTracker.Ready := True;
  FTracker.Writable := True;
  FHandoff := FTracker;
  FService.Start(Base, FIde, Hooks);
end;

procedure TAtlasNoteHandoffTests.TearDown;
begin
  if FService <> nil then
  begin
    FService.Release;
  end;
  FService := nil;
  FKeep := nil;
  if FTracker <> nil then
  begin
    FTracker.Done := nil;
  end;
  FTracker := nil;
  FHandoff := nil;
  FFake := nil;
  FIde := nil;
  FBook := Default(TAtlasNoteBook);
  FActiveIssue := '';
  FInsertError := '';
  FMessage := '';
  FreeAndNil(FTexts);
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasNoteHandoffTests.Keep(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'NotesKeepAfterHandoff', AOn);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasNoteHandoffTests.Insert(const AFileName: string; ALine: Integer;
  const ALines: TArray<string>; const ATitle: string): string;
var
  mLines: TArray<string>;
begin
  Result := FInsertError;
  if Result = '' then
  begin
    mLines := FTexts[AFileName].Split([#10]);
    FTexts[AFileName] := string.Join(#10, Copy(mLines, 0, ALine) + ALines + Copy(mLines, ALine, MaxInt));
  end;
end;

function TAtlasNoteHandoffTests.Base: TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.Message :=
    procedure(AText: string)
    begin
      FMessage := AText;
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := FTexts[AFileName];
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := cProject;
    end;
  Result.InsertLines := Insert;
  Result.Handoff :=
    function: IAtlasIssueHandoff
    begin
      Result := FHandoff;
    end;
  Result.ActiveIssue :=
    function(AProject: string): string
    begin
      Result := FActiveIssue;
    end;
end;

function TAtlasNoteHandoffTests.Hooks: TAtlasNoteActionHooks;
begin
  Result := Default(TAtlasNoteActionHooks);
  Result.Book :=
    function(AProject: string): TAtlasNoteBook
    begin
      Result := FBook;
    end;
  Result.Change :=
    function(const AProject: string; const AChange: TAtlasNoteBookChange; const ASelectId: string): Boolean
    begin
      Result := AChange(FBook);
    end;
  Result.ListProject :=
    function: string
    begin
      Result := cProject;
    end;
  Result.Target :=
    function(out AFileName: string; out ALine: Integer): Boolean
    begin
      Result := FIde.ActiveFile(AFileName, ALine);
    end;
end;

function TAtlasNoteHandoffTests.AddNote(const AText: string): string;
begin
  Result := FBook.Add(cFile, TAtlasLineAnchors.Lines(FTexts[cFile]), cCodeLine, AText, 0);
end;

function TAtlasNoteHandoffTests.Captions(const AId: string): string;
var
  mCommand: TAtlasResultsItemCommand;
begin
  Result := '';
  for mCommand in FService.Menu(AId) do
  begin
    Result := Result + mCommand.Caption + '|';
  end;
end;

procedure TAtlasNoteHandoffTests.Run(const AId: string; AIndex: Integer);
var
  mCommands: TArray<TAtlasResultsItemCommand>;
begin
  mCommands := FService.Menu(AId);
  mCommands[AIndex].Run(AId);
end;

procedure TAtlasNoteHandoffTests.TodoIsInsertedAndNoteRemoved;
begin
  Run(AddNote('Rundung prüfen'), 0);
  Assert.AreEqual(UnitText(cTodo + #10 + cCode), FTexts[cFile]);
  Assert.AreEqual(0, FBook.Count, 'Vorgabe: gelöscht');
  Assert.AreEqual('', FMessage);
end;

procedure TAtlasNoteHandoffTests.KeptNoteFollowsItsLine;
begin
  Keep(True);
  Run(AddNote('Rundung prüfen'#10'bei großen Zahlen'), 0);
  Assert.AreEqual(UnitText(cTodo + #10'  //       bei großen Zahlen'#10 + cCode), FTexts[cFile]);
  Assert.AreEqual(1, FBook.Count);
  Assert.AreEqual(cCodeLine + 2, FBook.Notes[0].Line);
  Assert.IsFalse(FBook.Notes[0].LineChanged);
end;

procedure TAtlasNoteHandoffTests.KeptNoteStaysAtItsOfTwoEqualBlocks;
const
  // Mehr gleiche Zeilen, als die Verankerung um eine Stelle herum vergleicht.
  cOpen = '  Lock;'#10'  Load;'#10'  Check;'#10'  Sort;'#10;
  cCount = '  Inc(FCount);';
  cClose = #10'  Save;'#10'  Show;'#10'  Log;'#10'  Unlock;';
begin
  Keep(True);
  FTexts[cFile] := UnitText(cOpen + cCount + cClose + #10 + cOpen + cCount + cClose);
  Run(FBook.Add(cFile, TAtlasLineAnchors.Lines(FTexts[cFile]), cCodeLine + 13, 'zweimal?', 0), 0);
  Assert.AreEqual(UnitText(cOpen + cCount + cClose + #10 + cOpen + '  // TODO: zweimal?'#10 + cCount + cClose),
    FTexts[cFile]);
  Assert.AreEqual(cCodeLine + 14, FBook.Notes[0].Line);
end;

procedure TAtlasNoteHandoffTests.FailedInsertKeepsNote;
begin
  FInsertError := 'schreibgeschützt';
  Run(AddNote('Rundung prüfen'), 0);
  Assert.AreEqual(1, FBook.Count);
  Assert.AreEqual('TODO nicht eingefügt: schreibgeschützt', FMessage);
end;

procedure TAtlasNoteHandoffTests.TodoUsesCurrentText;
var
  mId: string;
begin
  mId := AddNote('Rundung prüfen');
  FTexts[cFile] := UnitText('  if X = 0 then'#10'    Exit(0);'#10 + cCode);
  Run(mId, 0);
  Assert.AreEqual(UnitText('  if X = 0 then'#10'    Exit(0);'#10 + cTodo + #10 + cCode), FTexts[cFile]);
end;

procedure TAtlasNoteHandoffTests.EntriesFollowTracker;
var
  mId: string;
begin
  mId := AddNote('Rundung prüfen');
  Assert.AreEqual('Als TODO einfügen|Issue anlegen …|Als Kommentar an Issue …|', Captions(mId));
  FTracker.Writable := False;
  Assert.AreEqual('Als TODO einfügen|Issue anlegen …|', Captions(mId));
  FTracker.Ready := False;
  Assert.AreEqual('Als TODO einfügen|', Captions(mId));
  Assert.IsFalse(FService.CanCreateIssue or FService.CanComment);
  FTracker := nil;
  FHandoff := nil;
  Assert.AreEqual('Als TODO einfügen|', Captions(mId));
  Assert.IsFalse(FService.CanCreateIssue or FService.CanComment);
  Assert.AreEqual('', Captions('fehlt'));
end;

procedure TAtlasNoteHandoffTests.CreatedIssueRemovesNote;
begin
  Run(AddNote('Rundung prüfen'), 1);
  Assert.AreEqual('create', FTracker.Asked);
  Assert.AreEqual(cProject, FTracker.Note.Project);
  Assert.AreEqual('Rundung prüfen', FTracker.Note.Text);
  Assert.AreEqual(cFile, FTracker.Note.FileName);
  Assert.AreEqual(cCodeLine, FTracker.Note.Line);
  Assert.AreEqual('TKunde.Runde', FTracker.Note.Method);
  Assert.AreEqual(cCode, FTracker.Note.LineText);
  Assert.AreEqual(1, FBook.Count, 'Abbrechen ändert nichts');
  FTracker.Done();
  Assert.AreEqual(0, FBook.Count);
end;

procedure TAtlasNoteHandoffTests.ChangedNoteIsNotRemoved;
var
  mId: string;
begin
  mId := AddNote('Rundung prüfen');
  Run(mId, 1);
  FBook.SetText(mId, 'Rundung prüfen, auch bei negativen Zahlen', 0);
  FTracker.Done();
  Assert.AreEqual(1, FBook.Count);
  Assert.AreEqual('Rundung prüfen, auch bei negativen Zahlen', FBook.Notes[0].Text);
  Assert.AreEqual('Die Notiz wurde seit dem Weitergeben geändert und bleibt.', FMessage);
end;

procedure TAtlasNoteHandoffTests.DeletedNoteNeedsNoMessage;
var
  mId: string;
begin
  mId := AddNote('Rundung prüfen');
  Run(mId, 1);
  FBook.Remove(mId);
  FTracker.Done();
  Assert.AreEqual(0, FBook.Count);
  Assert.AreEqual('', FMessage);
end;

procedure TAtlasNoteHandoffTests.KeptNoteTakesLineWithKey;
begin
  Keep(True);
  FTexts[cFile] := UnitText('  // TODO: Rundung');
  Run(AddNote('Rundung prüfen'), 1);
  FTexts[cFile] := UnitText('  // TODO #3340: Rundung');
  FTracker.Done();
  Assert.AreEqual(1, FBook.Count);
  Assert.IsFalse(FBook.Notes[0].LineChanged);
  Assert.AreEqual('// TODO #3340: Rundung', FBook.Notes[0].Anchor.Text);
end;

procedure TAtlasNoteHandoffTests.CommentGoesToActiveIssue;
begin
  FActiveIssue := '#753';
  Run(AddNote('Rundung prüfen'), 2);
  Assert.AreEqual('comment #753', FTracker.Asked);
  Assert.AreEqual('Rundung prüfen', FTracker.Note.Text);
  Assert.AreEqual(1, FBook.Count, 'noch nicht gesendet');
  FTracker.Done();
  Assert.AreEqual(0, FBook.Count);
end;

procedure TAtlasNoteHandoffTests.CommentAsksWithoutActiveIssue;
var
  mId: string;
begin
  mId := AddNote('Rundung prüfen');
  SetLength(FTracker.Issues, 1);
  FTracker.Issues[0].Key := 'ATL-12';
  FTracker.Issues[0].Title := 'Summen falsch';
  Run(mId, 2);
  Assert.AreEqual('', FTracker.Asked, 'erst nach der Auswahl');
  Assert.AreEqual(2, Integer(Length(FFake.Picks)));
  Assert.AreEqual('ATL-12', FFake.Picks[0].Caption);
  Assert.AreEqual('Summen falsch', FFake.Picks[0].Description);
  Assert.AreEqual('Andere Kennung …', FFake.Picks[1].Caption);
  FFake.Choose(0);
  Assert.AreEqual('comment ATL-12', FTracker.Asked);
  Run(mId, 2);
  FFake.Choose(1);
  Assert.AreEqual('comment ', FTracker.Asked, 'der Tracker fragt nach der Kennung');
end;

procedure TAtlasNoteHandoffTests.CommentWithoutKnownIssuesAsksKey;
begin
  Run(AddNote('Rundung prüfen'), 2);
  Assert.AreEqual('comment ', FTracker.Asked);
  Assert.AreEqual(0, Integer(Length(FFake.Picks)));
end;

procedure TAtlasNoteHandoffTests.OrphanGoesWithoutLine;
var
  mId: string;
begin
  mId := AddNote('Rundung prüfen');
  FTexts[cFile] := 'unit Kunde;'#10'end.'#10;
  Assert.AreEqual('Issue anlegen …|Als Kommentar an Issue …|', Captions(mId));
  Run(mId, 0);
  Assert.AreEqual(-1, FTracker.Note.Line);
  Assert.AreEqual('', FTracker.Note.LineText);
  Assert.AreEqual('TKunde.Runde', FTracker.Note.Method);
end;

procedure TAtlasNoteHandoffTests.CommandsUseNoteAtCursor;
begin
  AddNote('Rundung prüfen');
  FFake.Active(cFile, cCodeLine);
  Assert.IsTrue(FService.CanCreateIssue and FService.CanComment);
  FService.IssueAtCursor;
  Assert.AreEqual('create', FTracker.Asked);
  FService.CommentAtCursor;
  Assert.AreEqual('comment ', FTracker.Asked);
  FService.TodoAtCursor;
  Assert.AreEqual(UnitText(cTodo + #10 + cCode), FTexts[cFile]);
  Assert.AreEqual(0, FBook.Count);
end;

procedure TAtlasNoteHandoffTests.CommandsReportMissingNote;
begin
  AddNote('Rundung prüfen');
  FFake.Active(cFile, 1);
  FService.TodoAtCursor;
  Assert.AreEqual('An dieser Zeile steht keine Notiz.', FMessage);
  FFake.Active(cFile, cCodeLine);
  FTracker.Ready := False;
  FTracker.Writable := False;
  FMessage := '';
  FService.IssueAtCursor;
  Assert.AreEqual('Für Demo.dproj ist kein Issue-Tracker eingerichtet.', FMessage);
  FMessage := '';
  FService.CommentAtCursor;
  Assert.AreEqual('Atlas kann für Demo.dproj keine Issue-Kommentare schreiben (Issue-Fenster oder Schreibrecht ' +
    'ist aus).', FMessage);
  Assert.AreEqual('', FTracker.Asked);
end;

procedure TAtlasNoteHandoffTests.ReleaseForgetsAnswers;
begin
  Run(AddNote('Rundung prüfen'), 1);
  FService.Release;
  Assert.AreEqual(1, FTracker.Forgotten);
  FTracker.Done();
  Assert.AreEqual(1, FBook.Count);
  Assert.AreEqual('', Captions(FBook.Notes[0].Id));
  Assert.IsFalse(FService.CanCreateIssue);
end;

end.
