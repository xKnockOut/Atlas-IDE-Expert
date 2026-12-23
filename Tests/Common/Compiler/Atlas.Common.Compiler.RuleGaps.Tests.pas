unit Atlas.Common.Compiler.RuleGaps.Tests;

// Tests der Regellücken (#3933): Compilermeldungen ohne passenden Atlas-Befund finden, im Speicher zusammenführen
// (90 Tage) und nach Code gruppieren.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleGapsTests = class
  public
    /// <summary>Meldung mit Regel, aber ohne Befund: Lücke mit Stelle, Ausschnitt, Version und Datum.</summary>
    [Test]
    procedure MessageWithoutFindingIsGap;
    /// <summary>Die Lücke nennt die Produktnummer, auch wenn der Bau die BDS-Version angibt.</summary>
    [Test]
    procedure DelphiVersionIsProductNumber;
    /// <summary>Befund einer zugeordneten Regel im Zeilenfenster derselben Datei deckt die Meldung.</summary>
    [Test]
    procedure FindingOfMappedRuleCoversMessage;
    /// <summary>Befund einer anderen Regel, außerhalb des Fensters oder in anderer Datei deckt nicht.</summary>
    [Test]
    procedure OtherRuleLineOrFileLeavesGap;
    /// <summary>Stelle seit dem Prüflauf verschoben: der Befund an der neuen Zeile (LineNow) deckt.</summary>
    [Test]
    procedure MovedSiteIsCoveredAtLineNow;
    /// <summary>Meldung am Ende einer Funktion (W1035): der Befund am Kopf (RoutineLine) deckt.</summary>
    [Test]
    procedure FindingAtRoutineCoversMessageAtItsEnd;
    /// <summary>Meldungen zu XML-Kommentaren stehen in dcc an fremden Zeilen: Jeder Befund der Regel in der Datei
    /// deckt.</summary>
    [Test]
    procedure DocCommentMessageIsCoveredAnywhereInFile;
    /// <summary>W1033 steht in dcc am Ende der Package-Datei.</summary>
    [Test]
    procedure PackageMessageIsCoveredAnywhereInFile;
    /// <summary>Die Lücke nennt die Zeile, in der die Stelle jetzt steht; dort steht auch ihr Ausschnitt.</summary>
    [Test]
    procedure MovedSiteIsStoredAtLineNow;
    /// <summary>Code ohne Regel (unbekannt): immer eine Lücke, auch mit Befund an der Stelle.</summary>
    [Test]
    procedure UnknownCodeIsGap;
    /// <summary>Ausgenommene Codes, Folgefehler und Meldungen ohne Datei sind keine Lücken.</summary>
    [Test]
    procedure ExemptFollowUpAndNoFileAreSkipped;
    /// <summary>Zusammenführen: ältere als 90 Tage fallen weg, gleiche Stelle wird durch die neue ersetzt.</summary>
    [Test]
    procedure MergeDropsOldAndReplacesSameSite;
    /// <summary>Zeile seit dem letzten Bau verschoben: Der jüngste Bau ersetzt alle Stellen desselben Codes in
    /// derselben Datei; andere Codes, andere Dateien gleichen Namens bleiben.</summary>
    [Test]
    procedure MergeReplacesCodeOfSameFile;
    /// <summary>Eine Meldung, die jetzt ein Befund deckt, nimmt die alte Lücke mit; eine nicht verglichene nicht.
    /// </summary>
    [Test]
    procedure MergeDropsCoveredSites;
    /// <summary>Verglichen: je Code und Datei ein Eintrag, ohne Folgefehler und Meldungen ohne Datei.</summary>
    [Test]
    procedure ComparedNamesCodesAndFiles;
    /// <summary>Entfernen: genau die Stelle, ohne Datei alle Lücken des Codes.</summary>
    [Test]
    procedure WithoutDropsSiteOrCode;
    /// <summary>Dieselbe Meldung an derselben Stelle zweimal im Bau (z. B. zwei Plattformen) zählt einmal.</summary>
    [Test]
    procedure RepeatedMessageCountsOnce;
    /// <summary>Nur eine Meldung mit Regel, Datei und ohne Vorgänger kann ein Befund decken.</summary>
    [Test]
    procedure NeedsFindingsOnlyWithMappedRule;
    /// <summary>Gruppen je Code, nach Anzahl absteigend; Zuletzt, Delphi und Beispiel aus dem jüngsten Eintrag.
    /// </summary>
    [Test]
    procedure GroupsByCodeSortedByCount;
    /// <summary>Alle Lücken eines Baus haben dasselbe Datum: Dann ordnen Datei, Zeile und Text, das Beispiel ist
    /// das der ersten Stelle.</summary>
    [Test]
    procedure SameDateSitesAreSortedByPlace;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.RuleGaps;

