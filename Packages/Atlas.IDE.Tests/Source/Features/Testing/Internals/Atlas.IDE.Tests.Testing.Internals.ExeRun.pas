/// <summary>Die Test-EXE eines Testprojekts ausführen und einsammeln, was sie hinterlässt; läuft im Thread des
/// Laufs.</summary>
/// <remarks>
/// Die Test-EXE eines Testprojekts ausführen und einsammeln, was sie hinterlässt (#69), aus
/// Atlas.IDE.Tests.Testing.Internals.Runner gelöst; läuft im Thread des Laufs:
/// - Mit --exitbehavior:Continue --xmlfile:&lt;temp&gt; [--run:…] über den Prozessläufer der Versionsverwaltung
/// (Zeitlimit des
///   Laufs, Abbruch beim Entladen); passen die Namen nicht in --run (zu lang, ein Komma im Namen, #2400), stehen sie in
///   einer Datei neben dem Bericht (--runlist, ein Name je Zeile). Danach liest der Lauf den Bericht, die letzten
///   Zeilen der Ausgabe und den Leckbericht am Programmende (FastMM, Datei neben der EXE, bzw. die Ausgabe) und löscht
///   die Temp-Dateien.
/// - Protokoll je Test (tests.log, #2168): Die leere Seitendatei neben dem Bericht legt der Lauf vor dem Start an
///   (Atlas.IDE.Tests.Testing.Internals.Log); ist der Atlas-Logger im Testprojekt eingetragen, schreibt er hinein.
/// - Zeitgrenze je Test (tests.testTimeoutSec, #2397): Während die EXE läuft, fragt eine Wache die Seitendatei im Takt
///   ab (Atlas.IDE.Tests.Testing.Internals.Hang). Ist derselbe Test länger offen als die Grenze, beendet der Lauf die
/// EXE; der
///   Hänger steht in der Ausgabe.
/// - Abbruch von außen (ACancel, z. B. „Rest abbrechen“ bei „Zuletzt rote zuerst“, #2401): Der Lauf beendet die EXE,
///   sobald ACancel True liefert; Hung bleibt False.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExeRun;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Hang;

type
  /// <summary>Neuer Prozessläufer; ACancelled bricht ab.</summary>
  TAtlasTestsRunnerFactory = Atlas.IDE.Tests.Testing.Contract.Host.TAtlasTestsRunnerFactory;
  /// <summary>Was die Test-EXE hinterlässt: Bericht, letzte Zeilen der Ausgabe, Leckbericht am Programmende ('' ohne)
  /// und für das Protokoll je Test (#2168) die ganze Ausgabe und die Seitendatei des Atlas-Loggers. Hung: Ein Test
  /// überschritt die Zeitgrenze je Test, Atlas beendete die EXE (#2397); HungTest nennt ihn.</summary>
  TAtlasTestsExeOutput = record
    Xml: string;
    Lines: TArray<string>;
    LeakText: string;
    Output: string;
    LogFile: string;
    Hung: Boolean;
    HungTest: TAtlasTestHung;
  end;

  TAtlasTestExeRun = class
  public
    /// <summary>Test-EXE von ATarget mit Bericht in einer Temp-Datei ausführen (im Thread des Laufs). Mit ALog (#2168)
    /// liegt die Seitendatei des Atlas-Loggers bereit; mit ALimitMs &gt; 0 beendet der Lauf die EXE, sobald ein Test
    /// so lange offen ist (#2397, AExe.Hung). Liefert ACancel (nil = nie) True, endet die EXE (#2401).</summary>
    class function Run(const AFactory: TAtlasTestsRunnerFactory; const ATarget: TAtlasTestTarget; ALog: Boolean;
      ALimitMs: Int64; const ACancel: TFunc<Boolean>; out AExe: TAtlasTestsExeOutput): TAtlasVcsRunResult; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Files.TextFile,
  Atlas.Text.Lines,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.Files,
  Atlas.IDE.Tests.Testing.Internals.Leaks,
  Atlas.IDE.Tests.Testing.Internals.Log;

const
  /// <summary>So viele letzte Zeilen der Ausgabe zeigt die Meldung „kein Bericht“.</summary>
  cOutputLines = 5;

