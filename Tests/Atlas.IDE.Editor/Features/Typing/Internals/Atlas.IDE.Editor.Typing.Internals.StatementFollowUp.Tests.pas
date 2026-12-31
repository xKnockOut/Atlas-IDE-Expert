unit Atlas.IDE.Editor.Typing.Internals.StatementFollowUp.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.StatementCompletion,
  Atlas.IDE.Editor.Typing.Internals.StatementFollowUp;

type
  /// <summary>Rumpf und case-Zweige vom Server für „Anweisung vervollständigen“ (#697), ohne Server.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasStatementFollowUpTests = class
  private
    FActions: TArray<TLspCodeAction>;
    FAsked: string;
    function Source: TAtlasStatementActionsFunc;
    function FollowUp(AKind: TAtlasStatementFollowUp; var AText: TAtlasStatementText): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutFollowUpNothingIsAsked;
    [Test]
    procedure InsertsMethodBodyWithLineBreakOfBuffer;
    [Test]
    procedure LinesAboveCursorShiftIt;
    [Test]
    procedure SkipsOtherTagsDisabledActionsAndFiles;
    [Test]
    procedure PutsCursorIntoFirstCaseBranch;
    [Test]
    procedure KeepsTextAndReportsClientError;
    [Test]
    procedure KeepsTextAndReportsOverlappingEdits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

const
  cFileName = 'C:\P\Unit1.pas';

function EditOf(AStartLine, AStartCharacter, AEndLine, AEndCharacter: Integer; const AText: string): TLspTextEdit;
begin
  Result.StartPos := TLspTextPosition.Create(AStartLine, AStartCharacter);
  Result.EndPos := TLspTextPosition.Create(AEndLine, AEndCharacter);
  Result.NewText := AText;
end;

function ActionOf(const ATag, AFileName: string; const AEdits: TArray<TLspTextEdit>): TLspCodeAction;
begin
  Result := Default(TLspCodeAction);
  Result.Tag := ATag;
  SetLength(Result.Edit.Files, 1);
  Result.Edit.Files[0].FileName := AFileName;
  Result.Edit.Files[0].Edits := AEdits;
end;

function TextOf(const AText, ALineBreak: string; ACursorLine, ACursorCharacter: Integer): TAtlasStatementText;
begin
  Result.FileName := cFileName;
  Result.Text := AText;
  Result.LineBreak := ALineBreak;
  Result.CursorLine := ACursorLine;
  Result.CursorCharacter := ACursorCharacter;
end;

{ TAtlasStatementFollowUpTests }

procedure TAtlasStatementFollowUpTests.TearDown;
begin
  FActions := nil;
  FAsked := '';
end;

function TAtlasStatementFollowUpTests.Source: TAtlasStatementActionsFunc;
begin
  Result :=
    function(const AFileName, AText: string; const APosition: TLspTextPosition): TArray<TLspCodeAction>
    begin
      FAsked := Format('%s|%s|%d,%d', [AFileName, AText, APosition.Line, APosition.Character]);
      if FActions = nil then
      begin
        raise ELspClientError.Create('weg');
      end;
      Result := FActions;
    end;
end;

function TAtlasStatementFollowUpTests.FollowUp(AKind: TAtlasStatementFollowUp; var AText: TAtlasStatementText): string;
var
  mEdit: TAtlasStatementEdit;
begin
  mEdit := Default(TAtlasStatementEdit);
  mEdit.FollowUp := AKind;
  mEdit.FollowLine := 1;
  mEdit.FollowCharacter := 3;
  TAtlasStatementFollowUps.Run(Source(), mEdit, AText, Result);
end;

procedure TAtlasStatementFollowUpTests.WithoutFollowUpNothingIsAsked;
var
  mText: TAtlasStatementText;
