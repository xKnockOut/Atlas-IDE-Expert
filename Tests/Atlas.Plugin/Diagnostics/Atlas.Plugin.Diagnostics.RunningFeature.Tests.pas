/// <summary>Laufende Funktion der Absturzsicherheit für die Hänger-Sicherung (#4009): Arbeit der IDE und modale
/// Dialoge gehören keiner Funktion.</summary>
unit Atlas.Plugin.Diagnostics.RunningFeature.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Guard;

type
  [TestFixture]
  TAtlasRunningFeatureTests = class
  private
    FFolder: string;
    FOldFolder: string;
    FFeature: TAtlasFeature;
    FHasFeature: Boolean;
    FName: string;
    /// <summary>Hält fest, was der Wächter in diesem Augenblick sähe.</summary>
    procedure Look;
    /// <summary>Look, während ein modaler Dialog offen ist.</summary>
    procedure LookInDialog;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingRunsOutsideTheGuard;
    [Test]
    procedure InnermostFeatureIsRunning;
    [Test]
    procedure WorkOfTheIdeBelongsToNoFeature;
    /// <summary>Im modalen Dialog läuft keine Funktion; das Protokoll nennt weiter die, die ihn öffnete.</summary>
    [Test]
    procedure ModalDialogBelongsToNoFeature;
    [Test]
    procedure FeatureInsideTheDialogCounts;
    [Test]
    procedure FeatureRunsAgainAfterTheDialog;
    /// <summary>Ein zweiter Dialog aus dem ersten heraus: Auch dann gehört die Zeit keiner Funktion.</summary>
    [Test]
    procedure NestedDialogBelongsToNoFeature;
    /// <summary>Endet ein Dialog, den niemand gemeldet hat, bleibt die laufende Funktion stehen.</summary>
    [Test]
    procedure UnmatchedModalEndChangesNothing;
    /// <summary>Eine Funktion in einem Befehl des Benutzers (#4345): Sie bleibt die laufende, und der Wächter erfährt
    /// vom Befehl.</summary>
    [Test]
    procedure FeatureInACommandIsMarked;
    /// <summary>Was im modalen Dialog des Befehls läuft, gehört nicht zu ihm.</summary>
    [Test]
    procedure FeatureInTheDialogOfACommandIsNotMarked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.RunningFeature;

{ TAtlasRunningFeatureTests }

procedure TAtlasRunningFeatureTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasRunningFeature' + TGUID.NewGuid.ToString);
  FOldFolder := TAtlasGuard.RotatingLog.Folder;
  TAtlasGuard.RotatingLog.Folder := FFolder;
  TAtlasGuard.EnableAll;
  FHasFeature := False;
  FName := '';
end;

procedure TAtlasRunningFeatureTests.TearDown;
begin
  TAtlasGuard.EnableAll;
  TAtlasGuard.RotatingLog.Folder := FOldFolder;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FOldFolder := '';
  FName := '';
end;

procedure TAtlasRunningFeatureTests.Look;
begin
  FHasFeature := TAtlasRunningFeature.Current(FFeature);
  FName := TAtlasGuard.CurrentFeatureName;
end;

procedure TAtlasRunningFeatureTests.LookInDialog;
begin
  TAtlasRunningFeature.ModalBegin;
  Look;
  TAtlasRunningFeature.ModalEnd;
end;

procedure TAtlasRunningFeatureTests.NothingRunsOutsideTheGuard;
begin
  Look;
  Assert.IsFalse(FHasFeature);
end;

procedure TAtlasRunningFeatureTests.InnermostFeatureIsRunning;
begin
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.FormStructure,
        procedure
        begin
          Look;
        end);
    end);
  Assert.IsTrue(FHasFeature);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.FormStructure, FFeature);
end;

procedure TAtlasRunningFeatureTests.WorkOfTheIdeBelongsToNoFeature;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasGuard.RunIde(
        procedure
        begin
          Look;
        end);
    end);
  Assert.IsFalse(FHasFeature);
