unit Atlas.Common.DocCoverage.Analysis.Tests;

// Tests der Doku-Abdeckung (#2428): Zählregeln wie requirePublic (override, Properties ohne Typ ausgenommen),
// <inheritdoc/> und Doku am Rumpf zählen, Sichtbarkeit (auch all, #4023), Unit-Kopf als eigenes Mitglied (#4023),
// Gruppen je Ordner und Unit, Lücken nach Verwendungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocCoverageAnalysisTests = class
  public
    /// <summary>Öffentliche Mitglieder und freie Routinen; override, private und Property ohne Typ zählen nicht.
    /// </summary>
    [Test]
    procedure CountsPublicMembersAndFreeRoutines;
    /// <summary>Doku am Rumpf zählt nur mit BodyDocs.</summary>
    [Test]
    procedure BodyDocCountsOnlyWhenEnabled;
    /// <summary>published nur published, protected auch protected.</summary>
    [Test]
    procedure VisibilityChoosesMembers;
    /// <summary>all zählt auch private und strict private (#4023).</summary>
    [Test]
    procedure AllCountsEveryVisibility;
    /// <summary>Jede Unit zählt als Mitglied der Art unit, dokumentiert mit ///-Block über unit (#4023).</summary>
    [Test]
    procedure CountsUnitHeader;
    /// <summary>Lücken nach Verwendungen absteigend, bei Gleichstand nach Name; Limit und MinReferences.</summary>
    [Test]
    procedure GapsOrderedByReferences;
    /// <summary>Abdeckung je Ordner und je Unit, Pfade relativ zur Wurzel.</summary>
    [Test]
    procedure GroupsByFolderAndUnit;
    /// <summary>Auswahl der Units nach Ordner oder Dateiliste; Bibliotheken nie.</summary>
    [Test]
    procedure SelectsUnitsByFolderOrFiles;
    /// <summary>Über den Index: Auswahl nach Ordner, Pfade relativ zur Wurzel.</summary>
    [Test]
    procedure FromIndexSelectsAndCounts;
    /// <summary>"published", "public", "protected", "all"; anderes nicht.</summary>
    [Test]
    procedure ParsesVisibility;
    /// <summary>Laufzeit über einen großen erzeugten Bestand.</summary>
    [Test]
    [Category('Benchmark')]
    procedure BenchmarkManyUnits;
    /// <summary>Auswahl über die Dateien einer großen Projektgruppe: früher je Unit eine Suche durch alle Dateien
    /// (Atlas-Doku riss das Zeitlimit des Servers).</summary>
    [Test]
    [Category('Benchmark')]
    procedure BenchmarkSelectManyFiles;
    /// <summary>Abbruch: Analyze hört nach der laufenden Unit auf (Baum des Doku-Fensters im Hintergrund).</summary>
    [Test]
    procedure CancelledStopsAfterCurrentUnit;
    /// <summary>Text, Zeilen und Syntaxbaum einer Unit sind frei, bevor die nächste gelesen wird: Der Baum des
    /// Doku-Fensters hielt sonst alle Dateien einer Projektgruppe zugleich im Speicher.</summary>
    [Test]
    procedure ReleasesSourcesAfterEachUnit;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.SymbolIndex,
  Atlas.Common.DocCoverage.Analysis;

