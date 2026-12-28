unit Atlas.IDE.Tests.Testing.Hosting.LeakSetupModel.Tests;

// Dialog „Leckprüfung einrichten …“ ohne Steuerelemente (#1880, #3990): Zeilen des Stands mit Haken bzw. Kreuz,
// Beschriftung nicht möglicher Varianten, Hinweis zum Herunterladen, Vorauswahl nur bei möglicher Variante,
// gewählte Variante, „Bericht als Datei“ nur mit FastMM und „Einrichten …“ nur mit einer Wahl.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasLeakSetupModelTests = class
  public
    [Test]
    procedure FoundLineHasCheckMark;
    [Test]
    procedure MissingLineHasCrossAndOwnText;
    [Test]
    procedure PackageLineKeepsItsTextEitherWay;
    [Test]
    procedure UnavailableChoiceSaysSo;
    [Test]
    procedure DownloadHintWhileAFastMMIsMissing;
    [Test]
    procedure PreselectsOnlyAnAvailableChoice;
    [Test]
    procedure ChosenIsTheCheckedChoice;
    [Test]
    procedure FileReportOnlyWithFastMM;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Contract.LeakSetup,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.LeakSetupModel;

function Info: TAtlasLeakSetupInfo;
begin
  Result := Default(TAtlasLeakSetupInfo);
  Result.Project := 'C:\P\App.dproj';
  Result.MainSource := 'C:\P\App.dpr';
  Result.HasUses := True;
  Result.HasMainBlock := True;
  Result.UsesManager := TAtlasLeakChoice.Simple;
end;

function LeakStatus(ALine: TAtlasLeakLine; AOk: Boolean; const AValue: string): TAtlasLeakStatus;
begin
  Result.Line := ALine;
  Result.Ok := AOk;
  Result.Value := AValue;
end;

function Checks(ASimple, AFastMM4, AFastMM5: Boolean): TAtlasLeakChecks;
begin
  Result[TAtlasLeakChoice.Simple] := ASimple;
  Result[TAtlasLeakChoice.FastMM4] := AFastMM4;
  Result[TAtlasLeakChoice.FastMM5] := AFastMM5;
end;

{ TAtlasLeakSetupModelTests }

procedure TAtlasLeakSetupModelTests.FoundLineHasCheckMark;
begin
  Assert.AreEqual(#$2713' ' + TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakSource5Found,
    ['C:\Lib\FastMM5.pas']), TAtlasLeakSetupModel.StatusText(LeakStatus(TAtlasLeakLine.Source5, True,
    'C:\Lib\FastMM5.pas')));
  Assert.AreEqual(#$2713' ' + TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakMonitorFound, ['FastMM5']),
    TAtlasLeakSetupModel.StatusText(LeakStatus(TAtlasLeakLine.LeakMonitor, True, 'FastMM5')));
end;

procedure TAtlasLeakSetupModelTests.MissingLineHasCrossAndOwnText;
begin
  Assert.AreEqual(#$2717' ' + TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakDllMissing, ['FM.dll']),
    TAtlasLeakSetupModel.StatusText(LeakStatus(TAtlasLeakLine.Dll, False, 'FM.dll')));
  Assert.AreEqual(#$2717' ' + TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakFileReportOff, ['']),
    TAtlasLeakSetupModel.StatusText(LeakStatus(TAtlasLeakLine.FileReport, False, '')));
end;

procedure TAtlasLeakSetupModelTests.PackageLineKeepsItsTextEitherWay;
var
  mText: string;
begin
  // Ein Package kann nicht eingerichtet werden: Die Zeile nennt das, mit Kreuz.
  mText := TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakPackage, ['App']);
  Assert.AreEqual(#$2717' ' + mText, TAtlasLeakSetupModel.StatusText(LeakStatus(TAtlasLeakLine.Package, False,
    'App')));
  Assert.AreEqual(#$2713' ' + mText, TAtlasLeakSetupModel.StatusText(LeakStatus(TAtlasLeakLine.Package, True, 'App')));
end;

procedure TAtlasLeakSetupModelTests.UnavailableChoiceSaysSo;
var
  mInfo: TAtlasLeakSetupInfo;
  mFastMM4: string;
begin
  mInfo := Info;
  mInfo.Sources[TAtlasLeakChoice.FastMM5].FileName := 'C:\Lib\FastMM5.pas';
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakChoiceFastMM5),
    TAtlasLeakSetupModel.ChoiceCaption(mInfo, TAtlasLeakChoice.FastMM5));
  Assert.AreEqual(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakChoiceSimple),
    TAtlasLeakSetupModel.ChoiceCaption(mInfo, TAtlasLeakChoice.Simple));
  mFastMM4 := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.LeakChoiceFastMM4);
  Assert.AreEqual(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.LeakChoiceUnavailable, [mFastMM4]),
    TAtlasLeakSetupModel.ChoiceCaption(mInfo, TAtlasLeakChoice.FastMM4), 'FastMM4 nicht gefunden');
