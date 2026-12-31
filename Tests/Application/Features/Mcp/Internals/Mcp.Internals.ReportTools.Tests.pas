unit Mcp.Internals.ReportTools.Tests;

// Tests für resolve_address und analyze_report (#74): Adressen lesen und über die Map auflösen, Prüfung
// Map gegen EXE in der Ausgabe, Absturzbericht mit betroffener Stelle im Projekt, Stapelzeilen ohne
// Debug-Informationen über die Map, Leckbericht mit und ohne Aufrufstapel, fremder Text; Diagnosepaket und Protokoll
// mit Hängern (#3636).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpReportToolsTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParsesAddresses;
    [Test]
    procedure RejectsBadAddresses;
    [Test]
    procedure ResolvesAbsoluteAndOffset;
    [Test]
    procedure NamesOtherModule;
    [Test]
    procedure ReportsMapMismatch;
    [Test]
    procedure ResolveWithoutMapFails;
    [Test]
    procedure ResolvesMessageWithSegmentAndCheck;
    [Test]
    procedure RejectsMessageWithoutAddress;
    [Test]
    procedure AnalyzesMadExceptWithProjectSite;
    [Test]
    procedure AnalyzesFramesWithoutDebugInfoViaMap;
    [Test]
    procedure AnalyzesExceptionTextViaMap;
    [Test]
    procedure AnalyzesFastMMLeaks;
    [Test]
    procedure AnalyzesRtlLeakDialog;
    [Test]
    procedure OtherTextFails;
    [Test]
    procedure AnalyzesDiagnosticPackage;
    [Test]
    procedure AnalyzesDiagnosticPackageInEnglish;
    [Test]
    procedure PackageWithStabilityBookNamesVersions;
    [Test]
    procedure PackageWithMainThreadTimesNamesModules;
    [Test]
    procedure AnalyzesHangLogText;
    [Test]
    procedure VersionArgumentOverridesPackage;
    [Test]
    procedure BrokenKnownFileStillAnalyzes;
    [Test]
    procedure ResolvesHangFramesViaMap;
    [Test]
    procedure UnreadablePackageFails;
    /// <summary>issueDraft (#2643): Titel und Markdown mit den Rahmen aus Units des Projekts.</summary>
    [Test]
    procedure IssueDraftNamesProjectFrames;
    [Test]
    procedure IssueDraftResolvesFramesViaMap;
    [Test]
    procedure IssueDraftForLeak;
    [Test]
    procedure IssueDraftForOtherTextIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.MapFile,
  Atlas.Text.MapFile.PeImage,
  Mcp.Contract.Errors,
  Mcp.Internals.ReportTools,
  Atlas.Tests.HangSamples,
  Atlas.Common.Diagnostics.RuntimeReport,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Diagnostics.RuntimeReport.TestSupport,
  Atlas.Text.IssueDraft;

