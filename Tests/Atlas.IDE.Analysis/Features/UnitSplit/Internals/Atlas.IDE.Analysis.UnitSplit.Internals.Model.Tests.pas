unit Atlas.IDE.Analysis.UnitSplit.Internals.Model.Tests;

// Logik des Dialogs „Unit aufteilen“ (#2154, Stufe 2): Antwort von atlas.server.splitUnit lesen, Argumente bauen,
// Deklarationen verschieben, Gruppen anlegen und umbenennen, Gründe gegen das Anwenden; dazu das Protokoll, über das
// der Dialog die Regeln erreicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasUnitSplitModelTests = class
  public
    [Test]
    procedure ParsesAnswer;
    [Test]
    procedure RejectsAnswerWithoutGroups;
    [Test]
    procedure ArgumentsWithAndWithoutGroups;
    [Test]
    procedure MoveMemberUpdatesGroupsAndLines;
    [Test]
    procedure MoveMemberIgnoresUnknownTarget;
    [Test]
    procedure AddGroupPicksFreeName;
    [Test]
    procedure RenameGroupTrims;
    [Test]
    procedure ProblemsInOrder;
    [Test]
    procedure ChecksUnitNames;
    [Test]
    procedure ProtocolDelegatesToRules;
  end;

/// <summary>Antwort von atlas.server.splitUnit: Lager mit zwei Gruppen (Lager, Lager.Shelf).</summary>
function SampleUnitSplitAnswer: string;

implementation

uses
  Atlas.IDE.Analysis.UnitSplit.Contract,
  Atlas.IDE.Analysis.UnitSplit.Internals.Model,
  Atlas.IDE.Analysis.UnitSplit.Providers.Protocol;

function SampleUnitSplitAnswer: string;
begin
  Result :=
    '{"unit":"Lager","lines":900,"maxLines":700,"nodes":3,' +
    '"memberVisibility":["TShelf.FItems"],"widelyUsed":["TItem"],' +
    '"declarations":[' +
    '{"name":"TItem","lines":40,"interface":true,"type":true},' +
    '{"name":"TShelf","lines":500,"interface":true,"type":true},' +
    '{"name":"TStore","lines":300,"interface":true,"type":true}],' +
    '"groups":[' +
    '{"unit":"Lager","keeps":true,"shared":false,"onCycle":false,"lines":340,"members":["TItem","TStore"],' +
    '"toInterface":[],"uses":[{"unit":"Lager.Shelf","interface":true,"names":["TShelf"]}]},' +
    '{"unit":"Lager.Shelf","keeps":false,"shared":false,"onCycle":false,"lines":500,"members":["TShelf"],' +
    '"toInterface":["Helper"],"uses":[]}]}';
end;

function SampleModel: TAtlasUnitSplitModel;
begin
  Assert.IsTrue(TAtlasUnitSplitRules.Parse(SampleUnitSplitAnswer, Result), 'Beispiel lesbar');
end;

{ TAtlasUnitSplitModelTests }

procedure TAtlasUnitSplitModelTests.ParsesAnswer;
var
  mModel: TAtlasUnitSplitModel;
begin
  mModel := SampleModel;
  Assert.AreEqual('Lager', mModel.UnitName);
  Assert.AreEqual(900, mModel.Lines);
  Assert.AreEqual(700, mModel.MaxLines);
  Assert.AreEqual(3, Integer(Length(mModel.Declarations)));
  Assert.AreEqual(2, Integer(Length(mModel.Groups)));
  Assert.IsTrue(mModel.Groups[0].Keeps);
  Assert.AreEqual('Lager.Shelf', mModel.Groups[1].UnitName);
  Assert.AreEqual(1, Integer(Length(mModel.Groups[0].Uses_)));
  Assert.AreEqual('Lager.Shelf', mModel.Groups[0].Uses_[0].UnitName);
  Assert.IsTrue(mModel.Groups[0].Uses_[0].InInterface);
  Assert.AreEqual('Helper', mModel.Groups[1].ToInterface[0]);
  Assert.AreEqual('TShelf.FItems', mModel.MemberVisibility[0]);
  Assert.AreEqual('TItem', mModel.WidelyUsed[0]);
  Assert.AreEqual(1, mModel.GroupOf('tshelf'), 'Groß-/Kleinschreibung egal');
  Assert.AreEqual(-1, mModel.GroupOf('TMissing'));
  Assert.AreEqual(500, mModel.LinesOf('TShelf'));
  Assert.AreEqual(0, mModel.LinesOf('TMissing'));