const
  cNow = 46000.5;

function Explanation(const ACode, AFile: string; ALine: Integer; const ARules: TArray<string>):
  TCompilerExplanation;
begin
  Result := Default(TCompilerExplanation);
  Result.Message.Code := ACode;
  Result.Message.Text := 'Text zu ' + ACode;
  Result.Message.FileName := AFile;
  Result.Message.Line := ALine;
  Result.SourceLine := 'Foo(Bar);';
  Result.Rules := ARules;
end;

function Finding(const AFile: string; ALine: Integer; const ARule: string): TRuleGapFinding;
begin
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.RuleId := ARule;
end;

function Gap(const ACode, AFile: string; ALine: Integer; ADate: TDateTime): TRuleGap;
begin
  Result := Default(TRuleGap);
  Result.Code := ACode;
  Result.Text := 'Text ' + ACode + ' ' + IntToStr(ALine);
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.Date := ADate;
end;

function CompareOne(const AExplanation: TCompilerExplanation; const AFindings: TArray<TRuleGapFinding>):
  TArray<TRuleGap>;
begin
  Result := TRuleGaps.Compare(TArray<TCompilerExplanation>.Create(AExplanation), AFindings, '12', cNow);
end;

{ TRuleGapsTests }

procedure TRuleGapsTests.MessageWithoutFindingIsGap;
var
  mGaps: TArray<TRuleGap>;
begin
  mGaps := CompareOne(Explanation('E2010', 'C:\Src\Main.pas', 12, ['type-mismatch']), nil);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(mGaps)));
  Assert.AreEqual('E2010', mGaps[0].Code);
  Assert.AreEqual('Text zu E2010', mGaps[0].Text);
  Assert.AreEqual('C:\Src\Main.pas', mGaps[0].FileName);
  Assert.AreEqual(12, mGaps[0].Line);
  Assert.AreEqual('Foo(Bar);', mGaps[0].Snippet);
  Assert.AreEqual('12', mGaps[0].DelphiVersion);
  Assert.AreEqual(Double(cNow), Double(mGaps[0].Date), 0.0001);
end;

procedure TRuleGapsTests.DelphiVersionIsProductNumber;
begin
  Assert.AreEqual('13', TRuleGaps.Compare([Explanation('E9999', 'C:\Src\Main.pas', 12, nil)], nil, '37.0',
    cNow)[0].DelphiVersion);
end;

procedure TRuleGapsTests.FindingOfMappedRuleCoversMessage;
begin
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(Explanation('E2010', 'C:\Src\Main.pas', 12,
    ['overload-resolution', 'type-mismatch']), [Finding('/home/ci/src/main.pas', 14, 'type-mismatch')]))));
end;

procedure TRuleGapsTests.OtherRuleLineOrFileLeavesGap;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := Explanation('E2010', 'C:\Src\Main.pas', 12, ['type-mismatch']);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(CompareOne(mExplanation,
    [Finding('C:\Src\Main.pas', 12, 'line-length')]))), 'andere Regel');
  Assert.AreEqual(NativeInt(1), NativeInt(Length(CompareOne(mExplanation,
    [Finding('C:\Src\Main.pas', 15, 'type-mismatch')]))), 'außerhalb des Fensters');
  Assert.AreEqual(NativeInt(1), NativeInt(Length(CompareOne(mExplanation,
    [Finding('C:\Src\Other.pas', 12, 'type-mismatch')]))), 'andere Datei');
end;