const
  cRoot = 'C:\P';
  cKundenFile = 'C:\P\Src\Kunden.pas';
  cWerkzeugFile = 'C:\P\Lib\Werkzeug.pas';

  cKunden =
    'unit Kunden;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBasis = class'#10 +
    '  public'#10 +
    '    /// <summary>Lädt.</summary>'#10 +
    '    procedure Lade; virtual;'#10 +
    '    procedure Speichere; virtual;'#10 +
    '    property Tag: Integer read GetTag;'#10 +
    '    function GetTag: Integer;'#10 +
    '  end;'#10 +
    '  TKunde = class(TBasis)'#10 +
    '  private'#10 +
    '    procedure Intern;'#10 +
    '    function GetName: string;'#10 +
    '    function GetFarbe: Integer;'#10 +
    '  protected'#10 +
    '    procedure Schutz;'#10 +
    '  public'#10 +
    '    procedure Lade; override;'#10 +
    '    /// <inheritdoc/>'#10 +
    '    procedure Speichere; override;'#10 +
    '    /// <param name="A">Wert.</param>'#10 +
    '    procedure NurParam(A: Integer);'#10 +
    '    procedure AmRumpf;'#10 +
    '    property Name: string read GetName;'#10 +
    '    property Tag;'#10 +
    '  published'#10 +
    '    property Farbe: Integer read GetFarbe;'#10 +
    '  end;'#10 +
    '/// <summary>Frei.</summary>'#10 +
    'procedure Frei;'#10 +
    'procedure Offen;'#10 +
    'implementation'#10 +
    '/// <summary>Am Rumpf.</summary>'#10 +
    'procedure TKunde.AmRumpf;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Frei;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Offen;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cWerkzeug =
    '/// <summary>Werkzeuge.</summary>'#10 +
    'unit Werkzeug;'#10 +
    'interface'#10 +
    'type'#10 +
    '  IWerkzeug = interface'#10 +
    '    /// <inheritdoc/>'#10 +
    '    procedure Benutze;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

function Units: TArray<TUnitIndex>;
begin
  Result := [TIndexExtractor.ExtractText(cKunden, cKundenFile, nil),
    TIndexExtractor.ExtractText(cWerkzeug, cWerkzeugFile, nil)];
end;

function ReadText: TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cKundenFile) then
      begin
        AText := cKunden;
      end
      else if SameText(AFileName, cWerkzeugFile) then
      begin
        AText := cWerkzeug;
      end
      else
      begin
        Result := False;
      end;
    end;
end;

function UsageCount: TDocCoverageUsageCount;
begin
  Result :=
    function(const AName: string): Integer
    begin
      Result := 0;
      if SameText(AName, 'Offen') or SameText(AName, 'Speichere') then
      begin
        Result := 5;
      end
      else if SameText(AName, 'Name') then
      begin
        Result := 1;
      end;
    end;
end;

function Input(const AUnits: TArray<TUnitIndex>): TDocCoverageInput;
begin
  Result := Default(TDocCoverageInput);
  Result.Units := AUnits;
  Result.Root := cRoot;
  Result.ReadText := ReadText();
  Result.UsageCount := UsageCount();
end;

function GapNames(const AResult: TDocCoverageResult): string;
var
  mGap: TDocGap;
begin
  Result := '';
  for mGap in AResult.Gaps do
  begin
    Result := Result + mGap.Name + ' ';
  end;
  Result := Trim(Result);
end;

procedure TDocCoverageAnalysisTests.CountsPublicMembersAndFreeRoutines;
var
  mResult: TDocCoverageResult;
begin
  mResult := TDocCoverage.Analyze(Input([Units[0]]), TDocCoverageOptions.Default);
  // Unit Kunden, TBasis.Lade, TBasis.Speichere, TBasis.Tag, TBasis.GetTag, TKunde.NurParam, TKunde.AmRumpf,
  // TKunde.Name, TKunde.Farbe, Frei, Offen; dokumentiert: Lade, AmRumpf (Rumpf), Frei.
  Assert.AreEqual(11, mResult.Total);
  Assert.AreEqual(3, mResult.Documented);
  Assert.AreEqual(8, mResult.GapCount);
  Assert.AreEqual(300 / 11, mResult.Percent, 0.01);
end;

procedure TDocCoverageAnalysisTests.BodyDocCountsOnlyWhenEnabled;
var
  mOptions: TDocCoverageOptions;
begin
  mOptions := TDocCoverageOptions.Default;
  mOptions.BodyDocs := False;
  Assert.AreEqual(2, TDocCoverage.Analyze(Input([Units[0]]), mOptions).Documented);
end;

procedure TDocCoverageAnalysisTests.VisibilityChoosesMembers;
var
  mOptions: TDocCoverageOptions;
  mResult: TDocCoverageResult;