end;

procedure TAtlasUnitSplitModelTests.RejectsAnswerWithoutGroups;
var
  mModel: TAtlasUnitSplitModel;
begin
  Assert.IsFalse(TAtlasUnitSplitRules.Parse('', mModel), 'leer');
  Assert.IsFalse(TAtlasUnitSplitRules.Parse('{"unit":"Lager"}', mModel), 'ohne groups');
  Assert.IsFalse(TAtlasUnitSplitRules.Parse('[1]', mModel), 'kein Objekt');
end;

procedure TAtlasUnitSplitModelTests.ArgumentsWithAndWithoutGroups;
var
  mModel: TAtlasUnitSplitModel;
begin
  mModel := SampleModel;
  Assert.AreEqual('["file:///c:/src/Lager.pas"]',
    TAtlasUnitSplitRules.Arguments('file:///c:/src/Lager.pas', mModel, False));
  Assert.AreEqual('["file:///c:/src/Lager.pas",{"groups":[{"unit":"Lager","members":["TItem","TStore"]},' +
    '{"unit":"Lager.Shelf","members":["TShelf"]}]}]',
    TAtlasUnitSplitRules.Arguments('file:///c:/src/Lager.pas', mModel, True));
end;

procedure TAtlasUnitSplitModelTests.MoveMemberUpdatesGroupsAndLines;
var
  mModel: TAtlasUnitSplitModel;
begin
  mModel := SampleModel;
  TAtlasUnitSplitRules.MoveMember(mModel, 'TStore', 1);
  Assert.AreEqual(1, Integer(Length(mModel.Groups[0].Members)));
  Assert.AreEqual('TItem', mModel.Groups[0].Members[0]);
  Assert.AreEqual(2, Integer(Length(mModel.Groups[1].Members)));
  Assert.AreEqual('TStore', mModel.Groups[1].Members[1]);
  Assert.AreEqual(40, mModel.Groups[0].Lines);
  Assert.AreEqual(800, mModel.Groups[1].Lines);
end;

procedure TAtlasUnitSplitModelTests.MoveMemberIgnoresUnknownTarget;
var
  mModel: TAtlasUnitSplitModel;
begin
  mModel := SampleModel;
  TAtlasUnitSplitRules.MoveMember(mModel, 'TStore', 5);
  TAtlasUnitSplitRules.MoveMember(mModel, 'TStore', -1);
  TAtlasUnitSplitRules.MoveMember(mModel, 'TMissing', 1);
  TAtlasUnitSplitRules.MoveMember(mModel, 'TStore', 0);
  Assert.AreEqual(2, Integer(Length(mModel.Groups[0].Members)));
  Assert.AreEqual(1, Integer(Length(mModel.Groups[1].Members)));
end;

procedure TAtlasUnitSplitModelTests.AddGroupPicksFreeName;
var
  mModel: TAtlasUnitSplitModel;
  mGroup: Integer;
begin
  mModel := SampleModel;
  mModel.Groups[1].UnitName := 'Lager.Part2';
  mGroup := TAtlasUnitSplitRules.AddGroup(mModel);
  Assert.AreEqual(2, mGroup);
  Assert.AreEqual('Lager.Part3', mModel.Groups[2].UnitName, 'Part2 ist schon vergeben');
  Assert.AreEqual(0, Integer(Length(mModel.Groups[2].Members)));
