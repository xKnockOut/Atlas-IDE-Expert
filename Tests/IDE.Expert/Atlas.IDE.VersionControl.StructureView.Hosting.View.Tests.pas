unit Atlas.IDE.VersionControl.StructureView.Hosting.View.Tests;

// Strukturvergleich ohne VCL (#3954): Protokoll, Zeilen je Art, Suche, Statuszeile, Zeilenunterschied eines Elements,
// Stellen eines Bezeichners, ganzer Zeilenvergleich und die Zeit bei großen Units.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasStructureViewTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsCarryBothVersionsAndUnits;
    [Test]
    procedure ParsesEveryKind;
    [Test]
    procedure ReportsSyntaxErrorAndBrokenAnswer;
    [Test]
    procedure CellsNameElementAndChange;
    [Test]
    procedure MovedElementNamesItsUnitAndBody;
    [Test]
    procedure SearchFindsNameAndKind;
    [Test]
    procedure OverloadsHaveDifferentKeys;
    [Test]
    procedure SummaryCountsChangesAndUnchanged;
    [Test]
    procedure HeadingNamesFileAndVersions;
    [Test]
    procedure ComparesOnlyPascalFiles;
    [Test]
    procedure DetailsShowOnlyTheElement;
    [Test]
    procedure DetailsOfAddedAndRemovedElement;
    [Test]
    procedure DetailsSummarizeLongEqualRuns;
    [Test]
    procedure DetailsOfRenamedIdentifierListItsPlaces;
    [Test]
    procedure PlaceIsTheElementInTheNewVersion;
    [Test]
    procedure PlaceOfRenamedIdentifierIsItsFirstUse;
    [Test]
    procedure PlaceOfMovedElementIsInItsNewUnit;
    [Test]
    procedure EqualLinesAreSaid;
    [Test]
    procedure WholeDiffShowsTheFile;
    [Test]
    [Category('Benchmark')]
    procedure WholeDiffOfLargeUnitIsFast;
    /// <summary>Zugleich verschoben und anderer Ort stehen in der Spalte „Änderung“.</summary>
    [Test]
    procedure ChangeNamesMoveAndPlace;
    /// <summary>Andere Parameter: Der Name zeigt beide Fassungen.</summary>
    [Test]
    procedure OtherParametersShowBothNames;
    /// <summary>Deklaration und Rumpf stehen untereinander.</summary>
    [Test]
    procedure DetailsShowEveryBlock;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  System.JSON,
  System.NetEncoding,
  Atlas.Text.Json,
  Atlas.IDE.VersionControl.StructureView.Contract,
  Atlas.IDE.VersionControl.StructureView.Hosting.View;

const
  cOldText = 'unit Kasse;'#13#10'A'#13#10'B'#13#10'C'#13#10'end.';
  cNewText = 'unit Kasse;'#13#10'A'#13#10'X'#13#10'C'#13#10'end.';
  cAnswer = '{"parsed":true,"unchanged":18,"changes":[' +
    '{"kind":"changed","name":"TKasse.Buchen","added":12,"removed":4,"oldFrom":2,"oldTo":4,"old":[1,1,2,4],' +
    '"newFrom":2,"newTo":4,"new":[1,1,2,4]},' +
    '{"kind":"added","name":"TKasse.Storno","newFrom":3,"newTo":3,"new":[3,3]},' +
    '{"kind":"removed","name":"TKasse.Alt","oldFrom":3,"oldTo":3,"old":[3,3]},' +
    '{"kind":"moved","name":"TKasse.Free"},' +
    '{"kind":"movedToUnit","name":"TKasse.ParseBon","targetUnit":"Kasse.Bon.pas","targetName":"TBon.Parse",' +
    '"targetLine":12,"bodyChanged":true},' +
    '{"kind":"renamed","name":"TKasse.Neu","oldName":"TKasse.Create2","added":1,"removed":1},' +
    '{"kind":"identifierRenamed","name":"FTimeout","oldName":"FTimeout","newName":"FTimeoutMs","places":7}]}';

function Versions(const AOld, ANew: string): TAtlasStructureVersions;
begin
  Result.Old.Caption := 'r1482';
  Result.Old.FileName := 'Kasse.pas';
  Result.Old.Text := AOld;
  Result.New.Caption := 'Lokal';
  Result.New.FileName := 'Kasse.pas';
  Result.New.Text := ANew;
end;

