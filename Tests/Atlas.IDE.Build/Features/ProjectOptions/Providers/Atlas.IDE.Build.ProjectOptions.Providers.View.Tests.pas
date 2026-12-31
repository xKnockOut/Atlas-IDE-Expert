unit Atlas.IDE.Build.ProjectOptions.Providers.View.Tests;

// Fenster „Projektoptionen“ (#525), Kern: Antwort des Servers in die Tabelle, Argumente des Befehls, Auswahl der
// Zeilen („nur Abweichungen“, Suchtext), Köpfe der Spalten mit einem und mit zwei Projekten, Texte der Zellen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsViewTests = class
  public
    [Test]
    procedure ReadsColumnsAndRows;
    [Test]
    procedure ReadsCellsWithOrigin;
    [Test]
    procedure UnknownGroupIsOther;
    [Test]
    procedure NullAndBrokenAreNoView;
    [Test]
    procedure ArgumentsListProjectsAndBase;
    [Test]
    procedure DeviationsOnly;
    [Test]
    procedure SelectWithoutFilterKeepsAllRows;
    [Test]
    procedure SelectOnlyDeviations;
    [Test]
    procedure SelectByNameIgnoresCase;
    [Test]
    procedure SelectByValue;
    [Test]
    procedure CaptionOfOneProjectHasNoProjectName;
    [Test]
    procedure CaptionOfTwoProjectsCarriesProjectName;
    [Test]
    procedure CaptionOutOfRangeIsEmpty;
    [Test]
    procedure ProjectNameWithoutFolderAndExtension;
    [Test]
    procedure CellTextSeparatesListEntries;
    [Test]
    procedure EmptyCellHasNoText;
    [Test]
    procedure OnlyHereTextJoinsEntries;
    /// <summary>Kern für die IDE-Seite: Lesen und Argumente über die Methodenreferenzen.</summary>
    [Test]
    procedure LogicReadsAndBuildsArguments;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Providers.View;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasProjectOptionsLogic;
begin
  Result := TAtlasProjectOptionsReader.Create;
end;

const
  cAnswer =
    '{"columns":[' +
    '{"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","caption":"Debug · Win32","base":false},' +
    '{"project":"C:\\P\\App.dproj","config":"Release","platform":"Win32","caption":"Release · Win32","base":false}],' +
    '"rows":[' +
    '{"name":"DCC_Define","group":"defines","list":true,"differs":true,"cells":[' +
    '{"present":true,"value":"DEBUG;TRACE","origin":"Konfiguration Debug","differs":true,"onlyHere":["DEBUG"]},' +
    '{"present":true,"value":"RELEASE;TRACE","origin":"Konfiguration Release","differs":true,"onlyHere":["RELEASE"]}]},' +
    '{"name":"DCC_Optimize","group":"compiler","list":false,"differs":false,"cells":[' +
    '{"present":true,"value":"false","origin":"Projekt","differs":false,"onlyHere":[]},' +
    '{"present":true,"value":"false","origin":"Projekt","differs":false,"onlyHere":[]}]},' +
    '{"name":"Debugger_Launcher","group":"mystery","list":false,"differs":true,"cells":[' +
    '{"present":false,"value":"","origin":"","differs":true,"onlyHere":[]},' +
    '{"present":true,"value":"x.exe","origin":"Projekt","differs":true,"onlyHere":[]}]}]}';

function Read(const AText: string): TAtlasProjectOptionsView;
begin
  Assert.IsTrue(Logic.Read(AText, Result), 'Antwort lesbar');
end;

function TwoProjects: TAtlasProjectOptionsView;
begin
  Result := Default(TAtlasProjectOptionsView);
  SetLength(Result.Columns, 2);
  Result.Columns[0].Project := 'C:\P\App.dproj';
  Result.Columns[0].Caption := 'Debug · Win32';
  Result.Columns[1].Project := 'D:\Other\Tool.dproj';
  Result.Columns[1].Caption := 'Debug · Win32';
end;

{ TAtlasProjectOptionsViewTests }

