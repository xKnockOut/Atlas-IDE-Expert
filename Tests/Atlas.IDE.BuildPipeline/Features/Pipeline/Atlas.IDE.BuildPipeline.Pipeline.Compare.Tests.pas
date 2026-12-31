unit Atlas.IDE.BuildPipeline.Pipeline.Compare.Tests;

// Tests für den Vergleich eines Builds mit dem letzten erfolgreichen (#2637): neue und weggefallene Meldungen
// (verschobene Zeilen zählen nicht), Dauer und Größe mit Schwellen, make gegen build, erster Build; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildCompareTests = class
  public
    /// <summary>Nur make und build vergleichen sich.</summary>
    [Test]
    procedure OnlyMakeAndBuildCompare;
    /// <summary>Schlüssel: Art, Code, Dateiname ohne Ordner und Text; Zeile, Ordner und Schreibweise zählen nicht;
    /// Fehler und Infos haben keinen.</summary>
    [Test]
    procedure KeysIgnoreLineFolderAndCase;
    /// <summary>Ohne Vergleichsstand derselben Konfiguration und Plattform bleibt alles wie bisher.</summary>
    [Test]
    procedure NoReferenceShowsNothing;
    /// <summary>Neue und weggefallene Meldungen; eine verschobene Zeile ist nicht neu.</summary>
    [Test]
    procedure NewAndGoneMessages;
    /// <summary>Mehr neue Meldungen als Zeilen: die ersten, dazu die Gesamtzahl.</summary>
    [Test]
    procedure NewMessagesAreLimited;
    /// <summary>Dauer: Zunahme ab der Schwelle ist hervorgehoben; ohne Vorher-Wert nichts.</summary>
    [Test]
    procedure DurationFollowsThreshold;
    /// <summary>Größe: gegen den neuesten Stand (make oder build) mit gleichem Dateinamen.</summary>
    [Test]
    procedure SizeUsesNewestReferenceWithSameName;
    /// <summary>make vergleicht Dauer und Größe, aber keine Meldungen (make meldet nur neu übersetzte Units).</summary>
    [Test]
    procedure MakeComparesDurationButNotMessages;
    /// <summary>Ein abgeschnittener Stand (cMaxMessages Schlüssel) täuscht neue Meldungen vor: nicht vergleichen.
    /// </summary>
    [Test]
    procedure TruncatedReferenceSkipsMessages;
    /// <summary>Der Stand zum Merken: bei build die Schlüssel, bei make keine; Dauer, Größe und Name.</summary>
    [Test]
    procedure ReferenceToRemember;
    /// <summary>Hot: Zunahme in Prozent ab der Schwelle; nie bei Abnahme oder ohne Vorher-Wert.</summary>
    [Test]
    procedure HotNeedsIncreaseAtThreshold;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare,
  Atlas.IDE.BuildPipeline.Pipeline.Compare;

const
  cNow = 46000.5;

