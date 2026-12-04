unit Atlas.IDE.Tracker.Issues.Hosting.AttachDialog.Tests;

// Dialog „An Issue anhängen“ (#1276) ohne IDE: Quellen ohne Daten sind
// gesperrt, die Liste zeigt genau die Dateien (Namen eindeutig, Größe), die
// auch im Ordner des Laufs liegen; Bilder werden auf die Höchstbreite
// verkleinert; Logdatei mit „nur die letzten Zeilen“; „Senden“ nur mit
// gültiger Kennung und Inhalt; Text im Kommentar und ein Pfad bei „Logdatei“
// setzen den Haken davor.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasAttachDialogTests = class
  private
    FLanguage: TAtlasLanguage;
    FDir: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SourcesWithoutDataAreDisabled;
    [Test]
    procedure DebugNoteAndExceptionsAreListed;
    /// <summary>Abnahme: Formular und Bildschirmfoto in einem Schritt, verkleinert auf maxImageWidth.</summary>
    [Test]
    procedure ImagesScaledWithUniqueNames;
    /// <summary>Abnahme: Logdatei mit den letzten 200 Zeilen.</summary>
    [Test]
    procedure LogFileLastLines;
    [Test]
    procedure MissingLogShowsHint;
    [Test]
    procedure SendNeedsKeyAndContent;
    [Test]
    procedure TextSetsCheck;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Types,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Attach,
  Atlas.IDE.Tracker.Issues.Hosting.Capture,
  Atlas.IDE.Tracker.Issues.Hosting.AttachDialog,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Contract.Attach;

function Input: TAtlasAttachDialogInput;
begin
  Result := TAtlasAttachDialogInput.Empty;
  Result.Tracker := 'YouTrack';
  Result.CanUpload := True;
  Result.Key := 'ATL-7';
  Result.KeyOf :=
    function(AInput: string): string
    begin
      Result := '';
      if (Pos('-', AInput) > 1) and (Pos(' ', AInput) = 0) then
      begin
        Result := UpperCase(AInput);
      end;
    end;
  // Wie die IDE (Atlas.IDE.Tracker.Issues.IdeAttach): Ende der Logdatei über TAtlasAttachLog.
  Result.Sources.ReadLog :=
    function(const AFileName: string; ALines: Integer; out AText: string): Boolean
    begin
      Result := TAtlasAttachLog.ReadTail(AFileName, ALines, TAtlasAttachLog.cMaxBytes, AText);
    end;
end;

function Bitmap(AWidth, AHeight: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(AWidth, AHeight);
  Result.Canvas.Brush.Color := clSilver;
  Result.Canvas.FillRect(Rect(0, 0, AWidth, AHeight));
end;

function ImageWidth(const AFile: TAtlasAttachFile): Integer;
var
  mBitmap: TBitmap;
begin
  mBitmap := TAtlasAttachImages.FromPng(AFile.Data);
  try
    Result := mBitmap.Width;
  finally
    mBitmap.Free;
  end;
end;

{ TAtlasAttachDialogTests }

procedure TAtlasAttachDialogTests.Setup;
begin
  TAtlasTrackerFiles.Install(TAtlasTrackerLocalFiles.Create, nil);
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FDir := TPath.Combine(TPath.GetTempPath, 'AtlasAttachDialogTests-' + TGUID.NewGuid.ToString);
end;

procedure TAtlasAttachDialogTests.TearDown;
begin
  TAtlasTrackerFiles.Uninstall;
  TAtlasStrings.Language := FLanguage;
  if TDirectory.Exists(FDir) then
  begin
    TDirectory.Delete(FDir, True);
  end;
  FDir := '';
end;

procedure TAtlasAttachDialogTests.SourcesWithoutDataAreDisabled;
var
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
begin
  mTemp := TAtlasAttachTemp.Create(FDir);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, Input, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.IsFalse(mDialog.Sources.Parts.Screenshot.Enabled, 'kein Programm');
      Assert.IsFalse(mDialog.Sources.Parts.WindowBox.Enabled);
      // Kurz in der schmalen Liste, die Erklärung als Hinweis.
      Assert.AreEqual(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachNoProgram),
        mDialog.Sources.Parts.WindowBox.Items[0]);
      Assert.AreEqual(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachNoProgramHint),
        mDialog.Sources.Parts.WindowBox.Hint);
      Assert.IsFalse(mDialog.Sources.Parts.FormCheck.Enabled, 'kein Formular');
      Assert.IsFalse(mDialog.Sources.Parts.DebugNote.Enabled, 'nicht angehalten');
      Assert.IsFalse(mDialog.Sources.Parts.Exceptions.Enabled, 'leerer Verlauf');
      Assert.AreEqual(0, Integer(mDialog.Parts.List.Items.Count));
      Assert.IsFalse(mDialog.Parts.Send.Enabled, 'nichts zu senden');
      Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachUploadHint, ['YouTrack']),
        mDialog.Parts.Hint.Caption);
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
  end;
