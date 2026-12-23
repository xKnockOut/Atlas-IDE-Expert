/// <summary>Nachrichtenfeld im Commit-Dialog der IDE (#2587): Erkennung am Namen des Formulars, erstes beschreibbares
/// Memo, jedes Feld nur einmal.</summary>
unit Atlas.ToolsApi.Windows.CommitDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.StdCtrls;

type
  /// <summary>Steht für den Commit-Dialog der IDE.</summary>
  TIdeCommitForm = class(TForm);

  /// <summary>Steht für ein eigenes Fenster von Atlas mit „Commit“ im Namen.</summary>
  TAtlasCommitPlanForm = class(TForm);

  /// <summary>Formulare ohne Anzeige, gebaut im Test.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasCommitDialogTests = class
  private
    /// <summary>Formular des Tests.</summary>
    FForm: TForm;
    /// <summary>Beschreibbares Memo in einem Bereich von FForm.</summary>
    FMemo: TMemo;
    /// <summary>FForm als AForm: davor ein gesperrtes und ein unsichtbares Memo, dann ein Bereich mit FMemo.</summary>
    procedure Build(AForm: TForm);
  public
    /// <summary>Noch kein Formular.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gesperrte und unsichtbare Felder zählen nicht, das Feld im Bereich ist das Nachrichtenfeld.</summary>
    [Test]
    procedure FindsFirstWritableMemo;
    /// <summary>Formulare ohne „Commit“ im Namen und eigene Fenster von Atlas haben kein Nachrichtenfeld.</summary>
    [Test]
    procedure IgnoresOtherForms;
    /// <summary>Andockbare Fenster von Atlas haben ein Formular der IDE und sind nur am Namen zu erkennen.</summary>
    [Test]
    procedure IgnoresOwnDockWindow;
    /// <summary>Ohne Formular und ohne Fenster des Feldes gibt es nichts.</summary>
    [Test]
    procedure NeedsFormAndHandle;
    /// <summary>Der Text ersetzt den bisherigen, die Schreibmarke steht am Ende.</summary>
    [Test]
    procedure SetTextMovesCaretToEnd;
    /// <summary>Jedes Feld kommt nur einmal, nach Forget noch einmal; ein zweiter Wächter zählt für sich.</summary>
    [Test]
    procedure WatchTakesEachMemoOnce;
  end;

implementation

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.ToolsApi.Windows.CommitDialog;

{ TAtlasCommitDialogTests }

procedure TAtlasCommitDialogTests.Setup;
begin
  FForm := nil;
  FMemo := nil;
end;

procedure TAtlasCommitDialogTests.TearDown;
begin
  FMemo := nil;
  FreeAndNil(FForm);
end;

procedure TAtlasCommitDialogTests.Build(AForm: TForm);
var
  mMemo: TMemo;
  mPanel: TPanel;
begin
  FForm := AForm;
  mMemo := TMemo.Create(FForm);
  mMemo.Parent := FForm;
  mMemo.ReadOnly := True;
  mMemo := TMemo.Create(FForm);
  mMemo.Parent := FForm;
  mMemo.Visible := False;
  mPanel := TPanel.Create(FForm);
  mPanel.Parent := FForm;
  FMemo := TMemo.Create(FForm);
  FMemo.Parent := mPanel;
end;

procedure TAtlasCommitDialogTests.FindsFirstWritableMemo;
begin
  Build(TIdeCommitForm.CreateNew(nil));
  FMemo.HandleNeeded;
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(FForm) = FMemo);
end;

procedure TAtlasCommitDialogTests.IgnoresOtherForms;
begin
  Build(TForm.CreateNew(nil));
  FMemo.HandleNeeded;
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(FForm) = nil, 'anderes Formular');
  FForm.Name := 'GitCommitView';
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(FForm) = FMemo, 'am Namen erkannt');
  FreeAndNil(FForm);
  Build(TAtlasCommitPlanForm.CreateNew(nil));
  FMemo.HandleNeeded;
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(FForm) = nil, 'eigenes Fenster');
end;

procedure TAtlasCommitDialogTests.IgnoresOwnDockWindow;
begin
  Build(TForm.CreateNew(nil));
  FMemo.HandleNeeded;
  FForm.Name := 'AtlasCommitSplit';
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(FForm) = nil);
end;

procedure TAtlasCommitDialogTests.NeedsFormAndHandle;
begin
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(nil) = nil, 'ohne Formular');
  Build(TIdeCommitForm.CreateNew(nil));
  Assert.IsTrue(TAtlasCommitDialog.MemoOf(FForm) = nil, 'ohne Fenster');
end;

procedure TAtlasCommitDialogTests.SetTextMovesCaretToEnd;
begin
  Build(TIdeCommitForm.CreateNew(nil));
  FMemo.HandleNeeded;
  TAtlasCommitDialog.SetText(FMemo, 'Belege drucken (#12)');
  Assert.AreEqual('Belege drucken (#12)', TAtlasCommitDialog.TextOf(FMemo));
  Assert.AreEqual(Length('Belege drucken (#12)'), Integer(FMemo.SelStart));
end;

procedure TAtlasCommitDialogTests.WatchTakesEachMemoOnce;
var
  mFirst, mSecond: TAtlasCommitDialogWatch;
begin
  Build(TIdeCommitForm.CreateNew(nil));
  FMemo.HandleNeeded;
  mSecond := nil;
  mFirst := TAtlasCommitDialogWatch.Create;
  try
    mSecond := TAtlasCommitDialogWatch.Create;
    Assert.IsTrue(mFirst.Take(nil) = nil, 'ohne Dialog');
    Assert.IsTrue(mFirst.Take(FForm) = FMemo, 'zum ersten Mal');
    Assert.IsTrue(mFirst.Take(FForm) = nil, 'nur einmal je Feld');
    mFirst.Forget(FMemo);
    Assert.IsTrue(mFirst.Take(FForm) = FMemo, 'nach dem Vergessen wieder');
    Assert.IsTrue(mSecond.Take(FForm) = FMemo, 'jeder Wächter für sich');
  finally
    mSecond.Free;
    mFirst.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommitDialogTests);

end.
