unit Atlas.IDE.Editor.Refactoring.Providers.Commands.Tests;

// Tests für die Umbauten hinter IAtlasRefactoringCommands: welche Client-Befehle es gibt, wann die Sitzung gefragt
// wird, die Umbauten der Gliederung, „Sicher löschen“ an einer Stelle und die Wahl der Teile einer Code-Aktion.
// Die Abläufe selbst fragen den Server; hier läuft keiner, sie enden mit der Meldung „kein Server“.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasRefactoringCommandsTests = class
  private
    FCommands: IAtlasRefactoringCommands;
    FMessages: TArray<string>;
    FSessions: Integer;
    /// <summary>Erzeugt FCommands mit den Diensten AServices.</summary>
    procedure UseServices(const AServices: TAtlasRefactoringServices);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ForeignCommandIsLeftToTheCaller;
    /// <summary>Jeder Umbaudialog fragt einmal nach der Sitzung und meldet ohne Server genau das.</summary>
    [Test]
    procedure DialogsAskForSessionOnce;
    /// <summary>Fehlende Unit und Projektwarnung laufen ohne Server.</summary>
    [Test]
    procedure ArgumentCommandsRunWithoutSession;
    [Test]
    procedure ProjectWarningReachesProjects;
    [Test]
    procedure SelectionRunsOutlineCommands;
    [Test]
    procedure SafeDeleteAtPositionAsksForSession;
    [Test]
    procedure ChooseActionsWithoutDialogsIsCancelled;
    [Test]
    procedure ChooseActionsReturnsTheChoice;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Refactoring.Providers.Commands,
  Atlas.IDE.Editor.Refactoring.TestSupport;

const
  // Client-Befehle, die der Server mit den Code-Aktionen meldet.
  cDialogCommands: array [0 .. 20] of string = ('atlas.createOverload', 'atlas.changeSignature',
    'atlas.propertyFromAccessors', 'atlas.inlineAccessor', 'atlas.safeDelete', 'atlas.invertBoolean',
    'atlas.disableWarning', 'atlas.promoteVariable', 'atlas.anonymousMethod', 'atlas.methodKind', 'atlas.typeAlias',
    'atlas.inlineTypeAlias', 'atlas.enumTable', 'atlas.enumTablesSync', 'atlas.extractInterface',
    'atlas.extractSuperclass', 'atlas.moveMember', 'atlas.outToResult', 'atlas.changeType', 'atlas.extractClass',
    'atlas.moveClass');
  cArgumentCommands: array [0 .. 3] of string = ('atlas.disableWarningProject', 'atlas.addSearchPath',
    'atlas.addUnitToProject', 'atlas.showInfo');
  cOutlineCommands: array [0 .. 4] of string = ('atlas.moveMember', 'atlas.extractInterface',
    'atlas.extractSuperclass', 'atlas.safeDelete', 'atlas.server.reorderMember');

{ TAtlasRefactoringCommandsTests }

procedure TAtlasRefactoringCommandsTests.Setup;
begin
  FMessages := nil;
  FSessions := 0;
  UseServices(Default(TAtlasRefactoringServices));
end;

procedure TAtlasRefactoringCommandsTests.UseServices(const AServices: TAtlasRefactoringServices);
var
  mHost: TAtlasRefactoringCommandsHost;
begin
  mHost := Default(TAtlasRefactoringCommandsHost);
  mHost.Services := AServices;
  mHost.Session :=
    function: TLspSession
    begin
      Inc(FSessions);
      Result := nil;
    end;
  mHost.Say :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
  FCommands := TAtlasRefactoringCommands.Create(mHost);
end;

procedure TAtlasRefactoringCommandsTests.TearDown;
begin
  FCommands := nil;
  FMessages := nil;
end;

procedure TAtlasRefactoringCommandsTests.ForeignCommandIsLeftToTheCaller;
begin
  Assert.IsFalse(FCommands.TryRun('atlas.copyText', '["x"]'), 'Befehl der Shell');
  Assert.IsFalse(FCommands.TryRun('atlas.server.organizeUses', '[]'), 'Befehl des Servers');
  Assert.AreEqual(0, FSessions, 'fremde Befehle fragen nicht nach der Sitzung');
end;

procedure TAtlasRefactoringCommandsTests.DialogsAskForSessionOnce;
var
  mCommand: string;
begin
  for mCommand in cDialogCommands do
  begin
    FSessions := 0;
    FMessages := nil;
    Assert.IsTrue(FCommands.TryRun(mCommand, '[]'), mCommand);
    Assert.AreEqual(1, FSessions, mCommand);
    Assert.AreEqual(1, Integer(Length(FMessages)), mCommand);
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), FMessages[0], mCommand);
  end;
end;

procedure TAtlasRefactoringCommandsTests.ArgumentCommandsRunWithoutSession;
var
  mCommand: string;
begin
  for mCommand in cArgumentCommands do
  begin
    Assert.IsTrue(FCommands.TryRun(mCommand, '[]'), mCommand);
  end;
  Assert.AreEqual(0, FSessions);
end;

procedure TAtlasRefactoringCommandsTests.ProjectWarningReachesProjects;
var
  mServices: TAtlasRefactoringServices;
begin
  mServices := Default(TAtlasRefactoringServices);
  mServices.Projects := TTestRefactoringProjects.Create;
  UseServices(mServices);
  Assert.IsTrue(FCommands.TryRun('atlas.disableWarningProject', '["file:///C:/P/A.pas","W1000","SYMBOL_DEPRECATED"]'));
  Assert.AreEqual(1, Integer(Length(FMessages)), 'Datei gehört zu keinem Projekt');
  Assert.Contains(FMessages[0], 'A.pas');
end;

procedure TAtlasRefactoringCommandsTests.SelectionRunsOutlineCommands;
var
  mCommand: string;
begin
  for mCommand in cOutlineCommands do
  begin
    FMessages := nil;
    FCommands.RunSelected(mCommand, '[]', TArray<string>.Create('Draw'));
    Assert.AreEqual(1, Integer(Length(FMessages)), mCommand);
    Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), FMessages[0], mCommand);
  end;
  FMessages := nil;
  FCommands.RunSelected('atlas.changeSignature', '[]', nil);
  Assert.AreEqual(0, Integer(Length(FMessages)), 'kein Umbau der Gliederung');
end;

procedure TAtlasRefactoringCommandsTests.SafeDeleteAtPositionAsksForSession;
begin
  FCommands.SafeDeleteAt('C:\P\A.pas', 3, 4);
  Assert.AreEqual(1, FSessions);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), FMessages[0]);
end;

procedure TAtlasRefactoringCommandsTests.ChooseActionsWithoutDialogsIsCancelled;
var
  mChosen: TArray<Boolean>;
begin
  Assert.IsFalse(FCommands.ChooseActions('Titel', '', TArray<string>.Create('a'), mChosen));
  Assert.AreEqual(0, Integer(Length(mChosen)));
end;

procedure TAtlasRefactoringCommandsTests.ChooseActionsReturnsTheChoice;
var
  mServices: TAtlasRefactoringServices;
  mChosen: TArray<Boolean>;
begin
  mServices := Default(TAtlasRefactoringServices);
  mServices.Dialogs := TTestRefactoringDialogs.Create;
  UseServices(mServices);
  Assert.IsTrue(FCommands.ChooseActions('Titel', '', TArray<string>.Create('a', 'b'), mChosen));
  // Die Attrappe wählt nur den ersten Teil.
  Assert.AreEqual(2, Integer(Length(mChosen)));
  Assert.IsTrue(mChosen[0]);
  Assert.IsFalse(mChosen[1]);
end;

end.