end;

procedure TAtlasAttachDialogTests.DebugNoteAndExceptionsAreListed;
var
  mInput: TAtlasAttachDialogInput;
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
  mFiles: TAtlasAttachFiles;
begin
  mInput := Input;
  mInput.CanUpload := False;
  mInput.Tracker := 'GitHub';
  mInput.Sources.DebugNote := '# Debug-Notiz' + #13#10;
  mInput.Sources.DebugNoteName := 'debug-notiz-2026-10-28-1405.md';
  mInput.Sources.ExceptionsText := 'EConvertError: x' + #13#10;
  mInput.Sources.ExceptionCount := 3;
  mTemp := TAtlasAttachTemp.Create(FDir);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachFallbackHint, ['GitHub']),
        mDialog.Parts.Hint.Caption);
      Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachExceptions, [3]),
        mDialog.Sources.Parts.Exceptions.Caption);
      mDialog.Sources.Parts.DebugNote.Checked := True;
      mDialog.Sources.Parts.Exceptions.Checked := True;
      mFiles := mDialog.Files;
      Assert.AreEqual(2, Integer(Length(mFiles)));
      Assert.AreEqual('debug-notiz-2026-10-28-1405.md', mFiles[0].Name);
      Assert.IsTrue(mFiles[0].IsMarkdown);
      Assert.AreEqual('exception-verlauf.txt', mFiles[1].Name);
      Assert.AreEqual(2, Integer(mDialog.Parts.List.Items.Count));
      Assert.AreEqual('Debug-Notiz', mDialog.Parts.List.Items[0].Caption);
      Assert.AreEqual(TAtlasAttachDialog.SizeText(mFiles[1].Size), mDialog.Parts.List.Items[1].SubItems[0]);
      // Der Ordner des Laufs enthält genau diese Dateien.
      Assert.AreEqual(2, Integer(Length(TDirectory.GetFiles(mTemp.Folder))));
      mDialog.Sources.Parts.DebugNote.Checked := False;
      Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(mTemp.Folder))));
      Assert.IsTrue(mDialog.CanSend);
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
  end;
  mFiles := nil;
end;

procedure TAtlasAttachDialogTests.ImagesScaledWithUniqueNames;
var
  mInput: TAtlasAttachDialogInput;
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
  mForm, mShot: TBitmap;
  mFiles: TAtlasAttachFiles;
begin
  mForm := Bitmap(1000, 500);
  mShot := Bitmap(640, 100);
  mTemp := TAtlasAttachTemp.Create(FDir);
  try
    mInput := Input;
    mInput.Sources.FormImage := mForm;
    mInput.Sources.FormName := 'Form1';
    mInput.Sources.MaxImageWidth := 500;
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.IsTrue(mDialog.Sources.Parts.FormCheck.Enabled);
      Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachForm, ['Form1']),
        mDialog.Sources.Parts.FormCheck.Caption);
      mDialog.Sources.SetScreenshot(mShot);
      Assert.IsTrue(mDialog.Sources.Parts.Screenshot.Checked, 'aufgenommen = angehakt');
      mDialog.Sources.Parts.FormCheck.Checked := True;
      mFiles := mDialog.Files;
      Assert.AreEqual(2, Integer(Length(mFiles)));
      Assert.AreEqual('bildschirmfoto.png', mFiles[0].Name);
      Assert.AreEqual('formular-Form1.png', mFiles[1].Name);
      Assert.IsTrue(mFiles[0].IsImage);
      Assert.AreEqual(500, ImageWidth(mFiles[0]), 'verkleinert');
      Assert.AreEqual(500, ImageWidth(mFiles[1]));
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
    mForm.Free;
    mShot.Free;
  end;
  mFiles := nil;
end;

procedure TAtlasAttachDialogTests.LogFileLastLines;
var
  mInput: TAtlasAttachDialogInput;
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
  mLines: TStringList;
  mLog: string;
  mIndex: Integer;
  mFiles: TAtlasAttachFiles;