procedure TRuleGapsTests.MovedSiteIsCoveredAtLineNow;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := Explanation('E2010', 'C:\Src\Main.pas', 12, ['type-mismatch']);
  mExplanation.LineNow := 40;
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(mExplanation,
    [Finding('C:\Src\Main.pas', 40, 'type-mismatch')]))));
end;

procedure TRuleGapsTests.FindingAtRoutineCoversMessageAtItsEnd;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := Explanation('W1035', 'C:\Src\Main.pas', 60, ['result-not-set']);
  mExplanation.RoutineLine := 12;
  Assert.AreEqual(0, Integer(Length(CompareOne(mExplanation, [Finding('C:\Src\Main.pas', 12, 'result-not-set')]))));
  Assert.AreEqual(1, Integer(Length(CompareOne(mExplanation, [Finding('C:\Src\Main.pas', 30, 'result-not-set')]))),
    'andere Funktion');
end;

procedure TRuleGapsTests.DocCommentMessageIsCoveredAnywhereInFile;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := Explanation('W1206', 'C:\Src\Main.pas', 210, ['xmldoc-mismatch']);
  Assert.AreEqual(0, Integer(Length(CompareOne(mExplanation, [Finding('C:\Src\Main.pas', 12, 'xmldoc-mismatch')]))));
  Assert.AreEqual(1, Integer(Length(CompareOne(mExplanation, [Finding('C:\Src\Other.pas', 12, 'xmldoc-mismatch')]))),
    'andere Datei');
end;

procedure TRuleGapsTests.PackageMessageIsCoveredAnywhereInFile;
begin
  // Echte Ausgabe: dcc nennt Zeile 16 der 14 Zeilen langen .dpk, die Regel meldet am Eintrag in contains.
  Assert.AreEqual(0, Integer(Length(CompareOne(Explanation('W1033', 'C:\Src\CmW1033.dpk', 16,
    ['implicit-package-import']), [Finding('C:\Src\CmW1033.dpk', 12, 'implicit-package-import')]))));
end;

procedure TRuleGapsTests.MovedSiteIsStoredAtLineNow;
var
  mExplanation: TCompilerExplanation;
begin
  mExplanation := Explanation('E9999', 'C:\Src\Main.pas', 12, nil);
  mExplanation.LineNow := 40;
  Assert.AreEqual(40, CompareOne(mExplanation, nil)[0].Line);
end;

procedure TRuleGapsTests.UnknownCodeIsGap;
begin
  Assert.AreEqual(NativeInt(1), NativeInt(Length(CompareOne(Explanation('E9999', 'C:\Src\Main.pas', 12, nil),
    [Finding('C:\Src\Main.pas', 12, 'type-mismatch')]))));
end;

procedure TRuleGapsTests.ExemptFollowUpAndNoFileAreSkipped;
var
  mFollowUp: TCompilerExplanation;
begin
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(Explanation('F2613', 'C:\Src\Main.pas', 3, nil), nil))),
    'Unit nicht gefunden');
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(Explanation('F1026', 'C:\Src\Main.pas', 3, nil), nil))),
    'Datei nicht gefunden');
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(Explanation('F2063', 'C:\Src\Main.pas', 3, nil), nil))),
    'nennt nur, dass eine andere Unit Fehler hat');
  mFollowUp := Explanation('E2250', 'C:\Src\Main.pas', 12, nil);
  mFollowUp.FollowUpOf := 'E2003';
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(mFollowUp, nil))), 'Folgefehler');
  Assert.AreEqual(NativeInt(0), NativeInt(Length(CompareOne(Explanation('E2010', '', 0, nil), nil))), 'ohne Datei');
end;

procedure TRuleGapsTests.MergeDropsOldAndReplacesSameSite;
var
  mMerged: TArray<TRuleGap>;
  mNew: TRuleGap;
begin
  mNew := Gap('E2010', 'C:\Src\Main.pas', 12, cNow);
  mMerged := TRuleGaps.Merge([Gap('W1000', 'C:\Src\Old.pas', 5, cNow - 91),
    Gap('E2010', 'c:\src\main.pas', 12, cNow - 10), Gap('H2443', 'C:\Src\Kept.pas', 7, cNow - 89)], [mNew], nil, cNow);
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mMerged)));
  Assert.AreEqual('H2443', mMerged[0].Code);
  Assert.AreEqual('E2010', mMerged[1].Code);
  Assert.AreEqual(Double(cNow), Double(mMerged[1].Date), 0.0001, 'neuere Meldung ersetzt die alte');
