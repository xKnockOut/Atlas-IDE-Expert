unit Core.CommitSplit.Protocol.Tests;

// Tests des Befehls atlas.server.commitSplit (#2589): Antwort mit Dateien, Blöcken und Gruppen, geänderte Aufteilung
// aus den gemerkten Ständen, geänderte Dateien, Fehler. Laden mit git und svn prüft Core.CommitSplit.Source.Tests.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.CommitMessage.Progress,
  Core.CommitSplit.Protocol,
  Core.CommitSplit.Source;

type
  [TestFixture]
  TCommitSplitProtocolTests = class
  private const
    /// <summary>So lange warten die Anfragen: Auch unter Last kommt die Antwort in einem Stück.</summary>
    cWaitMs = 600000;
  private
    FState: TCommitSplitState;
    FError: string;
    FLoads: Integer;
    FProtocol: ICommitSplitProtocol;
    /// <summary>Antwort auf {"uri": …, AExtra}; der Aufrufer gibt sie frei.</summary>
    function Ask(const AExtra: string): TJSONObject;
    /// <summary>Symbol des einzigen Blocks, wenn Kasse.pas von AOld nach ANew geändert ist.</summary>
    function SymbolOf(const AOld, ANew: string): string;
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
    /// <summary>„check“ liest neu; ohne Änderung bleibt die Aufteilung.</summary>
    [Test]
    procedure CheckedSplitIsLoadedAgain;
    /// <summary>Bleibt das Plugin nach „check“ bei seiner Aufteilung, rechnet der Server mit dem alten Stand weiter.
    /// </summary>
    [Test]
    procedure KeptSplitIsStillKnown;
    /// <summary>Eine neue Methode gibt dem Block ihren Namen, nicht die Methode davor.</summary>
    [Test]
    procedure NewMethodNamesItsBlock;
    /// <summary>Ein Block in einer lokalen Routine nennt sie, nicht die Methode darum.</summary>
    [Test]
    procedure LocalRoutineNamesItsBlock;
    /// <summary>Was der Server schreibt, liest das Plugin: Dateien, Blöcke und Kennungen kommen im Plan an.</summary>
    [Test]
    procedure PluginReadsAnswer;
    /// <summary>Große Dateien mit vielen Blöcken bleiben schnell; die Routinen werden einmal gesammelt.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ManyConstantsStayFast;
    /// <summary>Dauert das Laden länger, nennt die Antwort den Stand; die Kennung führt zum Vorschlag.</summary>
    [Test]
    procedure SlowLoadNamesItsProgress;
    /// <summary>Beim Bilden der Nachrichten hört der Aufrufer von jeder Datei.</summary>
    [Test]
    procedure MessagesReportEveryFile;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.SyncObjs,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Providers.Plan,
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

/// <summary>Befehl, der beim Laden von AState eine von zwei Dateien meldet und dann auf ARelease wartet; seine Anfragen
/// warten nur kurz.</summary>
function WaitingProtocol(ARelease: TEvent; const AState: TCommitSplitState): ICommitSplitProtocol;
var
  mState: TCommitSplitState;
begin
  mState := AState;
  Result := TCommitSplitProtocol.Create(
    function(const AFileName: string; const AStep: TCommitStep; out ALoaded: TCommitSplitState;
      out AError: string): Boolean
    begin
      AStep(TCommitStage.Reading, 1, 2);
      ARelease.WaitFor(INFINITE);
      ALoaded := mState;
      AError := '';
      Result := True;
    end, 50);
end;

{ TCommitSplitProtocolTests }

procedure TCommitSplitProtocolTests.Setup;
begin
  FState := StateOf('s1');
  FError := '';
  FLoads := 0;
  FProtocol := TCommitSplitProtocol.Create(
    function(const AFileName: string; const AStep: TCommitStep; out AState: TCommitSplitState;
      out AError: string): Boolean
    begin
      Inc(FLoads);
      AState := FState;
      AError := FError;
      Result := FError = '';
    end, cWaitMs);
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

procedure TCommitSplitProtocolTests.CheckedSplitIsLoadedAgain;
const
  cChecked = ', "stamp": "s1", "check": true, "groups": [{"kind": "change", "title": "Frist", "blocks": [0, 1]}]';
var
  mAnswer: TJSONObject;