end;

procedure TAtlasRunningFeatureTests.ModalDialogBelongsToNoFeature;
begin
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      LookInDialog;
    end);
  Assert.IsFalse(FHasFeature);
  Assert.AreEqual(TAtlasGuard.FeatureName(TAtlasFeature.EditorCommands), FName);
end;

procedure TAtlasRunningFeatureTests.FeatureInsideTheDialogCounts;
begin
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      TAtlasRunningFeature.ModalBegin;
      TAtlasGuard.Run(TAtlasFeature.EventMap,
        procedure
        begin
          Look;
        end);
      TAtlasRunningFeature.ModalEnd;
    end);
  Assert.IsTrue(FHasFeature);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.EventMap, FFeature);
end;

procedure TAtlasRunningFeatureTests.FeatureRunsAgainAfterTheDialog;
begin
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      LookInDialog;
      Look;
    end);
  Assert.IsTrue(FHasFeature);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.EditorCommands, FFeature);
end;

procedure TAtlasRunningFeatureTests.UnmatchedModalEndChangesNothing;
begin
  TAtlasGuard.Run(TAtlasFeature.EditorCommands,
    procedure
    begin
      TAtlasRunningFeature.ModalEnd;
      Look;
    end);
  Assert.IsTrue(FHasFeature);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.EditorCommands, FFeature);
end;

procedure TAtlasRunningFeatureTests.NestedDialogBelongsToNoFeature;
begin
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      // Den äußeren Dialog melden Anwendung und Dialogklasse, den inneren nur die Dialogklasse.
      TAtlasRunningFeature.ModalBegin;
      TAtlasRunningFeature.ModalBegin;
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          LookInDialog;
        end);
      Assert.IsFalse(FHasFeature, 'im inneren Dialog');
      TAtlasRunningFeature.ModalEnd;
      Look;
      Assert.IsFalse(FHasFeature, 'wieder im äußeren');
      TAtlasRunningFeature.ModalEnd;
      Look;
      Assert.IsTrue(FHasFeature, 'nach beiden');
    end);
  Assert.AreEqual(Ord(TAtlasFeature.Menu), Ord(FFeature));
end;

procedure TAtlasRunningFeatureTests.FeatureInACommandIsMarked;
var
  mCommand: Boolean;
begin
  mCommand := False;
  TAtlasCommandScope.Run(TAtlasFeature.Menu, 'Befehl',
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          Look;
          mCommand := TAtlasRunningFeature.InCommand;
        end);
    end);
  Assert.IsTrue(mCommand);
  Assert.IsTrue(FHasFeature);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.Outline, FFeature);
  TAtlasGuard.Run(TAtlasFeature.Outline,
    procedure
    begin
      mCommand := TAtlasRunningFeature.InCommand;
    end);
  Assert.IsFalse(mCommand, 'nach dem Befehl');
end;

procedure TAtlasRunningFeatureTests.FeatureInTheDialogOfACommandIsNotMarked;
var
  mTimer, mInner: Boolean;
begin
  mTimer := True;
  mInner := False;
  TAtlasCommandScope.Run(TAtlasFeature.Menu, 'Befehl',
    procedure
    begin
      TAtlasRunningFeature.ModalBegin;
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          mTimer := TAtlasRunningFeature.InCommand;
        end);
      TAtlasCommandScope.Run(TAtlasFeature.Menu, 'Befehl im Dialog',
        procedure
        begin
          mInner := TAtlasRunningFeature.InCommand;
        end);
      TAtlasRunningFeature.ModalEnd;
      Look;
    end);
  Assert.IsFalse(mTimer, 'Zeitgeber während des Dialogs');
  Assert.IsTrue(mInner, 'Befehl aus dem Dialog');
  Assert.IsTrue(FHasFeature, 'nach dem Dialog wieder die Funktion des Befehls');
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.Menu, FFeature);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRunningFeatureTests);

end.
