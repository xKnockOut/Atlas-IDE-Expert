unit Atlas.IDE.Build.ProjectOptionSearch.Hosting.Dialog.Tests;

// Dialog „Optionen suchen“ (#792): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle Steuerelemente
// (TAtlasDialogSmoke), zeigt je Treffer eine Zeile und wählt die erste, fragt bei Eingabe den Server, hält die alten
// Treffer bei einem Fehler, wählt mit den Pfeiltasten und kopiert den gewählten Treffer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasOptionSearchDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndStartQuery;
    [Test]
    procedure ShowsOneRowPerHitAndSelectsFirst;
    [Test]
    procedure SetQueryAsksServerAtOnce;
    [Test]
    procedure ErrorKeepsOldHits;
    [Test]
    procedure SelectRowChoosesTheHit;
    [Test]
    procedure CopySelectedHandsHitAndColumns;
    [Test]
    procedure NoHitsLeaveNothingSelected;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptionSearch.Contract,
  Atlas.IDE.Build.ProjectOptionSearch.Providers.View,
  Atlas.IDE.Build.ProjectOptionSearch.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasOptionSearchLogic;
begin
  Result := TAtlasOptionSearchReader.Create;
end;

const
  cAnswer =
    '{"bds":"23.0","total":2,"columns":[{"caption":"Debug, Win32"},{"caption":"Release, Win32"}],"hits":[' +
    '{"name":"DCC_RangeChecking","known":true,"display":"Range checking","otherDisplay":"Bereichsprüfung",' +
    '"page":"Building › Delphi Compiler › Compiling","pageLeaf":["Compiling","Kompilieren"],' +
    '"pageGroup":["Delphi Compiler","Delphi-Compiler"],"kind":"flag","switch":"$R","longSwitch":"$RANGECHECKS",' +
    '"match":"name","differs":true,"set":true,"cells":[' +
    '{"present":true,"value":"true","origin":"Konfiguration Debug"},{"present":false,"value":"","origin":""}]},' +
    '{"name":"DCC_IntegerOverflowCheck","known":true,"display":"Overflow checking","otherDisplay":"",' +
    '"page":"Building › Delphi Compiler › Compiling","pageLeaf":["Compiling","Kompilieren"],' +
    '"pageGroup":["Delphi Compiler","Delphi-Compiler"],"kind":"flag","switch":"$Q","longSwitch":"$OVERFLOWCHECKS",' +
    '"match":"name","differs":false,"set":false,"cells":[' +
    '{"present":false,"value":"","origin":""},{"present":false,"value":"","origin":""}]}]}';

function SampleResult: TAtlasOptionSearchResult;
begin
  Assert.IsTrue(Logic.Read(cAnswer, Result), 'Antwort lesbar');
end;

{ TAtlasOptionSearchDialogTests }

procedure TAtlasOptionSearchDialogTests.BuildsWithWindowAndStartQuery;
var
  mDialog: TAtlasOptionSearchDialog;
begin
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', 'range');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(0, Integer(Length(mDialog.Answer.Hits)), 'ohne Antwort keine Treffer');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOptionSearchDialogTests.ShowsOneRowPerHitAndSelectsFirst;
var
  mDialog: TAtlasOptionSearchDialog;
  mHit: TAtlasOptionSearchHit;
begin
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowResult(SampleResult);
    Assert.AreEqual(2, Integer(Length(mDialog.Answer.Hits)));
    Assert.IsTrue(mDialog.SelectedHit(mHit), 'der erste Treffer ist gewählt');
    Assert.AreEqual('DCC_RangeChecking', mHit.Name);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOptionSearchDialogTests.SetQueryAsksServerAtOnce;
var
  mDialog: TAtlasOptionSearchDialog;
  mAsked: string;
begin
  mAsked := '';
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnSearch :=
      procedure(const AQuery: string)
      begin
        mAsked := AQuery;
      end;
    mDialog.SetQuery('  $Q ');
    Assert.AreEqual('$Q', mAsked, 'ohne Leerraum am Rand');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOptionSearchDialogTests.ErrorKeepsOldHits;
var
  mDialog: TAtlasOptionSearchDialog;
  mHit: TAtlasOptionSearchHit;
begin
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowResult(SampleResult);
    mDialog.ShowError('Der Server läuft nicht.');
    Assert.IsTrue(mDialog.SelectedHit(mHit), 'die alten Treffer bleiben stehen');
    Assert.AreEqual(2, Integer(Length(mDialog.Answer.Hits)));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOptionSearchDialogTests.SelectRowChoosesTheHit;
var
  mDialog: TAtlasOptionSearchDialog;
  mHit: TAtlasOptionSearchHit;
begin
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowResult(SampleResult);
    mDialog.SelectRow(1);
    Assert.IsTrue(mDialog.SelectedHit(mHit));
    Assert.AreEqual('DCC_IntegerOverflowCheck', mHit.Name);
    mDialog.SelectRow(7);
    Assert.IsTrue(mDialog.SelectedHit(mHit), 'eine Zeile außerhalb ändert nichts');
    Assert.AreEqual('DCC_IntegerOverflowCheck', mHit.Name);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOptionSearchDialogTests.CopySelectedHandsHitAndColumns;
var
  mDialog: TAtlasOptionSearchDialog;
  mName: string;
  mColumns: Integer;
begin
  mName := '';
  mColumns := 0;
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnCopy :=
      procedure(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>)
      begin
        mName := AHit.Name;
        mColumns := Length(AColumns);
      end;
    mDialog.CopySelected;
    Assert.AreEqual('', mName, 'ohne Treffer wird nichts kopiert');
    mDialog.ShowResult(SampleResult);
    mDialog.CopySelected;
    Assert.AreEqual('DCC_RangeChecking', mName);
    Assert.AreEqual(2, mColumns);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOptionSearchDialogTests.NoHitsLeaveNothingSelected;
var
  mDialog: TAtlasOptionSearchDialog;
  mHit: TAtlasOptionSearchHit;
  mEmpty: TAtlasOptionSearchResult;
begin
  mDialog := TAtlasOptionSearchDialog.CreateDialog(nil, 'App', '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.ShowResult(SampleResult);
    mEmpty := Default(TAtlasOptionSearchResult);
    mDialog.ShowResult(mEmpty);
    Assert.IsFalse(mDialog.SelectedHit(mHit));
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionSearchDialogTests);

end.
