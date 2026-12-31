unit Atlas.IDE.Editor.Toolbar.Hosting.SectionJumps.Tests;

// Abschnittssprünge ohne offenen Editor: Befehle aus Palette, Menü und Tasten schaden nicht und lassen die
// Rücksprungpunkte stehen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Hosting.SectionJumps;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeSectionJumpsTests = class
  private
    FParts: TAtlasToolbarParts;
    FJumps: TAtlasIdeSectionJumps;
    FSaid: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure JumpWithoutEditorDoesNothing;
    [Test]
    procedure ReturnWithoutEditorKeepsThePoint;
    [Test]
    procedure ForgetClosedFilesNeedsTheIde;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Toolbar.Providers.Plan,
  Atlas.IDE.Editor.Toolbar.Providers.ReturnPoints,
  Atlas.IDE.Editor.Toolbar.Providers.Sections;

{ TAtlasIdeSectionJumpsTests }

procedure TAtlasIdeSectionJumpsTests.Setup;
begin
  FSaid := '';
  FParts := Default(TAtlasToolbarParts);
  FParts.Plan := TAtlasToolbarPlanProvider.New;
  FParts.Points := TAtlasReturnPointsProvider.New;
  FParts.Sections := TAtlasToolbarSectionsProvider.New;
  FParts.Points.Jumped('C:\P\Unit1.pas', 20, 2, '');
  FJumps := TAtlasIdeSectionJumps.Create(FParts,
    procedure(AText: string)
    begin
      FSaid := FSaid + AText;
    end);
end;

procedure TAtlasIdeSectionJumpsTests.TearDown;
begin
  FJumps.Free;
  FJumps := nil;
  FParts := Default(TAtlasToolbarParts);
  FSaid := '';
end;

procedure TAtlasIdeSectionJumpsTests.JumpWithoutEditorDoesNothing;
begin
  FJumps.GoToSection(TAtlasSectionTarget.InterfacePart);
  Assert.AreEqual('', FSaid);
  Assert.AreEqual(1, FParts.Points.Count, 'kein neuer Ausgangspunkt');
end;

procedure TAtlasIdeSectionJumpsTests.ReturnWithoutEditorKeepsThePoint;
begin
  FJumps.ReturnFromSection;
  Assert.AreEqual('', FSaid);
  Assert.AreEqual(1, FParts.Points.Count);
end;

procedure TAtlasIdeSectionJumpsTests.ForgetClosedFilesNeedsTheIde;
begin
  FJumps.ForgetClosedFiles;
  Assert.AreEqual(1, FParts.Points.Count, 'ohne Liste der Module bleibt der Punkt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeSectionJumpsTests);

end.
