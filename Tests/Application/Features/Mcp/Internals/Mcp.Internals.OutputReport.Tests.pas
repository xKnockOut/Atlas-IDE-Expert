unit Mcp.Internals.OutputReport.Tests;

// Tests für find_output_source (#2613): Muster je Eingabezeile mit Werten und anderer Sprache, Projekt-Units
// ohne Bibliotheken, Grenze je Zeile und Argumente; mit outputRoutines nur Ausgabestellen mit Aufruf, Routine und
// gleichem Text (#4002).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.OutputSource;

type
  [TestFixture]
  TMcpOutputReportTests = class
  private
    FIndex: ISymbolIndex;
    FService: TOutputSourceService;
    function Report(const AText: string; ALimit: Integer = 5): string;
    /// <summary>Ausgabestellen zu AText mit den eigenen Ausgabe-Routinen ARoutines.</summary>
    function ReportSites(const AText: string; const ARoutines: TArray<string>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsPatternWithValuesAndPartner;
    [Test]
    procedure EachLineOnItsOwn;
    [Test]
    procedure SkipsLibraryUnits;
    [Test]
    procedure LimitsPatternsPerLine;
    [Test]
    procedure ReadsArguments;
    [Test]
    procedure ChangedUnitIsReadAgain;
    [Test]
    procedure WithoutProjectRaises;
    [Test]
    procedure ReadsOutputRoutines;
    [Test]
    procedure SitesNameCallAndRoutine;
    [Test]
    procedure SitesMarkEqualText;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Mcp.Contract.Errors,
  Mcp.Internals.OutputReport;

const
  cTextsFile = 'C:\P\Texte.pas';
  cRtlFile = 'C:\Rtl\Fremd.pas';
  cDataFile = 'C:\P\Daten.pas';
  cDaten =
    'unit Daten;'#10 +                                                                     // 1
    'interface'#10 +                                                                       // 2
    'type TData = class procedure Connect; end;'#10 +                                      // 3
    'implementation'#10 +                                                                  // 4
    'procedure TData.Connect;'#10 +                                                        // 5
    'begin'#10 +                                                                           // 6
    '  FLog.Warn(Format(''Verbindung zu %s getrennt, neuer Versuch in %d s'', [A, 5]));'#10 + // 7
    '  OutputDebugString(''Server bereit nach Start'');'#10 +                              // 8
    '  S := ''Server bereit nach Start'';'#10 +                                            // 9
    'end;'#10 +
    'end.';
  cTexte =
    'unit Texte;'#10 +                                                            // 1
    'interface'#10 +                                                              // 2
    'const'#10 +                                                                  // 3
    '  cTexts: array[TT] of TAtlasText = ('#10 +                                 // 4
    '    (De: ''Zeitgrenze von %d s erreicht.''; En: ''Time limit of %d s reached.''),'#10 + // 5
    '    (De: ''Lauf %s beendet.''; En: ''Run %s finished.''),'#10 +             // 6
    '    (De: ''Lauf beendet.''; En: ''Run finished.''));'#10 +                  // 7
    'implementation'#10 +
    'end.';
  cTexteNeu =
    'unit Texte;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cJob = ''Job %s done.'';'#10 +
    'implementation'#10 +
    'end.';
  cRtl =
    'unit Fremd;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cFremd = ''Time limit of %d s reached.'';'#10 +
    'implementation'#10 +
    'end.';

var
  GTexteNeu: Boolean;

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cTextsFile) and GTexteNeu then
  begin
    AText := cTexteNeu;
  end
  else if SameText(AFileName, cTextsFile) then
  begin
    AText := cTexte;
  end
  else if SameText(AFileName, cDataFile) then
  begin
    AText := cDaten;
  end
  else if SameText(AFileName, cRtlFile) then
  begin
    AText := cRtl;
  end
  else
  begin
    Result := False;
  end;
end;

{ TMcpOutputReportTests }

