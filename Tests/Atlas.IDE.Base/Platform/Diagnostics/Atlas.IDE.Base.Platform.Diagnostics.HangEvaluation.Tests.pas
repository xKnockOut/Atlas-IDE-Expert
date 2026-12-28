unit Atlas.IDE.Base.Platform.Diagnostics.HangEvaluation.Tests;

// „Auswerten“ (#3636) im Hintergrund: Das Ergebnis kommt im Hauptthread an, der Knopf erfährt Beginn und Ende, eine
// zweite Auswertung während der ersten wird abgelehnt, nach dem Freigeben erreicht kein Ergebnis mehr den Besitzer.
// Der Knopf dazu (TAtlasHangButton) wertet die Dateien des Besitzers aus, ist ohne Dateien oder während der Auswertung
// gesperrt und nimmt nur sein eigenes „läuft“ aus der Statuszeile.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasHangEvaluationTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartShowsTheOutcomeAndReportsBusy;
    [Test]
    procedure StartPackageBuildsTheFilesFromTheInput;
    [Test]
    procedure SecondStartDuringTheFirstIsRefused;
    [Test]
    procedure BackgroundDeliversInTheMainThread;
    [Test]
    procedure FreeingTheOwnerDropsTheOutcome;
    [Test]
    procedure SetupIsKept;
    [Test]
    procedure ButtonEvaluatesTheFilesOfTheOwner;
    [Test]
    procedure ButtonIsLockedWithoutFiles;
    [Test]
    procedure ButtonShowsRunningInTheStatusOnlyWhileRunning;
    [Test]
    procedure ButtonClickEvaluates;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.IDE.Base.Platform.Diagnostics.HangAnalysis,
  Atlas.IDE.Base.Platform.Diagnostics.HangEvaluation,
  Atlas.Tests.HangSamples,
  Atlas.Tests.TempFolder;

type
  /// <summary>Merkt sich, was die Auswertung zeigt und meldet.</summary>
  TEvaluationLog = class
  public
    Shown: TArray<TAtlasHangOutcome>;
    Busy: TArray<Boolean>;
    function Setup(const AKnownFile: string): TAtlasHangSetup;
    function BusyChanged: TProc<Boolean>;
  end;

function TEvaluationLog.Setup(const AKnownFile: string): TAtlasHangSetup;
begin
  Result := Default(TAtlasHangSetup);
  Result.Enabled := True;
  Result.KnownFile := AKnownFile;
  Result.Show :=
    procedure(AOutcome: TAtlasHangOutcome)
    begin
      Shown := Shown + [AOutcome];
    end;
end;

function TEvaluationLog.BusyChanged: TProc<Boolean>;
begin
  Result :=
    procedure(ABusy: Boolean)
    begin
      Busy := Busy + [ABusy];
    end;
end;

function SampleFiles: TAtlasPackageFiles;
begin
  Result := TArray<TAtlasPackageFile>.Create(
    TAtlasPackageFile.Create('atlas-info.txt', TAtlasPackagePart.Versions, THangSamples.AtlasInfo),
    TAtlasPackageFile.Create('plugin/atlas.log', TAtlasPackagePart.Logs, THangSamples.AtlasLog));
end;

{ TAtlasHangEvaluationTests }

procedure TAtlasHangEvaluationTests.Setup;
begin
  TAtlasHangEvaluation.Synchronous := True;
end;

procedure TAtlasHangEvaluationTests.TearDown;
begin
  TAtlasHangEvaluation.Synchronous := False;
end;

procedure TAtlasHangEvaluationTests.StartShowsTheOutcomeAndReportsBusy;
var
  mLog: TEvaluationLog;
  mEvaluation: TAtlasHangEvaluation;
begin
  mLog := TEvaluationLog.Create;
  try
    mEvaluation := TAtlasHangEvaluation.Create(mLog.Setup(''), mLog.BusyChanged());
    try
      Assert.IsFalse(mEvaluation.Busy);
      Assert.IsTrue(mEvaluation.Start(SampleFiles));
      Assert.AreEqual(1, Integer(Length(mLog.Shown)));
      Assert.AreEqual('', mLog.Shown[0].Problem);
      Assert.IsTrue(mLog.Shown[0].Text <> '');
      Assert.AreEqual(2, Integer(Length(mLog.Busy)));
      Assert.IsTrue(mLog.Busy[0], 'erst „läuft“');
      Assert.IsFalse(mLog.Busy[1], 'dann wieder frei');
      Assert.IsFalse(mEvaluation.Busy);
      Assert.IsTrue(mEvaluation.Start(nil), 'danach geht die nächste');
      Assert.AreEqual(2, Integer(Length(mLog.Shown)));
      Assert.IsTrue(mLog.Shown[1].Problem <> '', 'ein leeres Paket zeigt den Grund');
    finally
      mEvaluation.Free;
    end;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.StartPackageBuildsTheFilesFromTheInput;