const
  cNl = #13#10;

  cMap =
    ' Start         Length     Name                   Class' + cNl +
    ' 0001:00401000 0000A000H .text                   CODE' + cNl + cNl +
    '  Address             Publics by Value' + cNl + cNl +
    ' 0001:00000000       System.TObject.Create' + cNl +
    ' 0001:00000100       Kunden.Liste.TKundenListe.Lade' + cNl +
    ' 0001:00000200       Main.TMainForm.FormCreate' + cNl + cNl +
    'Line numbers for Kunden.Liste(Kunden.Liste.pas) segment .text' + cNl + cNl +
    '    40 0001:00000100    42 0001:00000110    44 0001:00000130' + cNl + cNl +
    'Line numbers for Main(Main.pas) segment .text' + cNl + cNl +
    '    17 0001:00000200' + cNl + cNl +
    'Program entry point at 0001:00000200' + cNl;

  cMadExcept =
    'madExcept version  : 5.1.3' + cNl +
    'exception class    : EAccessViolation' + cNl +
    'exception message  : Access violation at address 00401112 in module ''Kunden.exe''. Read of address 0.' + cNl +
    cNl +
    'main thread ($1a2c):' + cNl +
    '00401112 +012 Kunden.exe   System.SysUtils   900 +1 RaiseIt' + cNl +
    '00401112 +012 Kunden.exe   Kunden.Liste       42 +3 TKundenListe.Lade' + cNl +
    '00401200 +000 Kunden.exe   Main               17 +0 TMainForm.FormCreate' + cNl +
    cNl +
    'thread $2b3c (TSyncWorker):' + cNl +
    '770a2f1c +00c ntdll.dll                          NtWaitForSingleObject' + cNl;

  cJclWithoutDebugInfo =
    'Exception EAccessViolation in module Kunden.exe' + cNl +
    '[00501112]{Kunden.exe}' + cNl +
    '[00501200]{Kunden.exe}' + cNl +
    '[76B0F989]{KERNEL32.DLL} BaseThreadInitThunk' + cNl;

  cSeparator = '--------------------------------2026/11/13 10:00:00--------------------------------';

  cFastMM =
    cSeparator + cNl +
    'A memory block has been leaked. The size is: 20' + cNl + cNl +
    'This block was allocated by thread 0x1A2C, and the stack trace (return addresses) at the time was:' + cNl +
    '4068F6 [System.pas][System][@GetMem$qqri][4843]' + cNl +
    '40A3C3 [System.pas][System][TObject.NewInstance][17926]' + cNl +
    '4C2B10 [Kunden.Liste.pas][Kunden.Liste][TKundenListe.Lade][42]' + cNl + cNl +
    'The block is currently used for an object of class: TStringList' + cNl + cNl +
    cSeparator + cNl +
    'This application has leaked memory. The small block leaks are (excluding expected leaks registered by ' +
    'pointer):' + cNl + cNl +
    '13 - 20 bytes: TStringList x 1' + cNl;

  cRtlDialog =
    'An unexpected memory leak has occurred. The unexpected small block leaks are:' + cNl + cNl +
    '1 - 12 bytes: TKunde x 3, UnicodeString x 5' + cNl + cNl +
    'The sizes of unexpected leaked medium and large blocks are: 40100' + cNl;

function Symbols(AMap: TMapFile; AMatch: TMapImageMatch): TReportSymbols;
begin
  Result := Default(TReportSymbols);
  Result.Map := AMap;
  Result.MapName := 'Kunden.map';
  Result.Module := 'Kunden.exe';
  Result.Match := AMatch;
end;

{ TMcpReportToolsTests }

procedure TMcpReportToolsTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMcpReportToolsTests.TearDown;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMcpReportToolsTests.ParsesAddresses;
var
  mAddresses: TArray<TMcpAddress>;
begin
  mAddresses := TMcpReportTools.ParseAddresses('00401112, $401200;Kunden.exe+$1110' + cNl + '0x401000');
  Assert.AreEqual(4, Integer(Length(mAddresses)));
  Assert.AreEqual<UInt64>($401112, mAddresses[0].Value);
  Assert.IsFalse(mAddresses[0].IsOffset);
  Assert.AreEqual<UInt64>($401200, mAddresses[1].Value);
  Assert.IsTrue(mAddresses[2].IsOffset);
  Assert.AreEqual('Kunden.exe', mAddresses[2].Module);
  Assert.AreEqual<UInt64>($1110, mAddresses[2].Value);
  Assert.AreEqual<UInt64>($401000, mAddresses[3].Value);
end;

procedure TMcpReportToolsTests.RejectsBadAddresses;
begin
  Assert.WillRaise(
    procedure
    begin
      TMcpReportTools.ParseAddresses('00401112 Zeile');
    end, EMcpToolError);
  Assert.WillRaise(
    procedure
    begin
      TMcpReportTools.ParseAddresses(' , ');
    end, EMcpToolError);
end;

