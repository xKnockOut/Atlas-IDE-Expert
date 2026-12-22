unit Atlas.Plugin.Diagnostics.Hangs.Tests;

// Tests für den Einfrier-Wächter (#501), Teil ohne Windows.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasHangTests = class
  public
    [Test]
    procedure BelowThresholdWritesNothing;
    [Test]
    procedure ReportNamesAtlasActionAndCountsSession;
    [Test]
    procedure ActivityScopesNest;
    [Test]
    procedure ActivityTimesOutermostDuringStart;
    /// <summary>Der künstliche Hänger läuft unter seinem Namen und meldet sich danach ab.</summary>
    [Test]
    procedure HangTestRunsAsNamedActivity;
    /// <summary>Ohne Aktion nennt der Wächter die innerste Funktion aus TAtlasGuard.Run; RunIde ist keine
    /// Funktion von Atlas; nach einer Exception ist der Stapel wieder leer.</summary>
    [Test]
    procedure RunningNamesGuardFeature;
    [Test]
    procedure StackScanMapsAddressesToModules;
    /// <summary>Zeiger in die Daten eines Moduls (Konstanten, Klassen, Modul-Handle) sind keine Rahmen und machen
    /// einen Hänger nicht zu einem mit Atlas.</summary>
    [Test]
    procedure StackScanSkipsDataOfModules;
    /// <summary>Ein Atlas-Rahmen unterhalb der 24 angezeigten zählt als beteiligt und steht im Bericht.</summary>
    [Test]
    procedure AtlasFrameBelowShownFramesCounts;
    /// <summary>Unter dem obersten Atlas-Rahmen nennt der Hänger auch die Atlas-Aufrufer darunter: Sonst blieb
    /// offen, wer etwa das JSON-Lesen auslöste.</summary>
    [Test]
    procedure AtlasCallersFollowTheAtlasFrame;
    [Test]
    procedure IgnoredCodeIsNoAtlasFrame;
    /// <summary>Für den Diagnosebericht nur Atlas-Rahmen, oberste zuerst, und die Zahl fremder Rahmen darüber
    /// (#3291).</summary>
    [Test]
    procedure AtlasPartKeepsOnlyAtlasFrames;
    /// <summary>Liegt der Atlas-Rahmen unter den gezeigten, steht er allein da; die Zahl darüber ist eine
    /// Untergrenze.</summary>
    [Test]
    procedure AtlasPartTakesDeepAtlasFrame;
    [Test]
    procedure AtlasPartIsCapped;
    [Test]
    procedure AtlasPartWithoutAtlasIsEmpty;
    /// <summary>Das Protokoll nennt vom Vordergrundfenster nur die Art: kein Titel mit Projekt- oder
    /// Formularnamen, keine Klasse eines Formulars aus dem Nutzerprojekt, kein fremdes Programm.</summary>
    [Test]
    procedure WindowKindHidesTitleAndUserClasses;
    /// <summary>Rahmen nennen Atlas-Module und Module von IDE und Windows; andere Packages heißen &lt;modul&gt;.
    /// </summary>
    [Test]
    procedure PublicNameHidesOtherModules;
    /// <summary>GDI, USER und Adressraum zur Zeit des Hängers (#4010) stehen hinter dem Fenster; ohne Messung
    /// fehlt der Teil.</summary>
    [Test]
    procedure ReportNamesHandlesOfTheIde;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.Plugin.Diagnostics.StartTimes,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.Hangs;

function MakeHang(ADurationMs: Int64; const AActivity: string): TAtlasHang;
begin
  Result := Default(TAtlasHang);
  Result.DurationMs := ADurationMs;
  Result.At := EncodeTime(10, 15, 0, 0);
  Result.Activity := AActivity;
end;

{ TAtlasHangTests }

procedure TAtlasHangTests.BelowThresholdWritesNothing;
var
  mMonitor: TAtlasHangMonitor;
