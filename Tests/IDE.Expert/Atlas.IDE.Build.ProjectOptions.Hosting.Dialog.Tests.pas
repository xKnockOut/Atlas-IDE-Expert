unit Atlas.IDE.Build.ProjectOptions.Hosting.Dialog.Tests;

// Dialog „Projektoptionen“ (#525): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Option eine Zeile, filtert nach Abweichungen und Suchtext, nennt Wert
// und Herkunft einer Zelle und zeigt eine neue Antwort des Servers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsAllRows;
    [Test]
    procedure FilterKeepsOnlyDeviations;
    [Test]
    procedure SearchFiltersByName;
    [Test]
    procedure CellHintNamesValueAndOrigin;
    [Test]
    procedure CellHintOfMissingValueSaysNotSet;
    [Test]
    procedure CellHintOutsideTableIsEmpty;
    [Test]
    procedure ShowViewReplacesTable;
    [Test]
    procedure CompareSelectionAddsSecondProject;
    [Test]
    procedure SingleProjectHasNoChoice;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.View,
  Atlas.IDE.Build.ProjectOptions.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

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
    '{"name":"Debugger_Launcher","group":"linker","list":false,"differs":true,"cells":[' +
    '{"present":false,"value":"","origin":"","differs":true,"onlyHere":[]},' +
    '{"present":true,"value":"x.exe","origin":"Projekt","differs":true,"onlyHere":[]}]}]}';

function SampleView: TAtlasProjectOptionsView;
begin
  Assert.IsTrue(TAtlasProjectOptionsReader.FromText(cAnswer, Result), 'Antwort lesbar');
end;

function Projects(const AFiles: array of string): TArray<string>;
var
  mFile: string;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    Result := Result + [mFile];
  end;
end;

{ TAtlasProjectOptionsDialogTests }

procedure TAtlasProjectOptionsDialogTests.BuildsWithWindowAndShowsAllRows;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(3, Integer(Length(mDialog.Shown)));
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.FilterKeepsOnlyDeviations;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SetFilter(True, '');
    Assert.AreEqual(2, Integer(Length(mDialog.Shown)));
    Assert.AreEqual('DCC_Define', mDialog.Shown[0].Name);
    mDialog.SetFilter(False, '');
    Assert.AreEqual(3, Integer(Length(mDialog.Shown)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.SearchFiltersByName;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SetFilter(False, 'optimize');
    Assert.AreEqual(1, Integer(Length(mDialog.Shown)));
    Assert.AreEqual('DCC_Optimize', mDialog.Shown[0].Name);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintNamesValueAndOrigin;
var
  mDialog: TAtlasProjectOptionsDialog;
  mHint: string;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    // Spalte 0 und 1 sind Gruppe und Option, die Werte beginnen bei Spalte 2.
    mHint := mDialog.CellHint(0, 3);
    Assert.Contains(mHint, 'DCC_Define');
    Assert.Contains(mHint, 'Release');
    Assert.Contains(mHint, 'RELEASE; TRACE');
    Assert.Contains(mHint, 'Konfiguration Release');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintOfMissingValueSaysNotSet;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreNotEqual('', mDialog.CellHint(2, 2));
    Assert.DoesNotContain(mDialog.CellHint(2, 2), 'x.exe');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CellHintOutsideTableIsEmpty;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual('', mDialog.CellHint(-1, 2), 'keine Zeile');
    Assert.AreEqual('', mDialog.CellHint(0, 0), 'Gruppenspalte');
    Assert.AreEqual('', mDialog.CellHint(0, 1), 'Optionsspalte');
    Assert.AreEqual('', mDialog.CellHint(9, 2), 'Zeile hinter dem Ende');
    Assert.AreEqual('', mDialog.CellHint(0, 9), 'Spalte hinter dem Ende');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.ShowViewReplacesTable;
var
  mDialog: TAtlasProjectOptionsDialog;
  mView: TAtlasProjectOptionsView;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mView := SampleView;
    SetLength(mView.Rows, 1);
    mDialog.ShowView(mView);
    Assert.AreEqual(1, Integer(Length(mDialog.Shown)));
    mDialog.ShowError('Fehler');
    Assert.AreEqual(1, Integer(Length(mDialog.Shown)), 'ein Fehler lässt die Tabelle stehen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.CompareSelectionAddsSecondProject;
var
  mDialog: TAtlasProjectOptionsDialog;
  mAsked: TArray<string>;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj', 'C:\Q\Tool.dproj']),
    SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnLoad :=
      procedure(const AProjects: TArray<string>; AWithBase: Boolean)
      begin
        mAsked := Copy(AProjects);
      end;
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
    mDialog.SelectCompare(1);
    Assert.AreEqual(2, Integer(Length(mDialog.SelectedProjects)));
    Assert.AreEqual('C:\Q\Tool.dproj', mDialog.SelectedProjects[1]);
    Assert.AreEqual(2, Integer(Length(mAsked)), 'der Dialog holt die Tabelle für beide Projekte');
    // Dasselbe Projekt zweimal vergleicht nichts.
    mDialog.SelectCompare(0);
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasProjectOptionsDialogTests.SingleProjectHasNoChoice;
var
  mDialog: TAtlasProjectOptionsDialog;
begin
  mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, Projects(['C:\P\App.dproj']), SampleView);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SelectCompare(0);
    Assert.AreEqual(1, Integer(Length(mDialog.SelectedProjects)));
  finally
    mDialog.Free;
  end;
end;

end.