end;

procedure TRuleGapsTests.MergeReplacesCodeOfSameFile;
var
  mMerged: TArray<TRuleGap>;
begin
  mMerged := TRuleGaps.Merge([Gap('W1036', 'C:\Src\Main.pas', 12, cNow - 2), Gap('W1036', 'C:\Src\Main.pas', 40,
    cNow - 2), Gap('H2077', 'C:\Src\Main.pas', 12, cNow - 2), Gap('W1036', 'D:\Alt\Main.pas', 12, cNow - 2)],
    [Gap('W1036', 'c:\src\main.pas', 13, cNow)], nil, cNow);
  Assert.AreEqual(3, Integer(Length(mMerged)));
  Assert.AreEqual('H2077', mMerged[0].Code);
  Assert.AreEqual('D:\Alt\Main.pas', mMerged[1].FileName);
  Assert.AreEqual(13, mMerged[2].Line);
end;

procedure TRuleGapsTests.MergeDropsCoveredSites;
var
  mMerged: TArray<TRuleGap>;
begin
  mMerged := TRuleGaps.Merge([Gap('W1036', 'C:\Src\Main.pas', 12, cNow - 2), Gap('W1036', 'C:\Src\Other.pas', 12,
    cNow - 2)], nil, TRuleGaps.Compared([Explanation('W1036', 'c:\src\main.pas', 14, ['possibly-uninitialized'])]),
    cNow);
  Assert.AreEqual(1, Integer(Length(mMerged)));
  Assert.AreEqual('C:\Src\Other.pas', mMerged[0].FileName);
end;

procedure TRuleGapsTests.ComparedNamesCodesAndFiles;
var
  mFollowUp: TCompilerExplanation;
  mCompared: TArray<TRuleGapFileCode>;
begin
  mFollowUp := Explanation('E2250', 'C:\Src\Main.pas', 12, nil);
  mFollowUp.FollowUpOf := 'E2003';
  mCompared := TRuleGaps.Compared(TArray<TCompilerExplanation>.Create(Explanation('W1036', 'C:\Src\Main.pas', 12, nil),
    Explanation('W1036', 'C:\Src\Main.pas', 40, nil), mFollowUp, Explanation('E2010', '', 0, nil)));
  Assert.AreEqual(1, Integer(Length(mCompared)));
  Assert.AreEqual('W1036', mCompared[0].Code);
  Assert.AreEqual('C:\Src\Main.pas', mCompared[0].FileName);
end;

procedure TRuleGapsTests.WithoutDropsSiteOrCode;
var
  mGaps, mRest: TArray<TRuleGap>;
  mCode: TRuleGap;
begin
  mGaps := [Gap('E2010', 'C:\Src\Main.pas', 12, cNow), Gap('E2010', 'C:\Src\Main.pas', 20, cNow),
    Gap('H2443', 'C:\Src\Main.pas', 12, cNow)];
  mRest := TRuleGaps.Without(mGaps, [Gap('E2010', 'C:\Src\Main.pas', 12, 0)]);
  Assert.AreEqual(2, Integer(Length(mRest)));
  Assert.AreEqual(20, mRest[0].Line);
  mCode := Default(TRuleGap);
  mCode.Code := 'e2010';
  mRest := TRuleGaps.Without(mGaps, TArray<TRuleGap>.Create(mCode));
  Assert.AreEqual(1, Integer(Length(mRest)));
  Assert.AreEqual('H2443', mRest[0].Code);
end;

procedure TRuleGapsTests.RepeatedMessageCountsOnce;
var
  mTwice: TCompilerExplanation;
begin
  mTwice := Explanation('E9999', 'C:\Src\Main.pas', 12, nil);
  Assert.AreEqual(2, Integer(Length(TRuleGaps.Compare(TArray<TCompilerExplanation>.Create(mTwice, mTwice,
    Explanation('E9999', 'C:\Src\Main.pas', 13, nil)), nil, '12', cNow))));
