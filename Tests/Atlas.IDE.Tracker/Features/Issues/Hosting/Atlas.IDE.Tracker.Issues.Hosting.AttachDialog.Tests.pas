unit Atlas.IDE.Tracker.Issues.Hosting.AttachDialog.Tests;

// Dialog „An Issue anhängen“ (#1276) ohne IDE: Quellen ohne Daten sind
// gesperrt, die Liste zeigt genau die Dateien (Namen eindeutig, Größe), die
// auch im Ordner des Laufs liegen; Bilder werden auf die Höchstbreite
// verkleinert; Logdatei mit „nur die letzten Zeilen“; „Senden“ nur mit
// gültiger Kennung und Inhalt; Text im Kommentar und ein Pfad bei „Logdatei“
// setzen den Haken davor. Ohne Recht im Projekt des Issues sind Dateien bzw.
// Kommentar gesperrt und folgen dem gewählten Issue und neu gelesenen Rechten
// (#2437).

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
    /// <summary>#2437: Ohne „Dateien anhängen“ sind die Quellen gesperrt, ein reiner Kommentar geht hinaus.</summary>
    [Test]
    procedure MissingAttachKeepsComment;
    /// <summary>#2437: Kommt das Recht, sind Auswahl, Hinweise und Dateien wieder wie ohne Sperre.</summary>
    [Test]
    procedure AttachRightRestoresSources;
    /// <summary>#2437: Ohne „Kommentieren“ gehen nur die Dateien hinaus; der Text bleibt für später stehen.</summary>
    [Test]
    procedure MissingCommentKeepsFiles;
    /// <summary>#2437: Fehlt beides, ist „Senden“ gesperrt und der Hinweis nennt beide Gründe.</summary>
    [Test]
    procedure MissingBothBlocksSend;
    /// <summary>#2437: Die Sperre gehört zum Issue; eine unfertige Kennung lässt sie stehen.</summary>
    [Test]
    procedure OtherIssueChangesLock;
    /// <summary>#2437: Nach dem Schließen meldet sich niemand mehr beim Dialog.</summary>
    [Test]
    procedure ClosedDialogStopsWatching;
    /// <summary>#2436: Die Auswahl gehört zum Projekt des Issues; eine unfertige Kennung und die Rückkehr lassen die
    /// Wahl stehen.</summary>
    [Test]
    procedure AudienceFollowsIssue;
    /// <summary>#2436: Der Hinweis sagt, dass die Dateien trotz beschränktem Kommentar alle sehen; ohne Recht zu
    /// kommentieren ist die Auswahl gesperrt.</summary>
    [Test]
    procedure LimitedCommentExplainsFiles;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Controls.ControlLocks,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Internals.Attach,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker,
  Atlas.IDE.Tracker.Issues.Hosting.Capture,
  Atlas.IDE.Tracker.Issues.Hosting.AttachDialog,
  Atlas.IDE.Tracker.Issues.Hosting.AttachSources,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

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
  // Wie die IDE (Atlas.IDE.Tracker.Issues.Internals.IdeAttach): Ende der Logdatei über TAtlasAttachLog.
  Result.Sources.ReadLog :=
    function(const AFileName: string; ALines: Integer; out AText: string): Boolean
    begin
      Result := TAtlasAttachLog.ReadTail(TTrackerTestEnvironment.Files, AFileName, ALines, TAtlasAttachLog.cMaxBytes,
        AText);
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

const
  /// <summary>Grund, wenn das Recht für die Dateien fehlt.</summary>
  cNoAttach = 'Kein Recht „Dateien anhängen“ in ATL';
  /// <summary>Grund, wenn das Recht für den Kommentar fehlt.</summary>
  cNoComment = 'Kein Recht „Kommentieren“ in ATL';