var
  mLog: TEvaluationLog;
  mEvaluation: TAtlasHangEvaluation;
  mInput: TAtlasPackageInput;
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasHangEval' + IntToStr(Random(1000000)));
  ForceDirectories(mFolder);
  mLog := TEvaluationLog.Create;
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'atlas.log'), THangSamples.AtlasLog, TEncoding.UTF8);
    mInput := Default(TAtlasPackageInput);
    mInput.AtlasVersion := THangSamples.cVersion;
    mInput.PluginLog := TPath.Combine(mFolder, 'atlas.log');
    mInput.SettingsJson := '{}';
    mInput.Created := EncodeDate(2026, 12, 7);
    mEvaluation := TAtlasHangEvaluation.Create(mLog.Setup(''), mLog.BusyChanged());
    try
      Assert.IsTrue(mEvaluation.StartPackage(mInput, [TAtlasPackagePart.Logs, TAtlasPackagePart.Versions]));
      Assert.AreEqual(1, Integer(Length(mLog.Shown)));
      Assert.AreEqual('', mLog.Shown[0].Problem);
      Assert.IsTrue(mLog.Shown[0].Text <> '');
    finally
      mEvaluation.Free;
    end;
  finally
    mLog.Free;
    TTestTempFolder.Remove(mFolder);
  end;
end;

procedure TAtlasHangEvaluationTests.SecondStartDuringTheFirstIsRefused;
var
  mLog: TEvaluationLog;
  mEvaluation: TAtlasHangEvaluation;
  mRefused: Boolean;
  mSetup: TAtlasHangSetup;
begin
  mLog := TEvaluationLog.Create;
  try
    mSetup := mLog.Setup('');
    mRefused := False;
    // Das Zeichen „läuft“ kommt, bevor ausgewertet wird: Dort ist ein zweiter Start schon zu früh.
    mEvaluation := nil;
    mEvaluation := TAtlasHangEvaluation.Create(mSetup,
      procedure(ABusy: Boolean)
      begin
        if ABusy and Assigned(mEvaluation) then
        begin
          mRefused := not mEvaluation.Start(SampleFiles);
        end;
      end);
    try
      Assert.IsTrue(mEvaluation.Start(SampleFiles));
      Assert.IsTrue(mRefused, 'zweiter Start während der ersten Auswertung');
      Assert.AreEqual(1, Integer(Length(mLog.Shown)), 'nur eine Anzeige');
    finally
      mEvaluation.Free;
    end;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.BackgroundDeliversInTheMainThread;
var
  mLog: TEvaluationLog;
  mEvaluation: TAtlasHangEvaluation;
  mDeadline: TAtlasDeadline;
begin
  TAtlasHangEvaluation.Synchronous := False;
  mLog := TEvaluationLog.Create;
  try
    mEvaluation := TAtlasHangEvaluation.Create(mLog.Setup(''), mLog.BusyChanged());
    try
      Assert.IsTrue(mEvaluation.Start(SampleFiles));
      Assert.IsTrue(mEvaluation.Busy or (Length(mLog.Shown) = 1), 'läuft oder ist schon da');
      mDeadline := TAtlasDeadline.After(5000);
      while (Length(mLog.Shown) = 0) and not mDeadline.Reached do
      begin
        CheckSynchronize(10);
      end;
      Assert.AreEqual(1, Integer(Length(mLog.Shown)), 'das Ergebnis kommt im Hauptthread an');
      Assert.AreEqual('', mLog.Shown[0].Problem);
      Assert.IsFalse(mEvaluation.Busy);
      Assert.IsFalse(mLog.Busy[High(mLog.Busy)]);
    finally
      mEvaluation.Free;
    end;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.FreeingTheOwnerDropsTheOutcome;
var
  mLog: TEvaluationLog;
  mEvaluation: TAtlasHangEvaluation;
begin
  TAtlasHangEvaluation.Synchronous := False;
  mLog := TEvaluationLog.Create;
  try
    mEvaluation := TAtlasHangEvaluation.Create(mLog.Setup(''), mLog.BusyChanged());
    Assert.IsTrue(mEvaluation.Start(SampleFiles));
    mEvaluation.Free;
    // Was danach noch zugestellt würde, erreicht den Besitzer nicht mehr.
    CheckSynchronize(50);
    Assert.AreEqual(0, Integer(Length(mLog.Shown)), 'nach dem Freigeben keine Anzeige');
    Assert.AreEqual(1, Integer(Length(mLog.Busy)), 'und keine Rückmeldung mehr, nur das „läuft“ von vorher');
  finally
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.SetupIsKept;
var
  mLog: TEvaluationLog;
  mEvaluation: TAtlasHangEvaluation;
begin
  mLog := TEvaluationLog.Create;
  try
    mEvaluation := TAtlasHangEvaluation.Create(mLog.Setup('C:\x\known-hangs.json'), nil);
    try
      Assert.IsTrue(mEvaluation.Setup.Enabled);
      Assert.AreEqual('C:\x\known-hangs.json', mEvaluation.Setup.KnownFile);
      Assert.IsTrue(mEvaluation.Start(SampleFiles), 'ohne Rückmeldung für den Knopf geht es auch');
    finally
      mEvaluation.Free;
    end;
  finally
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.ButtonEvaluatesTheFilesOfTheOwner;
var
  mLog: TEvaluationLog;
  mForm: TForm;
  mHang: TAtlasHangButton;
