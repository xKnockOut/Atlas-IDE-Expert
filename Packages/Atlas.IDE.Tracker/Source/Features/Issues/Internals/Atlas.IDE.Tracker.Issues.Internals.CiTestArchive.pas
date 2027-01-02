/// <summary>Testberichte aus den ZIP-Artefakten eines CI-Laufs: zählt sie zusammen und sammelt die Fehlschläge.
/// </summary>
/// <remarks>
/// GitHub Actions (#1435) hat keinen eigenen Testbericht; Workflows legen ihn als Artefakt ab. Gelesen werden alle
/// XML-Dateien des Archivs, die ein Bericht sind (JUnit oder NUnit, TTestResults), aus dem Speicher und nie auf die
/// Platte. Das Archiv kommt vom Server: Anzahl und entpackte Größe der Dateien sind begrenzt, und zwar über alle
/// Archive eines Laufs zusammen. Entpackt wird nie mehr, als das Verzeichnis des Archivs nennt (ZIP-Bombe). Ein
/// defektes oder zu großes Archiv lässt die Tests unbekannt. Der NUnit-Bericht von DUnitX nennt nur die Methode;
/// der Name eines Fehlschlags bekommt die Fixture davor.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.CiTestArchive;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract;

type
  /// <summary>Liest die Testberichte eines Artefakts in einen Lauf.</summary>
  TAtlasCiTestArchive = record
  public const
    /// <summary>Höchstens so groß darf das Archiv sein (Bytes).</summary>
    cMaxArchiveBytes = 8 * 1024 * 1024;
    /// <summary>Höchstens so groß dürfen die Berichte aller Archive zusammen entpackt sein (Bytes).</summary>
    cMaxReportBytes = 32 * 1024 * 1024;
    /// <summary>Höchstens so viele Berichte aller Archive werden gelesen.</summary>
    cMaxReports = 200;
  public
    /// <summary>Zähler und Fehlschläge aller Berichte in AZips (z. B. je Plattform eines) in ABuild eintragen
    /// (TestsKnown). False ohne Bericht mit Tests und schon bei einem defekten oder zu großen Archiv, weil eine
    /// Teilsumme falsch wäre, ebenso, sobald AContinue vor einem Bericht False liefert (nil = nie); ABuild bleibt dann
    /// unverändert.</summary>
    class function Read(const AZips: TArray<TBytes>; var ABuild: TAtlasCiBuild;
      const AContinue: TFunc<Boolean>): Boolean; overload; static;
    /// <summary>Dasselbe, ohne abzubrechen.</summary>
    class function Read(const AZips: TArray<TBytes>; var ABuild: TAtlasCiBuild): Boolean; overload; static;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.ZLib,
  System.Zip,
  Atlas.Text.TestResults,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Tracker.Issues.Internals.CiReports;

const
  cReportExtension = '.xml';

type
  /// <summary>Was von den Grenzen für die Berichte eines Laufs noch übrig ist.</summary>
  TReportBudget = record
    /// <summary>Entpackte Bytes.</summary>
    Bytes: Int64;
    /// <summary>Dateien.</summary>
    Files: Integer;
    /// <summary>Zieht eine Datei mit ABytes ab; False, wenn sie nicht mehr hineinpasst.</summary>
    function Take(ABytes: Int64): Boolean;
  end;

function TReportBudget.Take(ABytes: Int64): Boolean;
begin
  Result := (Files > 0) and (ABytes >= 0) and (ABytes <= Bytes);
  if Result then
  begin
    Dec(Files);
    Dec(Bytes, ABytes);
  end;
end;

/// <summary>Name des Tests ACase, mindestens „Fixture.Methode“. Der NUnit-Bericht von DUnitX nennt nur „Methode“ und
/// die Fixture in der Suite: Gleichnamige Methoden zweier Fixtures wären sonst derselbe Test. Die Unit nennt er nicht
/// zuverlässig, er lässt Ebenen des Namensraums aus.</summary>
function TestNameOf(const ACase: TTestCaseResult): string;
begin
  Result := ACase.FullName;
  if (ACase.UnitName = '') and (ACase.Fixture <> '') and not StartsText(ACase.Fixture + '.', Result) then
  begin
    Result := ACase.Fixture + '.' + Result;
  end;
end;

/// <summary>Ergebnis AResult zu ABuild zählen, Fehlschläge anhängen.</summary>
procedure AddReport(const AResult: TTestRunResult; var ABuild: TAtlasCiBuild);
var
  mCase: TTestCaseResult;
begin
  Inc(ABuild.Passed, AResult.Count(TTestOutcome.Passed));
  Inc(ABuild.Failed, AResult.Count(TTestOutcome.Failed) + AResult.Count(TTestOutcome.Error));
  Inc(ABuild.Skipped, AResult.Count(TTestOutcome.Skipped));
  for mCase in AResult.Failures do
  begin
    TAtlasCiReports.AddFailure(ABuild, TestNameOf(mCase), mCase.Message);
  end;
