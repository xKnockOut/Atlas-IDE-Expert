unit Atlas.IDE.Build.ConditionalSymbols.Providers.View.Tests;

// Bedingte Symbole (#572), Kern des Plugins: Antwort des Servers lesen, Argumente, Zeilen des Fensters und Ziel des
// Sprungs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasConditionalSymbolsViewTests = class
  public
    [Test]
    procedure ReadsTheReportOfTheServer;
    [Test]
    procedure ReadsPlacesFromOne;
    [Test]
    procedure UnreadableAnswerIsNotAReport;
    [Test]
    procedure AnswerWithoutSymbolsIsNotAReport;
    [Test]
    procedure ArgumentsAskForAllSymbols;
    [Test]
    procedure LogicReadsAndBuildsArguments;
    [Test]
    procedure RowsShowOnlyFindingsUnlessAll;
    [Test]
    procedure JumpTargetPrefersTheFirstQuery;
    [Test]
    procedure SymbolWithoutPlaceHasNoJumpTarget;
    [Test]
    procedure OptionsInAllColumnsAreDetected;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.IDE.Build.ConditionalSymbols.Providers.View;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasConditionalLogic;
begin
  Result := TAtlasConditionalReader.Create;
end;

const
  cReport =
    '{"format":1,"project":"C:\\P\\App.dproj","columns":["Basis","Debug, Win32","Release, Win32"],"files":2,' +
    '"issueCount":2,"uncertain":true,"symbols":[' +
    '{"name":"APP","status":"unused","queries":0,"unknownQueries":0,"definitions":0,"compiler":false,' +
    '"external":false,"projectColumns":["Basis","Debug, Win32","Release, Win32"],"queryPlaces":[],' +
    '"definitionPlaces":[]},' +
    '{"name":"DEBGU","status":"unknown","queries":1,"unknownQueries":1,"definitions":0,"compiler":false,' +
    '"external":false,"projectColumns":[],"queryPlaces":[{"file":"C:\\P\\Main.pas","line":9,"column":9}],' +
    '"definitionPlaces":[]},' +
    '{"name":"DEBUG","status":"ok","queries":1,"unknownQueries":0,"definitions":0,"compiler":false,' +
    '"external":false,"projectColumns":["Debug, Win32"],"queryPlaces":[{"file":"C:\\P\\Main.pas","line":11,' +
    '"column":9}],"definitionPlaces":[]},' +
    '{"name":"NIE_GEFRAGT","status":"unused","queries":0,"unknownQueries":0,"definitions":1,"compiler":false,' +
    '"external":false,"projectColumns":[],"queryPlaces":[],"definitionPlaces":[{"file":"C:\\P\\Main.pas",' +
    '"line":17,"column":10}]}]}';

function Sample: TAtlasConditionalReport;
begin
  Assert.IsTrue(Logic.Read(cReport, Result), 'Bericht lesbar');
end;

procedure TAtlasConditionalSymbolsViewTests.ReadsTheReportOfTheServer;
var
  mReport: TAtlasConditionalReport;
begin
  mReport := Sample;
  Assert.AreEqual('C:\P\App.dproj', mReport.Project);
  Assert.AreEqual(3, Integer(Length(mReport.Columns)));
  Assert.AreEqual(2, mReport.Files);
  Assert.AreEqual(2, mReport.IssueCount);
  Assert.IsTrue(mReport.Uncertain);
  Assert.AreEqual(4, Integer(Length(mReport.Symbols)));
  Assert.AreEqual('DEBGU', mReport.Symbols[1].Name);
  Assert.AreEqual(Ord(TAtlasConditionalStatus.Unknown), Ord(mReport.Symbols[1].Status));
  Assert.AreEqual(Ord(TAtlasConditionalStatus.Unused), Ord(mReport.Symbols[0].Status));
  Assert.AreEqual(Ord(TAtlasConditionalStatus.Ok), Ord(mReport.Symbols[2].Status));
  Assert.AreEqual(1, mReport.Symbols[1].UnknownQueries);
  Assert.AreEqual(1, mReport.Symbols[3].Definitions);
  Assert.AreEqual('Debug, Win32', mReport.Symbols[2].ProjectColumns[0]);
end;

procedure TAtlasConditionalSymbolsViewTests.ReadsPlacesFromOne;
var
  mReport: TAtlasConditionalReport;