function Sample: TAtlasStructureAnswer;
begin
  Assert.IsTrue(TAtlasStructureCompareView.Parse(cAnswer, Result));
end;

/// <summary>Block AFirst bis ALast; ohne Zeilen, wenn AFirst 0 ist.</summary>
function Block(AFirst, ALast: Integer): TArray<TAtlasStructureLines>;
begin
  Result := nil;
  if AFirst > 0 then
  begin
    SetLength(Result, 1);
    Result[0].First := AFirst;
    Result[0].Last := ALast;
  end;
end;

/// <summary>Änderung AKind mit den Zeilen AOldFirst bis AOldLast und ANewFirst bis ANewLast; 0 = keine.</summary>
function Change(AKind: TAtlasStructureChangeKind; AOldFirst, AOldLast, ANewFirst, ANewLast: Integer):
  TAtlasStructureChange;
begin
  Result := Default(TAtlasStructureChange);
  Result.Kind := AKind;
  Result.Name := 'Buchen';
  Result.OldLines := Block(AOldFirst, AOldLast);
  Result.NewLines := Block(ANewFirst, ANewLast);
  Result.OldLine := AOldFirst;
  Result.NewLine := ANewFirst;
end;

/// <summary>ACount Zeilen „Zeile n“, dahinter ALast.</summary>
function ManyLines(ACount: Integer; const ALast: string): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, ACount + 1);
  for mIndex := 0 to ACount - 1 do
  begin
    mLines[mIndex] := 'Zeile ' + mIndex.ToString;
  end;
  mLines[ACount] := ALast;
  Result := string.Join(#13#10, mLines);
end;

/// <summary>Zeilen der Einzelheiten ohne Titel und Leerzeile.</summary>
function Body(const ADetails: string): string;
begin
  Result := string.Join('|', Copy(ADetails.Split([sLineBreak]), 2, MaxInt));
end;

{ TAtlasStructureViewTests }

procedure TAtlasStructureViewTests.SetUp;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasStructureViewTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasStructureViewTests.ArgumentsCarryBothVersionsAndUnits;
var
  mUnit: TAtlasStructureUnit;
  mList: TJSONArray;
  mItem: TJSONObject;
  mUnits: TArray<TJSONObject>;
begin
  mUnit.FileName := 'Kasse.Bon.pas';
  mUnit.OldText := '';
  mUnit.NewText := 'unit Bon;';
  mList := TJSONObject.ParseJSONValue(TAtlasStructureCompareView.Arguments(Versions('Größe', 'neu'), [mUnit])) as
    TJSONArray;
  try
    mItem := mList.Items[0] as TJSONObject;
    Assert.AreEqual(#$FEFF + 'Größe',
      TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(TJsonRead.Text(mItem, 'old'))));
    mUnits := TJsonRead.Objects(mItem, 'units');
    Assert.AreEqual(1, Integer(Length(mUnits)));
    Assert.AreEqual('Kasse.Bon.pas', TJsonRead.Text(mUnits[0], 'file'));
    Assert.AreEqual(#$FEFF + 'unit Bon;',
      TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(TJsonRead.Text(mUnits[0], 'new'))));
  finally
    mList.Free;
  end;
end;

procedure TAtlasStructureViewTests.ParsesEveryKind;
var
  mAnswer: TAtlasStructureAnswer;
  mIndex: Integer;
begin
  mAnswer := Sample;
  Assert.IsTrue(mAnswer.Parsed);
  Assert.AreEqual(18, mAnswer.Unchanged);
  Assert.AreEqual(Ord(High(TAtlasStructureChangeKind)), Integer(High(mAnswer.Changes)));
  for mIndex := 0 to High(mAnswer.Changes) do
  begin
    Assert.AreEqual(mIndex, Integer(Ord(mAnswer.Changes[mIndex].Kind)));
  end;
  Assert.AreEqual(12, mAnswer.Changes[0].AddedLines);
  Assert.AreEqual(4, mAnswer.Changes[0].RemovedLines);
  Assert.AreEqual(2, Integer(Length(mAnswer.Changes[0].OldLines)));
  Assert.AreEqual(2, mAnswer.Changes[0].OldLines[1].First);
  Assert.AreEqual(4, mAnswer.Changes[0].NewLines[1].Last);
  Assert.AreEqual(2, mAnswer.Changes[0].NewLine);
end;