begin
  Ask('').Free;
  mAnswer := Ask(cChecked);
  try
    Assert.AreEqual(2, FLoads);
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'stale'));
    Assert.IsNull(TJsonRead.Items(mAnswer, 'files'));
  finally
    mAnswer.Free;
  end;
  FState := StateOf('s2');
  mAnswer := Ask(cChecked);
  try
    Assert.AreEqual(3, FLoads);
    Assert.IsTrue(TJsonRead.Flag(mAnswer, 'stale'));
    Assert.AreEqual('s2', TJsonRead.Text(mAnswer, 'stamp'));
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.KeptSplitIsStillKnown;
const
  cGroups = ', "stamp": "s1", "groups": [{"kind": "change", "title": "Frist", "blocks": [0, 1]}]';
var
  mAnswer: TJSONObject;
begin
  Ask('').Free;
  FState := StateOf('s2');
  Ask(cGroups + ', "check": true').Free;
  FState := StateOf('s3');
  Ask(cGroups + ', "check": true').Free;
  Assert.AreEqual(3, FLoads);
  mAnswer := Ask(cGroups);
  try
    Assert.AreEqual(3, FLoads);
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'stale'));
    Assert.AreEqual('s1', TJsonRead.Text(mAnswer, 'stamp'));
  finally
    mAnswer.Free;
  end;
end;

function TCommitSplitProtocolTests.SymbolOf(const AOld, ANew: string): string;
var
  mAnswer: TJSONObject;