begin
  mMonitor := TAtlasHangMonitor.Create(500);
  try
    Assert.AreEqual('', mMonitor.Finish(MakeHang(499, '')));
    Assert.AreEqual(0, Integer(mMonitor.Count));
  finally
    mMonitor.Free;
  end;
end;

procedure TAtlasHangTests.AtlasPartKeepsOnlyAtlasFrames;
var
  mHang: TAtlasHang;
  mPart: TAtlasHangFrames;
begin
  mHang := MakeHang(800, '');
  mHang.Window := 'Kunde.Rechnung.pas';
  mHang.Frames := ['user32.dll+10', 'Kunde.Pakete270.bpl+20', 'Atlas.IDE.Base370.bpl+30 TA.Paint (A.pas:5)',
    'coreide370.bpl+40', 'Atlas.Plugin370.bpl+50 TB.Run (B.pas:9)'];
  mPart := TAtlasHangMonitor.AtlasPart(mHang);
  Assert.AreEqual(2, mPart.ForeignAbove);
  Assert.IsFalse(mPart.Deeper);
  Assert.AreEqual(2, Integer(Length(mPart.Frames)));
  Assert.AreEqual('Atlas.IDE.Base370.bpl+30 TA.Paint (A.pas:5)', mPart.Frames[0]);
  Assert.AreEqual('Atlas.Plugin370.bpl+50 TB.Run (B.pas:9)', mPart.Frames[1]);
end;

procedure TAtlasHangTests.AtlasPartTakesDeepAtlasFrame;
var
  mHang: TAtlasHang;
  mPart: TAtlasHangFrames;
begin
  mHang := MakeHang(800, '');
  mHang.Frames := ['user32.dll+10', 'coreide370.bpl+40', 'vcl370.bpl+60'];
  mHang.AtlasFrame := 'Atlas.IDE.Base370.bpl+30 TA.Paint (A.pas:5)';
  mPart := TAtlasHangMonitor.AtlasPart(mHang);
  Assert.AreEqual(3, mPart.ForeignAbove);
  Assert.IsTrue(mPart.Deeper);
  Assert.AreEqual(1, Integer(Length(mPart.Frames)));
  Assert.AreEqual(mHang.AtlasFrame, mPart.Frames[0]);
end;

procedure TAtlasHangTests.AtlasPartIsCapped;
var
  mHang: TAtlasHang;
  mIndex: Integer;
begin
  mHang := MakeHang(800, '');
  SetLength(mHang.Frames, TAtlasHangMonitor.cReportFrames + 3);
  for mIndex := 0 to High(mHang.Frames) do
  begin
    mHang.Frames[mIndex] := Format('Atlas.IDE.Base370.bpl+%d', [mIndex]);
  end;
  Assert.AreEqual(TAtlasHangMonitor.cReportFrames, Integer(Length(TAtlasHangMonitor.AtlasPart(mHang).Frames)));
end;

procedure TAtlasHangTests.AtlasPartWithoutAtlasIsEmpty;
var
  mHang: TAtlasHang;
  mPart: TAtlasHangFrames;
begin
  mHang := MakeHang(800, '');
  mHang.Frames := ['user32.dll+10', 'coreide370.bpl+40'];
  mPart := TAtlasHangMonitor.AtlasPart(mHang);
  Assert.AreEqual(0, Integer(Length(mPart.Frames)));
  Assert.AreEqual(0, mPart.ForeignAbove);
  Assert.IsFalse(mPart.Deeper);
end;

procedure TAtlasHangTests.ReportNamesAtlasActionAndCountsSession;
var
  mMonitor: TAtlasHangMonitor;
  mHang: TAtlasHang;
  mText: string;