procedure TAtlasProjectOptionsViewTests.ReadsColumnsAndRows;
var
  mView: TAtlasProjectOptionsView;
begin
  mView := Read(cAnswer);
  Assert.AreEqual(2, Integer(Length(mView.Columns)));
  Assert.AreEqual('Release · Win32', mView.Columns[1].Caption);
  Assert.AreEqual('Release', mView.Columns[1].Config);
  Assert.AreEqual('Win32', mView.Columns[1].Platform);
  Assert.AreEqual('C:\P\App.dproj', mView.Columns[1].Project);
  Assert.IsFalse(mView.Columns[1].IsBase);
  Assert.AreEqual(3, Integer(Length(mView.Rows)));
  Assert.AreEqual('DCC_Define', mView.Rows[0].Name);
  Assert.IsTrue(mView.Rows[0].IsList);
  Assert.IsTrue(mView.Rows[0].Differs);
  Assert.IsTrue(mView.Rows[0].Group = TAtlasProjectOptionGroup.Defines);
  Assert.IsTrue(mView.Rows[1].Group = TAtlasProjectOptionGroup.Compiler);
end;

procedure TAtlasProjectOptionsViewTests.ReadsCellsWithOrigin;
var
  mCell: TAtlasProjectOptionCell;
begin
  mCell := Read(cAnswer).Rows[0].Cells[1];
  Assert.IsTrue(mCell.Present);
  Assert.AreEqual('RELEASE;TRACE', mCell.Value);
  Assert.AreEqual('Konfiguration Release', mCell.Origin);
  Assert.IsTrue(mCell.Differs);
  Assert.AreEqual(1, Integer(Length(mCell.OnlyHere)));
  Assert.AreEqual('RELEASE', mCell.OnlyHere[0]);
end;

procedure TAtlasProjectOptionsViewTests.UnknownGroupIsOther;
begin
  Assert.IsTrue(Read(cAnswer).Rows[2].Group = TAtlasProjectOptionGroup.Other);
end;

procedure TAtlasProjectOptionsViewTests.NullAndBrokenAreNoView;
var
  mView: TAtlasProjectOptionsView;
begin
  Assert.IsFalse(Logic.Read('', mView), 'leer');
  Assert.IsFalse(Logic.Read('null', mView), 'null');
  Assert.IsFalse(Logic.Read('{"columns":3}', mView), 'Spalten ohne Liste');
  Assert.IsFalse(Logic.Read('{', mView), 'kaputt');
  Assert.AreEqual(0, Integer(Length(mView.Rows)));
end;

procedure TAtlasProjectOptionsViewTests.ArgumentsListProjectsAndBase;
var
  mArguments: TJSONValue;
  mOptions: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue(Logic.Arguments(
    TArray<string>.Create('C:\P\App.dproj', 'D:\Q\Tool.dproj'), True));
  try
    Assert.IsTrue(mArguments is TJSONArray);
    mOptions := TJSONArray(mArguments).Items[0] as TJSONObject;
    Assert.AreEqual(2, TJSONArray(mOptions.GetValue('projects')).Count);
    Assert.AreEqual('D:\Q\Tool.dproj', TJSONArray(mOptions.GetValue('projects')).Items[1].Value);
    Assert.IsTrue(mOptions.GetValue<Boolean>('withBase'));
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasProjectOptionsViewTests.DeviationsOnly;
var
  mRows: TAtlasProjectOptionRows;
begin
  mRows := Read(cAnswer).Deviations;
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('DCC_Define', mRows[0].Name);
  Assert.AreEqual('Debugger_Launcher', mRows[1].Name);
end;

procedure TAtlasProjectOptionsViewTests.SelectWithoutFilterKeepsAllRows;
begin
  Assert.AreEqual(3, Integer(Length(Read(cAnswer).Select(False, ''))));
  Assert.AreEqual(3, Integer(Length(Read(cAnswer).Select(False, '   '))), 'Leerraum filtert nicht');
end;

procedure TAtlasProjectOptionsViewTests.SelectOnlyDeviations;
var
  mRows: TAtlasProjectOptionRows;