end;

procedure TAtlasLeakSetupModelTests.DownloadHintWhileAFastMMIsMissing;
var
  mInfo: TAtlasLeakSetupInfo;
begin
  mInfo := Info;
  Assert.IsTrue(TAtlasLeakSetupModel.NeedsDownloadHint(mInfo), 'beide fehlen');
  mInfo.Sources[TAtlasLeakChoice.FastMM4].FileName := 'C:\Lib\FastMM4.pas';
  Assert.IsTrue(TAtlasLeakSetupModel.NeedsDownloadHint(mInfo), 'FastMM5 fehlt');
  mInfo.Sources[TAtlasLeakChoice.FastMM4].FileName := '';
  mInfo.Sources[TAtlasLeakChoice.FastMM5].FileName := 'C:\Lib\FastMM5.pas';
  Assert.IsTrue(TAtlasLeakSetupModel.NeedsDownloadHint(mInfo), 'FastMM4 fehlt');
  mInfo.Sources[TAtlasLeakChoice.FastMM4].FileName := 'C:\Lib\FastMM4.pas';
  Assert.IsFalse(TAtlasLeakSetupModel.NeedsDownloadHint(mInfo), 'beide da');
end;

procedure TAtlasLeakSetupModelTests.PreselectsOnlyAnAvailableChoice;
var
  mInfo: TAtlasLeakSetupInfo;
  mChecks: TAtlasLeakChecks;
begin
  mInfo := Info;
  mInfo.Sources[TAtlasLeakChoice.FastMM4].FileName := 'C:\Lib\FastMM4.pas';
  mChecks := TAtlasLeakSetupModel.Initial(mInfo);
  Assert.IsFalse(mChecks[TAtlasLeakChoice.Simple]);
  Assert.IsTrue(mChecks[TAtlasLeakChoice.FastMM4], 'Vorauswahl FastMM4');
  Assert.IsFalse(mChecks[TAtlasLeakChoice.FastMM5]);
  // Ein Package hat keine mögliche Variante: nichts vorgewählt.
  mInfo.IsPackage := True;
  mChecks := TAtlasLeakSetupModel.Initial(mInfo);
  Assert.IsFalse(TAtlasLeakSetupModel.AnyChosen(mChecks));
end;

procedure TAtlasLeakSetupModelTests.ChosenIsTheCheckedChoice;
begin
  Assert.AreEqual<TAtlasLeakChoice>(TAtlasLeakChoice.Simple, TAtlasLeakSetupModel.Chosen(Checks(False, False, False)),
    'ohne Wahl');
  Assert.AreEqual<TAtlasLeakChoice>(TAtlasLeakChoice.FastMM5,
    TAtlasLeakSetupModel.Chosen(Checks(False, False, True)));
  Assert.AreEqual<TAtlasLeakChoice>(TAtlasLeakChoice.FastMM4,
    TAtlasLeakSetupModel.Chosen(Checks(False, True, False)));
  Assert.IsFalse(TAtlasLeakSetupModel.AnyChosen(Checks(False, False, False)));
  Assert.IsTrue(TAtlasLeakSetupModel.AnyChosen(Checks(True, False, False)));
end;

procedure TAtlasLeakSetupModelTests.FileReportOnlyWithFastMM;
begin
  // Der Speichermanager der RTL meldet nur im Fenster.
  Assert.IsFalse(TAtlasLeakSetupModel.FileReportEnabled(Checks(True, False, False)), 'Einfach');
  Assert.IsFalse(TAtlasLeakSetupModel.FileReportEnabled(Checks(False, False, False)), 'ohne Wahl');
  Assert.IsTrue(TAtlasLeakSetupModel.FileReportEnabled(Checks(False, True, False)), 'FastMM4');
  Assert.IsTrue(TAtlasLeakSetupModel.FileReportEnabled(Checks(False, False, True)), 'FastMM5');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLeakSetupModelTests);

end.
