unit Atlas.IDE.Editor.Toolbar.Internals.Sections.Tests;

// Abschnitte der Datei im Editor (TAtlasToolbarSections): gelesen wird nur bei neuer Fassung oder anderer Datei,
// Sprungziele, Abschnitt am Cursor und Wechsel der uses-Klausel.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasToolbarSectionsTests = class
  private
    FSections: IAtlasToolbarSections;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyWithoutText;
    [Test]
    procedure FindsTargetsAndSection;
    [Test]
    procedure UsesTogglesToOtherClause;
    [Test]
    procedure SameVersionIsNotReadAgain;
    [Test]
    procedure OtherFileIsReadAgain;
    [Test]
    procedure ForgetReadsAgain;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Toolbar.Internals.Sections;

const
  cFile = 'C:\Projekt\Unit1.pas';
  cUnit = 'unit Unit1;'#10'interface'#10'uses A;'#10'implementation'#10'uses B;'#10'end.';
  cProgram = 'program P;'#10'begin'#10'end.';

{ TAtlasToolbarSectionsTests }

procedure TAtlasToolbarSectionsTests.Setup;
begin
  FSections := TAtlasToolbarSections.Create;
end;

procedure TAtlasToolbarSectionsTests.TearDown;
begin
  FSections := nil;
end;

procedure TAtlasToolbarSectionsTests.EmptyWithoutText;
var
  mLine, mCharacter: Integer;
begin
  Assert.AreEqual('', FSections.FileName);
  Assert.IsFalse(FSections.Target(TAtlasSectionTarget.InterfacePart, 0, 0, mLine, mCharacter));
  Assert.AreEqual<TAtlasCodeSection>(TAtlasCodeSection.None, FSections.SectionAt(0, 0));
end;

procedure TAtlasToolbarSectionsTests.FindsTargetsAndSection;
var
  mLine, mCharacter: Integer;
begin
  FSections.Read(cFile, cUnit, 1);
  Assert.AreEqual(cFile, FSections.FileName);
  Assert.IsTrue(FSections.Target(TAtlasSectionTarget.ImplementationPart, 0, 0, mLine, mCharacter));
  Assert.AreEqual(3, mLine);
  Assert.AreEqual(0, mCharacter);
  Assert.IsFalse(FSections.Target(TAtlasSectionTarget.Initialization_, 0, 0, mLine, mCharacter));
  Assert.AreEqual<TAtlasCodeSection>(TAtlasCodeSection.InterfacePart, FSections.SectionAt(1, 0));
end;

procedure TAtlasToolbarSectionsTests.UsesTogglesToOtherClause;
var
  mToImplementation: Boolean;
begin
  FSections.Read(cFile, cUnit, 1);
  Assert.IsTrue(FSections.UsesToward(2, 2, mToImplementation), 'in der Klausel des interface-Teils');
  Assert.IsTrue(mToImplementation);
  Assert.IsTrue(FSections.UsesToward(4, 2, mToImplementation));
  Assert.IsFalse(mToImplementation);
  Assert.IsFalse(FSections.UsesToward(1, 0, mToImplementation), 'außerhalb');
end;

procedure TAtlasToolbarSectionsTests.SameVersionIsNotReadAgain;
var
  mLine, mCharacter: Integer;
begin
  FSections.Read(cFile, cUnit, 1);
  FSections.Read(cFile, cProgram, 1);
  Assert.IsTrue(FSections.Target(TAtlasSectionTarget.InterfacePart, 0, 0, mLine, mCharacter), 'alter Stand gilt');
  FSections.Read(cFile, cProgram, 2);
  Assert.IsFalse(FSections.Target(TAtlasSectionTarget.InterfacePart, 0, 0, mLine, mCharacter), 'neue Fassung gelesen');
end;

procedure TAtlasToolbarSectionsTests.OtherFileIsReadAgain;
var
  mLine, mCharacter: Integer;
begin
  FSections.Read(cFile, cUnit, 1);
  FSections.Read('C:\Projekt\P.dpr', cProgram, 1);
  Assert.IsFalse(FSections.Target(TAtlasSectionTarget.InterfacePart, 0, 0, mLine, mCharacter));
  Assert.AreEqual('C:\Projekt\P.dpr', FSections.FileName);
end;

procedure TAtlasToolbarSectionsTests.ForgetReadsAgain;
var
  mLine, mCharacter: Integer;
begin
  FSections.Read(cFile, cUnit, 1);
  FSections.Forget;
  Assert.AreEqual('', FSections.FileName);
  FSections.Read(cFile, cProgram, 1);
  Assert.IsFalse(FSections.Target(TAtlasSectionTarget.InterfacePart, 0, 0, mLine, mCharacter), 'neu gelesen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasToolbarSectionsTests);

end.
