unit Atlas.ToolsApi.Commands.IdeActions.Tests;

// Tests für die Suche nach Aktionen der IDE an einer eigenen Aktionsliste.

interface

uses
  DUnitX.TestFramework,
  Vcl.ActnList;

type
  [TestFixture]
  TAtlasIdeActionsTests = class
  private
    FList: TActionList;
    FRun, FStep: TAction;
    /// <summary>Legt eine Aktion mit Name und Tastenkürzel in FList an.</summary>
    function AddAction(const AName, AShortCut: string): TAction;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsByNameIgnoringCase;
    [Test]
    procedure NameWinsOverShortCut;
    [Test]
    procedure ShortCutReplacesMissingName;
    [Test]
    procedure NothingWithoutNameAndShortCut;
    [Test]
    procedure NothingWithoutList;
  end;

implementation

uses
  Vcl.Menus,
  Atlas.ToolsApi.Commands.IdeActions;

function TAtlasIdeActionsTests.AddAction(const AName, AShortCut: string): TAction;
begin
  Result := TAction.Create(FList);
  Result.Name := AName;
  Result.ShortCut := TextToShortCut(AShortCut);
  Result.ActionList := FList;
end;

procedure TAtlasIdeActionsTests.Setup;
begin
  FList := TActionList.Create(nil);
  FStep := AddAction('RunStepOverCommand', 'F8');
  FRun := AddAction('RunRunCommand', 'F9');
end;

procedure TAtlasIdeActionsTests.TearDown;
begin
  FList.Free;
  FList := nil;
  FRun := nil;
  FStep := nil;
end;

procedure TAtlasIdeActionsTests.FindsByNameIgnoringCase;
begin
  Assert.IsTrue(TAtlasIdeActions.FindIn(FList, 'runruncommand', 0) = FRun);
  Assert.IsTrue(TAtlasIdeActions.FindIn(FList, 'RunOther', 0) = nil);
end;

procedure TAtlasIdeActionsTests.NameWinsOverShortCut;
begin
  Assert.IsTrue(TAtlasIdeActions.FindIn(FList, 'RunRunCommand', FStep.ShortCut) = FRun);
end;

procedure TAtlasIdeActionsTests.ShortCutReplacesMissingName;
begin
  Assert.IsTrue(TAtlasIdeActions.FindIn(FList, 'RunOther', FRun.ShortCut) = FRun);
  Assert.IsTrue(TAtlasIdeActions.FindIn(FList, '', FStep.ShortCut) = FStep);
end;

procedure TAtlasIdeActionsTests.NothingWithoutNameAndShortCut;
begin
  // Weder ein leerer Name noch „keine Taste“ darf auf irgendeine Aktion treffen.
  AddAction('', '');
  Assert.IsTrue(TAtlasIdeActions.FindIn(FList, '', 0) = nil);
end;

procedure TAtlasIdeActionsTests.NothingWithoutList;
begin
  Assert.IsTrue(TAtlasIdeActions.FindIn(nil, 'RunRunCommand', FRun.ShortCut) = nil);
end;

end.
