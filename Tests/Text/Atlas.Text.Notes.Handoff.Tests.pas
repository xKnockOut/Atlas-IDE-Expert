unit Atlas.Text.Notes.Handoff.Tests;

// Tests der Weitergabe einer Notiz (#3336): TODO-Kommentar im Stil der Datei über der Zeile der Notiz,
// Issue-Entwurf und Kommentarentwurf mit Stelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TNoteHandoffTests = class
  public
    [Test]
    procedure TodoTakesIndentOfLine;
    /// <summary>Folgezeilen stehen unter dem Text der ersten Zeile, leere Zeilen als leerer Kommentar.</summary>
    [Test]
    procedure TodoContinuesMultiLineNote;
    [Test]
    procedure TodoSkipsEmptyEdgesOfNote;
    [Test]
    procedure TodoOfEmptyNoteHasNoLines;
    [Test]
    procedure TodoStyleDefaultsToColon;
    /// <summary>Die häufigste Form unter den TODO-Kommentaren der Datei gilt; Strings zählen nicht.</summary>
    [Test]
    procedure TodoStyleFollowsMajorityOfFile;
    [Test]
    procedure TodoInPlainStyle;
    /// <summary>Format der To-Do-Liste der IDE; eine } im Text schließt den Kommentar nicht.</summary>
    [Test]
    procedure TodoInBraceStyle;
    /// <summary>Liegt die Zeile in einem mehrzeiligen Kommentar, kommt das TODO über dessen Anfang.</summary>
    [Test]
    procedure TodoGoesAboveBlockComment;
    [Test]
    procedure LocationIsRelativeToRoot;
    /// <summary>Außerhalb der Arbeitsbereiche nur der Dateiname, ohne Ordner.</summary>
    [Test]
    procedure LocationOutsideRootsNamesFileOnly;
    /// <summary>Verwaiste Notiz: Die Zeile ist nicht mehr bekannt.</summary>
    [Test]
    procedure LocationWithoutLine;
    [Test]
    procedure IssueDraftTakesTitleFromFirstLine;
    [Test]
    procedure IssueDraftShortensLongTitle;
    [Test]
    procedure CommentDraftHasTextAndLocation;
    [Test]
    procedure CommentDraftInEnglish;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.IssueDraft,
  Atlas.Text.Notes.Handoff;

const
  cNl = #13#10;

/// <summary>Notiz in Source/Kunde.pas, Zeile 43, in TKunde.Runde unter dem Arbeitsbereich C:\Proj.</summary>
function NoteInput(const AText: string): TNoteHandoffInput;
begin
  Result := Default(TNoteHandoffInput);
  Result.Text := AText;
  Result.FileName := 'C:\Proj\Source\Kunde.pas';
  Result.Line := 42;
  Result.Method := 'TKunde.Runde';
  Result.Roots := ['C:\Proj'];
end;

/// <summary>Kommentarzeilen des TODOs für ANote an Zeile ALine von ASource, mit | verbunden.</summary>
function TodoText(const ASource: string; ALine: Integer; const ANote: string): string;
begin
  Result := string.Join('|', TNoteHandoff.Todo(ASource, ALine, ANote).Lines);
end;

procedure TNoteHandoffTests.TodoTakesIndentOfLine;
var
  mTodo: TNoteTodo;
begin
  mTodo := TNoteHandoff.Todo('begin' + cNl + '  if A then' + cNl + '    B;' + cNl + 'end;', 2, 'Rundung prüfen');
  Assert.AreEqual(2, mTodo.Line);
  Assert.AreEqual('    // TODO: Rundung prüfen', string.Join('|', mTodo.Lines));
end;

