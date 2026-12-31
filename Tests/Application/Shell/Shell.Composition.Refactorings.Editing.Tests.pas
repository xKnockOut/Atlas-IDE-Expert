unit Shell.Composition.Refactorings.Editing.Tests;

// Dienste für Editing aus denen der Shell: gleiche Quellen, dazu Aktionen aus Lsp und Datenfluss für „Typ ändern“.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ShellPartBench;

type
  [TestFixture]
  TShellRefactoringsEditingTests = class
  private
    FBench: TShellPartBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PassesSourcesOfTheShell;
    /// <summary>Ohne Namenstabellen und ohne Compilermeldungen kommen keine Aktionen dazu.</summary>
    [Test]
    procedure ForeignActionsAreEmptyWithoutSources;
    [Test]
    procedure ChangeTypeHasFlowAndCheck;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Editing.Adapters.RefactoringCommands,
  Shell.Composition.Refactorings.Editing,
  Shell.Composition.Refactorings.Services;

const
  cFile = 'C:\P\Lager.pas';
  cText = 'unit Lager;'#10'interface'#10'implementation'#10'end.'#10;

{ TShellRefactoringsEditingTests }

procedure TShellRefactoringsEditingTests.Setup;
begin
  FBench := TShellPartBench.Create;
  FBench.OpenUnit(cFile, cText);
end;

procedure TShellRefactoringsEditingTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TShellRefactoringsEditingTests.PassesSourcesOfTheShell;
var
  mServices: TEditingCommandServices;
begin
  mServices := EditingServicesOf(FBench.Services, nil);
  Assert.IsTrue(mServices.Base.Documents = FBench.Store);
  Assert.IsTrue(mServices.Base.Index = FBench.Index);
  Assert.AreEqual(cFile, string.Join('|', mServices.ProjectFiles()));
  Assert.AreEqual(FBench.Settings.CreateMethod, mServices.SettingsFor('file:///C:/P/Lager.pas').CreateMethod);
end;

procedure TShellRefactoringsEditingTests.ForeignActionsAreEmptyWithoutSources;
var
  mServices: TEditingCommandServices;
begin
  mServices := EditingServicesOf(FBench.Services, nil);
  Assert.AreEqual(0, Integer(Length(mServices.EnumTableActions('file:///C:/P/Lager.pas', Default(TTextRange)))));
  Assert.AreEqual(0, Integer(Length(mServices.MissingUnitActions('file:///C:/P/Lager.pas', Default(TTextRange)))));
end;

procedure TShellRefactoringsEditingTests.ChangeTypeHasFlowAndCheck;
var
  mServices: TEditingCommandServices;
begin
  mServices := EditingServicesOf(FBench.Services, nil);
  Assert.IsTrue(Assigned(mServices.ChangeTypeFlow), 'Datenfluss');
  Assert.IsTrue(Assigned(mServices.ChangeTypeCheck), 'Prüfung');
end;

initialization
  TDUnitX.RegisterTestFixture(TShellRefactoringsEditingTests);

end.