begin
  mOptions := TDocCoverageOptions.Default;
  mOptions.Visibility := TDocCoverageVisibility.Published;
  mResult := TDocCoverage.Analyze(Input([Units[0]]), mOptions);
  Assert.AreEqual(2, mResult.Total);
  Assert.AreEqual('Kunden TKunde.Farbe', GapNames(mResult));
  mOptions.Visibility := TDocCoverageVisibility.Protected;
  Assert.AreEqual(12, TDocCoverage.Analyze(Input([Units[0]]), mOptions).Total);
end;

procedure TDocCoverageAnalysisTests.AllCountsEveryVisibility;
var
  mOptions: TDocCoverageOptions;
  mResult: TDocCoverageResult;
begin
  mOptions := TDocCoverageOptions.Default;
  mOptions.Visibility := TDocCoverageVisibility.All;
  mOptions.Limit := 0;
  mResult := TDocCoverage.Analyze(Input([Units[0]]), mOptions);
  // Wie protected (12) und dazu die privaten TKunde.Intern, TKunde.GetName, TKunde.GetFarbe.
  Assert.AreEqual(15, mResult.Total);
  Assert.AreEqual(3, mResult.Documented);
  Assert.Contains(GapNames(mResult), 'TKunde.Intern');
  Assert.Contains(GapNames(mResult), 'TKunde.GetFarbe');
end;

procedure TDocCoverageAnalysisTests.CountsUnitHeader;
var
  mInput: TDocCoverageInput;
  mOptions: TDocCoverageOptions;
  mResult: TDocCoverageResult;
begin
  mOptions := TDocCoverageOptions.Default;
  mOptions.Limit := 0;
  mResult := TDocCoverage.Analyze(Input(Units), mOptions);
  Assert.AreEqual('Kunden', mResult.Gaps[3].Name);
  Assert.AreEqual('unit', mResult.Gaps[3].Kind);
  Assert.AreEqual('unit Kunden;', mResult.Gaps[3].Signature);
  Assert.AreEqual('Src/Kunden.pas', mResult.Gaps[3].FileName);
  Assert.AreEqual(1, mResult.Gaps[3].Line);
  // Werkzeug hat seinen Block über unit und keine Lücke.
  Assert.DoesNotContain(GapNames(mResult), 'Werkzeug');
  // Ohne lesbaren Text zählt der Kopf nicht: 10 Mitglieder in Kunden, 1 in Werkzeug.
  mInput := Input(Units);
  mInput.ReadText := nil;
  Assert.AreEqual(11, TDocCoverage.Analyze(mInput, mOptions).Total);
end;

procedure TDocCoverageAnalysisTests.GapsOrderedByReferences;
var
  mOptions: TDocCoverageOptions;
  mResult: TDocCoverageResult;
begin
  mResult := TDocCoverage.Analyze(Input([Units[0]]), TDocCoverageOptions.Default);
  Assert.AreEqual('Offen TBasis.Speichere TKunde.Name Kunden TBasis.GetTag TBasis.Tag TKunde.Farbe TKunde.NurParam',
    GapNames(mResult));
  Assert.AreEqual(5, mResult.Gaps[0].References);
  Assert.AreEqual('routine', mResult.Gaps[0].Kind);
  Assert.AreEqual('Src/Kunden.pas', mResult.Gaps[0].FileName);
  Assert.AreEqual(33, mResult.Gaps[0].Line);
  Assert.AreEqual('procedure Offen', mResult.Gaps[0].Signature);
  mOptions := TDocCoverageOptions.Default;
  mOptions.MinReferences := 1;
  mOptions.Limit := 2;
  mResult := TDocCoverage.Analyze(Input([Units[0]]), mOptions);
  Assert.AreEqual('Offen TBasis.Speichere', GapNames(mResult));
  Assert.AreEqual(3, mResult.GapCount);
  // Die Abdeckung zählt weiter alle.
  Assert.AreEqual(11, mResult.Total);
end;

procedure TDocCoverageAnalysisTests.GroupsByFolderAndUnit;
var
  mResult: TDocCoverageResult;
