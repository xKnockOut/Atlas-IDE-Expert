/// <summary>Rechnung zur Aufteilung in Commits (#2589): Serverantwort, Verschieben, Umbenennen, Ordnen und die
/// Verteilung für git bzw. svn.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.CommitSplit.Contract;

type
  /// <summary>TAtlasCommitSplitPlan über IAtlasCommitSplitPlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitPlanTests = class
  private
    FPlan: IAtlasCommitSplitPlan;
    /// <summary>Gruppen von AData als „Titel:Blöcke“, durch „|“ getrennt, dahinter „ -Blöcke“ für nicht aufgenommene.
    /// </summary>
    function Shape(const AData: TAtlasCommitSplitData): string;
  public
    /// <summary>Neue Rechnung je Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Rechnung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der erste Aufruf nennt nur den Ordner.</summary>
    [Test]
    procedure FirstArgumentsNameFolder;
    /// <summary>Danach gehen Kennung und Gruppen mit; nicht aufgenommene Blöcke sind die letzte Gruppe, damit der
    /// Server auch zu ihnen Abhängigkeiten nennt.</summary>
    [Test]
    procedure LaterArgumentsNameGroups;
    /// <summary>Antwort mit Dateien, Blöcken, Gruppen und Abhängigkeiten.</summary>
    [Test]
    procedure ReadsProposal;
    /// <summary>Ohne Arbeitskopie NoVcs mit dem Grund, unlesbare Antwort Failed.</summary>
    [Test]
    procedure ReadsFailures;
    /// <summary>Zeigen Gruppen oder Blöcke der Antwort ins Leere, ist sie unlesbar.</summary>
    [Test]
    procedure ReadsBrokenIndexesAsFailure;
    /// <summary>SVN: Eine Datei steht ganz in der ersten Gruppe mit einem ihrer Blöcke; danach muss der Server neu
    /// rechnen.</summary>
    [Test]
    procedure SvnKeepsFilesTogether;
    /// <summary>Verschobene Blöcke stehen sortiert in der neuen Gruppe, die alte Aufteilung bleibt unberührt.
    /// </summary>
    [Test]
    procedure MovesBlocks;
    /// <summary>Eine leere Gruppe fällt weg, auch wenn das Ziel dahinter liegt.</summary>
    [Test]
    procedure DropsEmptiedGroup;
    /// <summary>„Nicht aufnehmen“ und zurück.</summary>
    [Test]
    procedure SkipsAndTakesBlocks;
    /// <summary>Blöcke im Index bleiben, und nichts kommt zu ihnen dazu.</summary>
    [Test]
    procedure StagedGroupIsFixed;
    /// <summary>Verschieben in die eigene Gruppe ändert nichts.</summary>
    [Test]
    procedure MovingHomeChangesNothing;
    /// <summary>SVN: Mit einem Block wandert die ganze Datei.</summary>
    [Test]
    procedure SvnMovesWholeFile;
    /// <summary>Eine neue Gruppe steht hinten und hat keine Begründung.</summary>
    [Test]
    procedure GroupsBlocks;
    /// <summary>Ohne verschiebbare Blöcke entsteht keine Gruppe.</summary>
    [Test]
    procedure GroupsNothingWithoutBlocks;
    /// <summary>Eine andere erste Zeile ist ein neuer Titel; den Rest der Nachricht führt der Server weiter.</summary>
    [Test]
    procedure NewFirstLineIsTitle;
    /// <summary>Eine eigene Nachricht gibt den Titel vor und bleibt, wenn der Server neu rechnet.</summary>
    [Test]
    procedure OwnMessageSurvivesServer;
    /// <summary>Nachricht und Abhängigkeiten kommen aus der Antwort; die Gruppe nach der letzten sind die nicht
    /// aufgenommenen Blöcke.</summary>
    [Test]
    procedure MergesMessagesAndNeeds;
    /// <summary>Haben sich die Dateien geändert, zählt der neue Vorschlag.</summary>
    [Test]
    procedure StaleAnswerReplacesAll;
    /// <summary>Reihenfolge ändern; vor die Gruppe im Index und über die Enden hinaus geht nichts.</summary>
    [Test]
    procedure ShiftsGroups;
    /// <summary>Verteilung für git: alle Blöcke je Datei mit Commit, der Index als erster Commit ohne Blöcke, Dateien
    /// ohne aufgenommenen Block fehlen.</summary>
    [Test]
    procedure PlansCommits;
    /// <summary>Eine leere Nachricht wird durch den Titel ersetzt.</summary>
    [Test]
    procedure PlansTitleForEmptyMessage;
    /// <summary>Mit einer leeren ersten Zeile bekommt der Commit den letzten Titel, nicht die Liste darunter.</summary>
    [Test]
    procedure PlansTitleForEmptyFirstLine;
    /// <summary>„check“ geht mit, wenn die Dateien geprüft werden sollen.</summary>
    [Test]
    procedure CheckIsSent;
    /// <summary>Die Kennung des Index kommt aus der Antwort in die Verteilung und bleibt beim Nachrechnen.</summary>
    [Test]
    procedure StagedStampReachesPlan;
    /// <summary>Eine Gruppe, die es nicht mehr gibt, ist kein Ziel.</summary>
    [Test]
    procedure MovedBeyondGroupsChangesNothing;
    /// <summary>Wer den Titel löscht und neu schreibt, behält die Liste des Servers.</summary>
    [Test]
    procedure EmptiedTitleKeepsServerBody;
  end;