begin
  mMonitor := TAtlasHangMonitor.Create(500);
  try
    mHang := MakeHang(730, 'Vervollständigung filtern');
    mHang.Window := TAtlasHangWindow.cEditor;
    mHang.Frames := ['Atlas.IDE.Expert.bpl+1A2B', 'coreide370.bpl+FF'];
    mText := mMonitor.Finish(mHang);
    Assert.Contains(mText, 'Hänger 730 ms um 10:15:00');
    Assert.Contains(mText, 'Atlas: Vervollständigung filtern, 730 ms');
    Assert.Contains(mText, 'Fenster: Editorfenster');
    Assert.Contains(mText, 'Atlas.IDE.Expert.bpl+1A2B');
    // Ohne Aktion, aber Atlas im Stapel: zählt als beteiligt.
    mHang := MakeHang(1500, '');
    mHang.Frames := ['Atlas.IDE.Expert.bpl+10'];
    Assert.Contains(mMonitor.Finish(mHang), 'Atlas im Aufrufstapel');
    mMonitor.Finish(MakeHang(600, ''));
    Assert.AreEqual('Sitzung: 3 Hänger, längster 1500 ms, 2 mit Atlas', mMonitor.Summary);
  finally
    mMonitor.Free;
  end;
end;

procedure TAtlasHangTests.ReportNamesHandlesOfTheIde;
const
  cGdi = 9412;
  cUser = 2455;
var
  mMonitor: TAtlasHangMonitor;
  mHang: TAtlasHang;
begin
  mMonitor := TAtlasHangMonitor.Create(500);
  try
    mHang := MakeHang(75000, '');
    mHang.Window := TAtlasHangWindow.cEditor;
    Assert.DoesNotContain(mMonitor.Finish(mHang), 'Speicher: ');
    mHang.Handles.Gdi := cGdi;
    mHang.Handles.User := cUser;
    mHang.Handles.GdiLimit := TAtlasGuiHandles.cDefaultLimit;
    mHang.Handles.UserLimit := TAtlasGuiHandles.cDefaultLimit;
    Assert.Contains(mMonitor.Finish(mHang),
      '; Fenster: Editorfenster; Speicher: GDI 9 412/10 000 · USER 2 455/10 000' + sLineBreak);
  finally
    mMonitor.Free;
  end;
end;

procedure TAtlasHangTests.ActivityScopesNest;
var
  mOuter, mInner: IInterface;
begin
  Assert.AreEqual('', TAtlasActivity.Current);
  mOuter := TAtlasActivity.Scope('Vervollständigung');
  mInner := TAtlasActivity.Scope('Filtern');
  Assert.AreEqual('Filtern', TAtlasActivity.Current);
  mInner := nil;
  Assert.AreEqual('Vervollständigung', TAtlasActivity.Current);
  mOuter := nil;
  Assert.AreEqual('', TAtlasActivity.Current);
end;

procedure TAtlasHangTests.ActivityTimesOutermostDuringStart;
var
  mTimes: TAtlasStartTimes;
  mClock: TFunc<Int64>;
  mTick: Int64;
  mOuter, mInner: IInterface;
  mParts: TArray<TAtlasStartPart>;
begin
  // Bis zur freien Nachrichtenschleife zählt jede äußerste Atlas-Aktion zu den Startanteilen.
  mTick := 0;
  mClock :=
    function: Int64
    begin
      Inc(mTick, 40);
      Result := mTick;
    end;
  mTimes := TAtlasStartTimes.Create(mClock);
  try
    TAtlasActivity.TimeInto(mTimes);
    try
      mOuter := TAtlasActivity.Scope('Bauen beim Öffnen');
      mInner := TAtlasActivity.Scope('Compilerprüfung');
      mInner := nil;
      mOuter := nil;
    finally
      TAtlasActivity.TimeInto(nil);
    end;
    mParts := mTimes.Slowest(10);
    Assert.AreEqual(1, Integer(Length(mParts)), 'die innere Aktion steckt in der äußeren');
    Assert.AreEqual('Aktion Bauen beim Öffnen', mParts[0].Name);
    Assert.AreEqual(Int64(40), mParts[0].Ms);
    // Nach TimeInto(nil) zählt nichts mehr.
    mOuter := TAtlasActivity.Scope('Symbolhinweis');
    mOuter := nil;
    Assert.AreEqual(Int64(40), mTimes.Total);
    Assert.AreEqual('', TAtlasActivity.Current);
  finally
    mTimes.Free;
  end;
