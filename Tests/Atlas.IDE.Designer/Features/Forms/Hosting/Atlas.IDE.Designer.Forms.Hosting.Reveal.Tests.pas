unit Atlas.IDE.Designer.Forms.Hosting.Reveal.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms;

type
  /// <summary>Komponenten finden und verdeckte Registerseiten zeigen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TDesignerRevealTests = class
  private
    FForm: TForm;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsRootByName;
    [Test]
    procedure FindsOwnedComponentIgnoringCase;
    [Test]
    procedure FindsNothingWithoutRootOrName;
    [Test]
    procedure IgnoresComponentsOfOtherOwners;
    [Test]
    procedure RevealActivatesHiddenPage;
    [Test]
    procedure RevealReportsNothingToDo;
  end;

implementation

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Designer.Forms.Hosting.Reveal;

/// <summary>Zwei Registerseiten auf AForm; ASecond ist die verdeckte mit einem Knopf darauf.</summary>
function ButtonOnHiddenPage(AForm: TForm; out APages: TPageControl; out ASecond: TTabSheet): TButton;
var
  mFirst: TTabSheet;
begin
  APages := TPageControl.Create(AForm);
  APages.Parent := AForm;
  mFirst := TTabSheet.Create(AForm);
  mFirst.PageControl := APages;
  ASecond := TTabSheet.Create(AForm);
  ASecond.PageControl := APages;
  Result := TButton.Create(AForm);
  Result.Parent := ASecond;
  APages.ActivePage := mFirst;
end;

{ TDesignerRevealTests }

procedure TDesignerRevealTests.Setup;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Name := 'frmMain';
end;

procedure TDesignerRevealTests.TearDown;
begin
  FForm.Free;
end;

procedure TDesignerRevealTests.FindsRootByName;
begin
  Assert.IsTrue(TAtlasDesignerReveal.FindComponent(FForm, 'FRMMAIN') = FForm);
end;

procedure TDesignerRevealTests.FindsOwnedComponentIgnoringCase;
var
  mButton: TButton;
begin
  mButton := TButton.Create(FForm);
  mButton.Name := 'btnOk';
  Assert.IsTrue(TAtlasDesignerReveal.FindComponent(FForm, 'BTNOK') = mButton);
end;

procedure TDesignerRevealTests.FindsNothingWithoutRootOrName;
begin
  Assert.IsTrue(TAtlasDesignerReveal.FindComponent(nil, 'btnOk') = nil, 'ohne Formular');
  Assert.IsTrue(TAtlasDesignerReveal.FindComponent(FForm, '') = nil, 'ohne Namen');
  Assert.IsTrue(TAtlasDesignerReveal.FindComponent(FForm, 'btnFehlt') = nil, 'unbekannt');
end;

procedure TDesignerRevealTests.IgnoresComponentsOfOtherOwners;
var
  mOwner, mInner: TComponent;
begin
  // Nur eingebettete Frames (csInline) werden durchsucht, nicht jede Komponente mit eigenen Teilen.
  mOwner := TComponent.Create(FForm);
  mInner := TComponent.Create(mOwner);
  mInner.Name := 'Teil';
  Assert.IsTrue(TAtlasDesignerReveal.FindComponent(FForm, 'Teil') = nil);
end;

procedure TDesignerRevealTests.RevealActivatesHiddenPage;
var
  mPages: TPageControl;
  mSecond: TTabSheet;
  mButton: TButton;
begin
  mButton := ButtonOnHiddenPage(FForm, mPages, mSecond);
  Assert.IsTrue(TAtlasDesignerReveal.Reveal(mButton), 'Seite gewechselt');
  Assert.IsTrue(mPages.ActivePage = mSecond, 'verdeckte Seite gezeigt');
  Assert.IsFalse(TAtlasDesignerReveal.Reveal(mButton), 'schon sichtbar');
end;

procedure TDesignerRevealTests.RevealReportsNothingToDo;
begin
  Assert.IsFalse(TAtlasDesignerReveal.Reveal(nil), 'keine Komponente');
  Assert.IsFalse(TAtlasDesignerReveal.Reveal(FForm), 'ohne Registerseite');
end;

initialization
  TDUnitX.RegisterTestFixture(TDesignerRevealTests);

end.