/// <summary>Antwort des Servers unter Git: Gruppe im Index, zwei mit Quelltext („Zwei“ verwendet cX aus „Eins“), eine
/// mit einem Bild; Blöcke 0, 1 und 3, 2, 4.</summary>
function GitSplitAnswer: string;
/// <summary>Antwort unter SVN: Die Blöcke 0 und 1 derselben Datei liegen in zwei Gruppen, Block 2 in einer dritten.
/// </summary>
function SvnSplitAnswer: string;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Tests.RecordText,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.IDE.VersionControl.CommitSplit.Providers.Plan;

const
  /// <summary>Dateien: 0 Index, 1 und 2 Quelltext, 3 Bild. Blöcke: 0 im Index, 1 und 2 in Datei 1, 3 in Datei 2, 4 das
  /// Bild.</summary>
  cFiles = '"files":[{"path":"/k/A.pas","staged":true},{"path":"/k/A.pas","stamp":"a1"},' +
    '{"path":"/k/B.pas","old":"/k/C.pas"},' +
    '{"path":"/k/x.png","whole":true}],"blocks":[{"file":0,"newCount":1},' +
    '{"file":1,"oldStart":3,"oldCount":1,"newStart":3,"newCount":2,"symbol":"TA.X","text":"-a\n+b\n+c"},' +
    '{"file":1,"oldStart":9,"newStart":10,"newCount":1},{"file":2,"oldStart":1,"oldCount":1,"newStart":1},' +
    '{"file":3}]';
  /// <summary>Vorschlag mit vier Gruppen.</summary>
  cGit = '{"vcs":true,"kind":"git","root":"/k","stamp":"s1",' + cFiles + ',"groups":[' +
    '{"kind":"staged","title":"Index","message":"Index","blocks":[0]},' +
    '{"kind":"change","title":"Eins","reason":"weil","message":"Eins\n\n- A","blocks":[1,3]},' +
    '{"kind":"change","title":"Zwei","message":"Zwei","blocks":[2],"needs":[{"group":1,"name":"cX"}]},' +
    '{"kind":"files","title":"Bild","message":"Bild","blocks":[4]}]}';
  /// <summary>Unter SVN liegen die Blöcke von Datei 1 in zwei Gruppen.</summary>
  cSvn = '{"vcs":true,"kind":"svn","root":"/k","stamp":"s1",' +
    '"files":[{"path":"/k/A.pas"},{"path":"/k/B.pas"}],"blocks":[{"file":0,"newCount":1},' +
    '{"file":0,"newStart":5,"newCount":1},{"file":1,"newCount":1}],"groups":[' +
    '{"kind":"change","title":"Eins","message":"Eins","blocks":[0]},' +
    '{"kind":"change","title":"Zwei","message":"Zwei","blocks":[1]},' +
    '{"kind":"change","title":"Drei","message":"Drei","blocks":[2],"needs":[{"group":1,"name":"cX"}]}]}';

function GitSplitAnswer: string;
begin
  Result := cGit;
end;