function Msg(ASeverity: TAtlasCompilerSeverity; const ACode, AFile: string; ALine: Integer;
  const AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Column := 1;
  Result.Text := AText;
end;

function Current(const AKind: string; ADurationMs, ABytes: Int64;
  const AMessages: TArray<TAtlasCompilerMessage>): TAtlasCompareCurrent;
begin
  Result := Default(TAtlasCompareCurrent);
  Result.Configuration := 'Release';
  Result.Platform := 'Win32';
  Result.Kind := AKind;
  Result.DurationMs := ADurationMs;
  Result.OutputName := 'Kasse.exe';
  Result.OutputBytes := ABytes;
  Result.Messages := AMessages;
end;

function Reference(const AKind: string; ADurationMs, ABytes: Int64; AAt: Double;
  const AKeys: TArray<string>): TAtlasProjectBuildReference;
begin
  Result := Default(TAtlasProjectBuildReference);
  Result.Configuration := 'Release';
  Result.Platform := 'Win32';
  Result.Kind := AKind;
  Result.At := AAt;
  Result.DurationMs := ADurationMs;
  Result.OutputName := 'Kasse.exe';
  Result.OutputBytes := ABytes;
  Result.Messages := AKeys;
end;

function Limits: TAtlasCompareLimits;
begin
  Result.SizePercent := 10;
  Result.DurationPercent := 50;
end;

function BuildOf(const AReferences: array of TAtlasProjectBuildReference): TAtlasProjectBuild;
var
  mReference: TAtlasProjectBuildReference;
begin
  Result := TAtlasProjectBuild.Empty;
  for mReference in AReferences do
  begin
    Result.Remember(mReference);
  end;
end;

procedure TAtlasBuildCompareTests.OnlyMakeAndBuildCompare;
begin
  Assert.AreEqual('make', TAtlasBuildCompare.KindOf(TAtlasCompileKind.Make));
  Assert.AreEqual('build', TAtlasBuildCompare.KindOf(TAtlasCompileKind.Build));
  Assert.AreEqual('', TAtlasBuildCompare.KindOf(TAtlasCompileKind.Check));
  Assert.AreEqual('', TAtlasBuildCompare.KindOf(TAtlasCompileKind.Clean));
  Assert.AreEqual('', TAtlasBuildCompare.KindOf(TAtlasCompileKind.Link));
end;

procedure TAtlasBuildCompareTests.KeysIgnoreLineFolderAndCase;
var
  mFirst, mSecond: string;
begin
  mFirst := TAtlasBuildCompare.KeyOf(Msg(TAtlasCompilerSeverity.Warning, 'W1000', 'C:\P\Src\Debug.Viewer.pas', 44,
    'Text'));
  mSecond := TAtlasBuildCompare.KeyOf(Msg(TAtlasCompilerSeverity.Warning, 'W1000', 'D:\Anders\DEBUG.viewer.PAS', 99,
    'Text'));
  Assert.AreEqual('W|W1000|debug.viewer.pas|Text', mFirst);
  Assert.AreEqual(mFirst, mSecond, 'Zeile und Ordner zählen nicht');
  Assert.AreEqual('H|H2077|a.pas|Variable', TAtlasBuildCompare.KeyOf(Msg(TAtlasCompilerSeverity.Hint, 'H2077',
    'A.pas', 1, 'Variable')));
  Assert.AreEqual('', TAtlasBuildCompare.KeyOf(Msg(TAtlasCompilerSeverity.Error, 'E2003', 'A.pas', 1, 'x')));
  Assert.AreEqual('', TAtlasBuildCompare.KeyOf(Msg(TAtlasCompilerSeverity.Info, '', 'A.pas', 1, 'x')));
  Assert.AreEqual('W|W1000||Text', TAtlasBuildCompare.KeyOf(Msg(TAtlasCompilerSeverity.Warning, 'W1000', '', 0,
    'Text')), 'ohne Datei');
end;

procedure TAtlasBuildCompareTests.NoReferenceShowsNothing;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
begin
  mBuild := BuildOf([]);
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, nil), Limits);
  Assert.IsFalse(mView.Shown, 'erster Build');
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, nil)]);
  mView := TAtlasBuildCompare.View(mBuild, Current('', 41000, 100, nil), Limits);
  Assert.IsFalse(mView.Shown, 'Art ohne Vergleich');
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, nil)]);
  mBuild.References[0].Platform := 'Win64';
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, nil), Limits);
  Assert.IsFalse(mView.Shown, 'andere Plattform');
end;

procedure TAtlasBuildCompareTests.NewAndGoneMessages;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
begin
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, TArray<string>.Create('W|W1000|debug.viewer.pas|Alt',
    'H|H2077|b.pas|Y', 'H|H2164|c.pas|Z', 'H|H2164|d.pas|Z'))]);
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, TArray<TAtlasCompilerMessage>.Create(
    Msg(TAtlasCompilerSeverity.Warning, 'W1000', 'C:\P\Debug.Viewer.pas', 99, 'Alt'),
    Msg(TAtlasCompilerSeverity.Warning, 'W1001', 'C:\P\Neu.pas', 5, 'Neu'),
    Msg(TAtlasCompilerSeverity.Hint, 'H2077', 'C:\P\B.pas', 7, 'Y'),
    Msg(TAtlasCompilerSeverity.Error, 'E2003', 'C:\P\B.pas', 8, 'zählt nicht'))), Limits);
  Assert.IsTrue(mView.Shown);
  Assert.IsTrue(mView.MessagesCompared);
  Assert.AreEqual(1, mView.NewTotal);
  Assert.AreEqual(1, Integer(Length(mView.NewMessages)));
  Assert.AreEqual('W1001', mView.NewMessages[0].Code);
  Assert.AreEqual(5, mView.NewMessages[0].Line, 'mit Fundstelle für den Sprung');
  Assert.AreEqual(0, mView.GoneWarnings);
  Assert.AreEqual(2, mView.GoneHints);