procedure TAtlasStructureViewTests.ReportsSyntaxErrorAndBrokenAnswer;
var
  mAnswer: TAtlasStructureAnswer;
begin
  Assert.IsTrue(TAtlasStructureCompareView.Parse('{"parsed":false,"unchanged":0,"changes":[]}', mAnswer));
  Assert.IsFalse(mAnswer.Parsed);
  Assert.IsFalse(TAtlasStructureCompareView.Parse('', mAnswer));
  Assert.IsFalse(TAtlasStructureCompareView.Parse('{"error":"x"}', mAnswer));
end;

procedure TAtlasStructureViewTests.CellsNameElementAndChange;

  procedure Check(AIndex: Integer; const AMark, AName, AText: string);
  var
    mCells: TArray<string>;
  begin
    mCells := TAtlasStructureCompareView.Cells(Sample.Changes[AIndex]);
    Assert.AreEqual(AMark, mCells[0]);
    Assert.AreEqual(AName, mCells[1]);
    Assert.AreEqual(AText, mCells[2]);
  end;

begin
  Check(0, '~', 'TKasse.Buchen', 'geändert (+12 −4)');
  Check(1, '+', 'TKasse.Storno', 'neu');
  Check(2, '−', 'TKasse.Alt', 'entfernt');
  Check(3, '↕', 'TKasse.Free', 'in der Datei verschoben');
  Check(5, '✎', 'TKasse.Create2 → TKasse.Neu', 'umbenannt (+1 −1)');
  Check(6, '✎', 'FTimeout → FTimeoutMs', 'nur umbenannt, 7 Stellen');
end;

procedure TAtlasStructureViewTests.MovedElementNamesItsUnitAndBody;
var
  mChange: TAtlasStructureChange;
begin
  mChange := Sample.Changes[4];
  Assert.AreEqual('verschoben nach Kasse.Bon.pas als TBon.Parse, Rumpf geändert',
    TAtlasStructureCompareView.Cells(mChange)[2]);
  mChange.TargetName := mChange.Name;
  mChange.BodyChanged := False;
  mChange.TargetUnit := 'Src/Kasse.Bon.pas';
  Assert.AreEqual('verschoben nach Kasse.Bon.pas, Rumpf gleich', TAtlasStructureCompareView.Cells(mChange)[2]);
end;

procedure TAtlasStructureViewTests.SearchFindsNameAndKind;
begin
  Assert.AreEqual(7, Integer(Length(TAtlasStructureCompareView.Matching(Sample.Changes, ' '))));
  Assert.AreEqual(1, Integer(Length(TAtlasStructureCompareView.Matching(Sample.Changes, 'timeoutms'))));
  Assert.AreEqual(2, Integer(Length(TAtlasStructureCompareView.Matching(Sample.Changes, 'verschoben'))));
  Assert.AreEqual(0, Integer(Length(TAtlasStructureCompareView.Matching(Sample.Changes, 'fehlt'))));
end;

procedure TAtlasStructureViewTests.OverloadsHaveDifferentKeys;
begin
  Assert.AreNotEqual(TAtlasStructureCompareView.Key(Change(TAtlasStructureChangeKind.Changed, 2, 4, 2, 4)),
    TAtlasStructureCompareView.Key(Change(TAtlasStructureChangeKind.Changed, 8, 9, 8, 9)));
end;

procedure TAtlasStructureViewTests.SummaryCountsChangesAndUnchanged;
var
  mAnswer: TAtlasStructureAnswer;
begin
  mAnswer := Sample;
  Assert.AreEqual('7 Änderungen · 18 unverändert, ausgeblendet', TAtlasStructureCompareView.Summary(mAnswer));
  mAnswer.Unchanged := 0;
  mAnswer.Changes := Copy(mAnswer.Changes, 0, 1);
  Assert.AreEqual('1 Änderung', TAtlasStructureCompareView.Summary(mAnswer));
  mAnswer.Changes := nil;
  Assert.AreEqual('Keine Änderungen am Inhalt', TAtlasStructureCompareView.Summary(mAnswer));
end;

procedure TAtlasStructureViewTests.HeadingNamesFileAndVersions;
var
  mVersions: TAtlasStructureVersions;
begin
  mVersions := Versions('', '');
  mVersions.New.FileName := 'Src/Kasse.Main.pas';
  Assert.AreEqual('Kasse.Main.pas · r1482 ↔ Lokal', TAtlasStructureCompareView.Heading(mVersions));
  mVersions.New.FileName := '';
  Assert.AreEqual('Kasse.pas · r1482 ↔ Lokal', TAtlasStructureCompareView.Heading(mVersions));
