unit Atlas.IDE.Build.ProjectOptions.Hosting.Grid.Tests;

// Tabelle des Dialogs „Projektoptionen“ (#3875) ohne Liste: Sie überlagert die Antwort mit der Sitzung, bietet
// ohne Sitzung keine Aktionen an und hat vor dem ersten Füllen keinen Zellhinweis. Mit Liste prüft das die
// Testunit des Dialogs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsGridTests = class
  public
    [Test]
    procedure WithoutSessionOffersNoActions;
    [Test]
    procedure CellHintBeforeFillIsEmpty;
    [Test]
    procedure ViewWithoutSessionIsServerAnswer;
  end;

implementation

uses
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Providers.View,
  Atlas.IDE.Build.ProjectOptions.Hosting.Grid;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasProjectOptionsLogic;
begin
  Result := TAtlasProjectOptionsReader.Create;
end;

const
  cAnswer =
    '{"columns":[' +
    '{"project":"C:\\P\\App.dproj","config":"Debug","platform":"Win32","caption":"Debug · Win32","base":false}],' +
    '"rows":[' +
    '{"name":"DCC_Optimize","group":"compiler","list":false,"differs":false,"cells":[' +
    '{"present":true,"value":"false","origin":"Projekt","differs":false,"onlyHere":[]}]}]}';

function SampleView: TAtlasProjectOptionsView;
begin
  Assert.IsTrue(Logic.Read(cAnswer, Result), 'Antwort lesbar');
end;

{ TAtlasProjectOptionsGridTests }

procedure TAtlasProjectOptionsGridTests.WithoutSessionOffersNoActions;
var
  mGrid: TAtlasProjectOptionsGrid;
begin
  mGrid := TAtlasProjectOptionsGrid.Create(SampleView, nil, nil, nil);
  try
    Assert.AreEqual(0, Integer(Length(mGrid.MenuActions(0, 2))));
  finally
    mGrid.Free;
  end;
end;

procedure TAtlasProjectOptionsGridTests.CellHintBeforeFillIsEmpty;
var
  mGrid: TAtlasProjectOptionsGrid;
begin
  mGrid := TAtlasProjectOptionsGrid.Create(SampleView, nil, nil, nil);
  try
    Assert.AreEqual('', mGrid.CellHint(0, 2));
  finally
    mGrid.Free;
  end;
end;

procedure TAtlasProjectOptionsGridTests.ViewWithoutSessionIsServerAnswer;
var
  mGrid: TAtlasProjectOptionsGrid;
begin
  mGrid := TAtlasProjectOptionsGrid.Create(SampleView, nil, nil, nil);
  try
    Assert.AreEqual(1, Integer(Length(mGrid.View.Rows)));
    Assert.AreEqual('DCC_Optimize', mGrid.View.Rows[0].Name);
    Assert.AreEqual('false', mGrid.View.Rows[0].Cells[0].Value);
  finally
    mGrid.Free;
  end;
end;

end.