/// <summary>Zeitpunkt der letzten Änderung von AFileName; 0 ohne Datei.</summary>
function WrittenAt(const AFileName: string): TDateTime;
begin
  Result := 0;
  if (AFileName <> '') and FileExists(AFileName) then
  begin
    Result := TFile.GetLastWriteTimeUtc(AFileName);
  end;
end;

/// <summary>Leckbericht am Programmende (#1774): die Datei von FastMM, wenn der Lauf sie seit ABefore geschrieben
/// hat, sonst die Ausgabe AOutput des Programms.</summary>
function ShutdownLeakText(const ALogFile: string; ABefore: TDateTime; const AOutput: string): string;
begin
  Result := AOutput;
  if WrittenAt(ALogFile) > ABefore then
  begin
    Result := TFile.ReadAllText(ALogFile, TEncoding.ANSI);
  end;
end;

/// <summary>Argumente der Test-EXE für den Bericht AResultFile und die Namen ATests: Passen die Namen nicht in --run,
/// schreibt die Routine sie in die Datei AListFile neben dem Bericht (--runlist); sonst bleibt AListFile leer. Löst
/// eine Ausnahme aus, wenn die Datei nicht zu schreiben ist (ein Lauf mit allen Tests wäre das falsche Ergebnis).
/// </summary>
function RunArguments(const AResultFile: string; const ATests: TArray<string>;
  out AListFile: string): TArray<string>;
begin
  AListFile := '';
  if not TDUnitXCommandLine.NeedsRunList(ATests) then
  begin
    Result := TDUnitXCommandLine.Arguments(AResultFile, ATests);
    Exit;
  end;
  AListFile := ChangeFileExt(AResultFile, '.run.txt');
  // UTF-8 ohne Präambel: Der erste Name soll nicht mit einem BOM beginnen.
  TFile.WriteAllBytes(AListFile, TEncoding.UTF8.GetBytes(TDUnitXCommandLine.RunListText(ATests)));
  Result := TDUnitXCommandLine.ArgumentsWithList(AResultFile, AListFile, ATests);
end;

/// <summary>Leere Seitendatei des Protokolls je Test anlegen (#2168); '' wenn das nicht geht.</summary>
function PrepareSideFile(const AResultFile: string): string;
begin
  Result := TAtlasTestLog.SideFileOf(AResultFile);
  try
    TFile.WriteAllText(Result, '');
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
end;

/// <summary>Bericht AResultFile, Seitendatei ASideFile ('' = ohne Protokoll je Test) und Ausgabe des Laufs ARun
/// lesen; ALeakFile und ALeakBefore für den Leckbericht am Programmende.</summary>
function ReadExeOutput(const ARun: TAtlasVcsRunResult; const AResultFile, ASideFile, ALeakFile: string;
  ALeakBefore: TDateTime): TAtlasTestsExeOutput;
var
  mText: string;
begin
  Result := Default(TAtlasTestsExeOutput);
  if FileExists(AResultFile) then
  begin
    Result.Xml := TFile.ReadAllText(AResultFile, TEncoding.UTF8);
  end;
  mText := TrimRight(TEncoding.ANSI.GetString(ARun.Output));
  if ASideFile <> '' then
  begin
    Result.Output := mText;
    if FileExists(ASideFile) then
    begin
      Result.LogFile := TFile.ReadAllText(ASideFile, TEncoding.UTF8);
    end;
  end;
  Result.LeakText := ShutdownLeakText(ALeakFile, ALeakBefore, mText);
  Result.Lines := TAtlasTestRun.LastLines(TTextLines.SplitLines(mText), cOutputLines);
end;

type
  /// <summary>Wache über die Seitendatei des Atlas-Loggers (#2397): liest sie höchstens alle cPollMs, während die EXE
  /// läuft, und meldet, wenn ein Test länger offen ist als die Grenze (TAtlasTestWatch). Lebt im Thread des Laufs.
  /// </summary>
  TSideWatch = class
  private const
    /// <summary>Der Prozessläufer fragt alle 10 ms; die Datei zu lesen genügt fünfmal je Sekunde.</summary>
    cPollMs = 200;
  private
    FWatch: TAtlasTestWatch;
    FSideFile: string;
    FStartedAt: UInt64;
    FLastPoll: UInt64;
    FFound: Boolean;
    FHung: TAtlasTestHung;
  public
    constructor Create(ALimitMs: Int64; const ASideFile: string);
    destructor Destroy; override;
    /// <summary>Liest die Seitendatei, wenn es Zeit ist; True, sobald ein Test die Grenze erreicht hat (und danach).
    /// </summary>
    function Poll: Boolean;
    property Found: Boolean read FFound;
    property Hung: TAtlasTestHung read FHung;
  end;

