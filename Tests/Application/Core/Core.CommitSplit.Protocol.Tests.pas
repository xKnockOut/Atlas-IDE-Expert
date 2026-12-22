unit Core.CommitSplit.Protocol.Tests;

// Tests des Befehls atlas.server.commitSplit (#2589): Antwort mit Dateien, Blöcken und Gruppen, geänderte Aufteilung
// aus den gemerkten Ständen, geänderte Dateien, Fehler. Laden mit git und svn prüft Core.CommitSplit.Source.Tests.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Core.CommitSplit.Protocol,
  Core.CommitSplit.Source;

type
  [TestFixture]
  TCommitSplitProtocolTests = class
  private
    FState: TCommitSplitState;
    FError: string;
    FLoads: Integer;
    FProtocol: ICommitSplitProtocol;
    /// <summary>Antwort auf {"uri": …, AExtra}; der Aufrufer gibt sie frei.</summary>
    function Ask(const AExtra: string): TJSONObject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswerNamesFilesBlocksAndGroups;
    /// <summary>Geänderte Aufteilung: ohne neues Laden, nur die Gruppen.</summary>
    [Test]
    procedure RearrangedSplitUsesRememberedState;
    [Test]
    procedure NeedNamesEarlierGroup;
    [Test]
    procedure ChangedFilesGiveFreshProposal;
    [Test]
    procedure LongBlockIsCut;
    [Test]
    procedure ErrorNamesReason;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.VersionControl.Repository.Contract,
  Core.BreakingChange.Blocks,
  Core.CommitSplit;

const
  cOldUnit = 'unit Kasse;'#10'interface'#10'const'#10'  cGrenze = 1;'#10'procedure Warte;'#10'implementation'#10 +
    'procedure Warte;'#10'begin'#10'  Sleep(1);'#10'end;'#10'end.';

/// <summary>Stand mit der Unit Kasse.pas: neue Konstante und ihre Verwendung in Warte; AStamp als Kennung.</summary>
function StateOf(const AStamp: string): TCommitSplitState;
var
  mFile: TBreakingChangeFile;