begin
  mText := TextOf('A;', #10, 0, 2);
  Assert.AreEqual('', FollowUp(TAtlasStatementFollowUp.None, mText));
  Assert.AreEqual('', FAsked);
  Assert.AreEqual('A;', mText.Text);
end;

procedure TAtlasStatementFollowUpTests.InsertsMethodBodyWithLineBreakOfBuffer;
var
  mText: TAtlasStatementText;
begin
  FActions := [ActionOf('class.bodies', 'c:\p\unit1.pas', [EditOf(2, 0, 2, 0, 'begin'#10'end;'#13#10)])];
  mText := TextOf('type'#13#10'  procedure A;'#13#10, #13#10, 1, 14);
  Assert.AreEqual('', FollowUp(TAtlasStatementFollowUp.MethodBody, mText));
  Assert.AreEqual(cFileName + '|type'#13#10'  procedure A;'#13#10'|1,3', FAsked);
  Assert.AreEqual('type'#13#10'  procedure A;'#13#10'begin'#13#10'end;'#13#10, mText.Text);
  Assert.AreEqual(1, mText.CursorLine, 'Änderung unter dem Cursor verschiebt ihn nicht');
  Assert.AreEqual(14, mText.CursorCharacter);
end;

procedure TAtlasStatementFollowUpTests.LinesAboveCursorShiftIt;
var
  mText: TAtlasStatementText;
begin
  FActions := [ActionOf('class.bodies', cFileName, [EditOf(0, 0, 1, 0, 'x'#10'y'#10'z'#10)])];
  mText := TextOf('a'#10'b'#10'c', #10, 2, 1);
  Assert.AreEqual('', FollowUp(TAtlasStatementFollowUp.MethodBody, mText));
  Assert.AreEqual('x'#10'y'#10'z'#10'b'#10'c', mText.Text);
  Assert.AreEqual(4, mText.CursorLine, 'drei Zeilen statt einer');
end;

procedure TAtlasStatementFollowUpTests.SkipsOtherTagsDisabledActionsAndFiles;
var
  mText: TAtlasStatementText;
begin
  FActions := [ActionOf('case.complete', cFileName, [EditOf(0, 0, 0, 0, '1')]),
    ActionOf('class.bodies', cFileName, [EditOf(0, 0, 0, 0, '2')]),
    ActionOf('CLASS.BODIES', 'C:\P\Unit2.pas', [EditOf(0, 0, 0, 0, '3')]),
    ActionOf('class.bodies', cFileName, [EditOf(0, 0, 0, 0, '4')])];
  FActions[1].Disabled := 'geht nicht';
  mText := TextOf('a', #10, 0, 1);
  Assert.AreEqual('', FollowUp(TAtlasStatementFollowUp.MethodBody, mText));
  Assert.AreEqual('a', mText.Text, 'nur die erste nutzbare Aktion zählt, und die ändert eine andere Datei');
end;

procedure TAtlasStatementFollowUpTests.PutsCursorIntoFirstCaseBranch;
var
  mText: TAtlasStatementText;
begin
  FActions := [ActionOf('case.complete', cFileName, [EditOf(2, 0, 2, 0, '    alLeft: ;'#10'    alTop: ;'#10)])];
  mText := TextOf('  case A of'#13#10'    '#13#10'  end;', #13#10, 1, 4);
  Assert.AreEqual('', FollowUp(TAtlasStatementFollowUp.CaseBranches, mText));
  Assert.AreEqual('  case A of'#13#10'    alLeft: ;'#13#10'    alTop: ;'#13#10'  end;', mText.Text);
  Assert.AreEqual(1, mText.CursorLine);
  Assert.AreEqual(12, mText.CursorCharacter, 'vor dem Semikolon des ersten Zweigs');
end;

procedure TAtlasStatementFollowUpTests.KeepsTextAndReportsClientError;
var
  mText: TAtlasStatementText;
begin
  mText := TextOf('a', #10, 0, 1);
  Assert.AreEqual('weg', FollowUp(TAtlasStatementFollowUp.MethodBody, mText));
  Assert.AreEqual('a', mText.Text);
  Assert.AreEqual(0, mText.CursorLine);
end;

procedure TAtlasStatementFollowUpTests.KeepsTextAndReportsOverlappingEdits;
var
  mText: TAtlasStatementText;
begin
  FActions := [ActionOf('class.bodies', cFileName, [EditOf(0, 0, 0, 2, 'x'#10), EditOf(0, 1, 0, 3, 'y')])];
  mText := TextOf('abc'#10'd', #10, 1, 1);
  Assert.AreNotEqual('', FollowUp(TAtlasStatementFollowUp.MethodBody, mText));
  Assert.AreEqual('abc'#10'd', mText.Text);
  Assert.AreEqual(1, mText.CursorLine, 'ohne Änderung bleibt auch der Cursor');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStatementFollowUpTests);

end.