type
  /// <summary>Rechte im Projekt ATL und ein Dialog, der ihnen folgt (#2437).</summary>
  TRightsBench = class
  private
    /// <summary>Was in ATL gesperrt ist.</summary>
    FLocks: TAtlasAttachLocks;
    /// <summary>Was der Dialog nach dem Lesen der Rechte ausführt; nil = keiner offen.</summary>
    FRecheck: TProc;
    /// <summary>Ordner des Laufs.</summary>
    FTemp: IAtlasAttachTemp;
    /// <summary>Auswahlen der Projekte (#2436): überall für alle, in ATL steht „Nur Entwicklung“ zur Wahl.</summary>
    FAudiences: TAtlasAudienceChoices;
    /// <summary>Der offene Dialog.</summary>
    FDialog: TAtlasAttachDialog;
  public
    /// <summary>Dialog zu ATL-7 mit einer Debug-Notiz und einer vorgewählten Datei; der Ordner des Laufs ist ADir.
    /// AFiles und AComment sind die Gründe der Sperren ('' = frei).</summary>
    constructor Create(const ADir, AFiles, AComment: string);
    /// <summary>Gibt Dialog und Ordner frei.</summary>
    destructor Destroy; override;
    /// <summary>Rechte neu gelesen: AFiles und AComment sind die Gründe der Sperren.</summary>
    procedure Loaded(const AFiles, AComment: string);
    /// <summary>Issue AText eintippen.</summary>
    procedure Choose(const AText: string);
    /// <summary>Hinweis unter dem Issue.</summary>
    function Hint: string;
  end;

{ TRightsBench }

constructor TRightsBench.Create(const ADir, AFiles, AComment: string);
var
  mInput: TAtlasAttachDialogInput;
begin
  inherited Create;
  FLocks.Files := AFiles;
  FLocks.Comment := AComment;
  FTemp := TAtlasAttachTemp.Create(ADir, TTrackerTestEnvironment.Files);
  mInput := Input;
  mInput.Sources.DebugNote := '# Debug-Notiz' + #13#10;
  mInput.Sources.DebugNoteName := 'debug-notiz.md';
  mInput.Sources.Extra := [TAtlasAttachFile.CreateText(TAtlasAttachKind.LogFile, 'absturz.txt', 'EAccessViolation')];
  FAudiences := TAtlasAudienceChoices.Create(
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      Result := TAtlasAudienceChoice.Create(FixedDefault(''), nil);
      if AKey.StartsWith('ATL-') then
      begin
        Result.Offer(TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-1', 'Nur Entwicklung')));
      end;
    end);
  mInput.AudienceOf :=
    function(AKey: string): IAtlasAudienceChoice
    begin
      Result := FAudiences.Choice(Default(TAtlasTrackerTarget), AKey);
    end;
  mInput.LocksOf :=
    function(AKey: string): TAtlasAttachLocks
    begin
      Result := Default(TAtlasAttachLocks);
      if AKey.StartsWith('ATL-') then
      begin
        Result := FLocks;
      end;
    end;
  mInput.Watch :=
    procedure(ARecheck: TProc)
    begin
      FRecheck := ARecheck;
    end;
  FDialog := TAtlasAttachDialog.CreateFor(nil, mInput, FTemp);
  FDialog.HandleNeeded;
end;

destructor TRightsBench.Destroy;
begin
  FDialog.Free;
  FAudiences.Free;
  FTemp := nil;
  inherited;
end;

procedure TRightsBench.Loaded(const AFiles, AComment: string);
begin
  FLocks.Files := AFiles;
  FLocks.Comment := AComment;
  FRecheck();
end;

procedure TRightsBench.Choose(const AText: string);
begin
  FDialog.Parts.Issue.Text := AText;
  // Text im Code löst bei einer Klappliste kein OnChange aus: wie bei einer Eingabe aufrufen.
  FDialog.Parts.Issue.OnChange(FDialog.Parts.Issue);
end;

function TRightsBench.Hint: string;
begin
  Result := FDialog.Parts.Hint.Caption;
end;

{ TAtlasAttachDialogTests }

procedure TAtlasAttachDialogTests.Setup;
begin
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FDir := TPath.Combine(TPath.GetTempPath, 'AtlasAttachDialogTests-' + TGUID.NewGuid.ToString);
end;

procedure TAtlasAttachDialogTests.TearDown;
begin
  TTrackerTestEnvironment.Uninstall;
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
  mTemp := TAtlasAttachTemp.Create(FDir, TTrackerTestEnvironment.Files);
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
      Assert.IsFalse(mDialog.Sources.Parts.Extra.Enabled, 'kein Absturzfall');
      Assert.AreEqual(0, Integer(mDialog.Parts.List.Items.Count));
      Assert.IsFalse(mDialog.Parts.Send.Enabled, 'nichts zu senden');
      Assert.IsFalse(mDialog.Parts.Audience.Visible, 'keine Auswahl (#2436)');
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
  mTemp := TAtlasAttachTemp.Create(FDir, TTrackerTestEnvironment.Files);
  try
    mDialog := TAtlasAttachDialog.CreateFor(nil, mInput, mTemp);
    try
      mDialog.HandleNeeded;
      Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachFallbackHint, ['GitHub']),
        mDialog.Parts.Hint.Caption);
      Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachExceptions, [3]),
        mDialog.Sources.Parts.Exceptions.Caption);
      Assert.IsTrue(mDialog.Sources.Parts.Exceptions.Enabled, 'mit Einträgen');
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
  mTemp := TAtlasAttachTemp.Create(FDir, TTrackerTestEnvironment.Files);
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
      Assert.IsTrue(mDialog.Sources.Parts.FormMarkup.Enabled, 'Formular markieren');
      mDialog.Sources.SetScreenshot(mShot);
      Assert.IsTrue(mDialog.Sources.Parts.Screenshot.Enabled, 'mit Bild');
      Assert.IsTrue(mDialog.Sources.Parts.ShotMarkup.Enabled, 'Bild markieren');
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
  mTemp := TAtlasAttachTemp.Create(TPath.Combine(FDir, 'runs'), TTrackerTestEnvironment.Files);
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
  mTemp := TAtlasAttachTemp.Create(FDir, TTrackerTestEnvironment.Files);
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
  mTemp := TAtlasAttachTemp.Create(FDir, TTrackerTestEnvironment.Files);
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
  mTemp := TAtlasAttachTemp.Create(FDir, TTrackerTestEnvironment.Files);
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