end;

procedure TAtlasBuildCompareTests.NewMessagesAreLimited;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
  mMessages: TArray<TAtlasCompilerMessage>;
  mIndex: Integer;
begin
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, nil)]);
  mMessages := nil;
  for mIndex := 1 to TAtlasCompareView.cMaxNewLines + 5 do
  begin
    mMessages := mMessages + [Msg(TAtlasCompilerSeverity.Hint, 'H2077', 'A.pas', mIndex, 'Variable ' + IntToStr(mIndex))];
  end;
  mMessages := mMessages + [mMessages[0]];
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, mMessages), Limits);
  Assert.AreEqual(TAtlasCompareView.cMaxNewLines + 5, mView.NewTotal, 'doppelte Schlüssel zählen einmal');
  Assert.AreEqual(TAtlasCompareView.cMaxNewLines, Integer(Length(mView.NewMessages)));
  Assert.AreEqual(1, mView.NewMessages[0].Line, 'in der Reihenfolge des Builds');
end;

procedure TAtlasBuildCompareTests.DurationFollowsThreshold;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
begin
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, nil)]);
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, nil), Limits);
  Assert.IsTrue(mView.DurationKnown);
  Assert.AreEqual(Int64(41000), mView.DurationMs);
  Assert.AreEqual(Int64(38000), mView.BeforeMs);
  Assert.IsFalse(mView.DurationHot, '+8 % unter der Schwelle');
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 57000, 100, nil), Limits);
  Assert.IsTrue(mView.DurationHot, '+50 % erreicht die Schwelle');
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 30000, 100, nil), Limits);
  Assert.IsFalse(mView.DurationHot, 'kürzer');
  mBuild := BuildOf([Reference('build', 0, 100, cNow, nil)]);
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, nil), Limits);
  Assert.IsFalse(mView.DurationKnown, 'Vorher-Wert unbekannt');
  mView := TAtlasBuildCompare.View(BuildOf([Reference('build', 38000, 100, cNow, nil)]),
    Current('build', 0, 100, nil), Limits);
  Assert.IsFalse(mView.DurationKnown, 'Dauer unbekannt');
end;

procedure TAtlasBuildCompareTests.SizeUsesNewestReferenceWithSameName;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
begin
  mBuild := BuildOf([Reference('build', 38000, 30000000, cNow, nil), Reference('make', 3000, 32000000, cNow + 1, nil)]);
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 35200000, nil), Limits);
  Assert.IsTrue(mView.SizeKnown);
  Assert.AreEqual(Int64(32000000), mView.BeforeBytes, 'der neuere Stand, auch von make');
  Assert.AreEqual(Int64(35200000), mView.SizeBytes);
  Assert.AreEqual('Kasse.exe', mView.OutputName);
  Assert.IsTrue(mView.SizeHot, '+10 % erreicht die Schwelle');
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 33000000, nil), Limits);
  Assert.IsFalse(mView.SizeHot);
  mBuild.References[0].OutputName := 'Alt.exe';
  mBuild.References[1].OutputName := 'Alt.exe';
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 33000000, nil), Limits);
  Assert.IsFalse(mView.SizeKnown, 'anderer Dateiname');
  Assert.IsTrue(mView.Shown, 'die Dauer lässt sich noch vergleichen');
end;

procedure TAtlasBuildCompareTests.MakeComparesDurationButNotMessages;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
begin
  mBuild := BuildOf([Reference('make', 3000, 100, cNow, nil), Reference('build', 38000, 100, cNow - 1,
    TArray<string>.Create('H|H2077|b.pas|Y'))]);
  mView := TAtlasBuildCompare.View(mBuild, Current('make', 5000, 100, TArray<TAtlasCompilerMessage>.Create(
    Msg(TAtlasCompilerSeverity.Warning, 'W1001', 'Neu.pas', 5, 'Neu'))), Limits);
  Assert.IsTrue(mView.Shown);
  Assert.IsFalse(mView.MessagesCompared);
  Assert.AreEqual(0, mView.NewTotal);
  Assert.AreEqual(0, mView.GoneHints);
  Assert.IsTrue(mView.DurationKnown);
  Assert.AreEqual(Int64(3000), mView.BeforeMs, 'make gegen make');
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, nil)]);
  mView := TAtlasBuildCompare.View(mBuild, Current('make', 5000, 100, nil), Limits);
  Assert.IsFalse(mView.DurationKnown, 'kein make zum Vergleichen');
  Assert.IsTrue(mView.SizeKnown, 'die Größe schon');