end;

procedure TAtlasHangTests.HangTestRunsAsNamedActivity;
var
  mTimes: TAtlasStartTimes;
  mTick: Int64;
  mParts: TArray<TAtlasStartPart>;
begin
  mTick := 0;
  mTimes := TAtlasStartTimes.Create(
    function: Int64
    begin
      Inc(mTick, 40);
      Result := mTick;
    end);
  try
    TAtlasActivity.TimeInto(mTimes);
    try
      TAtlasActivity.HangTest(1);
    finally
      TAtlasActivity.TimeInto(nil);
    end;
    mParts := mTimes.Slowest(10);
    Assert.AreEqual(1, Integer(Length(mParts)));
    Assert.AreEqual('Aktion ' + TAtlasActivity.cHangTestName, mParts[0].Name);
    Assert.AreEqual('', TAtlasActivity.Current);
  finally
    mTimes.Free;
  end;
end;

procedure TAtlasHangTests.RunningNamesGuardFeature;
var
  mSeen: TArray<string>;
  mOther: TThread;
  mOtherName: string;
begin
  mSeen := nil;
  Assert.AreEqual('', TAtlasActivity.Running);
  TAtlasGuard.Run(TAtlasFeature.EditorToolbar,
    procedure
    var
      Scope: IInterface;
    begin
      mSeen := mSeen + [TAtlasActivity.Running];
      TAtlasGuard.Run(TAtlasFeature.Breadcrumbs,
        procedure
        begin
          mSeen := mSeen + [TAtlasActivity.Running];
        end);
      mSeen := mSeen + [TAtlasActivity.Running];
      TAtlasGuard.RunIde(
        procedure
        begin
          mSeen := mSeen + [TAtlasActivity.Running];
        end);
      Scope := TAtlasActivity.Scope('Tastenkarte');
      mSeen := mSeen + [TAtlasActivity.Running];
      Scope := nil;
      raise EAbort.Create('Test');
    end);
  Assert.AreEqual(TAtlasGuard.FeatureName(TAtlasFeature.EditorToolbar) + '|' +
    TAtlasGuard.FeatureName(TAtlasFeature.Breadcrumbs) + '|' + TAtlasGuard.FeatureName(TAtlasFeature.EditorToolbar) +
    '||Tastenkarte', string.Join('|', mSeen));
  Assert.AreEqual('', TAtlasActivity.Running, 'nach der Exception leer');
  // Aufrufe aus anderen Threads legen nichts auf.
  mOtherName := 'unberührt';
  mOther := TThread.CreateAnonymousThread(
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          mOtherName := TAtlasGuard.CurrentFeatureName;
        end);
    end);
  mOther.FreeOnTerminate := False;
  try
    mOther.Start;
    mOther.WaitFor;
  finally
    mOther.Free;
  end;
  Assert.AreEqual('', mOtherName);
  mSeen := nil;
  mOtherName := '';
end;

procedure TAtlasHangTests.StackScanMapsAddressesToModules;
var
  mModules: TArray<TAtlasModuleRange>;
  mFrames: TArray<string>;
begin
  SetLength(mModules, 2);
  mModules[0].Name := 'bds.exe';
  mModules[0].Base := $400000;
  mModules[0].Size := $10000;
  mModules[1].Name := 'Atlas.IDE.Expert.bpl';
  mModules[1].Base := $50000000;
  mModules[1].Size := $100000;
  // Daten ohne Modul fallen weg, gleiche Rahmen direkt hintereinander nur einmal.
  mFrames := TAtlasStackScan.Frames([$401234, $12, $50000100, $50000100, $400010], mModules);
  Assert.AreEqual('bds.exe+1234|Atlas.IDE.Expert.bpl+100|bds.exe+10', string.Join('|', mFrames));
  Assert.AreEqual(1, Integer(Length(TAtlasStackScan.Frames([$401234, $401235, $401236], mModules, 1))));