procedure TMcpReportToolsTests.ResolvesAbsoluteAndOffset;
var
  mMap: TMapFile;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    mText := TMcpReportTools.ResolveAddresses(TMcpReportTools.ParseAddresses('00401112 Kunden.exe+$1200 00409000'),
      Symbols(mMap, TMapImageMatch.Matches), ProjectFile);
    Assert.IsTrue(mText.Contains('Map: Kunden.map (passt zur EXE)'), mText);
    Assert.IsTrue(mText.Contains('00401112'), mText);
    Assert.IsTrue(mText.Contains('Kunden.Liste.TKundenListe.Lade, Zeile 42 (C:\Projekt\Kunden.Liste.pas)'), mText);
    Assert.IsTrue(mText.Contains('Kunden.exe+$1200'), mText);
    Assert.IsTrue(mText.Contains('Main.TMainForm.FormCreate, Zeile 17 (C:\Projekt\Main.pas)'), mText);
    Assert.IsTrue(mText.Contains('00409000'), mText);
    Assert.IsTrue(mText.Contains('Main.TMainForm.FormCreate'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.NamesOtherModule;
var
  mMap: TMapFile;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    mText := TMcpReportTools.ResolveAddresses(TMcpReportTools.ParseAddresses('ntdll.dll+$12F1C 7FFE0000'),
      Symbols(mMap, TMapImageMatch.Unknown), nil);
    Assert.IsTrue(mText.Contains('ohne EXE nicht geprüft'), mText);
    Assert.IsTrue(mText.Contains('ntdll.dll+$12F1C'), mText);
    Assert.IsTrue(mText.Contains('anderes Modul (ntdll.dll), Map gehört zu Kunden.exe'), mText);
    Assert.IsTrue(mText.Contains('7FFE0000'), mText);
    Assert.IsTrue(mText.Contains('nicht in der Map'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.ReportsMapMismatch;
var
  mMap: TMapFile;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  mMap := TMapFile.Create(cMap);
  try
    Assert.IsTrue(TMcpReportTools.MapStatus(Symbols(mMap, TMapImageMatch.EntryPointDiffers))
      .Contains('DOES NOT BELONG TO THE EXE: different entry point'));
    Assert.IsTrue(TMcpReportTools.MapStatus(Symbols(mMap, TMapImageMatch.CodeSizeDiffers))
      .Contains('different code size'));
    Assert.AreEqual('', TMcpReportTools.MapStatus(Default(TReportSymbols)));
  finally
    mMap.Free;
    end;
end;

procedure TMcpReportToolsTests.ResolveWithoutMapFails;
begin
  Assert.WillRaise(
    procedure
    begin
      TMcpReportTools.ResolveAddresses(TMcpReportTools.ParseAddresses('00401112'), Default(TReportSymbols), nil);
    end, EMcpToolError);
end;

procedure TMcpReportToolsTests.ResolvesMessageWithSegmentAndCheck;
var
  mMap: TMapFile;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    mText := TMcpReportTools.ResolveMessage('Exception ERangeError in Modul Kunden.exe bei 00001115.',
      Symbols(mMap, TMapImageMatch.Matches));
    Assert.IsTrue(mText.Contains('Map: Kunden.map (passt zur EXE)'), mText);
    Assert.IsTrue(mText.Contains('Segment 0001, Offset 00000115'), mText);
    Assert.IsTrue(mText.Contains('Kunden.Liste.pas:42'), mText);
    Assert.IsTrue(mText.Contains('Bereichsprüfung (R+)'), mText);
    mText := TMcpReportTools.ResolveMessage('Exception ERangeError in Modul Andere.bpl bei 00001115.',
      Symbols(mMap, TMapImageMatch.Matches));
    Assert.IsTrue(mText.Contains('anderes Modul (Andere.bpl)'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.RejectsMessageWithoutAddress;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(cMap);
  try
    Assert.WillRaise(
      procedure
      begin
        TMcpReportTools.ResolveMessage('Irgendein Text', Symbols(mMap, TMapImageMatch.Matches));
      end, EMcpToolError);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.AnalyzesMadExceptWithProjectSite;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeReport(cMadExcept, Default(TReportSymbols), ProjectFile);
  Assert.IsTrue(mText.Contains('Absturzbericht (madExcept): EAccessViolation'), mText);
  Assert.IsTrue(mText.Contains('Absturzadresse: 00401112 (Kunden.exe)'), mText);
  Assert.IsTrue(mText.Contains('System.SysUtils.RaiseIt, Zeile 900'), mText);
  // Erste Zeile mit Datei im Projekt, nicht die RTL-Zeile davor.
  Assert.IsTrue(mText.Contains(
    'Betroffene Stelle: Kunden.Liste.TKundenListe.Lade, Zeile 42 (C:\Projekt\Kunden.Liste.pas)'), mText);
  Assert.IsTrue(mText.Contains('Keine Map-Datei'), mText);
  Assert.IsTrue(mText.Contains('Aufrufstapel (main thread ($1a2c)):'), mText);
  Assert.IsTrue(mText.Contains(
    '  3. 00401200 Kunden.exe Main.TMainForm.FormCreate, Zeile 17 (C:\Projekt\Main.pas)'), mText);
  Assert.IsTrue(mText.Contains('Weitere Threads: thread $2b3c (TSyncWorker)'), mText);
end;

procedure TMcpReportToolsTests.AnalyzesFramesWithoutDebugInfoViaMap;
var
  mMap: TMapFile;
  mSymbols: TReportSymbols;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    // Programm war bei $500000 statt $400000 geladen (base).
    mSymbols := Symbols(mMap, TMapImageMatch.Matches);
    mSymbols.Base := $500000;
    mText := TMcpReportTools.AnalyzeReport(cJclWithoutDebugInfo, mSymbols, ProjectFile);
    Assert.IsTrue(mText.Contains('Absturzbericht (JclDebug)'), mText);
    Assert.IsTrue(mText.Contains(
      'Betroffene Stelle: Kunden.Liste.TKundenListe.Lade, Zeile 42 (C:\Projekt\Kunden.Liste.pas)'), mText);
    Assert.IsTrue(mText.Contains('  2. 00501200 Kunden.exe Main.TMainForm.FormCreate, Zeile 17'), mText);
    Assert.IsTrue(mText.Contains('  3. 76B0F989 KERNEL32.DLL BaseThreadInitThunk'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.AnalyzesExceptionTextViaMap;
var
  mMap: TMapFile;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    mText := TMcpReportTools.AnalyzeReport(
      'Zugriffsverletzung bei Adresse 00401130 in Modul ''Kunden.exe''. Lesen von Adresse 00000000.',
      Symbols(mMap, TMapImageMatch.Matches), ProjectFile);
    Assert.IsTrue(mText.Contains('Absturzbericht (Exception)'), mText);
    Assert.IsTrue(mText.Contains('Absturzadresse: 00401130 (Kunden.exe)'), mText);
    Assert.IsTrue(mText.Contains('Kunden.Liste.TKundenListe.Lade, Zeile 44'), mText);
    Assert.IsTrue(mText.Contains('Betroffene Stelle: Kunden.Liste.TKundenListe.Lade, Zeile 44'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.AnalyzesFastMMLeaks;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeReport(cFastMM, Default(TReportSymbols), ProjectFile);
  Assert.IsTrue(mText.Contains('Leckbericht: 1 Lecks (1 Arten)'), mText);
  Assert.IsTrue(mText.Contains('1. TStringList × 1 (20 Bytes)'), mText);
  Assert.IsTrue(mText.Contains(
    'erzeugt in Kunden.Liste.TKundenListe.Lade, Zeile 42 (C:\Projekt\Kunden.Liste.pas)'), mText);
end;

procedure TMcpReportToolsTests.AnalyzesRtlLeakDialog;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeReport(cRtlDialog, Default(TReportSymbols), nil);
  Assert.IsTrue(mText.Contains('Leckbericht: 9 Lecks (2 Arten)'), mText);
  Assert.IsTrue(mText.Contains('Ohne Aufrufstapel'), mText);
  Assert.IsTrue(mText.Contains('- UnicodeString × 5'), mText);
  Assert.IsTrue(mText.Contains('Mittlere und große Blöcke: 40100 Bytes'), mText);
end;

procedure TMcpReportToolsTests.OtherTextFails;
begin
  Assert.WillRaise(
    procedure
    begin
      TMcpReportTools.AnalyzeReport('unit Main; interface end.', Default(TReportSymbols), nil);
    end, EMcpToolError);
end;

function HangRequest(const AVersion: string = ''): THangRequest;
begin
  Result := Default(THangRequest);
  Result.KnownJson := THangSamples.KnownJson;
  Result.Version := AVersion;
end;

procedure TMcpReportToolsTests.AnalyzesDiagnosticPackage;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), HangRequest);
  Assert.IsTrue(mText.Contains('Auswertung des Diagnosepakets'), mText);
  Assert.IsTrue(mText.Contains('Atlas 2.4.0-rc.2'), mText);
  Assert.IsTrue(mText.Contains('behoben in Version 2.4.0'), mText);
  Assert.IsTrue(mText.Contains('nach dem Update'), mText);
  Assert.IsTrue(mText.Contains('[#3603](https://github.com/xKnockOut/Atlas-IDE-Expert/issues/3603)'), mText);
  Assert.IsTrue(mText.Contains('Nicht in Atlas lösbar'), mText);
  Assert.IsTrue(mText.Contains('Offenes Menü der IDE'), mText);
  Assert.IsTrue(mText.Contains('Vervollständigung filtern'), mText);
  Assert.IsTrue(mText.Contains('Suchen'), mText);
end;

procedure TMcpReportToolsTests.AnalyzesDiagnosticPackageInEnglish;
var
  mText: string;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), HangRequest);
  Assert.IsTrue(mText.Contains('Diagnostic package: hangs'), mText);
  Assert.IsTrue(mText.Contains('fixed in version 2.4.0'), mText);
  Assert.IsTrue(mText.Contains('Not solvable in Atlas'), mText);
  Assert.IsTrue(mText.Contains('Open IDE menu'), mText);
end;

procedure TMcpReportToolsTests.PackageWithStabilityBookNamesVersions;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Zip(['plugin/atlas.log', 'stability.jsonl'],
    [THangSamples.AtlasLog, '{"t":"2026-12-15T10:00:00Z","kind":"crash","atlas":"2.5.0-rc.3","delphi":"Delphi 12"}' +
    #10]), Default(TReportSymbols), HangRequest);
  Assert.IsTrue(mText.Contains('Stabilität je Version'), mText);
  Assert.IsTrue(mText.Contains('| 2.5.0-rc.3 · Delphi 12 | 1 | 1 |'), mText);
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), HangRequest);
  Assert.IsFalse(mText.Contains('Stabilität je Version'), mText);
end;

procedure TMcpReportToolsTests.PackageWithMainThreadTimesNamesModules;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Zip(['plugin/atlas.log', 'main-thread.json'],
    [THangSamples.AtlasLog, '{"windowSeconds":60,"modules":[{"module":"Atlas.IDE.Editor","windowUs":2000}]}']),
    Default(TReportSymbols), HangRequest);
  Assert.IsTrue(mText.Contains('Hauptthread je Modul'), mText);
  Assert.IsTrue(mText.Contains('| Atlas.IDE.Editor | 2.0 |'), mText);
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), HangRequest);
  Assert.IsFalse(mText.Contains('Hauptthread je Modul'), mText);
end;

procedure TMcpReportToolsTests.AnalyzesHangLogText;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeReport(THangSamples.AtlasLog, Default(TReportSymbols), nil, HangRequest);
  Assert.IsTrue(mText.Contains('5 Hänger'), mText);
  Assert.IsTrue(mText.Contains('behoben in Version 2.4.0'), mText);
  mText := TMcpReportTools.AnalyzeReport(THangSamples.DiagnosisReport, Default(TReportSymbols), nil, HangRequest);
  Assert.IsTrue(mText.Contains('2 Hänger'), mText);
end;

procedure TMcpReportToolsTests.VersionArgumentOverridesPackage;
var
  mText: string;
begin
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), HangRequest('2.4.1'));
  Assert.IsTrue(mText.Contains('Atlas 2.4.1'), mText);
  Assert.IsTrue(mText.Contains('trotzdem'), mText);
  Assert.IsFalse(mText.Contains('nach dem Update'), mText);
end;

procedure TMcpReportToolsTests.BrokenKnownFileStillAnalyzes;
var
  mRequest: THangRequest;
  mText: string;
begin
  mRequest := Default(THangRequest);
  mRequest.KnownJson := '{kaputt';
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), mRequest);
  Assert.IsTrue(mText.Contains('known-hangs.json ist nicht nutzbar'), mText);
  Assert.IsTrue(mText.Contains('Unit-Beziehungen'), mText);
  mRequest.KnownJson := '';
  mText := TMcpReportTools.AnalyzeHangPackage(THangSamples.Package, Default(TReportSymbols), mRequest);
  Assert.IsTrue(mText.Contains('ohne Urteile'), mText);