begin
  FState.Input.Files[0].OldLines := AOld.Split([#10]);
  FState.Input.Files[0].NewLines := ANew.Split([#10]);
  FState.Input := TCommitSplitInput.Create(FState.Input.Files, 0);
  mAnswer := Ask('');
  try
    Assert.AreEqual(1, Integer(TJsonRead.Items(mAnswer, 'blocks').Count));
    Result := TJsonRead.Text(TJsonRead.Objects(mAnswer, 'blocks')[0], 'symbol');
  finally
    mAnswer.Free;
  end;
end;

procedure TCommitSplitProtocolTests.NewMethodNamesItsBlock;
const
  cAlt = 'unit Kasse;'#10'implementation'#10'procedure TKasse.Alt;'#10'begin'#10'end;'#10#10;
  cZwei = 'procedure TKasse.Zwei;'#10'begin'#10'end;'#10'end.';
begin
  Assert.AreEqual('TKasse.Neu', SymbolOf(cAlt + cZwei, cAlt + 'procedure TKasse.Neu;'#10'begin'#10'  Tu;'#10 +
    'end;'#10#10 + cZwei));
  // Beim Entfernen gibt es im neuen Stand keine Zeile, die ihn nennen könnte.
  Assert.AreEqual('', SymbolOf(cAlt + 'procedure TKasse.Neu;'#10'begin'#10'end;'#10#10 + cZwei, cAlt + cZwei));
end;

procedure TCommitSplitProtocolTests.LocalRoutineNamesItsBlock;
const
  cText = 'unit Kasse;'#10'implementation'#10'procedure Aussen;'#10'  procedure Innen;'#10'  begin'#10'    A(1);'#10 +
    '  end;'#10'begin'#10'  B(1);'#10'end;'#10'end.';
begin
  Assert.AreEqual('Innen', SymbolOf(cText, cText.Replace('A(1)', 'A(2)')));
  Assert.AreEqual('Aussen', SymbolOf(cText, cText.Replace('B(1)', 'B(2)')));
  Assert.AreEqual('', SymbolOf(cText, cText.Replace('unit Kasse', 'unit Kassen')));
end;

procedure TCommitSplitProtocolTests.PluginReadsAnswer;
var
  mFiles: TArray<TBreakingChangeFile>;
  mPlan: IAtlasCommitSplitPlan;
  mData: TAtlasCommitSplitData;
  mResult: TAtlasVcsSplitPlan;
  mAnswer: TJSONObject;
  mBlock: Integer;
begin
  mFiles := nil;
  SetLength(mFiles, 4);
  mFiles[0] := FState.Input.Files[0];
  mFiles[1] := FState.Input.Files[0];
  mFiles[1].Path := 'src/Neu.pas';
  mFiles[1].OldPath := 'src/Alt.pas';
  mFiles[2] := FState.Input.Files[0];
  mFiles[2].Path := 'src/Zwei.pas';
  mFiles[3].Path := 'src/Bild.png';
  FState.Input := TCommitSplitInput.Create(mFiles, 1);
  FState.Input.Stamps := TArray<string>.Create('', 'k1', 'k2', 'k3');
  FState.StagedStamp := 'index';
  mPlan := TAtlasCommitSplitPlan.Create;
  mAnswer := Ask('');
  try
    mData := mPlan.Read(mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
  Assert.IsTrue(mData.Status = TAtlasCommitSplitStatus.Ready);
  Assert.AreEqual(4, Integer(Length(mData.Files)));
  Assert.IsTrue(mData.Files[0].Staged);
  Assert.IsFalse(mData.Files[1].Staged);
  Assert.IsTrue(mData.Files[3].Whole);
  Assert.IsFalse(mData.Files[2].Whole);
  Assert.AreEqual('src/Kasse.pas', mData.Files[0].Path);
  Assert.AreEqual(Integer(Length(FState.Input.Blocks)), Integer(Length(mData.Blocks)));
  for mBlock := 0 to High(mData.Blocks) do
  begin
    Assert.AreEqual(FState.Input.Blocks[mBlock].FileIndex, mData.Blocks[mBlock].FileIndex);
    Assert.AreEqual(FState.Input.Blocks[mBlock].OldStart, mData.Blocks[mBlock].OldStart);
    Assert.AreEqual(FState.Input.Blocks[mBlock].OldCount, mData.Blocks[mBlock].OldCount);
    Assert.AreEqual(FState.Input.Blocks[mBlock].NewStart, mData.Blocks[mBlock].NewStart);
    Assert.AreEqual(FState.Input.Blocks[mBlock].NewCount, mData.Blocks[mBlock].NewCount);
  end;
  mResult := mPlan.ToPlan(mData);
  Assert.IsTrue(mResult.StagedFirst);
  Assert.AreEqual('index', mResult.StagedStamp);
  Assert.AreEqual(3, Integer(Length(mResult.Files)));
  Assert.AreEqual('src/Neu.pas', mResult.Files[0].Path);
  Assert.AreEqual('src/Alt.pas', mResult.Files[0].OldPath);
  Assert.AreEqual('k1', mResult.Files[0].Stamp);
  Assert.AreEqual(2, Integer(Length(mResult.Files[0].Blocks)));
end;

procedure TCommitSplitProtocolTests.ManyConstantsStayFast;
const
  cLines = 20000;
var
  mLines: TArray<string>;
  mLine: Integer;
  mWatch: TStopwatch;
begin
  mLines := nil;
  SetLength(mLines, cLines + 5);
  mLines[0] := 'unit Kasse;';
  mLines[1] := 'interface';
  mLines[2] := 'const';
  for mLine := 1 to cLines do
  begin
    mLines[mLine + 2] := '  cWert' + mLine.ToString + ' = ' + mLine.ToString + ';';
  end;
  mLines[cLines + 3] := 'implementation';
  mLines[cLines + 4] := 'end.';
  FState.Input.Files[0].OldLines := nil;
  FState.Input.Files[0].NewLines := mLines;
  FState.Input := TCommitSplitInput.Create(FState.Input.Files, 0);
  mWatch := TStopwatch.StartNew;
  Ask('').Free;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 4000, mWatch.ElapsedMilliseconds.ToString);
end;

procedure TCommitSplitProtocolTests.SlowLoadNamesItsProgress;
var
  mAnswer: TJSONObject;
  mRelease: TEvent;
  mRun: string;
begin
  mRelease := TEvent.Create(nil, True, False, '');
  try
    FProtocol := WaitingProtocol(mRelease, FState);
    mAnswer := Ask('');
    try
      Assert.IsTrue(TJsonRead.Flag(mAnswer, 'pending'));
      Assert.AreEqual('reading', TJsonRead.Text(mAnswer, 'stage'));
      mRun := TJsonRead.Text(mAnswer, 'run');
    finally
      mAnswer.Free;
    end;
    mRelease.SetEvent;
    repeat
      mAnswer := Ask(', "run": "' + mRun + '"');
      try
        mRun := TJsonRead.Text(mAnswer, 'run');
        Assert.IsTrue((mRun <> '') or (TJsonRead.Text(mAnswer, 'stamp') = 's1'), mAnswer.ToJSON([]));
      finally
        mAnswer.Free;
      end;
    until mRun = '';
    FProtocol := nil;
  finally
    mRelease.Free;
  end;
end;

procedure TCommitSplitProtocolTests.MessagesReportEveryFile;
var
  mHeard: string;
begin
  mHeard := '';
  TCommitSplit.Propose(FState.Input,
    procedure(AStage: TCommitStage; ADone, ATotal: Integer)
    begin
      mHeard := mHeard + Format('%d:%d/%d ', [Ord(AStage), ADone, ATotal]);
    end);
  Assert.AreEqual(Format('%d:0/1 ', [Ord(TCommitStage.Messages)]), mHeard);
end;

initialization
  TDUnitX.RegisterTestFixture(TCommitSplitProtocolTests);

end.