end;

procedure TAtlasStructureViewTests.ComparesOnlyPascalFiles;
var
  mVersions: TAtlasStructureVersions;
begin
  mVersions := Versions('', '');
  mVersions.Old.FileName := 'Kasse.pas.~12~';
  Assert.IsTrue(TAtlasStructureCompareView.CanCompare(mVersions));
  mVersions.New.FileName := 'Kasse.dfm';
  Assert.IsFalse(TAtlasStructureCompareView.CanCompare(mVersions));
end;

procedure TAtlasStructureViewTests.DetailsShowOnlyTheElement;
var
  mDetails: string;
begin
  mDetails := TAtlasStructureCompareView.Details(Versions(cOldText, cNewText),
    Change(TAtlasStructureChangeKind.Changed, 2, 4, 2, 4));
  Assert.IsTrue(mDetails.StartsWith('Zeilenunterschied von Buchen'));
  Assert.AreEqual('  A|- B|+ X|  C', Body(mDetails));
end;

procedure TAtlasStructureViewTests.DetailsOfAddedAndRemovedElement;
begin
  Assert.AreEqual('+ X', Body(TAtlasStructureCompareView.Details(Versions(cOldText, cNewText),
    Change(TAtlasStructureChangeKind.Added, 0, 0, 3, 3))));
  Assert.AreEqual('- B', Body(TAtlasStructureCompareView.Details(Versions(cOldText, cNewText),
    Change(TAtlasStructureChangeKind.Removed, 3, 3, 0, 0))));
end;

procedure TAtlasStructureViewTests.DetailsSummarizeLongEqualRuns;
begin
  Assert.AreEqual('… 7 gleiche Zeilen|  Zeile 7|  Zeile 8|  Zeile 9|- alt|+ neu',
    Body(TAtlasStructureCompareView.Details(Versions(ManyLines(10, 'alt'), ManyLines(10, 'neu')),
    Change(TAtlasStructureChangeKind.Changed, 1, 11, 1, 11))));
  // Vier gleiche Zeilen davor: Für eine einzelne lohnt keine Zusammenfassung.
  Assert.AreEqual('  Zeile 0|  Zeile 1|  Zeile 2|  Zeile 3|- alt|+ neu',
    Body(TAtlasStructureCompareView.Details(Versions(ManyLines(4, 'alt'), ManyLines(4, 'neu')),
    Change(TAtlasStructureChangeKind.Changed, 1, 5, 1, 5))));
end;

procedure TAtlasStructureViewTests.DetailsOfRenamedIdentifierListItsPlaces;
var
  mChange: TAtlasStructureChange;
  mDetails: string;
