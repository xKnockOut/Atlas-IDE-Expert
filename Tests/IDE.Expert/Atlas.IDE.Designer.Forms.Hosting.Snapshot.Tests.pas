unit Atlas.IDE.Designer.Forms.Hosting.Snapshot.Tests;

// Tests für den Stand von Lage und Größe (TAtlasDesignerSnapshot) gegen die
// Fälschung des Designers mit echten VCL-Steuerelementen auf einem nie
// gezeigten Formular: Zurück geht nur, was der Befehl geändert hat und was
// seitdem niemand angefasst hat (#4376); verankerte Kinder stehen auch dann
// richtig, wenn sie vor ihren Elternelementen angelegt wurden.
// Nur unter Delphi (VCL).

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot,
  Atlas.Tests.DesignSurfaceFake;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerSnapshotTests = class
  private
    FFake: TAtlasDesignSurfaceFake;
    FSurface: IAtlasDesignSurface;
    FForm: TForm;
    FFirst: TPanel;
    FSecond: TPanel;
    FSnapshot: TAtlasDesignerSnapshot;
    /// <summary>Formular ohne Steuerelemente, das der Designer schon anzeigt (mit Fenster).</summary>
    function NewForm(const AName: string): TForm;
    /// <summary>Panel AName im Formular an der Lage ALeft, ATop, AWidth × AHeight.</summary>
    function Panel(const AName: string; ALeft, ATop, AWidth, AHeight: Integer): TPanel;
    /// <summary>Wie ein Werkzeug: Stand merken, AChange ausführen, Änderungen festhalten.</summary>
    procedure Run(const AChange: TProc);
    /// <summary>Der Befehl der meisten Tests: verschiebt beide Panels nach Left = 50.</summary>
    procedure MoveBoth;
    /// <summary>Kind mit akLeft und akRight in FFirst (300 breit): Left 10, 200 breit.</summary>
    function AnchoredChild: TPanel;
    /// <summary>Wie „An Inhalt anpassen“: FFirst wird 218 breit, AChild steht danach wieder wie vorher.</summary>
    procedure ShrinkAround(AChild: TControl);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RestoresWhatTheCommandChanged;
    [Test]
    procedure WorkOnOtherControlsStays;
    [Test]
    procedure ControlChangedSinceStays;
    [Test]
    procedure ControlInOtherParentStays;
    [Test]
    procedure RenamedControlIsRestored;
    [Test]
    procedure DeletedControlIsForgotten;
    [Test]
    procedure ControlAddedSinceStays;
    [Test]
    procedure NothingToRestoreWithoutChange;
    [Test]
    procedure NothingToRestoreBeforeKeep;
    [Test]
    procedure NothingToRestoreWhenAllChangedSince;
    [Test]
    procedure OtherFormIsNotTouched;
    [Test]
    procedure ReopenedFormHasNothingToRestore;
    [Test]
    procedure SecondRestoreDoesNothing;
    [Test]
    procedure RestoreReportsToDesigner;
    [Test]
    procedure FormSizeIsRestored;
    [Test]
    procedure FormSizeChangedSinceStays;
    [Test]
    procedure ScrolledParentKeepsPlaces;
    [Test]
    procedure AnchoredLevelsCreatedInsideOut;
    [Test]
    procedure AnchoredChildLeftAloneByCommandStays;
    [Test]
    procedure AnchoredChildChangedSinceStays;
    [Test]
    procedure AlignedChildFollowsItsParent;
    [Test]
    procedure NewCommandReplacesTheOld;
    [Test]
    procedure FreedBeforeForm;
  end;

implementation

const
  cNewLeft = 50;

{ TAtlasDesignerSnapshotTests }

function TAtlasDesignerSnapshotTests.NewForm(const AName: string): TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.Name := AName;
  // Im Designer hat das Formular immer ein Fenster (siehe UndoFlow.Vcl.Tests).
  Result.HandleNeeded;
  Result.ClientWidth := 600;
  Result.ClientHeight := 400;
end;