begin
  mFile := Default(TBreakingChangeFile);
  mFile.Path := 'src/Kasse.pas';
  mFile.OldLines := cOldUnit.Split([#10]);
  mFile.NewLines := cOldUnit.Replace('cGrenze = 1;', 'cGrenze = 1;'#10'  cFrist = 2;')
    .Replace('Sleep(1)', 'Sleep(cFrist)').Split([#10]);
  Result := Default(TCommitSplitState);
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := 'src';
  Result.Input := TCommitSplitInput.Create([mFile], 0);
  Result.Input.Stamps := TArray<string>.Create('platte');
  Result.Stamp := AStamp;
end;

{ TCommitSplitProtocolTests }

procedure TCommitSplitProtocolTests.Setup;
begin
  FState := StateOf('s1');
  FError := '';
  FLoads := 0;
  FProtocol := TCommitSplitProtocol.Create(
    function(const AFileName: string; out AState: TCommitSplitState; out AError: string): Boolean
    begin
      Inc(FLoads);
      AState := FState;
      AError := FError;
      Result := FError = '';
    end);
end;

procedure TCommitSplitProtocolTests.TearDown;
begin
  FProtocol := nil;
  FState := Default(TCommitSplitState);
  FError := '';
end;

function TCommitSplitProtocolTests.Ask(const AExtra: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJsonRead.ParseArray('[{"uri": "file:///src/Kasse.pas"' + AExtra + '}]');
  try
    Result := TJsonRead.AsObject(FProtocol.Execute(mArguments));
  finally
    mArguments.Free;
  end;
end;

procedure TCommitSplitProtocolTests.AnswerNamesFilesBlocksAndGroups;
var
  mAnswer, mBlock: TJSONObject;
begin
  mAnswer := Ask('');
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'vcs'));
    Assert.AreEqual('git', TJsonRead.Text(mAnswer, 'kind'));
    Assert.AreEqual('s1', TJsonRead.Text(mAnswer, 'stamp'));
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'stale'));
    Assert.AreEqual(1, Integer(TJsonRead.Items(mAnswer, 'files').Count));
    Assert.AreEqual('platte', TJsonRead.Text(TJsonRead.Objects(mAnswer, 'files')[0], 'stamp'));
    Assert.AreEqual(2, Integer(TJsonRead.Items(mAnswer, 'blocks').Count));
    mBlock := TJsonRead.Objects(mAnswer, 'blocks')[1];
    Assert.AreEqual(9, TJsonRead.Int(mBlock, 'newStart'));
    Assert.AreEqual('Warte', TJsonRead.Text(mBlock, 'symbol'));
    Assert.AreEqual('-  Sleep(1);'#10'+  Sleep(cFrist);', TJsonRead.Text(mBlock, 'text'));
    // Konstante und Verwendung gehören zusammen.
    Assert.AreEqual(1, Integer(TJsonRead.Items(mAnswer, 'groups').Count));
    Assert.AreEqual('change', TJsonRead.Text(TJsonRead.Objects(mAnswer, 'groups')[0], 'kind'));
    Assert.AreEqual(2, Integer(TJsonRead.Items(TJsonRead.Objects(mAnswer, 'groups')[0], 'blocks').Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.RearrangedSplitUsesRememberedState;
var
  mAnswer, mNeed: TJSONObject;
  mGroups: TArray<TJSONObject>;
begin
  Ask('').Free;
  mAnswer := Ask(', "stamp": "s1", "groups": [{"kind": "change", "title": "Frist nutzen", "blocks": [1]}, ' +
    '{"kind": "change", "title": "Frist", "blocks": [0]}]');
  try
    Assert.AreEqual(1, FLoads);
    Assert.IsNull(TJsonRead.Items(mAnswer, 'files'));
    mGroups := TJsonRead.Objects(mAnswer, 'groups');
    Assert.AreEqual(2, Integer(Length(mGroups)));
    Assert.AreEqual('Frist nutzen', TJsonRead.Text(mGroups[0], 'title'));
    Assert.StartsWith('Frist nutzen'#10, TJsonRead.Text(mGroups[0], 'message'));
    mNeed := TJsonRead.Objects(mGroups[0], 'needs')[0];
    Assert.AreEqual(1, TJsonRead.Int(mNeed, 'group'));
    Assert.AreEqual('cFrist', TJsonRead.Text(mNeed, 'name'));
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.NeedNamesEarlierGroup;
var
  mAnswer: TJSONObject;
begin
  Ask('').Free;
  mAnswer := Ask(', "stamp": "s1", "groups": [{"kind": "change", "title": "Frist", "blocks": [0]}, ' +
    '{"kind": "change", "title": "Frist nutzen", "blocks": [1]}]');
  try
    Assert.AreEqual(0, TJsonRead.Int(TJsonRead.Objects(TJsonRead.Objects(mAnswer, 'groups')[1], 'needs')[0], 'group'));
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.ChangedFilesGiveFreshProposal;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask(', "stamp": "alt", "groups": [{"kind": "change", "title": "Weg", "blocks": [1]}]');
  try
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'stale'));
    Assert.IsNotNull(TJsonRead.Items(mAnswer, 'files'));
    Assert.AreNotEqual('Weg', TJsonRead.Text(TJsonRead.Objects(mAnswer, 'groups')[0], 'title'));
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.LongBlockIsCut;
var
  mAnswer: TJSONObject;
  mFile: TBreakingChangeFile;
begin
  mFile := Default(TBreakingChangeFile);
  mFile.Path := 'src/Neu.txt';
  mFile.NewLines := StringOfChar(Char('x'), 3 * TCommitSplitProtocol.cMaxLines).Replace('x', 'x'#10)
    .TrimRight([#10]).Split([#10]);
  FState.Input := TCommitSplitInput.Create([mFile], 0);
  mAnswer := Ask('');
  try
    Assert.AreEqual(TCommitSplitProtocol.cMaxLines, Integer(Length(TJsonRead.Text(TJsonRead.Objects(mAnswer,
      'blocks')[0], 'text').Split([#10]))));
    Assert.AreEqual(3 * TCommitSplitProtocol.cMaxLines, TJsonRead.Int(TJsonRead.Objects(mAnswer, 'blocks')[0],
      'newCount'));
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.ErrorNamesReason;
var
  mAnswer: TJSONObject;
begin
  FError := 'ohne Arbeitskopie';
  mAnswer := Ask('');
  try
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'vcs'));
    Assert.AreEqual('ohne Arbeitskopie', TJsonRead.Text(mAnswer, 'message'));
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitProtocolTests);

end.