/// <summary>Alle Bedienelemente der Gruppe „Was anhängen?“.</summary>
function SourceControls(const AParts: TAtlasAttachSourceParts): TArray<TWinControl>;
begin
  Result := TArray<TWinControl>.Create(AParts.Screenshot, AParts.WindowBox, AParts.Pick, AParts.ShotMarkup,
    AParts.FormCheck, AParts.FormMarkup, AParts.Log, AParts.LogBox, AParts.LogBrowse, AParts.LogLines, AParts.LogCount,
    AParts.DebugNote, AParts.Exceptions, AParts.Extra);
end;

procedure TAtlasAttachDialogTests.MissingAttachKeepsComment;
var
  mBench: TRightsBench;
  mSources: TAtlasAttachSourceParts;
  mControl: TWinControl;
begin
  mBench := TRightsBench.Create(FDir, cNoAttach, '');
  try
    mSources := mBench.FDialog.Sources.Parts;
    for mControl in SourceControls(mSources) do
    begin
      Assert.IsFalse(mControl.Enabled, 'gesperrt');
      Assert.AreEqual(cNoAttach, mControl.Hint, 'mit Grund');
    end;
    Assert.IsTrue(mSources.Extra.Checked, 'die Auswahl bleibt');
    Assert.AreEqual(TAtlasControlLocks.LockedCaption(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachCrashCase, [1]),
      cNoAttach), mSources.Extra.Caption);
    Assert.AreEqual(cNoAttach, mBench.Hint);
    Assert.AreEqual(0, Integer(Length(mBench.FDialog.Files)));
    Assert.AreEqual(0, Integer(mBench.FDialog.Parts.List.Items.Count), 'die Liste zeigt, was gesendet wird');
    Assert.IsFalse(mBench.FDialog.Parts.Send.Enabled);
    Assert.IsTrue(mBench.FDialog.Parts.Comment.Enabled);
    mBench.FDialog.Parts.CommentMemo.Lines.Text := 'Siehe Protokoll';
    Assert.IsTrue(mBench.FDialog.Parts.Send.Enabled, 'reiner Kommentar');
    Assert.AreEqual(0, Integer(Length(mBench.FDialog.Files)));
    Assert.AreEqual(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachCommentOnly),
      mBench.FDialog.Parts.List.Items[0].Caption);
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.AttachRightRestoresSources;
var
  mBench: TRightsBench;
  mSources: TAtlasAttachSourceParts;