function TAtlasDesignerSnapshotTests.Panel(const AName: string; ALeft, ATop, AWidth, AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(FForm);
  Result.Name := AName;
  Result.Parent := FForm;
  Result.SetBounds(ALeft, ATop, AWidth, AHeight);
end;

procedure TAtlasDesignerSnapshotTests.Run(const AChange: TProc);
begin
  FSnapshot.Take(FForm);
  AChange();
  FSnapshot.Keep;
end;

procedure TAtlasDesignerSnapshotTests.MoveBoth;
begin
  Run(
    procedure
    begin
      FFirst.Left := cNewLeft;
      FSecond.Left := cNewLeft;
    end);
end;

procedure TAtlasDesignerSnapshotTests.Setup;
begin
  FForm := NewForm('Form1');
  FFake := TAtlasDesignSurfaceFake.Create(FForm);
  FSurface := FFake;
  FFirst := Panel('First', 10, 10, 100, 40);
  FSecond := Panel('Second', 20, 100, 100, 40);
  FSnapshot := TAtlasDesignerSnapshot.Create(nil);
end;

procedure TAtlasDesignerSnapshotTests.TearDown;
begin
  FreeAndNil(FSnapshot);
  FFake := nil;
  FSurface := nil;
end;

procedure TAtlasDesignerSnapshotTests.RestoresWhatTheCommandChanged;
begin
  MoveBoth;
  Assert.IsTrue(FSnapshot.CanRestore(FSurface));
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(10, FFirst.Left);
  Assert.AreEqual(20, FSecond.Left);
  Assert.AreEqual(0, FSnapshot.Skipped);
end;

procedure TAtlasDesignerSnapshotTests.WorkOnOtherControlsStays;
var
  mOther: TPanel;
begin
  mOther := Panel('Other', 300, 10, 100, 40);
  MoveBoth;
  mOther.SetBounds(320, 200, 80, 30);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(10, FFirst.Left);
  Assert.AreEqual(320, mOther.Left, 'vom Befehl nicht geändert, danach von Hand');
  Assert.AreEqual(80, mOther.Width);
  Assert.AreEqual(0, FSnapshot.Skipped);
end;

procedure TAtlasDesignerSnapshotTests.ControlChangedSinceStays;
begin
  MoveBoth;
  FSecond.Left := 77;
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(10, FFirst.Left);
  Assert.AreEqual(77, FSecond.Left);
  Assert.AreEqual(1, FSnapshot.Skipped);
end;

procedure TAtlasDesignerSnapshotTests.ControlInOtherParentStays;
var
  mBox: TPanel;
begin
  mBox := Panel('Box', 300, 10, 200, 200);
  MoveBoth;
  FSecond.Parent := mBox;
  FSecond.SetBounds(cNewLeft, 100, 100, 40);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(cNewLeft, FSecond.Left, 'gleiche Zahlen, aber in einem anderen Container');
  Assert.AreEqual(1, FSnapshot.Skipped);
end;

procedure TAtlasDesignerSnapshotTests.RenamedControlIsRestored;
begin
  MoveBoth;
  FFirst.Name := 'Renamed';
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(10, FFirst.Left);
end;

procedure TAtlasDesignerSnapshotTests.DeletedControlIsForgotten;
begin
  MoveBoth;
  FFake.Delete(FFirst);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(20, FSecond.Left);
  Assert.AreEqual(0, FSnapshot.Skipped, 'gelöscht ist nicht übergangen');
end;

procedure TAtlasDesignerSnapshotTests.ControlAddedSinceStays;
var
  mNew: TPanel;
begin
  MoveBoth;
  FFake.Delete(FFirst);
  mNew := Panel('First', cNewLeft, 10, 100, 40);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(cNewLeft, mNew.Left, 'neues Steuerelement unter dem frei gewordenen Namen');
end;

procedure TAtlasDesignerSnapshotTests.NothingToRestoreWithoutChange;
begin
  Run(
    procedure
    begin
      FFirst.Left := FFirst.Left;
    end);
  Assert.IsFalse(FSnapshot.CanRestore(FSurface));
  Assert.IsFalse(FSnapshot.Restore(FSurface));
end;

procedure TAtlasDesignerSnapshotTests.NothingToRestoreBeforeKeep;
begin
  Assert.IsFalse(FSnapshot.CanRestore(FSurface), 'ohne Stand');
  FSnapshot.Take(FForm);
  FFirst.Left := cNewLeft;
  Assert.IsFalse(FSnapshot.CanRestore(FSurface), 'Befehl noch nicht zu Ende');
end;

procedure TAtlasDesignerSnapshotTests.NothingToRestoreWhenAllChangedSince;
begin
  MoveBoth;
  FFirst.Left := 60;
  FSecond.Left := 70;
  Assert.IsFalse(FSnapshot.CanRestore(FSurface));
  Assert.IsFalse(FSnapshot.Restore(FSurface));
  Assert.AreEqual(60, FFirst.Left);
  Assert.AreEqual(2, FSnapshot.Skipped, 'beide blieben stehen');
end;

procedure TAtlasDesignerSnapshotTests.OtherFormIsNotTouched;
var
  mOther: IAtlasDesignSurface;
begin
  MoveBoth;
  mOther := TAtlasDesignSurfaceFake.Create(NewForm('Form2'));
  Assert.IsFalse(FSnapshot.CanRestore(mOther));
  Assert.IsFalse(FSnapshot.Restore(mOther));
  Assert.IsFalse(FSnapshot.CanRestore(nil), 'kein Formular aktiv');
  Assert.AreEqual(cNewLeft, FFirst.Left);
  Assert.IsTrue(FSnapshot.Restore(FSurface), 'im eigenen Formular weiter möglich');
end;

procedure TAtlasDesignerSnapshotTests.ReopenedFormHasNothingToRestore;
var
  mReopened: IAtlasDesignSurface;
begin
  MoveBoth;
  FFake.Close;
  FForm := NewForm('Form1');
  mReopened := TAtlasDesignSurfaceFake.Create(FForm);
  FFirst := Panel('First', cNewLeft, 10, 100, 40);
  Assert.IsFalse(FSnapshot.CanRestore(mReopened));
  Assert.IsFalse(FSnapshot.Restore(mReopened));
  Assert.AreEqual(cNewLeft, FFirst.Left);
end;

procedure TAtlasDesignerSnapshotTests.SecondRestoreDoesNothing;
begin
  MoveBoth;
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  FFirst.Left := cNewLeft;
  Assert.IsFalse(FSnapshot.CanRestore(FSurface));
  Assert.IsFalse(FSnapshot.Restore(FSurface));
  Assert.AreEqual(cNewLeft, FFirst.Left);
end;

procedure TAtlasDesignerSnapshotTests.RestoreReportsToDesigner;
begin
  MoveBoth;
  Assert.AreEqual(0, FFake.ModifiedCount);
  FSnapshot.Restore(FSurface);
  Assert.AreEqual(1, FFake.ModifiedCount);
end;

procedure TAtlasDesignerSnapshotTests.FormSizeIsRestored;
begin
  Run(
    procedure
    begin
      FForm.ClientWidth := 500;
      FForm.ClientHeight := 300;
    end);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(600, FForm.ClientWidth);
  Assert.AreEqual(400, FForm.ClientHeight);
end;

procedure TAtlasDesignerSnapshotTests.FormSizeChangedSinceStays;
begin
  Run(
    procedure
    begin
      FForm.ClientWidth := 500;
      FFirst.Left := cNewLeft;
    end);
  FForm.ClientWidth := 550;
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(550, FForm.ClientWidth);
  Assert.AreEqual(10, FFirst.Left);
  Assert.AreEqual(1, FSnapshot.Skipped);
end;

procedure TAtlasDesignerSnapshotTests.ScrolledParentKeepsPlaces;
var
  mBox: TScrollBox;
  mFar: TPanel;
begin
  mBox := TScrollBox.Create(FForm);
  mBox.Parent := FForm;
  mBox.SetBounds(300, 0, 200, 100);
  mBox.HandleNeeded;
  mFar := Panel('Far', 0, 900, 50, 50);
  mFar.Parent := mBox;
  FFirst.Parent := mBox;
  FFirst.SetBounds(10, 10, 100, 40);
  MoveBoth;
  // Ein Bildlauf verschiebt die Kinder, ist aber keine Änderung am Formular.
  mBox.VertScrollBar.Position := 30;
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(0, FSnapshot.Skipped);
  mBox.VertScrollBar.Position := 0;
  Assert.AreEqual(10, FFirst.Left);
  Assert.AreEqual(10, FFirst.Top);
end;

procedure TAtlasDesignerSnapshotTests.AnchoredLevelsCreatedInsideOut;
var
  mChild, mInner, mOuter: TPanel;
begin
  // Wie nach zweimal „Einpacken in“: Das Kind ist älter als sein Container, der älter als der äußere.
  mChild := Panel('Child', 0, 0, 160, 20);
  mInner := Panel('Inner', 0, 0, 180, 60);
  mOuter := Panel('Outer', 0, 200, 200, 100);
  mInner.Parent := mOuter;
  mInner.SetBounds(10, 10, 180, 60);
  mChild.Parent := mInner;
  mChild.SetBounds(10, 10, 160, 20);
  mInner.Anchors := [akLeft, akTop, akRight];
  mChild.Anchors := [akLeft, akTop, akRight];
  // Ohne Fenster zieht die VCL verankerte Kinder nicht mit.
  mInner.HandleNeeded;
  Run(
    procedure
    begin
      mOuter.Width := 300;
      mInner.Width := 250;
      mChild.Width := 230;
    end);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(200, mOuter.Width);
  Assert.AreEqual(180, mInner.Width);
  Assert.AreEqual(160, mChild.Width);
  Assert.AreEqual(10, mChild.Left);
end;

function TAtlasDesignerSnapshotTests.AnchoredChild: TPanel;
begin
  FFirst.SetBounds(0, 0, 300, 100);
  Result := Panel('Child', 0, 0, 200, 20);
  Result.Parent := FFirst;
  Result.SetBounds(10, 10, 200, 20);
  Result.Anchors := [akLeft, akTop, akRight];
  FFirst.HandleNeeded;
end;

procedure TAtlasDesignerSnapshotTests.ShrinkAround(AChild: TControl);
begin
  Run(
    procedure
    begin
      FFirst.Width := 218;
      AChild.SetBounds(10, 10, 200, 20);
    end);
end;

procedure TAtlasDesignerSnapshotTests.AnchoredChildLeftAloneByCommandStays;
var
  mChild: TPanel;
begin
  mChild := AnchoredChild;
  ShrinkAround(mChild);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(300, FFirst.Width);
  Assert.AreEqual(200, mChild.Width, 'der Anker darf es nicht mitziehen');
end;

procedure TAtlasDesignerSnapshotTests.AnchoredChildChangedSinceStays;
var
  mChild: TPanel;
begin
  mChild := AnchoredChild;
  Run(
    procedure
    begin
      FFirst.Width := 400;
    end);
  mChild.SetBounds(20, 30, 120, 20);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(1, FSnapshot.Skipped);
  Assert.AreEqual(300, FFirst.Width);
  Assert.AreEqual(20, mChild.Left);
  Assert.AreEqual(120, mChild.Width, 'Handarbeit bleibt, auch wenn der Container zurückgeht');
end;

procedure TAtlasDesignerSnapshotTests.AlignedChildFollowsItsParent;
var
  mChild: TPanel;
begin
  mChild := AnchoredChild;
  ShrinkAround(mChild);
  mChild.Align := alClient;
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(300, FFirst.Width);
  // Der Rand des Panels geht ab, darum keine feste Breite.
  Assert.IsTrue(mChild.Width > 218, 'ausgerichtete Steuerelemente ordnet die VCL an');
end;

procedure TAtlasDesignerSnapshotTests.NewCommandReplacesTheOld;
begin
  MoveBoth;
  Run(
    procedure
    begin
      FSecond.Left := 90;
    end);
  Assert.IsTrue(FSnapshot.Restore(FSurface));
  Assert.AreEqual(cNewLeft, FFirst.Left, 'nur der letzte Befehl');
  Assert.AreEqual(cNewLeft, FSecond.Left);
end;

procedure TAtlasDesignerSnapshotTests.FreedBeforeForm;
begin
  MoveBoth;
  FreeAndNil(FSnapshot);
  // Das Steuerelement darf nach dem Werkzeug keine Benachrichtigung mehr an es schicken.
  FFake.Delete(FFirst);
  Assert.IsNull(FForm.FindComponent('First'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerSnapshotTests);

end.