procedure TNoteHandoffTests.TodoContinuesMultiLineNote;
begin
  Assert.AreEqual('  // TODO: Erste|  //|  //       Dritte', TodoText('begin' + cNl + '  A;' + cNl + 'end;', 1,
    'Erste' + #10 + #10 + 'Dritte'));
end;

procedure TNoteHandoffTests.TodoSkipsEmptyEdgesOfNote;
begin
  Assert.AreEqual('// TODO: Erste|//       Zweite', TodoText('A;', 0, #10 + '  Erste  ' + #13#10 + 'Zweite' + #10#10));
end;

procedure TNoteHandoffTests.TodoOfEmptyNoteHasNoLines;
begin
  Assert.AreEqual(0, Integer(Length(TNoteHandoff.Todo('A;', 0, ' ' + #10 + ' ').Lines)));
end;

procedure TNoteHandoffTests.TodoStyleDefaultsToColon;
begin
  Assert.AreEqual(Ord(TNoteTodoStyle.Colon), Ord(TNoteHandoff.TodoStyle('begin' + cNl + '  // Kommentar' + cNl +
    'end;')));
end;

procedure TNoteHandoffTests.TodoStyleFollowsMajorityOfFile;
const
  cSource = '// TODO Eins' + cNl + '// todo Zwei' + cNl + '{ TODO : Drei }' + cNl +
    'S := ''// TODO: kein Kommentar'';' + cNl + 'T := ''// TODO: auch keiner'';';
begin
  Assert.AreEqual(Ord(TNoteTodoStyle.Plain), Ord(TNoteHandoff.TodoStyle(cSource)));
end;

procedure TNoteHandoffTests.TodoInPlainStyle;
begin
  Assert.AreEqual('// TODO Neu|//      Weiter', TodoText('// TODO Alt' + cNl + 'A;', 1, 'Neu' + #10 + 'Weiter'));
end;

procedure TNoteHandoffTests.TodoInBraceStyle;
const
  cSource = '{ TODO 1 -oAnna : Alt }' + cNl + 'A;';
begin
  Assert.AreEqual('{ TODO : Neu (x) }', TodoText(cSource, 1, 'Neu (x}'));
  Assert.AreEqual('{ TODO : Neu|  Weiter }', TodoText(cSource, 1, 'Neu' + #10 + 'Weiter'));
end;

procedure TNoteHandoffTests.TodoGoesAboveBlockComment;
const
  cSource = 'begin' + cNl + '  A; { Kommentar' + cNl + '    über Zeilen }' + cNl + '  B;' + cNl + 'end;';
var
  mTodo: TNoteTodo;
begin
  mTodo := TNoteHandoff.Todo(cSource, 2, 'Notiz');
  Assert.AreEqual(1, mTodo.Line);
  Assert.AreEqual('  // TODO: Notiz', string.Join('|', mTodo.Lines));
  Assert.AreEqual(3, TNoteHandoff.Todo(cSource, 3, 'Notiz').Line);
end;

procedure TNoteHandoffTests.LocationIsRelativeToRoot;
begin
  Assert.AreEqual('`Source/Kunde.pas:43` (TKunde.Runde)', TNoteHandoff.Location(NoteInput('x')));
end;

procedure TNoteHandoffTests.LocationOutsideRootsNamesFileOnly;
var
  mInput: TNoteHandoffInput;
begin
  mInput := NoteInput('x');
  mInput.Roots := ['C:\Andere'];
  mInput.Method := '';
  Assert.AreEqual('`Kunde.pas:43`', TNoteHandoff.Location(mInput));
end;

procedure TNoteHandoffTests.IssueDraftTakesTitleFromFirstLine;
var
  mInput: TNoteHandoffInput;
  mDraft: TIssueDraft;
begin
  mInput := NoteInput(#10 + 'Rundung nahe Int64-Grenze prüfen ' + #10 + 'Betrifft auch NiceMin.');
  mInput.Branch := 'main';
  mInput.Commit := '0123456789abcdef';
  mDraft := TNoteHandoff.IssueDraft(mInput);
  Assert.AreEqual('Rundung nahe Int64-Grenze prüfen', mDraft.Title);
  Assert.AreEqual('Rundung nahe Int64-Grenze prüfen' + sLineBreak + 'Betrifft auch NiceMin.' + sLineBreak +
    sLineBreak + 'Stelle: `Source/Kunde.pas:43` (TKunde.Runde)' + sLineBreak + sLineBreak + 'main ' + #$00B7 +
    ' 01234567' + sLineBreak, mDraft.Markdown);
end;

procedure TNoteHandoffTests.IssueDraftShortensLongTitle;
var
  mTitle: string;
begin
  mTitle := TNoteHandoff.IssueDraft(NoteInput(StringOfChar('a', 200))).Title;
  Assert.AreEqual(TIssueDrafts.cMaxTitleLength, Length(mTitle));
  Assert.AreEqual(#$2026, Copy(mTitle, Length(mTitle), 1));
end;

procedure TNoteHandoffTests.CommentDraftHasTextAndLocation;
begin
  Assert.AreEqual('Erste' + sLineBreak + 'Zweite' + sLineBreak + sLineBreak +
    'Stelle: `Source/Kunde.pas:43` (TKunde.Runde)' + sLineBreak, TNoteHandoff.CommentDraft(NoteInput('Erste' + #13#10 +
    'Zweite')));
end;

procedure TNoteHandoffTests.LocationWithoutLine;
var
  mInput: TNoteHandoffInput;
begin
  mInput := NoteInput('Prüfen');
  mInput.Line := -1;
  Assert.AreEqual('`Source/Kunde.pas` (TKunde.Runde)', TNoteHandoff.Location(mInput));
end;

procedure TNoteHandoffTests.CommentDraftInEnglish;
var
  mInput: TNoteHandoffInput;
begin
  mInput := NoteInput('Check');
  mInput.English := True;
  Assert.Contains(TNoteHandoff.CommentDraft(mInput), 'Location: `Source/Kunde.pas:43` (TKunde.Runde)');
end;

initialization
  TDUnitX.RegisterTestFixture(TNoteHandoffTests);

end.