end;

procedure TAtlasHangTests.StackScanSkipsDataOfModules;
var
  mModules: TArray<TAtlasModuleRange>;
  mAddresses: TArray<UInt64>;
  mHang: TAtlasHang;
begin
  SetLength(mModules, 2);
  mModules[0] := Default(TAtlasModuleRange);
  mModules[0].Name := 'dcc64370.dll';
  mModules[0].Base := $400000;
  mModules[0].Size := $100000;
  mModules[0].CodeStart := $1000;
  mModules[0].CodeSize := $80000;
  mModules[1] := Default(TAtlasModuleRange);
  mModules[1].Name := 'Atlas.IDE.Base370.bpl';
  mModules[1].Base := $50000000;
  mModules[1].Size := $2000000;
  mModules[1].CodeStart := $1000;
  mModules[1].CodeSize := $1000000;
  // Compile der IDE; darunter ein Zeiger in die Daten von Base und das Modul-Handle des Compilers.
  mAddresses := TArray<UInt64>.Create($401234, $480010, $51D46F3A, $400000);
  mHang := MakeHang(17633, '');
  mHang.Frames := TAtlasStackScan.Frames(mAddresses, mModules);
  mHang.AtlasFrame := TAtlasStackScan.FirstIn(mAddresses, mModules, 'Atlas');
  Assert.AreEqual('dcc64370.dll+1234|dcc64370.dll+80010', string.Join('|', mHang.Frames));
  Assert.AreEqual('', mHang.AtlasFrame);
  Assert.IsFalse(TAtlasHangMonitor.InvolvesAtlas(mHang));
  // Im Code von Base zählt die Adresse weiter.
  Assert.AreEqual('Atlas.IDE.Base370.bpl+7EC5E0',
    TAtlasStackScan.FirstIn(TArray<UInt64>.Create($507EC5E0), mModules, 'Atlas'));
  // Ohne bekannten Codebereich (CodeSize 0) zählt das ganze Abbild wie bisher.
  Assert.IsTrue(mModules[0].HoldsCode($401234));
  mModules[0].CodeSize := 0;
  Assert.IsTrue(mModules[0].HoldsCode($4F0000));
  mAddresses := nil;
  mModules := nil;
  mHang := Default(TAtlasHang);
end;

procedure TAtlasHangTests.AtlasFrameBelowShownFramesCounts;
var
  mModules: TArray<TAtlasModuleRange>;
  mAddresses: TArray<UInt64>;
  mIndex: Integer;
  mMonitor: TAtlasHangMonitor;
  mHang: TAtlasHang;
  mText: string;
begin
  SetLength(mModules, 2);
  mModules[0].Name := 'coreide370.bpl';
  mModules[0].Base := $400000;
  mModules[0].Size := $100000;
  mModules[1].Name := 'Atlas.IDE.Welcome370.bpl';
  mModules[1].Base := $50000000;
  mModules[1].Size := $100000;
  // 60 Rahmen der IDE (Projekt laden), darunter der Klick der Willkommensseite.
  mAddresses := nil;
  for mIndex := 1 to 60 do
  begin
    mAddresses := mAddresses + [UInt64($400000 + mIndex * 16)];
  end;
  mAddresses := mAddresses + [UInt64($50000200), UInt64($50000300)];
  mHang := MakeHang(13900, '');
  mHang.Frames := TAtlasStackScan.Frames(mAddresses, mModules);
  mHang.AtlasFrame := TAtlasStackScan.FirstIn(mAddresses, mModules, 'Atlas');
  Assert.AreEqual(24, Integer(Length(mHang.Frames)));
  Assert.AreEqual('Atlas.IDE.Welcome370.bpl+200', mHang.AtlasFrame);
  Assert.IsTrue(TAtlasHangMonitor.InvolvesAtlas(mHang));
  mMonitor := TAtlasHangMonitor.Create(500);
  try
    mText := mMonitor.Finish(mHang);
    Assert.Contains(mText, 'Atlas im Aufrufstapel');
    Assert.Contains(mText, '… Atlas.IDE.Welcome370.bpl+200');
  finally
    mMonitor.Free;
  end;
  // Ohne Atlas-Modul im Abzug: leer.
  Assert.AreEqual('', TAtlasStackScan.FirstIn([UInt64($400010)], mModules, 'Atlas'));
  Assert.AreEqual('', TAtlasStackScan.FirstIn(mAddresses, [mModules[0]], 'Atlas'));