end;

procedure TMcpReportToolsTests.ResolvesHangFramesViaMap;
var
  mMap: TMapFile;
  mSymbols: TReportSymbols;
  mRequest: THangRequest;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    mSymbols := Symbols(mMap, TMapImageMatch.Matches);
    mSymbols.MapName := 'Atlas.IDE.Base370.map';
    mSymbols.Module := 'Atlas.IDE.Base370.bpl';
    mRequest := Default(THangRequest);
    mRequest.KnownJson := '{"format":1,"hangs":[{"id":"lade","routines":["TKundenListe.Lade"],"issue":4000,' +
      '"title":"Laden","titleEn":"Load","explanation":"E","explanationEn":"E"}]}';
    mText := TMcpReportTools.AnalyzeReport(
      '2026-12-07 08:15:40.100 Hänger 700 ms um 08:15:40; Atlas: Laden, 700 ms' + #10 +
      '    Atlas.IDE.Base370.bpl+1110' + #10 + '    Atlas.IDE.Base370.bpl+1200' + #10, mSymbols, nil, mRequest);
    Assert.IsTrue(mText.Contains('bekannt'), mText);
    Assert.IsTrue(mText.Contains('#4000'), mText);
    Assert.IsTrue(mText.Contains('Kunden.Liste.TKundenListe.Lade'), mText);
    Assert.IsTrue(mText.Contains('Map: Atlas.IDE.Base370.map'), mText);
    // Ohne Map bleiben es Offsets, und der Eintrag mit Routinen greift nicht.
    mText := TMcpReportTools.AnalyzeReport(
      '2026-12-07 08:15:40.100 Hänger 700 ms um 08:15:40; Atlas: Laden, 700 ms' + #10 +
      '    Atlas.IDE.Base370.bpl+1110' + #10, Default(TReportSymbols), nil, mRequest);
    Assert.IsTrue(mText.Contains('neu'), mText);
    Assert.IsTrue(mText.Contains('ohne Symbole'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.UnreadablePackageFails;
var
  mBytes: TBytes;
begin
  mBytes := THangSamples.Package;
  SetLength(mBytes, Length(mBytes) div 2);
  Assert.WillRaise(
    procedure
    begin
      TMcpReportTools.AnalyzeHangPackage(mBytes, Default(TReportSymbols), Default(THangRequest));
    end, EMcpToolError);
end;

function DraftBase: TIssueDraftInput;
begin
  Result := Default(TIssueDraftInput);
  Result.AtlasVersion := '2.6.0';
end;

procedure TMcpReportToolsTests.IssueDraftNamesProjectFrames;
var
  mText: string;
begin
  mText := TMcpReportTools.IssueDraftSection(cMadExcept, Default(TReportSymbols), ProjectFile, DraftBase);
  Assert.IsTrue(mText.StartsWith('### issueDraft' + sLineBreak), mText);
  Assert.IsTrue(mText.Contains('title: EAccessViolation in TKundenListe.Lade: Access violation at address'), mText);
  Assert.IsTrue(mText.Contains('- `Kunden.Liste.pas:42` TKundenListe.Lade'), mText);
  Assert.IsTrue(mText.Contains('- `Main.pas:17` TMainForm.FormCreate'), mText);
  Assert.IsFalse(mText.Contains('- `System.SysUtils.pas'), mText);
  Assert.IsTrue(mText.Contains('Atlas 2.6.0'), mText);
end;

procedure TMcpReportToolsTests.IssueDraftResolvesFramesViaMap;
var
  mMap: TMapFile;
  mSymbols: TReportSymbols;
  mText: string;
begin
  mMap := TMapFile.Create(cMap);
  try
    mSymbols := Symbols(mMap, TMapImageMatch.Matches);
    mSymbols.Base := $500000;
    mText := TMcpReportTools.IssueDraftSection(cJclWithoutDebugInfo, mSymbols, ProjectFile, DraftBase);
    // JclDebug nennt die Klasse nur in der Meldung; der Titel beginnt dann mit der Routine.
    Assert.IsTrue(mText.Contains('title: TKundenListe.Lade: Exception EAccessViolation'), mText);
    Assert.IsTrue(mText.Contains('- `Kunden.Liste.pas:42` TKundenListe.Lade'), mText);
  finally
    mMap.Free;
  end;
end;

procedure TMcpReportToolsTests.IssueDraftForLeak;
var
  mText: string;
begin
  mText := TMcpReportTools.IssueDraftSection(cFastMM, Default(TReportSymbols), ProjectFile, DraftBase);
  Assert.IsTrue(mText.Contains('title: Speicherleck: TStringList (1' + #$00D7 + ') in TKundenListe.Lade'), mText);
  mText := TMcpReportTools.IssueDraftSection(cRtlDialog, Default(TReportSymbols), nil, DraftBase);
  Assert.IsTrue(mText.Contains('title: Speicherleck: UnicodeString (5' + #$00D7 + ')'), mText);
end;

procedure TMcpReportToolsTests.IssueDraftForOtherTextIsEmpty;
begin
  Assert.AreEqual('', TMcpReportTools.IssueDraftSection(THangSamples.AtlasLog, Default(TReportSymbols), nil,
    DraftBase));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpReportToolsTests);

end.