begin
  mBench := TRightsBench.Create(FDir, cNoAttach, '');
  try
    mSources := mBench.FDialog.Sources.Parts;
    mBench.Loaded('', '');
    Assert.IsTrue(mSources.Extra.Enabled, 'Dateien des Absturzfalls');
    Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachCrashCase, [1]), mSources.Extra.Caption);
    Assert.AreEqual('', mSources.Extra.Hint);
    Assert.IsTrue(mSources.DebugNote.Enabled, 'Debug-Notiz');
    Assert.IsTrue(mSources.Pick.Enabled, 'Per Klick wählen');
    Assert.AreEqual(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachWindowPickHint), mSources.Pick.Hint);
    Assert.IsTrue(mSources.Log.Enabled, 'Logdatei');
    Assert.IsTrue(mSources.LogBox.Enabled, 'Pfad der Logdatei');
    Assert.IsTrue(mSources.LogBrowse.Enabled, 'Logdatei suchen');
    Assert.IsTrue(mSources.LogLines.Enabled, 'nur die letzten Zeilen');
    Assert.IsTrue(mSources.LogCount.Enabled, 'Zahl der Zeilen');
    // Ohne Daten bleibt die Quelle auch mit Recht gesperrt, mit der alten Erklärung.
    Assert.IsFalse(mSources.WindowBox.Enabled, 'kein Programm');
    Assert.AreEqual(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachNoProgramHint), mSources.WindowBox.Hint);
    Assert.IsFalse(mSources.Screenshot.Enabled, 'kein Bild');
    Assert.IsFalse(mSources.ShotMarkup.Enabled, 'kein Bild');
    Assert.IsFalse(mSources.FormCheck.Enabled, 'kein Formular');
    Assert.IsFalse(mSources.FormMarkup.Enabled, 'kein Formular');
    Assert.IsFalse(mSources.Exceptions.Enabled, 'leerer Verlauf');
    Assert.AreEqual(TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachUploadHint, ['YouTrack']), mBench.Hint);
    Assert.AreEqual(1, Integer(Length(mBench.FDialog.Files)), 'die Auswahl gilt wieder');
    Assert.IsTrue(mBench.FDialog.Parts.Send.Enabled);
    // Und zurück: Das Recht wird entzogen, während der Dialog offen ist.
    mBench.Loaded(cNoAttach, '');
    Assert.AreEqual(0, Integer(Length(mBench.FDialog.Files)));
    Assert.IsFalse(mSources.Extra.Enabled);
    Assert.IsFalse(mBench.FDialog.Parts.Send.Enabled);
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.MissingCommentKeepsFiles;
var
  mBench: TRightsBench;
  mParts: TAtlasAttachDialogParts;
begin
  mBench := TRightsBench.Create(FDir, '', '');
  try
    mParts := mBench.FDialog.Parts;
    mParts.CommentMemo.Lines.Text := 'Siehe Protokoll';
    mBench.Loaded('', cNoComment);
    Assert.IsFalse(mParts.Comment.Enabled);
    Assert.IsFalse(mParts.CommentMemo.Enabled);
    Assert.AreEqual(cNoComment, mParts.CommentMemo.Hint);
    Assert.AreEqual(TAtlasControlLocks.LockedCaption(TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachComment),
      cNoComment), mParts.Comment.Caption);
    Assert.AreEqual(cNoComment, mBench.Hint);
    Assert.IsFalse(mBench.FDialog.WithComment, 'kein Kommentar, auch nicht mit Verweisen');
    Assert.AreEqual('', mBench.FDialog.CommentText);
    Assert.IsTrue(mBench.FDialog.CanSend, 'die Dateien gehen hinaus');
    mBench.FDialog.Sources.Parts.Extra.Checked := False;
    Assert.IsFalse(mParts.Send.Enabled, 'nur der gesperrte Kommentar');
    Assert.AreEqual(0, Integer(mParts.List.Items.Count), 'auch nicht „nur Kommentar“');
    mBench.Loaded('', '');
    Assert.IsTrue(mParts.Comment.Enabled);
    Assert.IsTrue(mParts.CommentMemo.Enabled);
    Assert.IsTrue(mBench.FDialog.WithComment);
    Assert.AreEqual('Siehe Protokoll', mBench.FDialog.CommentText);
    Assert.IsTrue(mParts.Send.Enabled);
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.MissingBothBlocksSend;
var
  mBench: TRightsBench;