begin
  mLog := TEvaluationLog.Create;
  mForm := TForm.CreateNew(nil);
  try
    mHang := TAtlasHangButton.CreateHang(mForm, TButton.Create(mForm), nil, mLog.Setup(''),
      function: TAtlasPackageFiles
      begin
        Result := SampleFiles;
      end);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalHint), mHang.Button.Hint);
    Assert.IsTrue(mHang.Button.ShowHint);
    Assert.IsTrue(mHang.Evaluate);
    Assert.AreEqual(1, Integer(Length(mLog.Shown)));
    Assert.AreEqual('', mLog.Shown[0].Problem);
    Assert.IsTrue(mHang.Button.Enabled, 'danach wieder frei');
  finally
    mForm.Free;
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.ButtonIsLockedWithoutFiles;
var
  mLog: TEvaluationLog;
  mForm: TForm;
  mHang: TAtlasHangButton;
  mFiles: TAtlasPackageFiles;
begin
  mLog := TEvaluationLog.Create;
  mForm := TForm.CreateNew(nil);
  try
    mFiles := nil;
    mHang := TAtlasHangButton.CreateHang(mForm, TButton.Create(mForm), nil, mLog.Setup(''),
      function: TAtlasPackageFiles
      begin
        Result := mFiles;
      end);
    mHang.Refresh;
    Assert.IsFalse(mHang.Button.Enabled, 'ohne Dateien nichts auszuwerten');
    Assert.IsFalse(mHang.Evaluate);
    Assert.AreEqual(0, Integer(Length(mLog.Shown)));
    mFiles := SampleFiles;
    mHang.Refresh;
    Assert.IsTrue(mHang.Button.Enabled);
    mFiles := nil;
  finally
    mForm.Free;
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.ButtonShowsRunningInTheStatusOnlyWhileRunning;
var
  mLog: TEvaluationLog;
  mForm: TForm;
  mStatus: TLabel;
  mHang: TAtlasHangButton;
  mDeadline: TAtlasDeadline;
  mRunning: string;
begin
  TAtlasHangEvaluation.Synchronous := False;
  mRunning := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.HangEvalRunning);
  mLog := TEvaluationLog.Create;
  mForm := TForm.CreateNew(nil);
  try
    mStatus := TLabel.Create(mForm);
    mStatus.Parent := mForm;
    mHang := TAtlasHangButton.CreateHang(mForm, TButton.Create(mForm), mStatus, mLog.Setup(''),
      function: TAtlasPackageFiles
      begin
        Result := SampleFiles;
      end);
    Assert.IsTrue(mHang.Evaluate);
    Assert.AreEqual(mRunning, mStatus.Caption, 'läuft');
    Assert.IsFalse(mHang.Button.Enabled, 'und sperrt den Knopf');
    Assert.IsFalse(mHang.Evaluate, 'keine zweite Auswertung währenddessen');
    mDeadline := TAtlasDeadline.After(5000);
    while (Length(mLog.Shown) = 0) and not mDeadline.Reached do
    begin
      CheckSynchronize(10);
    end;
    Assert.AreEqual(1, Integer(Length(mLog.Shown)));
    Assert.AreEqual('', mStatus.Caption, 'nach der Auswertung leer');
    Assert.IsTrue(mHang.Button.Enabled);
    // Was der Dialog inzwischen sagt, nimmt die Auswertung nicht weg.
    mStatus.Caption := 'Angelegt: x.zip';
    Assert.IsTrue(mHang.Evaluate);
    mStatus.Caption := 'Angelegt: y.zip';
    mDeadline := TAtlasDeadline.After(5000);
    while (Length(mLog.Shown) < 2) and not mDeadline.Reached do
    begin
      CheckSynchronize(10);
    end;
    Assert.AreEqual('Angelegt: y.zip', mStatus.Caption, 'fremde Meldung bleibt stehen');
  finally
    mForm.Free;
    mLog.Free;
  end;
end;

procedure TAtlasHangEvaluationTests.ButtonClickEvaluates;
var
  mLog: TEvaluationLog;
  mForm: TForm;
  mButton: TButton;
begin
  mLog := TEvaluationLog.Create;
  mForm := TForm.CreateNew(nil);
  try
    mButton := TButton.Create(mForm);
    TAtlasHangButton.CreateHang(mForm, mButton, nil, mLog.Setup(''),
      function: TAtlasPackageFiles
      begin
        Result := SampleFiles;
      end);
    mButton.Click;
    Assert.AreEqual(1, Integer(Length(mLog.Shown)), 'der Klick wertet aus');
  finally
    mForm.Free;
    mLog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangEvaluationTests);

end.