end;

procedure TAtlasHangTests.AtlasCallersFollowTheAtlasFrame;
var
  mModules: TArray<TAtlasModuleRange>;
  mAddresses: TArray<UInt64>;
  mIndex: Integer;
  mMonitor: TAtlasHangMonitor;
  mHang: TAtlasHang;
  mFound: TArray<string>;
  mText: string;
begin
  SetLength(mModules, 2);
  mModules[0].Name := 'rtl370.bpl';
  mModules[0].Base := $400000;
  mModules[0].Size := $100000;
  mModules[1].Name := 'Atlas.IDE.Base370.bpl';
  mModules[1].Base := $50000000;
  mModules[1].Size := $100000;
  // 30 Rahmen der RTL (JSON lesen), darunter Parse und seine Aufrufer; Parse steht zweimal hintereinander.
  mAddresses := nil;
  for mIndex := 1 to 30 do
  begin
    mAddresses := mAddresses + [UInt64($400000 + mIndex * 16)];
  end;
  mAddresses := mAddresses + [UInt64($50000200), UInt64($50000200), UInt64($400010), UInt64($50000300),
    UInt64($50000400), UInt64($50000500), UInt64($50000600)];
  mFound := TAtlasStackScan.AllIn(mAddresses, mModules, 'Atlas', nil, 4);
  Assert.AreEqual('Atlas.IDE.Base370.bpl+200|Atlas.IDE.Base370.bpl+300|Atlas.IDE.Base370.bpl+400|' +
    'Atlas.IDE.Base370.bpl+500', string.Join('|', mFound));
  mHang := MakeHang(512, '');
  mHang.Frames := TAtlasStackScan.Frames(mAddresses, mModules);
  mHang.AtlasFrame := mFound[0];
  mHang.AtlasCallers := Copy(mFound, 1, Length(mFound) - 1);
  mMonitor := TAtlasHangMonitor.Create(500);
  try
    mText := mMonitor.Finish(mHang);
    Assert.Contains(mText, '… Atlas.IDE.Base370.bpl+200');
    Assert.Contains(mText, 'Atlas.IDE.Base370.bpl+500');
  finally
    mMonitor.Free;
  end;
  // Im Diagnosebericht stehen die Aufrufer unter dem tiefen Rahmen.
  Assert.AreEqual(4, Integer(Length(TAtlasHangMonitor.AtlasPart(mHang).Frames)));
  Assert.IsTrue(TAtlasHangMonitor.AtlasPart(mHang).Deeper);
  mHang := Default(TAtlasHang);
end;

/// <summary>Code, der nur durchreicht (Hook der Nachrichtenschleifen), zählt nicht als Atlas im Abzug (#3504):
/// Seine Rücksprungadressen liegen nach Tausenden Aufrufen überall im Stapel, auch während die IDE allein arbeitet.
/// </summary>
procedure TAtlasHangTests.IgnoredCodeIsNoAtlasFrame;
var
  mModules: TArray<TAtlasModuleRange>;
  mHook: TArray<TAtlasCodeRange>;