end;

/// <summary>Stellen der XML-Dateien in AZip; zieht sie von ABudget ab. False, wenn sie nicht hineinpassen.</summary>
function ReportIndexes(AZip: TZipFile; var ABudget: TReportBudget; out AIndexes: TArray<Integer>): Boolean;
var
  mIndex: Integer;
begin
  AIndexes := nil;
  Result := True;
  for mIndex := 0 to AZip.FileCount - 1 do
  begin
    if SameText(ExtractFileExt(AZip.FileName[mIndex]), cReportExtension) then
    begin
      AIndexes := AIndexes + [mIndex];
      Result := Result and ABudget.Take(Int64(AZip.FileInfo[mIndex].UncompressedSize));
    end;
  end;
end;

/// <summary>Inhalt der Datei AIndex, so viele Bytes, wie das Verzeichnis nennt: TZipFile.Read(…, TBytes) liest sonst
/// bis zum Ende des Datenstroms, auch wenn er viel länger ist.</summary>
function ReadEntry(AZip: TZipFile; AIndex: Integer): TBytes;
var
  mContent: TStream;
  mHeader: TZipHeader;
begin
  Result := nil;
  SetLength(Result, Integer(AZip.FileInfo[AIndex].UncompressedSize));
  AZip.Read(AIndex, mContent, mHeader);
  try
    mContent.ReadBuffer(Result, Length(Result));
  finally
    mContent.Free;
  end;
end;

/// <summary>Alle Berichte aus AZip zu ABuild zählen, in den Grenzen von ABudget; False, wenn sie zu groß oder zu
/// viele sind oder AContinue vorher abbricht.</summary>
function ReadReports(AZip: TZipFile; const AContinue: TFunc<Boolean>; var ABudget: TReportBudget;
  var ABuild: TAtlasCiBuild): Boolean;
var
  mIndex: Integer;
  mIndexes: TArray<Integer>;
  mResult: TTestRunResult;
begin
  Result := ReportIndexes(AZip, ABudget, mIndexes);
  if not Result then
  begin
    Exit;
  end;
  for mIndex in mIndexes do
  begin
    if Assigned(AContinue) and not AContinue() then
    begin
      Exit(False);
    end;
    mResult := TTestResults.Parse(TAtlasTextFile.Decode(ReadEntry(AZip, mIndex)).Text);
    if mResult.Valid then
    begin
      AddReport(mResult, ABuild);
    end;
  end;
end;

/// <summary>Berichte des Archivs ABytes zu ASum zählen, in den Grenzen von ABudget; False, wenn es kein lesbares
/// Archiv oder zu groß ist.</summary>
function AddArchive(const ABytes: TBytes; const AContinue: TFunc<Boolean>; var ABudget: TReportBudget;
  var ASum: TAtlasCiBuild): Boolean;
var
  mStream: TBytesStream;
  mZip: TZipFile;
begin
  Result := False;
  mStream := TBytesStream.Create(ABytes);
  try
    mZip := TZipFile.Create;
    try
      try
        mZip.Open(mStream, zmRead);
        Result := ReadReports(mZip, AContinue, ABudget, ASum);
      except
        // Kein bzw. ein beschädigtes Archiv oder ein nicht lesbarer Bericht (EEncodingError bei ungültigem UTF-8
        // hinter einer BOM): Die Tests bleiben unbekannt, der Build gilt trotzdem.
        on E: Exception do
        begin
          if not ((E is EZipException) or (E is EZLibError) or (E is EStreamError) or
            (E is EEncodingError)) then
          begin
            raise;
          end;
        end;
      end;
    finally
      mZip.Free;
    end;
  finally
    mStream.Free;
  end;
end;

{ TAtlasCiTestArchive }

class function TAtlasCiTestArchive.Read(const AZips: TArray<TBytes>; var ABuild: TAtlasCiBuild): Boolean;
begin
  Result := Read(AZips, ABuild, nil);
end;

class function TAtlasCiTestArchive.Read(const AZips: TArray<TBytes>; var ABuild: TAtlasCiBuild;
  const AContinue: TFunc<Boolean>): Boolean;
var
  mZip: TBytes;
  mSum: TAtlasCiBuild;
  mBudget: TReportBudget;
begin
  mSum := TAtlasCiBuild.Empty;
  mBudget.Bytes := cMaxReportBytes;
  mBudget.Files := cMaxReports;
  for mZip in AZips do
  begin
    if not AddArchive(mZip, AContinue, mBudget, mSum) then
    begin
      Exit(False);
    end;
  end;
  Result := mSum.Passed + mSum.Failed + mSum.Skipped > 0;
  if Result then
  begin
    ABuild.TestsKnown := True;
    ABuild.Passed := mSum.Passed;
    ABuild.Failed := mSum.Failed;
    ABuild.Skipped := mSum.Skipped;
    ABuild.Failures := mSum.Failures;
  end;
end;

end.