begin
  mReport := Sample;
  Assert.AreEqual('C:\P\Main.pas', mReport.Symbols[1].QueryPlaces[0].FileName);
  Assert.AreEqual(9, mReport.Symbols[1].QueryPlaces[0].Line);
  Assert.AreEqual(9, mReport.Symbols[1].QueryPlaces[0].Column);
  Assert.AreEqual(17, mReport.Symbols[3].DefinitionPlaces[0].Line);
end;

procedure TAtlasConditionalSymbolsViewTests.UnreadableAnswerIsNotAReport;
var
  mReport: TAtlasConditionalReport;
begin
  Assert.IsFalse(Logic.Read('', mReport));
  Assert.IsFalse(Logic.Read('kein JSON', mReport));
  Assert.IsFalse(Logic.Read('null', mReport));
  Assert.AreEqual('', mReport.Project);
end;

procedure TAtlasConditionalSymbolsViewTests.AnswerWithoutSymbolsIsNotAReport;
var
  mReport: TAtlasConditionalReport;
begin
  Assert.IsFalse(Logic.Read('{"format":1,"project":"C:\\P\\App.dproj"}', mReport));
end;

procedure TAtlasConditionalSymbolsViewTests.ArgumentsAskForAllSymbols;
begin
  Assert.AreEqual('[{"project":"C:\\P\\App.dproj","all":true}]',
    Logic.Arguments('C:\P\App.dproj'));
end;

procedure TAtlasConditionalSymbolsViewTests.LogicReadsAndBuildsArguments;
var
  mLogic: IAtlasConditionalLogic;
  mReport: TAtlasConditionalReport;
begin
  mLogic := TAtlasConditionalReader.Create;
  Assert.IsTrue(mLogic.Read(cReport, mReport));
  Assert.AreEqual(4, Integer(Length(mReport.Symbols)));
  Assert.AreEqual('[{"project":"C:\\P\\A.dproj","all":true}]', mLogic.Arguments('C:\P\A.dproj'));
end;

procedure TAtlasConditionalSymbolsViewTests.RowsShowOnlyFindingsUnlessAll;
var
  mRows: TArray<Integer>;
begin
  mRows := TAtlasConditionalRows.Build(Sample, False);
  Assert.AreEqual(3, Integer(Length(mRows)), 'APP, DEBGU und NIE_GEFRAGT haben einen Befund');
  Assert.AreEqual(0, mRows[0]);
  Assert.AreEqual(1, mRows[1]);
  Assert.AreEqual(3, mRows[2]);
  Assert.AreEqual(4, Integer(Length(TAtlasConditionalRows.Build(Sample, True))));
end;

procedure TAtlasConditionalSymbolsViewTests.JumpTargetPrefersTheFirstQuery;
var
  mReport: TAtlasConditionalReport;
  mPlace: TAtlasConditionalPlace;
begin
  mReport := Sample;
  Assert.IsTrue(TAtlasConditionalRows.JumpTarget(mReport.Symbols[1], mPlace));
  Assert.AreEqual(9, mPlace.Line);
  Assert.IsTrue(TAtlasConditionalRows.JumpTarget(mReport.Symbols[3], mPlace), 'ohne Abfrage zur Definition');
  Assert.AreEqual(17, mPlace.Line);
end;

procedure TAtlasConditionalSymbolsViewTests.SymbolWithoutPlaceHasNoJumpTarget;
var
  mPlace: TAtlasConditionalPlace;
begin
  Assert.IsFalse(TAtlasConditionalRows.JumpTarget(Sample.Symbols[0], mPlace), 'nur in den Projektoptionen');
  Assert.AreEqual('', mPlace.FileName);
end;

procedure TAtlasConditionalSymbolsViewTests.OptionsInAllColumnsAreDetected;
var
  mReport: TAtlasConditionalReport;
begin
  mReport := Sample;
  Assert.IsTrue(TAtlasConditionalRows.InAllColumns(mReport, mReport.Symbols[0]));
  Assert.IsFalse(TAtlasConditionalRows.InAllColumns(mReport, mReport.Symbols[2]), 'nur in Debug');
  Assert.IsFalse(TAtlasConditionalRows.InAllColumns(mReport, mReport.Symbols[1]), 'nicht in den Optionen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionalSymbolsViewTests);

end.