begin
  SetLength(mModules, 2);
  mModules[0].Name := 'coreide370.bpl';
  mModules[0].Base := $400000;
  mModules[0].Size := $100000;
  mModules[1].Name := 'Atlas.IDE.Base370.bpl';
  mModules[1].Base := $50000000;
  mModules[1].Size := $100000;
  SetLength(mHook, 1);
  mHook[0].Start := $50000080;
  mHook[0].Size := $100;
  Assert.AreEqual('', TAtlasStackScan.FirstIn(TArray<UInt64>.Create($400010, $50000100), mModules, 'Atlas', mHook));
  Assert.AreEqual('Atlas.IDE.Base370.bpl+5000',
    TAtlasStackScan.FirstIn(TArray<UInt64>.Create($50000100, $400010, $50005000), mModules, 'Atlas', mHook));
  // Ränder: Start gehört dazu, Start + Size nicht mehr.
  Assert.AreEqual('', TAtlasStackScan.FirstIn(TArray<UInt64>.Create($50000080), mModules, 'Atlas', mHook));
  Assert.AreEqual('Atlas.IDE.Base370.bpl+180',
    TAtlasStackScan.FirstIn(TArray<UInt64>.Create($50000180), mModules, 'Atlas', mHook));
  // Ohne Ausnahmen wie bisher.
  Assert.AreEqual('Atlas.IDE.Base370.bpl+100',
    TAtlasStackScan.FirstIn(TArray<UInt64>.Create($50000100), mModules, 'Atlas'));
  mModules := nil;
  mHook := nil;
end;

procedure TAtlasHangTests.WindowKindHidesTitleAndUserClasses;
begin
  Assert.AreEqual(TAtlasHangWindow.cMain, TAtlasHangWindow.Kind('TAppBuilder', True));
  Assert.AreEqual(TAtlasHangWindow.cEditor, TAtlasHangWindow.Kind('TEditWindow', True));
  Assert.AreEqual(TAtlasHangWindow.cSystemDialog, TAtlasHangWindow.Kind('#32770', True));
  Assert.AreEqual('TAtlasSearchForm', TAtlasHangWindow.Kind('TAtlasSearchForm', True));
  // Formular im Designer: Die Klasse stammt aus dem Nutzerprojekt.
  Assert.AreEqual(TAtlasHangWindow.cOther, TAtlasHangWindow.Kind('TFormGross', True));
  Assert.AreEqual(TAtlasHangWindow.cForeign, TAtlasHangWindow.Kind('MozillaWindowClass', False));
  Assert.AreEqual(TAtlasHangWindow.cForeign, TAtlasHangWindow.Kind('TAppBuilder', False));
end;

procedure TAtlasHangTests.PublicNameHidesOtherModules;
const
  cIde = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
  cWindows = 'C:\Windows';
begin
  Assert.AreEqual('coreide370.bpl', TAtlasStackScan.PublicName(cIde + '\bin\coreide370.bpl', cIde, cWindows));
  Assert.AreEqual('user32.dll', TAtlasStackScan.PublicName('c:\windows\System32\user32.dll', cIde, cWindows));
  Assert.AreEqual('Atlas.IDE.Base370.bpl',
    TAtlasStackScan.PublicName('D:\Tools\Atlas\Win32\Atlas.IDE.Base370.bpl', cIde, cWindows));
  Assert.AreEqual(TAtlasStackScan.cOtherModule,
    TAtlasStackScan.PublicName('C:\Projekte\Wartung\Bpl\WartungKomponenten.bpl', cIde, cWindows));
  // Ordner, der nur so beginnt wie die IDE, gehört nicht dazu.
  Assert.AreEqual(TAtlasStackScan.cOtherModule,
    TAtlasStackScan.PublicName(cIde + 'x\Firma.bpl', cIde, cWindows));
  Assert.AreEqual(TAtlasStackScan.cOtherModule, TAtlasStackScan.PublicName('C:\Firma.bpl', '', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangTests);

end.