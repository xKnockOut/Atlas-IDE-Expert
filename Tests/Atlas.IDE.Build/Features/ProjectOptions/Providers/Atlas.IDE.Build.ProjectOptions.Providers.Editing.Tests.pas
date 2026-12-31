unit Atlas.IDE.Build.ProjectOptions.Providers.Editing.Tests;

// Bearbeiten der Projektoptionen (#3875) über den Vertrag, wie das Fenster es benutzt. Die Regeln selbst prüfen
// die Tests der Internals (Session, Values, Actions); hier geht es um den Weg vom Vertrag dorthin.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.Tests.ProjectOptionsStoreDouble;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectOptionsEditingTests = class
  private
    FEditing: IAtlasProjectOptionsEditing;
    FStore: TAtlasProjectOptionsStoreDouble;
    /// <summary>Eine Spalte Debug · Win32 mit der Option DCC_Optimize = false.</summary>
    function View: TAtlasProjectOptionsView;
  public
    /// <summary>Projekt mit der Ebene Debug · Win32.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Bearbeiten schreibt über die Sitzung; zwei Sitzungen kennen ihre Änderungen getrennt.</summary>
    [Test]
    procedure ApplyWritesThroughTheSession;
    /// <summary>„Zurücksetzen“ gibt es erst mit eigenem Wert.</summary>
    [Test]
    procedure OffersFollowTheSession;
    /// <summary>Werteart, erlaubte Werte, Schreibweise und Prüfung gehören zusammen.</summary>
    [Test]
    procedure ChoiceIsNormalizedAndValidated;
    /// <summary>Die Spalte „Basis“ steht für die Ebene ohne Konfiguration und Plattform.</summary>
    [Test]
    procedure BaseColumnHasBaseSite;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ProjectOptions.Providers.Editing;

const
  cProject = 'C:\P\App.dproj';
  cOption = 'DCC_Optimize';

{ TAtlasProjectOptionsEditingTests }

procedure TAtlasProjectOptionsEditingTests.Setup;
begin
  FEditing := TAtlasProjectOptionsEditing.Create;
  FStore := TAtlasProjectOptionsStoreDouble.Create;
  FStore.AddSite(TAtlasProjectOptionsStoreDouble.BaseSite(cProject));
  FStore.AddSite(TAtlasProjectOptionsStoreDouble.Site(cProject, 'Debug', 'Win32'));
end;

procedure TAtlasProjectOptionsEditingTests.TearDown;
begin
  FEditing := nil;
  FStore.Free;
end;

function TAtlasProjectOptionsEditingTests.View: TAtlasProjectOptionsView;
begin
  Result := Default(TAtlasProjectOptionsView);
  SetLength(Result.Columns, 1);
  Result.Columns[0].Project := cProject;
  Result.Columns[0].Config := 'Debug';
  Result.Columns[0].Platform := 'Win32';
  SetLength(Result.Rows, 1);
  Result.Rows[0].Name := cOption;
  SetLength(Result.Rows[0].Cells, 1);
  Result.Rows[0].Cells[0].Present := True;
  Result.Rows[0].Cells[0].Value := 'false';
end;

procedure TAtlasProjectOptionsEditingTests.ApplyWritesThroughTheSession;
var
  mFirst, mSecond: IAtlasProjectOptionsSession;
  mView: TAtlasProjectOptionsView;
begin
  mFirst := FEditing.NewSession(FStore.Store);
  mSecond := FEditing.NewSession(FStore.Store);
  Assert.IsTrue(FEditing.Apply(mFirst, View, 0, 0, TAtlasProjectOptionAction.Edit, 'true'));
  Assert.IsTrue(mFirst.HasPending);
  Assert.IsFalse(mSecond.HasPending);
  mView := mFirst.Overlay(View);
  Assert.AreEqual('true', mView.Rows[0].Cells[0].Value);
end;

procedure TAtlasProjectOptionsEditingTests.OffersFollowTheSession;
var
  mSession: IAtlasProjectOptionsSession;
  mView: TAtlasProjectOptionsView;
begin
  mView := View;
  mSession := FEditing.NewSession(FStore.Store);
  Assert.IsTrue(FEditing.Offers(FEditing.Available(View, 0, 0, mSession), TAtlasProjectOptionAction.Edit));
  Assert.IsFalse(FEditing.Offers(FEditing.Available(View, 0, 0, mSession),
    TAtlasProjectOptionAction.ResetToInherited));
  Assert.IsTrue(mSession.SetValue(mView.Columns[0].Site, cOption, 'true'));
  Assert.IsTrue(FEditing.Offers(FEditing.Available(View, 0, 0, mSession),
    TAtlasProjectOptionAction.ResetToInherited));
end;

procedure TAtlasProjectOptionsEditingTests.ChoiceIsNormalizedAndValidated;
var
  mKind: TAtlasOptionValueKind;
  mAllowed: string;
begin
  mKind := FEditing.KindOf('BT_BuildType', False, '');
  Assert.AreEqual(Ord(TAtlasOptionValueKind.Choice), Ord(mKind));
  Assert.AreEqual('Debug,Release', string.Join(',', FEditing.Choices('BT_BuildType')));
  Assert.AreEqual('Release', FEditing.Normalize(mKind, ' release ', 'BT_BuildType'));
  Assert.IsTrue(FEditing.Validate(mKind, 'BT_BuildType', 'release', mAllowed));
  Assert.IsFalse(FEditing.Validate(mKind, 'BT_BuildType', 'Test', mAllowed));
  Assert.AreEqual('Debug; Release', mAllowed);
end;

procedure TAtlasProjectOptionsEditingTests.BaseColumnHasBaseSite;
var
  mColumn: TAtlasProjectOptionColumn;
begin
  mColumn := Default(TAtlasProjectOptionColumn);
  mColumn.Project := cProject;
  mColumn.IsBase := True;
  mColumn.Config := 'Basis';
  mColumn.Platform := 'Win32';
  Assert.IsTrue(mColumn.Site.IsBase);
  Assert.AreEqual(cProject, mColumn.Site.Project);
  Assert.AreEqual('', mColumn.Site.Config + mColumn.Site.Platform);
end;

end.