function SvnSplitAnswer: string;
begin
  Result := cSvn;
end;

{ TAtlasCommitSplitPlanTests }

procedure TAtlasCommitSplitPlanTests.Setup;
begin
  FPlan := TAtlasCommitSplitPlan.Create;
end;

procedure TAtlasCommitSplitPlanTests.TearDown;
begin
  FPlan := nil;
end;

function TAtlasCommitSplitPlanTests.Shape(const AData: TAtlasCommitSplitData): string;
var
  mGroup: TAtlasSplitGroup;
begin
  Result := '';
  for mGroup in AData.Groups do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + mGroup.Title + ':' + TRecordText.Ints(mGroup.Blocks);
  end;
  if AData.Skipped <> nil then
  begin
    Result := Result + ' -' + TRecordText.Ints(AData.Skipped);
  end;
end;

procedure TAtlasCommitSplitPlanTests.FirstArgumentsNameFolder;
begin
  Assert.AreEqual('[{"uri":"file:///k"}]', FPlan.Arguments('file:///k', Default(TAtlasCommitSplitData), True));
end;

procedure TAtlasCommitSplitPlanTests.LaterArgumentsNameGroups;
var
  mArguments: TJSONArray;
  mArgument: TJSONObject;
  mGroups: TArray<TJSONObject>;