end;

procedure TRuleGapsTests.NeedsFindingsOnlyWithMappedRule;
var
  mFollowUp: TCompilerExplanation;
begin
  Assert.IsTrue(TRuleGaps.NeedsFindings(Explanation('E2010', 'C:\Src\Main.pas', 12, ['type-mismatch'])));
  Assert.IsFalse(TRuleGaps.NeedsFindings(Explanation('E9999', 'C:\Src\Main.pas', 12, nil)), 'ohne Regel');
  Assert.IsFalse(TRuleGaps.NeedsFindings(Explanation('E2010', '', 0, ['type-mismatch'])), 'ohne Datei');
  mFollowUp := Explanation('E2250', 'C:\Src\Main.pas', 12, ['overload-resolution']);
  mFollowUp.FollowUpOf := 'E2003';
  Assert.IsFalse(TRuleGaps.NeedsFindings(mFollowUp), 'Folgefehler');
end;

procedure TRuleGapsTests.GroupsByCodeSortedByCount;
var
  mGroups: TArray<TRuleGapGroup>;
  mLatest: TRuleGap;
begin
  mLatest := Gap('E2010', 'C:\Src\B.pas', 20, cNow);
  mLatest.DelphiVersion := '12';
  mGroups := TRuleGaps.Groups([Gap('H2443', 'C:\Src\A.pas', 1, cNow - 1), Gap('E2010', 'C:\Src\A.pas', 2, cNow - 2),
    mLatest, Gap('E2010', 'C:\Src\C.pas', 3, cNow - 3)]);
  Assert.AreEqual(NativeInt(2), NativeInt(Length(mGroups)));
  Assert.AreEqual('E2010', mGroups[0].Code);
  Assert.AreEqual(3, mGroups[0].Count);
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mGroups[0].Gaps)));
  Assert.AreEqual(Double(cNow), Double(mGroups[0].Last), 0.0001);
  Assert.AreEqual('12', mGroups[0].DelphiVersion);
  Assert.AreEqual(mLatest.Text, mGroups[0].Example);
  Assert.AreEqual('H2443', mGroups[1].Code);
  Assert.AreEqual(1, mGroups[1].Count);
end;

procedure TRuleGapsTests.SameDateSitesAreSortedByPlace;
const
  cLines = 20;
var
  mGaps: TArray<TRuleGap>;
  mGroup: TRuleGapGroup;
  mIndex: Integer;
begin
  SetLength(mGaps, 2 * cLines + 2);
  for mIndex := 0 to cLines - 1 do
  begin
    // 7 ist teilerfremd zu 20: jede Zeile einmal, durcheinander.
    mGaps[mIndex] := Gap('E2010', 'C:\Src\B.pas', (mIndex * 7) mod cLines + 1, cNow);
    mGaps[cLines + mIndex] := Gap('E2010', 'c:\src\a.pas', (mIndex * 7) mod cLines + 1, cNow);
  end;
  mGaps[2 * cLines] := Gap('E2010', 'C:\Src\A.pas', 1, cNow);
  mGaps[2 * cLines].Text := 'Anfang';
  mGaps[2 * cLines + 1] := Gap('E2010', 'C:\Src\Z.pas', 99, cNow + 1);
  mGroup := TRuleGaps.Groups(mGaps)[0];
  Assert.AreEqual(99, mGroup.Gaps[0].Line, 'jüngste zuerst');
  Assert.AreEqual('Text E2010 99', mGroup.Example);
  Assert.AreEqual('Anfang', mGroup.Gaps[1].Text, 'gleiche Zeile nach dem Text');
  for mIndex := 0 to cLines - 1 do
  begin
    Assert.AreEqual('c:\src\a.pas', mGroup.Gaps[mIndex + 2].FileName);
    Assert.AreEqual(mIndex + 1, mGroup.Gaps[mIndex + 2].Line);
    Assert.AreEqual('C:\Src\B.pas', mGroup.Gaps[cLines + mIndex + 2].FileName);
    Assert.AreEqual(mIndex + 1, mGroup.Gaps[cLines + mIndex + 2].Line);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleGapsTests);

end.