constructor TSideWatch.Create(ALimitMs: Int64; const ASideFile: string);
begin
  inherited Create;
  FWatch := TAtlasTestWatch.Create(ALimitMs);
  FSideFile := ASideFile;
  FStartedAt := TAtlasTicks.Now;
  FLastPoll := FStartedAt;
end;

destructor TSideWatch.Destroy;
begin
  FWatch.Free;
  inherited Destroy;
end;

function TSideWatch.Poll: Boolean;
var
  mBytes: TBytes;
begin
  Result := FFound;
  if Result or (TAtlasTicks.Since(FLastPoll) < cPollMs) then
  begin
    Exit;
  end;
  FLastPoll := TAtlasTicks.Now;
  // Die EXE schreibt gerade: ohne Ausnahme lesen; eine gesperrte oder fehlende Datei zählt später wieder.
  if TAtlasTextFile.TryReadAllBytes(FSideFile, mBytes) and
    FWatch.Update(TAtlasTestHangs.SideText(mBytes), TAtlasTicks.Since(FStartedAt)) then
  begin
    FFound := True;
    FHung := TAtlasTestHangs.HungOf(FWatch.Hung, FWatch.ElapsedMs);
  end;
  Result := FFound;
end;

class function TAtlasTestExeRun.Run(const AFactory: TAtlasTestsRunnerFactory; const ATarget: TAtlasTestTarget;
  ALog: Boolean; ALimitMs: Int64; const ACancel: TFunc<Boolean>; out AExe: TAtlasTestsExeOutput): TAtlasVcsRunResult;
var
  mRunner: IAtlasVcsRunner;
  mResultFile, mLeakFile, mSideFile, mListFile: string;
  mLeakBefore: TDateTime;
  mWatch: TSideWatch;
begin
  AExe := Default(TAtlasTestsExeOutput);
  mSideFile := '';
  mListFile := '';
  mLeakFile := TAtlasTestLeaks.LogFileOf(ATarget.Executable);
  mLeakBefore := WrittenAt(mLeakFile);
  mResultFile := TPath.Combine(TPath.GetTempPath, 'atlas-tests-' +
    TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '') + '.xml');
  if ALog then
  begin
    mSideFile := PrepareSideFile(mResultFile);
  end;
  mWatch := nil;
  if (mSideFile <> '') and (ALimitMs > 0) then
  begin
    mWatch := TSideWatch.Create(ALimitMs, mSideFile);
  end;
  try
    try
      mRunner := AFactory(
        function: Boolean
        begin
          Result := TAtlasShutdown.Signalled or ((mWatch <> nil) and mWatch.Poll) or
            (Assigned(ACancel) and ACancel());
        end);
      Result := mRunner.Run(ATarget.Executable, RunArguments(mResultFile, ATarget.Tests, mListFile),
        ExtractFileDir(ATarget.Executable), TAtlasTestRun.cTimeoutMs);
      AExe := ReadExeOutput(Result, mResultFile, mSideFile, mLeakFile, mLeakBefore);
      // Beendet, weil ein Test hing (nicht weil das Plugin entladen wird, nicht weil der Lauf fertig war).
      if (mWatch <> nil) and mWatch.Found and (Result.Outcome = TAtlasVcsOutcome.Cancelled) and
        not TAtlasShutdown.Signalled then
      begin
        AExe.Hung := True;
        AExe.HungTest := mWatch.Hung;
      end;
    except
      on E: Exception do
      begin
        Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Failed, -1, nil);
        AExe.Lines := [E.Message];
      end;
    end;
  finally
    mWatch.Free;
  end;
  TTextFiles.DeleteQuietly(mResultFile);
  TTextFiles.DeleteQuietly(mListFile);
  if mSideFile <> '' then
  begin
    TTextFiles.DeleteQuietly(mSideFile);
  end;
end;

end.