begin
  mResult := TDocCoverage.Analyze(Input(Units), TDocCoverageOptions.Default);
  Assert.AreEqual(13, mResult.Total);
  Assert.AreEqual(5, mResult.Documented);
  Assert.AreEqual(2, Integer(Length(mResult.Folders)));
  Assert.AreEqual('Lib', mResult.Folders[0].Name);
  Assert.AreEqual(2, mResult.Folders[0].Documented);
  Assert.AreEqual(2, mResult.Folders[0].Total);
  Assert.AreEqual('Src', mResult.Folders[1].Name);
  Assert.AreEqual(3, mResult.Folders[1].Documented);
  Assert.AreEqual(11, mResult.Folders[1].Total);
  Assert.AreEqual(2, Integer(Length(mResult.Units)));
  Assert.AreEqual('Kunden', mResult.Units[0].Name);
  Assert.AreEqual('Werkzeug', mResult.Units[1].Name);
  Assert.AreEqual(100.0, mResult.Units[1].Percent, 0.01);
end;

procedure TDocCoverageAnalysisTests.SelectsUnitsByFolderOrFiles;
var
  mUnits: TArray<TUnitIndex>;
begin
  mUnits := Units;
  mUnits[1].Library_ := True;
  Assert.AreEqual(1, Integer(Length(TDocCoverage.Select(mUnits, '', nil))));
  mUnits := Units;
  Assert.AreEqual(2, Integer(Length(TDocCoverage.Select(mUnits, '', nil))));
  Assert.AreEqual('Werkzeug', TDocCoverage.Select(mUnits, 'C:\P\Lib', nil)[0].UnitName);
  Assert.AreEqual(1, Integer(Length(TDocCoverage.Select(mUnits, 'c:/p/lib/', nil))));
  Assert.AreEqual('Kunden', TDocCoverage.Select(mUnits, '', [cKundenFile])[0].UnitName);
  Assert.AreEqual(0, Integer(Length(TDocCoverage.Select(mUnits, 'C:\P\Andere', nil))));
end;

procedure TDocCoverageAnalysisTests.FromIndexSelectsAndCounts;
var
  mResult: TDocCoverageResult;
begin
  mResult := TDocCoverage.FromIndex(TTestIndex.Build([cKunden, cKundenFile, cWerkzeug, cWerkzeugFile]), 'C:\P\Src',
    nil, cRoot, ReadText(), TDocCoverageOptions.Default);
  Assert.AreEqual(11, mResult.Total);
  Assert.AreEqual(3, mResult.Documented);
  Assert.AreEqual('Src/Kunden.pas', mResult.Gaps[0].FileName);
end;

procedure TDocCoverageAnalysisTests.ParsesVisibility;
var
  mVisibility: TDocCoverageVisibility;
begin
  Assert.IsTrue(TDocCoverageOptions.TryParseVisibility('Protected', mVisibility));
  Assert.AreEqual(Ord(TDocCoverageVisibility.Protected), Ord(mVisibility));
  Assert.IsTrue(TDocCoverageOptions.TryParseVisibility('', mVisibility));
  Assert.AreEqual(Ord(TDocCoverageVisibility.Public), Ord(mVisibility));
  Assert.IsTrue(TDocCoverageOptions.TryParseVisibility(' ALL ', mVisibility));
  Assert.AreEqual(Ord(TDocCoverageVisibility.All), Ord(mVisibility));
  Assert.AreEqual('all', TDocCoverageOptions.VisibilityName(TDocCoverageVisibility.All));
  Assert.IsFalse(TDocCoverageOptions.TryParseVisibility('private', mVisibility));
end;

procedure TDocCoverageAnalysisTests.BenchmarkManyUnits;
var
  mUnits: TArray<TUnitIndex>;
  mIndex: Integer;
  mWatch: TStopwatch;
  mResult: TDocCoverageResult;
