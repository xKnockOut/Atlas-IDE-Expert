unit Atlas.IDE.Build.GroupOrder.Providers.View.Tests;

// Argumente und Antworten von atlas.server.groupOrder (#557, #562), ohne IDE und ohne Meldungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.GroupOrder.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasGroupOrderReaderTests = class
  private
    FLogic: IAtlasGroupOrderLogic;
  public
    /// <summary>Legt den Leser an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Leser frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Prüfung nennt die Gruppe, die Ausgabeordner nur auf Wunsch.</summary>
    [Test]
    procedure CheckArgumentsNameGroupAndOutputDirs;
    /// <summary>Jede Korrektur wird ein Paar aus Projekt und Abhängigkeit.</summary>
    [Test]
    procedure FixArgumentsListEveryPair;
    /// <summary>Falsche Reihenfolge und Zyklus mit allen Feldern.</summary>
    [Test]
    procedure ReadsWrongOrderAndCycle;
    /// <summary>Ohne „findings“ ist es keine Antwort der Prüfung.</summary>
    [Test]
    procedure AnswerWithoutFindingsIsRefused;
    /// <summary>Beide Seiten und ihre Unterschiede.</summary>
    [Test]
    procedure ReadsOutputDirsWithBothSides;
    /// <summary>Neuer Text der Gruppe; '' bei fehlendem Feld oder unlesbarer Antwort.</summary>
    [Test]
    procedure FixedTextOrEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.GroupOrder.Providers.View;

procedure TAtlasGroupOrderReaderTests.Setup;
begin
  FLogic := TAtlasGroupOrderReader.Create;
end;

procedure TAtlasGroupOrderReaderTests.TearDown;
begin
  FLogic := nil;
end;

procedure TAtlasGroupOrderReaderTests.CheckArgumentsNameGroupAndOutputDirs;
begin
  Assert.AreEqual('[{"groupFile":"C:\\G.groupproj"}]', FLogic.CheckArguments('C:\G.groupproj', False));
  Assert.AreEqual('[{"groupFile":"C:\\G.groupproj","outputDirs":true}]',
    FLogic.CheckArguments('C:\G.groupproj', True));
end;

procedure TAtlasGroupOrderReaderTests.FixArgumentsListEveryPair;
var
  mFixes: TArray<TAtlasGroupOrderFinding>;
begin
  SetLength(mFixes, 2);
  mFixes[0].ProjectInclude := 'A.dproj';
  mFixes[0].PackageInclude := 'B.dproj';
  mFixes[1].ProjectInclude := 'C.dproj';
  mFixes[1].PackageInclude := 'D.dproj';
  Assert.AreEqual('[{"groupFile":"G","apply":[{"project":"A.dproj","dependency":"B.dproj"},' +
    '{"project":"C.dproj","dependency":"D.dproj"}]}]', FLogic.FixArguments('G', mFixes));
end;

procedure TAtlasGroupOrderReaderTests.ReadsWrongOrderAndCycle;
var
  mFindings: TArray<TAtlasGroupOrderFinding>;
begin
  Assert.IsTrue(FLogic.Read('{"findings":[{"kind":"wrongOrder","projectName":"Windows","packageName":"Common",' +
    '"projectInclude":"Windows.dproj","packageInclude":"Common.dproj","cycle":[]},' +
    '{"kind":"cycle","projectName":"A","packageName":"B","cycle":["A","B","A"]}]}', mFindings));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Kind = TAtlasGroupOrderKind.WrongOrder);
  Assert.AreEqual('Windows', mFindings[0].ProjectName);
  Assert.AreEqual('Common', mFindings[0].PackageName);
  Assert.AreEqual('Windows.dproj', mFindings[0].ProjectInclude);
  Assert.AreEqual('Common.dproj', mFindings[0].PackageInclude);
  Assert.IsTrue(mFindings[1].Kind = TAtlasGroupOrderKind.Cycle);
  Assert.AreEqual('A,B,A', string.Join(',', mFindings[1].Cycle));
end;

procedure TAtlasGroupOrderReaderTests.AnswerWithoutFindingsIsRefused;
var
  mFindings: TArray<TAtlasGroupOrderFinding>;
begin
  Assert.IsFalse(FLogic.Read('{"error":"x"}', mFindings));
  Assert.IsFalse(FLogic.Read('kein JSON', mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings)));
end;

procedure TAtlasGroupOrderReaderTests.ReadsOutputDirsWithBothSides;
var
  mFindings: TArray<TAtlasOutputDirFinding>;
begin
  mFindings := FLogic.ReadOutputDirs('{"findings":[],"outputDirs":[{"kind":"sharedDcu","target":"Dcu",' +
    '"a":{"projectName":"Server","config":"Debug","platform":"Win32"},' +
    '"b":{"projectName":"Tests","config":"Release","platform":"Win64"},' +
    '"differences":[{"kind":"switch","name":"DCC_Optimize","valueA":"true","valueB":"false"}]},' +
    '{"kind":"sharedFile","target":"App.exe"}]}');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsFalse(mFindings[0].SharedFile);
  Assert.AreEqual('Dcu', mFindings[0].Target);
  Assert.AreEqual('Server', mFindings[0].NameA);
  Assert.AreEqual('Debug, Win32', mFindings[0].TargetsA);
  Assert.AreEqual('Tests', mFindings[0].NameB);
  Assert.AreEqual('Release, Win64', mFindings[0].TargetsB);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Differences)));
  Assert.AreEqual('DCC_Optimize', mFindings[0].Differences[0].Name);
  Assert.AreEqual('true', mFindings[0].Differences[0].ValueA);
  Assert.AreEqual('false', mFindings[0].Differences[0].ValueB);
  Assert.IsTrue(mFindings[1].SharedFile);
  Assert.AreEqual(0, Integer(Length(FLogic.ReadOutputDirs('{"findings":[]}'))));
end;

procedure TAtlasGroupOrderReaderTests.FixedTextOrEmpty;
begin
  Assert.AreEqual('<Project/>', FLogic.FixedText('{"findings":[],"applied":1,"fixedText":"<Project/>"}'));
  Assert.AreEqual('', FLogic.FixedText('{"findings":[],"applied":0}'));
  Assert.AreEqual('', FLogic.FixedText('kein JSON'));
end;

end.