begin
  mChange := Sample.Changes[6];
  mDetails := TAtlasStructureCompareView.Details(Versions('',
    '  FTimeoutMs: Integer;'#13#10'  FTimeoutMsMax: Integer;'#13#10'  Wait(ftimeoutms);'), mChange);
  Assert.IsTrue(mDetails.StartsWith('Stellen von FTimeout → FTimeoutMs'));
  Assert.AreEqual('     1  FTimeoutMs: Integer;|     3  Wait(ftimeoutms);', Body(mDetails));
end;

procedure TAtlasStructureViewTests.PlaceIsTheElementInTheNewVersion;
var
  mPlace: TAtlasStructurePlace;
begin
  Assert.IsTrue(TAtlasStructureCompareView.TryPlace(Versions(cOldText, cNewText), Sample.Changes[0], mPlace));
  Assert.AreEqual('Kasse.pas', mPlace.FileName);
  Assert.AreEqual(2, mPlace.Line);
  Assert.IsFalse(TAtlasStructureCompareView.TryPlace(Versions(cOldText, cNewText), Sample.Changes[2], mPlace),
    'entfernt: im neuen Stand gibt es keine Stelle');
end;

procedure TAtlasStructureViewTests.PlaceOfRenamedIdentifierIsItsFirstUse;
var
  mPlace: TAtlasStructurePlace;
begin
  Assert.IsTrue(TAtlasStructureCompareView.TryPlace(Versions('',
    'type'#13#10'  FTimeoutMsMax: Integer;'#13#10'  FTimeoutMs: Integer;'#13#10'  Wait(FTimeoutMs);'),
    Sample.Changes[6], mPlace));
  Assert.AreEqual('Kasse.pas', mPlace.FileName);
  Assert.AreEqual(3, mPlace.Line);
end;

procedure TAtlasStructureViewTests.PlaceOfMovedElementIsInItsNewUnit;
var
  mPlace: TAtlasStructurePlace;
begin
  Assert.IsTrue(TAtlasStructureCompareView.TryPlace(Versions(cOldText, cNewText), Sample.Changes[4], mPlace));
  Assert.AreEqual('Kasse.Bon.pas', mPlace.FileName);
  Assert.AreEqual(12, mPlace.Line);
end;

procedure TAtlasStructureViewTests.EqualLinesAreSaid;
begin
  Assert.AreEqual('Die Zeilen sind gleich.', Body(TAtlasStructureCompareView.Details(Versions(cOldText, cOldText),
    Change(TAtlasStructureChangeKind.Moved, 2, 4, 2, 4))));
  Assert.AreEqual('Die Zeilen sind gleich.', TAtlasStructureCompareView.WholeDiff(Versions(cOldText, cOldText)));
end;

procedure TAtlasStructureViewTests.WholeDiffShowsTheFile;
begin
  Assert.AreEqual(string.Join(sLineBreak, TArray<string>.Create('  unit Kasse;', '  A', '- B', '+ X', '  C',
    '  end.')), TAtlasStructureCompareView.WholeDiff(Versions(cOldText, cNewText)));
end;

procedure TAtlasStructureViewTests.WholeDiffOfLargeUnitIsFast;
const
  cLines = 10000;
  cLimitMs = 2000;
var
  mWatch: TStopwatch;
  mDiff: string;
begin
  // Läuft im Hauptthread, wenn sich ein Stand nicht parsen lässt: Die IDE muss bedienbar bleiben.
  mWatch := TStopwatch.StartNew;
  mDiff := TAtlasStructureCompareView.WholeDiff(Versions(ManyLines(cLines, 'alt'),
    ManyLines(cLines, 'neu').Replace('Zeile 5000', 'Anders')));
  mWatch.Stop;
  Assert.IsTrue(mDiff.Contains('+ Anders'));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, mWatch.ElapsedMilliseconds.ToString + ' ms');
end;

procedure TAtlasStructureViewTests.ChangeNamesMoveAndPlace;

  procedure Check(const AFields, AText: string);
  var
    mAnswer: TAtlasStructureAnswer;
  begin
    Assert.IsTrue(TAtlasStructureCompareView.Parse('{"parsed":true,"changes":[{"name":"A",' + AFields + '}]}',
      mAnswer), AFields);
    Assert.AreEqual(AText, TAtlasStructureCompareView.Cells(mAnswer.Changes[0])[2]);
  end;

begin
  Check('"kind":"changed","added":2,"relocated":true', 'geändert und in der Datei verschoben (+2 −0)');
  Check('"kind":"renamed","added":2,"removed":1,"relocated":true',
    'umbenannt und in der Datei verschoben (+2 −1)');
  Check('"kind":"changed","added":2,"place":"public","oldPlace":"private"', 'geändert (+2 −0), private → public');
  Check('"kind":"changed","place":"public","oldPlace":"private"', 'private → public');
end;

procedure TAtlasStructureViewTests.OtherParametersShowBothNames;
var
  mChange: TAtlasStructureChange;
begin
  mChange := Change(TAtlasStructureChangeKind.Changed, 2, 4, 2, 4);
  mChange.Name := 'Buchen(Integer, string)';
  mChange.OldName := 'Buchen(Integer)';
  Assert.AreEqual('Buchen(Integer) → Buchen(Integer, string)', TAtlasStructureCompareView.Cells(mChange)[1]);
end;

procedure TAtlasStructureViewTests.DetailsShowEveryBlock;
var
  mChange: TAtlasStructureChange;
begin
  mChange := Change(TAtlasStructureChangeKind.Changed, 3, 4, 3, 4);
  mChange.OldLines := Block(1, 1) + mChange.OldLines;
  mChange.NewLines := Block(1, 1) + mChange.NewLines;
  Assert.AreEqual('  unit Kasse;|- B|+ X|  C', Body(TAtlasStructureCompareView.Details(Versions(cOldText, cNewText),
    mChange)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStructureViewTests);

end.