begin
  SetLength(mUnits, 400);
  for mIndex := 0 to High(mUnits) do
  begin
    mUnits[mIndex] := TIndexExtractor.ExtractText(cKunden, cKundenFile, nil);
  end;
  mWatch := TStopwatch.StartNew;
  mResult := TDocCoverage.Analyze(Input(mUnits), TDocCoverageOptions.Default);
  mWatch.Stop;
  Assert.AreEqual(4400, mResult.Total);
  // 400 Units mit Rumpfsuche: großzügige Grenze, gemessen werden etwa 0,1 s.
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

procedure TDocCoverageAnalysisTests.BenchmarkSelectManyFiles;
const
  cCount = 20000;
var
  mUnits: TArray<TUnitIndex>;
  mFiles: TArray<string>;
  mIndex: Integer;
  mWatch: TStopwatch;
  mSelected: TArray<TUnitIndex>;
begin
  SetLength(mUnits, cCount);
  SetLength(mFiles, cCount div 2);
  for mIndex := 0 to High(mUnits) do
  begin
    mUnits[mIndex] := Default(TUnitIndex);
    mUnits[mIndex].UnitName := 'Unit' + IntToStr(mIndex);
    mUnits[mIndex].FileName := 'C:\P\Src\Unit' + IntToStr(mIndex) + '.pas';
  end;
  // Jede zweite Unit gehört zum Projekt, in anderer Schreibweise und mit Schrägstrichen.
  for mIndex := 0 to High(mFiles) do
  begin
    mFiles[mIndex] := 'c:/p/src/UNIT' + IntToStr(2 * mIndex) + '.pas';
  end;
  mWatch := TStopwatch.StartNew;
  mSelected := TDocCoverage.Select(mUnits, '', mFiles);
  mWatch.Stop;
  Assert.AreEqual(cCount div 2, Integer(Length(mSelected)));
  Assert.AreEqual('Unit0', mSelected[0].UnitName);
  Assert.AreEqual('Unit2', mSelected[1].UnitName);
  // Linear gemessen wenige Millisekunden; quadratisch waren es viele Sekunden.
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
  mUnits := nil;
  mFiles := nil;
  mSelected := nil;
end;

procedure TDocCoverageAnalysisTests.CancelledStopsAfterCurrentUnit;
var
  mInput: TDocCoverageInput;
  mResult: TDocCoverageResult;
  mAsked: Integer;
begin
  mAsked := 0;
  mInput := Input(Units);
  mInput.Cancelled :=
    function: Boolean
    begin
      Inc(mAsked);
      Result := mAsked > 1;
    end;
  mResult := TDocCoverage.Analyze(mInput, TDocCoverageOptions.Default);
  // Nur Kunden gezählt (wie in CountsPublicMembersAndFreeRoutines), Werkzeug nicht mehr.
  Assert.AreEqual(1, Integer(Length(mResult.Units)));
  Assert.AreEqual('Kunden', mResult.Units[0].Name);
  Assert.AreEqual(2, mAsked);
end;

procedure TDocCoverageAnalysisTests.ReleasesSourcesAfterEachUnit;
var
  mKunden, mWerkzeug: string;
  mInput: TDocCoverageInput;
  mResult: TDocCoverageResult;
  mHeld: Integer;
begin
  // Eigene Kopien auf dem Heap: Ihr Referenzzähler zeigt, ob die Analyse den Text noch hält.
  mKunden := cKunden;
  UniqueString(mKunden);
  mWerkzeug := cWerkzeug;
  UniqueString(mWerkzeug);
  mHeld := -1;
  mInput := Input(Units);
  mInput.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cKundenFile) then
      begin
        AText := mKunden;
      end
      else if SameText(AFileName, cWerkzeugFile) then
      begin
        mHeld := StringRefCount(mKunden);
        AText := mWerkzeug;
      end
      else
      begin
        Result := False;
      end;
    end;
  mResult := TDocCoverage.Analyze(mInput, TDocCoverageOptions.Default);
  Assert.AreEqual(2, Integer(Length(mResult.Units)));
  Assert.AreEqual(1, mHeld, 'Text von Kunden noch gehalten, als Werkzeug gelesen wurde');
  mKunden := '';
  mWerkzeug := '';
end;

end.