procedure TMcpOutputReportTests.Setup;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cTexte, cTextsFile, nil));
  mUnit := TIndexExtractor.ExtractText(cRtl, cRtlFile, nil);
  mUnit.Library_ := True;
  FIndex.AddUnit(mUnit);
  FService := TOutputSourceService.Create(FIndex, ReadText);
end;

procedure TMcpOutputReportTests.TearDown;
begin
  FreeAndNil(FService);
  FIndex := nil;
end;

function TMcpOutputReportTests.Report(const AText: string; ALimit: Integer): string;
var
  mRequest: TMcpOutputRequest;
begin
  mRequest := Default(TMcpOutputRequest);
  mRequest.Text := AText;
  mRequest.Limit := ALimit;
  Result := TMcpOutputReport.Report(FService, mRequest);
end;

function TMcpOutputReportTests.ReportSites(const AText: string; const ARoutines: TArray<string>): string;
var
  mRequest: TMcpOutputRequest;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cDaten, cDataFile, nil));
  mRequest := Default(TMcpOutputRequest);
  mRequest.Text := AText;
  mRequest.Limit := 5;
  mRequest.Sites := True;
  mRequest.OutputRoutines := ARoutines;
  Result := TMcpOutputReport.Report(FService, mRequest);
end;

procedure TMcpOutputReportTests.ListsPatternWithValuesAndPartner;
var
  mText: string;
begin
  mText := Report('Time limit of 600 s reached.');
  Assert.Contains(mText, 'Zeile 1: Time limit of 600 s reached.');
  Assert.Contains(mText, '1 Muster passen:');
  Assert.Contains(mText, cTextsFile + ':5:47: ''Time limit of %d s reached.'' | Werte: %d = 600 | ' +
    'andere Sprache: ''Zeitgrenze von %d s erreicht.''');
end;

procedure TMcpOutputReportTests.EachLineOnItsOwn;
var
  mText: string;
