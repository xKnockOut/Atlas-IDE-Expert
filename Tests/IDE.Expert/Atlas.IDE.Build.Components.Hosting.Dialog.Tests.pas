unit Atlas.IDE.Build.Components.Hosting.Dialog.Tests;

// Dialog „Angaben ergänzen“ (#3618): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), reicht die Eingaben beim Speichern weiter, schließt bei Erfolg und zeigt bei einem
// Fehler die Meldung samt Vorschlag, ohne zu schließen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentDetailsDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsTheInput;
    [Test]
    procedure SaveHandsOverTheInputTrimmed;
    [Test]
    procedure SuccessClosesTheDialog;
    [Test]
    procedure InvalidLicenseShowsSuggestionAndStaysOpen;
    [Test]
    procedure ServerMessageWithoutSuggestionStaysOpen;
    [Test]
    procedure SaveInFollowsTheProjectFile;
    [Test]
    procedure SecondSaveWaitsForTheAnswer;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

function Sample: TAtlasComponentDetails;
begin
  Result := Default(TAtlasComponentDetails);
  Result.Folder := 'C:\Lib\Zeos';
  Result.Name := 'Zeos';
  Result.Version := '';
  Result.License := '';
  Result.InProject := True;
end;

{ TAtlasComponentDetailsDialogTests }

procedure TAtlasComponentDetailsDialogTests.BuildsWithWindowAndShowsTheInput;
var
  mDialog: TAtlasComponentDetailsDialog;
begin
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual('C:\Lib\Zeos', mDialog.Details.Folder);
    Assert.AreEqual('Zeos', mDialog.Details.Name);
    Assert.IsTrue(mDialog.Details.InProject);
    Assert.IsFalse(mDialog.Busy);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentDetailsDialogTests.SaveHandsOverTheInputTrimmed;
var
  mDialog: TAtlasComponentDetailsDialog;
  mSeen: TAtlasComponentDetails;
begin
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, True);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.SetInput(' Zeos ', ' 8.0 ', ' MPL-2.0 ', 'Zeos Team', 'pkg:github/zeos');
    mDialog.OnSave :=
      procedure(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone)
      begin
        mSeen := ADetails;
        ADone(Default(TAtlasComponentsSaveOutcome));
      end;
    mDialog.Save;
    Assert.AreEqual('Zeos', mSeen.Name);
    Assert.AreEqual('8.0', mSeen.Version);
    Assert.AreEqual('MPL-2.0', mSeen.License);
    Assert.AreEqual('Zeos Team', mSeen.Supplier);
    Assert.AreEqual('C:\Lib\Zeos', mSeen.Folder);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentDetailsDialogTests.SuccessClosesTheDialog;
var
  mDialog: TAtlasComponentDetailsDialog;
  mOutcome: TAtlasComponentsSaveOutcome;
begin
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, True);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mOutcome := Default(TAtlasComponentsSaveOutcome);
    mOutcome.Ok := True;
    mDialog.OnSave :=
      procedure(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone)
      begin
        ADone(mOutcome);
      end;
    mDialog.Save;
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    Assert.IsFalse(mDialog.Busy);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentDetailsDialogTests.InvalidLicenseShowsSuggestionAndStaysOpen;
var
  mDialog: TAtlasComponentDetailsDialog;
begin
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, True);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnSave :=
      procedure(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone)
      begin
        ADone(TAtlasComponentsSaveOutcome.Failure('license', 'Unknown license.', 'MIT'));
      end;
    mDialog.Save;
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult));
    Assert.IsTrue(mDialog.NoteText.Contains('MIT'), mDialog.NoteText);
    Assert.IsFalse(mDialog.Busy);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentDetailsDialogTests.ServerMessageWithoutSuggestionStaysOpen;
var
  mDialog: TAtlasComponentDetailsDialog;
begin
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, True);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnSave :=
      procedure(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone)
      begin
        ADone(TAtlasComponentsSaveOutcome.Failure('text', 'The settings file is not readable.', ''));
      end;
    mDialog.Save;
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult));
    Assert.IsTrue(mDialog.NoteText.Contains('not readable'), mDialog.NoteText);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentDetailsDialogTests.SaveInFollowsTheProjectFile;
var
  mDialog: TAtlasComponentDetailsDialog;
begin
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, False);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsFalse(mDialog.Details.InProject, 'ohne Projekt nur die globale Datei');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasComponentDetailsDialogTests.SecondSaveWaitsForTheAnswer;
var
  mDialog: TAtlasComponentDetailsDialog;
  mCalls: Integer;
  mDone: TAtlasComponentsSaveDone;
begin
  mCalls := 0;
  mDialog := TAtlasComponentDetailsDialog.CreateDialog(nil, Sample, True);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.OnSave :=
      procedure(const ADetails: TAtlasComponentDetails; const ADone: TAtlasComponentsSaveDone)
      begin
        Inc(mCalls);
        mDone := ADone;
      end;
    mDialog.Save;
    Assert.IsTrue(mDialog.Busy);
    mDialog.Save;
    Assert.AreEqual(1, mCalls, 'solange die Antwort fehlt, wird nicht noch einmal gespeichert');
    mDone(TAtlasComponentsSaveOutcome.Failure('', 'Failed.', ''));
    Assert.IsFalse(mDialog.Busy);
  finally
    mDone := nil;
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentDetailsDialogTests);

end.