end;

procedure TAtlasUnitSplitModelTests.RenameGroupTrims;
var
  mModel: TAtlasUnitSplitModel;
begin
  mModel := SampleModel;
  TAtlasUnitSplitRules.RenameGroup(mModel, 1, '  Lager.Regal ');
  Assert.AreEqual('Lager.Regal', mModel.Groups[1].UnitName);
  TAtlasUnitSplitRules.RenameGroup(mModel, 7, 'X');
  Assert.AreEqual(2, Integer(Length(mModel.Groups)));
end;

procedure TAtlasUnitSplitModelTests.ProblemsInOrder;
var
  mModel: TAtlasUnitSplitModel;
  mGroup: Integer;
begin
  mModel := SampleModel;
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.None), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));
  Assert.AreEqual(-1, mGroup);

  mModel := SampleModel;
  TAtlasUnitSplitRules.MoveMember(mModel, 'TShelf', 0);
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.Single), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)),
    'eine Gruppe mit Deklarationen');

  mModel := SampleModel;
  mModel.Groups[1].UnitName := '';
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.EmptyName), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));
  Assert.AreEqual(1, mGroup);

  mModel := SampleModel;
  mModel.Groups[1].UnitName := 'Lager.1Regal';
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.BadName), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));

  mModel := SampleModel;
  mModel.Groups[1].UnitName := 'lager';
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.DuplicateName), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));

  mModel := SampleModel;
  mModel.Groups[0].UnitName := 'Lager.Main';
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.KeeperRenamed), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));

  mModel := SampleModel;
  mModel.Groups[1].OnCycle := True;
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.Cycle), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));
  Assert.AreEqual(1, mGroup);

  // Leere Gruppen zählen nicht: ihr Name stört nicht.
  mModel := SampleModel;
  TAtlasUnitSplitRules.AddGroup(mModel);
  mModel.Groups[2].UnitName := '';
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.None), Ord(TAtlasUnitSplitRules.Problem(mModel, mGroup)));
end;

procedure TAtlasUnitSplitModelTests.ChecksUnitNames;
begin
  Assert.IsTrue(TAtlasUnitSplitRules.IsUnitName('Lager'));
  Assert.IsTrue(TAtlasUnitSplitRules.IsUnitName('Lager.Shelf.Items'));
  Assert.IsFalse(TAtlasUnitSplitRules.IsUnitName(''));
  Assert.IsFalse(TAtlasUnitSplitRules.IsUnitName('Lager.'));
  Assert.IsFalse(TAtlasUnitSplitRules.IsUnitName('Lager Shelf'));
  Assert.IsFalse(TAtlasUnitSplitRules.IsUnitName('2Lager'));
end;

procedure TAtlasUnitSplitModelTests.ProtocolDelegatesToRules;
var
  mProtocol: IAtlasUnitSplitProtocol;
  mModel: TAtlasUnitSplitModel;
  mGroup: Integer;
begin
  mProtocol := TAtlasUnitSplitProtocol.Create;
  Assert.IsTrue(mProtocol.Parse(SampleUnitSplitAnswer, mModel));
  mProtocol.MoveMember(mModel, 'TStore', 1);
  Assert.AreEqual(1, mModel.GroupOf('TStore'));
  mGroup := mProtocol.AddGroup(mModel);
  mProtocol.RenameGroup(mModel, mGroup, 'Lager.Store');
  mProtocol.MoveMember(mModel, 'TStore', mGroup);
  Assert.AreEqual(Ord(TAtlasUnitSplitProblem.None), Ord(mProtocol.Problem(mModel, mGroup)));
  Assert.AreEqual('["u",{"groups":[{"unit":"Lager","members":["TItem"]},{"unit":"Lager.Shelf","members":["TShelf"]},' +
    '{"unit":"Lager.Store","members":["TStore"]}]}]', mProtocol.Arguments('u', mModel, True));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitSplitModelTests);

end.