begin
  mText := Report('Lauf Nacht beendet.'#13#10#13#10'  Unbekannte Meldung xyz  ');
  Assert.Contains(mText, 'Zeile 1: Lauf Nacht beendet.');
  Assert.Contains(mText, '''Lauf %s beendet.'' | Werte: %s = Nacht');
  Assert.Contains(mText, 'Zeile 2: Unbekannte Meldung xyz');
  Assert.Contains(mText, 'Kein Muster in 1 Units des Projekts erzeugt diese Zeile.');
  Assert.DoesNotContain(mText, 'Zeile 3');
end;

procedure TMcpOutputReportTests.SkipsLibraryUnits;
begin
  Assert.DoesNotContain(Report('Time limit of 600 s reached.'), cRtlFile);
end;

procedure TMcpOutputReportTests.LimitsPatternsPerLine;
var
  mText: string;
begin
  // Auf diese Zeile passen „Run %s finished.“ und „Run finished.“; mit limit 1 steht nur das erste da.
  mText := Report('Run x finished. Run finished.', 1);
  Assert.Contains(mText, '2 Muster passen:');
  Assert.Contains(mText, '… und 1 weitere');
end;

procedure TMcpOutputReportTests.ReadsArguments;
var
  mArguments: TJSONObject;
  mRequest: TMcpOutputRequest;
begin
  mArguments := TJSONObject.ParseJSONValue('{"text":"a","unit":" Texte "}') as TJSONObject;
  try
    mRequest := TMcpOutputRequest.FromArguments(mArguments);
    Assert.AreEqual('a', mRequest.Text);
    Assert.AreEqual('Texte', mRequest.UnitFilter);
    Assert.AreEqual(TMcpOutputReport.cDefaultLimit, mRequest.Limit);
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"text":"a","limit":0}') as TJSONObject;
  try
    Assert.WillRaise(
      procedure
      begin
        TMcpOutputRequest.FromArguments(mArguments);
      end, EMcpToolError);
  finally
    mArguments.Free;
  end;
end;

procedure TMcpOutputReportTests.ChangedUnitIsReadAgain;
var
  mUnit: TUnitIndex;
begin
  Assert.Contains(Report('Run Nacht finished.'), '''Run %s finished.''');
  GTexteNeu := True;
  try
    // Gleicher Stand: die gemerkten Muster gelten weiter.
    Assert.Contains(Report('Run Nacht finished.'), '''Run %s finished.''');
    mUnit := TIndexExtractor.ExtractText(cTexteNeu, cTextsFile, nil);
    mUnit.Stamp := 4711;
    FIndex.AddUnit(mUnit);
    Assert.Contains(Report('Run Nacht finished.'), 'Kein Muster');
    Assert.Contains(Report('Job Nacht done.'), '''Job %s done.''');
  finally
    GTexteNeu := False;
  end;
end;

procedure TMcpOutputReportTests.WithoutProjectRaises;
var
  mRequest: TMcpOutputRequest;
begin
  mRequest := Default(TMcpOutputRequest);
  mRequest.Text := 'x';
  mRequest.Limit := 1;
  Assert.WillRaise(
    procedure
    begin
      TMcpOutputReport.Report(nil, mRequest);
    end, EMcpToolError);
end;

procedure TMcpOutputReportTests.ReadsOutputRoutines;
var
  mArguments: TJSONObject;
  mRequest: TMcpOutputRequest;
begin
  mArguments := TJSONObject.ParseJSONValue('{"text":"a","outputRoutines":["TLogger.Warn"," Log "]}') as TJSONObject;
  try
    mRequest := TMcpOutputRequest.FromArguments(mArguments);
    Assert.IsTrue(mRequest.Sites);
    Assert.AreEqual(2, Integer(Length(mRequest.OutputRoutines)));
    Assert.AreEqual('Log', mRequest.OutputRoutines[1]);
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"text":"a"}') as TJSONObject;
  try
    Assert.IsFalse(TMcpOutputRequest.FromArguments(mArguments).Sites);
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"text":"a","outputRoutines":null}') as TJSONObject;
  try
    Assert.IsFalse(TMcpOutputRequest.FromArguments(mArguments).Sites, 'null wie nicht angegeben');
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"text":"a","outputRoutines":[]}') as TJSONObject;
  try
    Assert.IsTrue(TMcpOutputRequest.FromArguments(mArguments).Sites, 'leere Liste: nur OutputDebugString');
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"text":"a","outputRoutines":" Log "}') as TJSONObject;
  try
    mRequest := TMcpOutputRequest.FromArguments(mArguments);
    Assert.IsTrue(mRequest.Sites);
    Assert.AreEqual('Log', string.Join(',', mRequest.OutputRoutines), 'einzelner Text wie eine Liste mit einem');
  finally
    mArguments.Free;
  end;
end;

procedure TMcpOutputReportTests.SitesNameCallAndRoutine;
var
  mText: string;
begin
  mText := ReportSites('Verbindung zu FB getrennt, neuer Versuch in 5 s', ['TLogger.Warn']);
  Assert.Contains(mText, cDataFile + ':7:');
  Assert.Contains(mText, 'Aufruf FLog.Warn in TData.Connect');
  Assert.Contains(mText, '%s = FB, %d = 5');
  Assert.Contains(ReportSites('Verbindung zu FB getrennt, neuer Versuch in 5 s', nil), 'Keine Ausgabestelle');
end;

procedure TMcpOutputReportTests.SitesMarkEqualText;
var
  mText: string;
begin
  mText := ReportSites('Server bereit nach Start', nil);
  Assert.Contains(mText, cDataFile + ':8:');
  Assert.Contains(mText, 'gleicher Text');
  Assert.DoesNotContain(mText, cDataFile + ':9:', 'Zuweisung ist keine Ausgabestelle');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpOutputReportTests);

end.