begin
  mBench := TRightsBench.Create(FDir, cNoAttach, cNoComment);
  try
    mBench.FDialog.Parts.CommentMemo.Lines.Text := 'Siehe Protokoll';
    Assert.IsFalse(mBench.FDialog.CanSend);
    Assert.IsFalse(mBench.FDialog.Parts.Send.Enabled);
    Assert.AreEqual(cNoAttach + #13#10 + cNoComment, mBench.Hint);
    // Ohne Hochladen haben beide denselben Grund.
    mBench.Loaded(cNoComment, cNoComment);
    Assert.AreEqual(cNoComment, mBench.Hint, 'einmal genügt');
    Assert.AreEqual('Siehe Protokoll', Trim(mBench.FDialog.Parts.CommentMemo.Lines.Text), 'der Text bleibt');
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.OtherIssueChangesLock;
var
  mBench: TRightsBench;
begin
  mBench := TRightsBench.Create(FDir, cNoAttach, '');
  try
    mBench.Choose('KASSE-1 Druckt nicht');
    Assert.AreEqual('KASSE-1', mBench.FDialog.Key);
    Assert.IsTrue(mBench.FDialog.Sources.Parts.Extra.Enabled, 'anderes Projekt');
    Assert.IsTrue(mBench.FDialog.Parts.Send.Enabled);
    mBench.Choose('ATL-8');
    Assert.IsFalse(mBench.FDialog.Sources.Parts.Extra.Enabled, 'wieder im Projekt ohne Recht');
    Assert.IsFalse(mBench.FDialog.Parts.Send.Enabled);
    mBench.Choose('KASSE');
    Assert.AreEqual('', mBench.FDialog.Key);
    Assert.IsFalse(mBench.FDialog.Sources.Parts.Extra.Enabled, 'beim Tippen flackert nichts');
    mBench.Choose('KASSE-1');
    Assert.IsTrue(mBench.FDialog.Sources.Parts.Extra.Enabled);
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.ClosedDialogStopsWatching;
var
  mBench: TRightsBench;
begin
  mBench := TRightsBench.Create(FDir, '', '');
  try
    Assert.IsTrue(Assigned(mBench.FRecheck), 'offen');
    FreeAndNil(mBench.FDialog);
    Assert.IsFalse(Assigned(mBench.FRecheck), 'geschlossen');
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.AudienceFollowsIssue;
var
  mBench: TRightsBench;
  mPicker: TAtlasAudiencePicker;
begin
  mBench := TRightsBench.Create(FDir, '', '');
  try
    mPicker := mBench.FDialog.Parts.Audience;
    Assert.IsTrue(mPicker.Visible);
    Assert.IsFalse(mPicker.Audience.Limited);
    mPicker.Choice := 1;
    mPicker.OnChange(mPicker);
    mBench.Choose('ATL');
    Assert.IsTrue(mPicker.Audience.Limited, 'unfertig');
    mBench.Choose('KASSE-1');
    Assert.AreEqual(1, Integer(Length(mPicker.Source.Rows)), 'eigene Auswahl');
    Assert.IsFalse(mPicker.Audience.Limited);
    mBench.Choose('ATL-8');
    Assert.AreEqual('Nur Entwicklung', mPicker.Audience.Group.Name, 'die Wahl in ATL bleibt');
  finally
    mBench.Free;
  end;
end;

procedure TAtlasAttachDialogTests.LimitedCommentExplainsFiles;
var
  mBench: TRightsBench;
  mPicker: TAtlasAudiencePicker;
  mUpload, mLimited: string;
begin
  mUpload := TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachUploadHint, ['YouTrack']);
  mLimited := TAtlasAttachStrings.Text(TAtlasAttachTextId.AttachCommentLimited);
  mBench := TRightsBench.Create(FDir, '', '');
  try
    mPicker := mBench.FDialog.Parts.Audience;
    Assert.AreEqual(mUpload, mBench.Hint, 'für alle');
    mPicker.Choice := 1;
    mPicker.OnChange(mPicker);
    Assert.AreEqual(mUpload + #13#10 + mLimited, mBench.Hint);
    mBench.Loaded('', cNoComment);
    Assert.IsFalse(mPicker.Enabled);
    Assert.AreEqual(cNoComment, mBench.Hint, 'der Grund der Sperre steht allein');
    mBench.Loaded('', '');
    Assert.IsTrue(mPicker.Enabled);
    Assert.AreEqual(mUpload + #13#10 + mLimited, mBench.Hint, 'die Wahl gilt weiter');
  finally
    mBench.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAttachDialogTests);

end.