end;

procedure TAtlasBuildCompareTests.TruncatedReferenceSkipsMessages;
var
  mBuild: TAtlasProjectBuild;
  mView: TAtlasCompareView;
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  mKeys := nil;
  for mIndex := 1 to TAtlasProjectBuild.cMaxMessages do
  begin
    mKeys := mKeys + ['H|H2077|a.pas|' + IntToStr(mIndex)];
  end;
  mBuild := BuildOf([Reference('build', 38000, 100, cNow, mKeys)]);
  mView := TAtlasBuildCompare.View(mBuild, Current('build', 41000, 100, TArray<TAtlasCompilerMessage>.Create(
    Msg(TAtlasCompilerSeverity.Warning, 'W1001', 'Neu.pas', 5, 'Neu'))), Limits);
  Assert.IsFalse(mView.MessagesCompared);
  Assert.AreEqual(0, mView.NewTotal);
  Assert.IsTrue(mView.DurationKnown, 'Dauer und Größe gelten trotzdem');
end;

procedure TAtlasBuildCompareTests.ReferenceToRemember;
var
  mReference: TAtlasProjectBuildReference;
  mMessages: TArray<TAtlasCompilerMessage>;
begin
  mMessages := TArray<TAtlasCompilerMessage>.Create(
    Msg(TAtlasCompilerSeverity.Warning, 'W1000', 'C:\P\A.pas', 1, 'Text'),
    Msg(TAtlasCompilerSeverity.Warning, 'W1000', 'C:\Q\a.pas', 9, 'Text'),
    Msg(TAtlasCompilerSeverity.Hint, 'H2077', 'B.pas', 2, 'Y'),
    Msg(TAtlasCompilerSeverity.Error, 'E2003', 'B.pas', 3, 'Z'));
  mReference := TAtlasBuildCompare.Reference(Current('build', 41000, 3145728, mMessages), cNow);
  Assert.AreEqual('Release', mReference.Configuration);
  Assert.AreEqual('Win32', mReference.Platform);
  Assert.AreEqual('build', mReference.Kind);
  Assert.AreEqual(41000, mReference.DurationMs);
  Assert.AreEqual('Kasse.exe', mReference.OutputName);
  Assert.AreEqual(Int64(3145728), mReference.OutputBytes);
  Assert.AreEqual(2, Integer(Length(mReference.Messages)), 'Schlüssel ohne Doppelte und ohne Fehler');
  Assert.AreEqual('W|W1000|a.pas|Text', mReference.Messages[0]);
  Assert.AreEqual('H|H2077|b.pas|Y', mReference.Messages[1]);
  mReference := TAtlasBuildCompare.Reference(Current('make', 3000, 100, mMessages), cNow);
  Assert.AreEqual('make', mReference.Kind);
  Assert.AreEqual(0, Integer(Length(mReference.Messages)), 'make kennt nicht alle Meldungen');
  mReference := TAtlasBuildCompare.Reference(Current('build', 3000000000000, 100, nil), cNow);
  Assert.AreEqual(0, mReference.DurationMs, 'unmögliche Dauer ist unbekannt');
end;

procedure TAtlasBuildCompareTests.HotNeedsIncreaseAtThreshold;
begin
  Assert.IsTrue(TAtlasBuildCompare.Hot(150, 100, 50));
  Assert.IsFalse(TAtlasBuildCompare.Hot(149, 100, 50));
  Assert.IsFalse(TAtlasBuildCompare.Hot(80, 100, 10), 'Abnahme');
  Assert.IsFalse(TAtlasBuildCompare.Hot(100, 0, 10), 'ohne Vorher-Wert');
  Assert.IsTrue(TAtlasBuildCompare.Hot(110, 100, 10));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildCompareTests);

end.