begin
  mArguments := TJSONObject.ParseJSONValue(FPlan.Arguments('file:///k', FPlan.Moved(FPlan.Read(cGit), [2],
    cAtlasSplitSkipped), False)) as TJSONArray;
  try
    mArgument := TJsonRead.AsObject(mArguments.Items[0]);
    Assert.AreEqual('s1', TJsonRead.Text(mArgument, 'stamp'));
    Assert.IsFalse(TJsonRead.Flag(mArgument, 'check'));
    mGroups := TJsonRead.Objects(mArgument, 'groups');
    Assert.AreEqual(4, Integer(Length(mGroups)));
    Assert.AreEqual('staged', TJsonRead.Text(mGroups[0], 'kind'));
    Assert.AreEqual('Eins', TJsonRead.Text(mGroups[1], 'title'));
    Assert.AreEqual('weil', TJsonRead.Text(mGroups[1], 'reason'));
    Assert.AreEqual('1,3', TRecordText.Ints(TJsonRead.Ints(mGroups[1], 'blocks')));
    Assert.AreEqual('files', TJsonRead.Text(mGroups[2], 'kind'));
    Assert.AreEqual('2', TRecordText.Ints(TJsonRead.Ints(mGroups[3], 'blocks')));
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasCommitSplitPlanTests.ReadsProposal;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Read(cGit);
  Assert.AreEqual<TAtlasCommitSplitStatus>(TAtlasCommitSplitStatus.Ready, mData.Status);
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.Git, mData.Kind);
  Assert.AreEqual('/k', mData.Root);
  Assert.AreEqual('s1', mData.Stamp);
  Assert.IsFalse(mData.Dirty);
  Assert.AreEqual('Index:0|Eins:1,3|Zwei:2|Bild:4', Shape(mData));
  Assert.IsTrue(mData.Files[0].Staged);
  Assert.AreEqual('/k/C.pas', mData.Files[2].OldPath);
  Assert.IsTrue(mData.Files[3].Whole);
  Assert.AreEqual(3, mData.Blocks[1].OldStart);
  Assert.AreEqual(1, mData.Blocks[1].OldCount);
  Assert.AreEqual(2, mData.Blocks[1].NewCount);
  Assert.AreEqual('TA.X', mData.Blocks[1].Symbol);
  Assert.AreEqual('-a'#10'+b'#10'+c', mData.Blocks[1].Text);
  Assert.AreEqual('weil', mData.Groups[1].Reason);
  Assert.AreEqual(1, mData.Groups[2].Needs[0].Group);
  Assert.AreEqual('cX', mData.Groups[2].Needs[0].Name);
end;

procedure TAtlasCommitSplitPlanTests.ReadsFailures;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Read('{"vcs":false,"message":"Konflikte"}');
  Assert.AreEqual<TAtlasCommitSplitStatus>(TAtlasCommitSplitStatus.NoVcs, mData.Status);
  Assert.AreEqual('Konflikte', mData.Reason);
  Assert.AreEqual<TAtlasCommitSplitStatus>(TAtlasCommitSplitStatus.Failed, FPlan.Read('kaputt').Status);
  Assert.AreEqual<TAtlasCommitSplitStatus>(TAtlasCommitSplitStatus.Failed, FPlan.Read('').Status);
end;

procedure TAtlasCommitSplitPlanTests.ReadsBrokenIndexesAsFailure;
begin
  Assert.AreEqual<TAtlasCommitSplitStatus>(TAtlasCommitSplitStatus.Failed,
    FPlan.Read('{"vcs":true,"files":[],"blocks":[{"file":0}],"groups":[]}').Status);
  Assert.AreEqual<TAtlasCommitSplitStatus>(TAtlasCommitSplitStatus.Failed,
    FPlan.Read('{"vcs":true,"files":[{"path":"a"}],"blocks":[{"file":0}],"groups":[{"blocks":[1]}]}').Status);
end;

procedure TAtlasCommitSplitPlanTests.SvnKeepsFilesTogether;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Read(cSvn);
  Assert.AreEqual('Eins:0,1|Drei:2', Shape(mData));
  Assert.IsTrue(mData.Dirty);
end;

procedure TAtlasCommitSplitPlanTests.MovesBlocks;
var
  mData, mMoved: TAtlasCommitSplitData;
begin
  mData := FPlan.Read(cGit);
  mMoved := FPlan.Moved(mData, [1], 2);
  Assert.AreEqual('Index:0|Eins:3|Zwei:1,2|Bild:4', Shape(mMoved));
  Assert.IsTrue(mMoved.Dirty);
  Assert.AreEqual(0, Integer(Length(mMoved.Groups[2].Needs)));
  Assert.AreEqual('Index:0|Eins:1,3|Zwei:2|Bild:4', Shape(mData));
  Assert.AreEqual(1, Integer(Length(mData.Groups[2].Needs)));
end;

procedure TAtlasCommitSplitPlanTests.DropsEmptiedGroup;
begin
  Assert.AreEqual('Index:0|Zwei:1,2,3|Bild:4', Shape(FPlan.Moved(FPlan.Read(cGit), [3, 1], 2)));
end;

procedure TAtlasCommitSplitPlanTests.SkipsAndTakesBlocks;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Moved(FPlan.Read(cGit), [4, 1], cAtlasSplitSkipped);
  Assert.AreEqual('Index:0|Eins:3|Zwei:2 -1,4', Shape(mData));
  Assert.AreEqual('Index:0|Eins:3|Zwei:2,4 -1', Shape(FPlan.Moved(mData, [4], 2)));
end;

procedure TAtlasCommitSplitPlanTests.StagedGroupIsFixed;
begin
  Assert.AreEqual('Index:0|Eins:3|Zwei:1,2|Bild:4', Shape(FPlan.Moved(FPlan.Read(cGit), [0, 1], 2)));
  Assert.AreEqual('Index:0|Eins:1,3|Zwei:2|Bild:4', Shape(FPlan.Moved(FPlan.Read(cGit), [1], 0)));
end;

procedure TAtlasCommitSplitPlanTests.MovingHomeChangesNothing;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Moved(FPlan.Read(cGit), [2], 2);
  Assert.AreEqual('Index:0|Eins:1,3|Zwei:2|Bild:4', Shape(mData));
  Assert.IsFalse(mData.Dirty);
end;

procedure TAtlasCommitSplitPlanTests.SvnMovesWholeFile;
begin
  Assert.AreEqual('Drei:0,1,2', Shape(FPlan.Moved(FPlan.Read(cSvn), [1], 1)));
end;

procedure TAtlasCommitSplitPlanTests.GroupsBlocks;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Grouped(FPlan.Read(cGit), [2, 1], 'Neu');
  Assert.AreEqual('Index:0|Eins:3|Bild:4|Neu:1,2', Shape(mData));
  Assert.AreEqual('', mData.Groups[3].Reason);
  Assert.AreEqual('Neu', mData.Groups[3].Message);
  Assert.IsTrue(mData.Dirty);
end;

procedure TAtlasCommitSplitPlanTests.GroupsNothingWithoutBlocks;
begin
  Assert.AreEqual('Index:0|Eins:1,3|Zwei:2|Bild:4', Shape(FPlan.Grouped(FPlan.Read(cGit), [0], 'Neu')));
end;

procedure TAtlasCommitSplitPlanTests.NewFirstLineIsTitle;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Worded(FPlan.Read(cGit), 1, 'Erster'#13#10#13#10'- A'#13#10);
  Assert.AreEqual('Erster', mData.Groups[1].Title);
  Assert.AreEqual('Erster'#10#10'- A', mData.Groups[1].Message);
  Assert.IsFalse(mData.Groups[1].OwnMessage);
  mData := FPlan.Worded(mData, 1, '');
  Assert.AreEqual('Erster', mData.Groups[1].Title);
  Assert.IsTrue(mData.Groups[1].OwnMessage);
end;

procedure TAtlasCommitSplitPlanTests.OwnMessageSurvivesServer;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Worded(FPlan.Read(cGit), 1, 'Mein Titel'#13#10#13#10'Text'#13#10);
  Assert.AreEqual('Mein Titel', mData.Groups[1].Title);
  Assert.AreEqual('Mein Titel'#10#10'Text', mData.Groups[1].Message);
  Assert.IsTrue(mData.Groups[1].OwnMessage);
  mData := FPlan.Merged(mData, FPlan.Read(cGit));
  Assert.AreEqual('Mein Titel'#10#10'Text', mData.Groups[1].Message);
  Assert.AreEqual('Mein Titel', mData.Groups[1].Title);
end;

procedure TAtlasCommitSplitPlanTests.MergesMessagesAndNeeds;
const
  cAnswer = '{"vcs":true,"kind":"git","root":"/k","stamp":"s1","groups":[' +
    '{"kind":"staged","title":"Index","message":"Index","blocks":[0]},' +
    '{"kind":"change","title":"Eins","message":"Eins\n\n- B","blocks":[3],"needs":[{"group":3,"name":"cY"}]},' +
    '{"kind":"files","title":"Bild","message":"Bild","blocks":[4]},{"kind":"change","title":"","blocks":[1,2]}]}';
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Merged(FPlan.Moved(FPlan.Read(cGit), [1, 2], cAtlasSplitSkipped), FPlan.Read(cAnswer));
  Assert.AreEqual('Index:0|Eins:3|Bild:4 -1,2', Shape(mData));
  Assert.IsFalse(mData.Dirty);
  Assert.AreEqual('Eins'#10#10'- B', mData.Groups[1].Message);
  Assert.AreEqual(cAtlasSplitSkipped, mData.Groups[1].Needs[0].Group);
  Assert.AreEqual('cY', mData.Groups[1].Needs[0].Name);
  Assert.AreEqual(5, Integer(Length(mData.Blocks)));
end;

procedure TAtlasCommitSplitPlanTests.StaleAnswerReplacesAll;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Merged(FPlan.Moved(FPlan.Read(cGit), [1, 3], cAtlasSplitSkipped),
    FPlan.Read(cGit.Replace('"stamp":"s1"', '"stamp":"s2","stale":true')));
  Assert.IsTrue(mData.Stale);
  Assert.AreEqual('s2', mData.Stamp);
  Assert.AreEqual('Index:0|Eins:1,3|Zwei:2|Bild:4', Shape(mData));
end;

procedure TAtlasCommitSplitPlanTests.ShiftsGroups;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Read(cGit);
  Assert.AreEqual('Index:0|Zwei:2|Eins:1,3|Bild:4', Shape(FPlan.Shifted(mData, 1, 1)));
  Assert.IsTrue(FPlan.Shifted(mData, 1, 1).Dirty);
  Assert.AreEqual('Index:0|Eins:1,3|Bild:4|Zwei:2', Shape(FPlan.Shifted(mData, 3, -1)));
  Assert.AreEqual(Shape(mData), Shape(FPlan.Shifted(mData, 1, -1)));
  Assert.AreEqual(Shape(mData), Shape(FPlan.Shifted(mData, 0, 1)));
  Assert.AreEqual(Shape(mData), Shape(FPlan.Shifted(mData, 3, 1)));
  Assert.IsFalse(FPlan.Shifted(mData, 3, 1).Dirty);
end;

procedure TAtlasCommitSplitPlanTests.PlansCommits;
var
  mPlan: TAtlasVcsSplitPlan;
begin
  mPlan := FPlan.ToPlan(FPlan.Moved(FPlan.Read(cGit), [1, 4], cAtlasSplitSkipped));
  Assert.IsTrue(mPlan.StagedFirst);
  Assert.AreEqual(3, Integer(Length(mPlan.Messages)));
  Assert.AreEqual('Eins'#10#10'- A', mPlan.Messages[1]);
  Assert.AreEqual(2, Integer(Length(mPlan.Files)));
  Assert.AreEqual('/k/A.pas', mPlan.Files[0].Path);
  Assert.AreEqual('a1', mPlan.Files[0].Stamp);
  Assert.AreEqual(2, Integer(Length(mPlan.Files[0].Blocks)));
  Assert.AreEqual(Integer(TAtlasVcsSplitBlock.cNoCommit), mPlan.Files[0].Blocks[0].Commit);
  Assert.AreEqual(2, mPlan.Files[0].Blocks[1].Commit);
  Assert.AreEqual(9, mPlan.Files[0].Blocks[1].OldStart);
  Assert.AreEqual(0, mPlan.Files[0].Blocks[1].OldCount);
  Assert.AreEqual(10, mPlan.Files[0].Blocks[1].NewStart);
  Assert.AreEqual(1, mPlan.Files[0].Blocks[1].NewCount);
  Assert.AreEqual('/k/C.pas', mPlan.Files[1].OldPath);
  Assert.AreEqual(1, mPlan.Files[1].Blocks[0].Commit);
end;

procedure TAtlasCommitSplitPlanTests.PlansTitleForEmptyMessage;
var
  mPlan: TAtlasVcsSplitPlan;
begin
  mPlan := FPlan.ToPlan(FPlan.Worded(FPlan.Read(cSvn), 1, ''));
  Assert.IsFalse(mPlan.StagedFirst);
  Assert.AreEqual('Drei', mPlan.Messages[1]);
end;

procedure TAtlasCommitSplitPlanTests.PlansTitleForEmptyFirstLine;
begin
  Assert.AreEqual('Eins'#10#10'- A', FPlan.ToPlan(FPlan.Worded(FPlan.Read(cGit), 1, #10#10'- A')).Messages[1]);
end;

procedure TAtlasCommitSplitPlanTests.CheckIsSent;
begin
  Assert.Contains(FPlan.Arguments('file:///k', FPlan.Read(cGit), True), '"check":true');
end;

procedure TAtlasCommitSplitPlanTests.StagedStampReachesPlan;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Read(cGit.Replace('"stamp":"s1",', '"stamp":"s1","stagedStamp":"i1",'));
  mData := FPlan.Merged(mData, FPlan.Read(cGit));
  Assert.AreEqual('i1', FPlan.ToPlan(mData).StagedStamp);
end;

procedure TAtlasCommitSplitPlanTests.MovedBeyondGroupsChangesNothing;
var
  mData: TAtlasCommitSplitData;
begin
  mData := FPlan.Moved(FPlan.Read(cGit), [3], 9);
  Assert.AreEqual(Shape(FPlan.Read(cGit)), Shape(mData));
  Assert.IsFalse(mData.Dirty);
end;

procedure TAtlasCommitSplitPlanTests.EmptiedTitleKeepsServerBody;
var
  mData, mAnswer: TAtlasCommitSplitData;
begin
  mData := FPlan.Worded(FPlan.Grouped(FPlan.Read(cGit), [2], 'Neue Gruppe'), 3, '');
  mAnswer := FPlan.Read(cGit);
  mAnswer.Groups[3].Message := 'Neue Gruppe'#10#10'- B';
  // Antwort, während die erste Zeile leer ist.
  mData := FPlan.Merged(mData, mAnswer);
  Assert.AreEqual(#10#10'- B', mData.Groups[3].Message);
  mData := FPlan.Worded(mData, 3, 'B'#10#10'- B');
  Assert.IsFalse(mData.Groups[3].OwnMessage);
  mAnswer.Groups[3].Message := 'B'#10#10'- B, C';
  Assert.AreEqual('B'#10#10'- B, C', FPlan.Merged(mData, mAnswer).Groups[3].Message);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitSplitPlanTests);

end.