begin
  mRows := Read(cAnswer).Select(True, '');
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('DCC_Define', mRows[0].Name);
end;

procedure TAtlasProjectOptionsViewTests.SelectByNameIgnoresCase;
var
  mRows: TAtlasProjectOptionRows;
begin
  mRows := Read(cAnswer).Select(False, 'optimize');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('DCC_Optimize', mRows[0].Name);
end;

procedure TAtlasProjectOptionsViewTests.SelectByValue;
var
  mRows: TAtlasProjectOptionRows;
begin
  mRows := Read(cAnswer).Select(False, 'x.exe');
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('Debugger_Launcher', mRows[0].Name);
  // Nur Abweichungen und Suchtext zusammen.
  Assert.AreEqual(0, Integer(Length(Read(cAnswer).Select(True, 'optimize'))));
end;

procedure TAtlasProjectOptionsViewTests.CaptionOfOneProjectHasNoProjectName;
begin
  Assert.AreEqual('Debug · Win32', Read(cAnswer).ColumnCaption(0));
  Assert.AreEqual(1, Read(cAnswer).ProjectCount);
end;

procedure TAtlasProjectOptionsViewTests.CaptionOfTwoProjectsCarriesProjectName;
var
  mView: TAtlasProjectOptionsView;
begin
  mView := TwoProjects;
  Assert.AreEqual(2, mView.ProjectCount);
  Assert.AreEqual('App: Debug · Win32', mView.ColumnCaption(0));
  Assert.AreEqual('Tool: Debug · Win32', mView.ColumnCaption(1));
end;

procedure TAtlasProjectOptionsViewTests.CaptionOutOfRangeIsEmpty;
begin
  Assert.AreEqual('', Read(cAnswer).ColumnCaption(7));
  Assert.AreEqual('', Read(cAnswer).ColumnCaption(-1));
end;

procedure TAtlasProjectOptionsViewTests.ProjectNameWithoutFolderAndExtension;
begin
  Assert.AreEqual('App', TAtlasProjectOptionsView.ProjectName('C:\P\App.dproj'));
  Assert.AreEqual('App', TAtlasProjectOptionsView.ProjectName('/home/p/App.dproj'));
  Assert.AreEqual('My.App', TAtlasProjectOptionsView.ProjectName('C:\P\My.App.dproj'));
  Assert.AreEqual('App', TAtlasProjectOptionsView.ProjectName('App'));
end;

procedure TAtlasProjectOptionsViewTests.CellTextSeparatesListEntries;
begin
  Assert.AreEqual('DEBUG; TRACE', Read(cAnswer).Rows[0].Cells[0].Text);
  Assert.AreEqual('false', Read(cAnswer).Rows[1].Cells[0].Text);
end;

procedure TAtlasProjectOptionsViewTests.EmptyCellHasNoText;
begin
  Assert.AreEqual('', Read(cAnswer).Rows[2].Cells[0].Text);
end;

procedure TAtlasProjectOptionsViewTests.OnlyHereTextJoinsEntries;
var
  mCell: TAtlasProjectOptionCell;
begin
  mCell := Default(TAtlasProjectOptionCell);
  Assert.AreEqual('', mCell.OnlyHereText);
  mCell.OnlyHere := TArray<string>.Create('A', 'B');
  Assert.AreEqual('A; B', mCell.OnlyHereText);
end;

procedure TAtlasProjectOptionsViewTests.LogicReadsAndBuildsArguments;
var
  mLogic: IAtlasProjectOptionsLogic;
  mView: TAtlasProjectOptionsView;
begin
  mLogic := TAtlasProjectOptionsReader.Create;
  Assert.IsTrue(mLogic.Read(cAnswer, mView));
  Assert.AreEqual(3, Integer(Length(mView.Rows)));
  Assert.IsFalse(mLogic.Read('', mView));
  Assert.IsTrue(mLogic.Arguments(TArray<string>.Create('C:\P\App.dproj'), False).Contains('"withBase":false'));
end;

end.