begin
  TDirectory.CreateDirectory(FDir);
  mLog := TPath.Combine(FDir, 'app.log');
  mLines := TStringList.Create;
  try
    for mIndex := 1 to 300 do
    begin
      mLines.Add('Zeile ' + IntToStr(mIndex));
    end;
    mLines.SaveToFile(mLog, TEncoding.UTF8);
  finally
    mLines.Free;
  end;
  mInput := Input;
  mInput.Sources.LogFiles := TArray<string>.Create(mLog);
  mTemp := TAtlasAttachTemp.Create(TPath.Combine(FDir, 'runs'));
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.AreEqual(mLog, mDialog.Sources.Parts.LogBox.Text);
      Assert.AreEqual('200', mDialog.Sources.Parts.LogCount.Text);
      mDialog.Sources.Parts.Log.Checked := True;
      mFiles := mDialog.Files;
      Assert.AreEqual(1, Integer(Length(mFiles)));
      Assert.AreEqual('app.log', mFiles[0].Name);
      Assert.AreEqual('app.log (letzte 200 Zeilen)', mFiles[0].DisplayName);
      Assert.IsTrue(mFiles[0].Text.StartsWith('Zeile 101'#13#10), mFiles[0].Text);
      Assert.IsTrue(mFiles[0].Text.EndsWith('Zeile 300'), mFiles[0].Text);
      mDialog.Sources.Parts.LogLines.Checked := False;
      mFiles := mDialog.Files;
      Assert.IsTrue(mFiles[0].Text.StartsWith('Zeile 1'#13#10), 'ganze Datei');
      Assert.AreEqual('app.log', mFiles[0].DisplayName);
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
  end;
  mFiles := nil;
end;

procedure TAtlasAttachDialogTests.MissingLogShowsHint;
var
  mInput: TAtlasAttachDialogInput;
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
begin
  mInput := Input;
  mInput.Sources.LogFiles := TArray<string>.Create(TPath.Combine(FDir, 'fehlt.log'));
  mTemp := TAtlasAttachTemp.Create(FDir);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, mTemp);
    try
      mDialog.HandleNeeded;
      mDialog.Sources.Parts.Log.Checked := True;
      Assert.AreEqual(0, Integer(Length(mDialog.Files)));
      Assert.IsFalse(mDialog.Parts.Send.Enabled);
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
  end;
end;

procedure TAtlasAttachDialogTests.SendNeedsKeyAndContent;
var
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
  mInput: TAtlasAttachDialogInput;
begin
  mInput := Input;
  mInput.Issues := TArray<string>.Create('ATL-1 Erstes Issue', 'ATL-2 Zweites Issue');
  mTemp := TAtlasAttachTemp.Create(FDir);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.AreEqual(2, Integer(mDialog.Parts.Issue.Items.Count));
      Assert.AreEqual('ATL-7', mDialog.Key, 'vorgewählt');
      mDialog.Parts.Issue.Text := 'ATL-2 Zweites Issue';
      Assert.AreEqual('ATL-2', mDialog.Key, 'nur die Kennung');
      mDialog.Parts.Comment.Checked := True;
      Assert.IsFalse(mDialog.CanSend, 'leerer Kommentar');
      mDialog.Parts.CommentMemo.Lines.Text := 'Siehe Anhang';
      Assert.IsTrue(mDialog.CanSend);
      Assert.AreEqual('Siehe Anhang', mDialog.CommentText);
      Assert.AreEqual(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachCommentOnly),
        mDialog.Parts.List.Items[0].Caption);
      mDialog.Parts.Issue.Text := 'kaputt';
      Assert.AreEqual('', mDialog.Key);
      Assert.IsFalse(mDialog.CanSend, 'ungültige Kennung');
      mDialog.Parts.Comment.Checked := False;
      Assert.AreEqual('', mDialog.CommentText, 'Haken aus = kein Kommentar');
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
  end;
end;

procedure TAtlasAttachDialogTests.TextSetsCheck;
var
  mTemp: IAtlasAttachTemp;
  mDialog: TAtlasAttachDialog;
  mLog: string;
begin
  mLog := TPath.Combine(FDir, 'app.log');
  mTemp := TAtlasAttachTemp.Create(FDir);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, Input, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.IsFalse(mDialog.Parts.Comment.Checked);
      mDialog.Parts.CommentMemo.Lines.Text := '   ';
      Assert.IsFalse(mDialog.Parts.Comment.Checked, 'nur Leerzeichen');
      mDialog.Parts.CommentMemo.Lines.Text := 'Siehe Anhang';
      Assert.IsTrue(mDialog.Parts.Comment.Checked, 'Text im Kommentar');
      Assert.IsTrue(mDialog.CanSend);
      Assert.IsFalse(mDialog.Sources.Parts.Log.Checked);
      // Text im Code löst bei einer Klappliste kein OnChange aus: wie bei einer Eingabe aufrufen.
      mDialog.Sources.Parts.LogBox.Text := mLog;
      mDialog.Sources.Parts.LogBox.OnChange(mDialog.Sources.Parts.LogBox);
      Assert.IsTrue(mDialog.Sources.Parts.Log.Checked, 'Pfad bei Logdatei');
    finally
      mDialog.Free;
    end;
  finally
    mTemp := nil;
  end;
  mLog := '';
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAttachDialogTests);

end.
