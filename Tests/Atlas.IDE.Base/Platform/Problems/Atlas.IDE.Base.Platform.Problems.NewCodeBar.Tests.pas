unit Atlas.IDE.Base.Platform.Problems.NewCodeBar.Tests;

// Schalter „Nur neu“ mit Klappmenü der Basis in der Leiste des Fensters „Atlas-Prüfung“ (#2374): Der Stand aus den
// Einstellungen löst kein Ereignis aus, Häkchen und Sperren folgen ihm, und jeder Eintrag des Menüs meldet seine Basis.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.Buttons,
  Vcl.Menus,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Problems.NewCodeBar;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasProblemsNewCodeBarTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FBar: TAtlasProblemsNewCodeBar;
    /// <summary>Knopf Nummer AIndex der Leiste: 0 = Schalter, 1 = Pfeil der Basis.</summary>
    function Button(AIndex: Integer): TSpeedButton;
    /// <summary>Klappmenü der Basis.</summary>
    function BaseMenu: TPopupMenu;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowStateSwitchesNothing;
    [Test]
    procedure CheckMarkFollowsTheBase;
    [Test]
    procedure SwitchClickIsReported;
    [Test]
    procedure WithoutVcsBothButtonsAreLocked;
    [Test]
    procedure UnderSvnOnlyTheBranchIsLocked;
    [Test]
    procedure EachEntryReportsItsBase;
  end;

implementation

uses
  System.SysUtils,
  System.Classes;

{ TAtlasProblemsNewCodeBarTests }

procedure TAtlasProblemsNewCodeBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FForm := TForm.CreateNew(nil);
  FBar := TAtlasProblemsNewCodeBar.CreateIn(FForm, FForm, 9, 22);
end;

procedure TAtlasProblemsNewCodeBarTests.TearDown;
begin
  FreeAndNil(FForm);
  FBar := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasProblemsNewCodeBarTests.Button(AIndex: Integer): TSpeedButton;
begin
  Result := FBar.Controls[AIndex] as TSpeedButton;
end;

function TAtlasProblemsNewCodeBarTests.BaseMenu: TPopupMenu;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to FBar.ComponentCount - 1 do
  begin
    if FBar.Components[mIndex] is TPopupMenu then
    begin
      Result := TPopupMenu(FBar.Components[mIndex]);
    end;
  end;
end;

procedure TAtlasProblemsNewCodeBarTests.ShowStateSwitchesNothing;
var
  mSwitched: Integer;
begin
  mSwitched := 0;
  FBar.OnSwitch :=
    procedure
    begin
      Inc(mSwitched);
    end;
  FBar.ShowState(True, 'branch', 30, '', '');
  Assert.IsTrue(FBar.SwitchedOn);
  FBar.ShowState(False, 'branch', 30, '', '');
  Assert.IsFalse(FBar.SwitchedOn);
  Assert.AreEqual(0, mSwitched);
end;

procedure TAtlasProblemsNewCodeBarTests.CheckMarkFollowsTheBase;
const
  cBases: array[0..2] of string = ('uncommitted', 'Branch', 'days');
var
  mBase, mItem: Integer;
begin
  for mBase := 0 to High(cBases) do
  begin
    FBar.ShowState(True, cBases[mBase], 7, '', '');
    for mItem := 0 to High(cBases) do
    begin
      Assert.IsTrue((mItem = mBase) = BaseMenu.Items[mItem].Checked, cBases[mBase] + ' ' + IntToStr(mItem));
    end;
  end;
  Assert.AreEqual('Letzte 7 Tage', BaseMenu.Items[2].Caption);
end;

procedure TAtlasProblemsNewCodeBarTests.SwitchClickIsReported;
var
  mSwitched: Integer;
begin
  mSwitched := 0;
  FBar.OnSwitch :=
    procedure
    begin
      Inc(mSwitched);
    end;
  Button(0).Click;
  Assert.AreEqual(1, mSwitched);
end;

procedure TAtlasProblemsNewCodeBarTests.WithoutVcsBothButtonsAreLocked;
begin
  FBar.ShowState(True, 'branch', 30, 'Hier ist keine Versionsverwaltung.', '');
  Assert.IsFalse(Button(0).Enabled);
  Assert.IsFalse(Button(1).Enabled);
  Assert.AreEqual('Hier ist keine Versionsverwaltung.', Button(0).Hint);
  FBar.ShowState(True, 'branch', 30, '', '');
  Assert.IsTrue(Button(0).Enabled);
  Assert.IsTrue(Button(1).Enabled);
  Assert.AreNotEqual('Hier ist keine Versionsverwaltung.', Button(0).Hint);
end;

procedure TAtlasProblemsNewCodeBarTests.UnderSvnOnlyTheBranchIsLocked;
begin
  FBar.ShowState(True, 'days', 30, '', 'SVN kennt keinen Abzweig.');
  Assert.IsTrue(Button(0).Enabled);
  Assert.IsTrue(BaseMenu.Items[0].Enabled);
  Assert.IsFalse(BaseMenu.Items[1].Enabled);
  Assert.IsTrue(BaseMenu.Items[2].Enabled);
end;

procedure TAtlasProblemsNewCodeBarTests.EachEntryReportsItsBase;
var
  mBases: string;
begin
  mBases := '';
  FBar.OnBase :=
    procedure(ABase: string)
    begin
      mBases := mBases + ABase + ' ';
    end;
  Assert.AreEqual('Nicht übertragene Änderungen', BaseMenu.Items[0].Caption);
  BaseMenu.Items[0].Click;
  Assert.AreEqual('Abzweig vom Hauptzweig', BaseMenu.Items[1].Caption);
  BaseMenu.Items[1].Click;
  BaseMenu.Items[2].Click;
  Assert.AreEqual('uncommitted branch days ', mBases);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProblemsNewCodeBarTests);

end.
