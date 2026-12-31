unit Atlas.IDE.Tests.Testing.Internals.MutantSuggest.Tests;

// Testvorschlag zu einer überlebenden Mutante (#2406): die Mutante der Zeile wählen (überlebt vor ohne Abdeckung,
// erkannte nie), die Anfrage an den Server bauen und die Antwort mit Titel und Hinweis lesen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasMutantSuggestTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PicksTheSurvivorOfTheLine;
    [Test]
    procedure SurvivorBeatsUncovered;
    [Test]
    procedure UncoveredWhenNothingSurvived;
    [Test]
    procedure KilledAndOtherLinesGiveNothing;
    [Test]
    procedure RequestHasUriAndMutant;
    [Test]
    procedure ParsesValuesWithTitle;
    [Test]
    procedure ParsesScaffoldWithHint;
    [Test]
    procedure NullIsNoSuggestion;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggest,
  Atlas.IDE.Tests.Testing.Internals.MutationResults;

const
  cValues = '{"uri":"file:///C:/P/Rabatt.pas","routine":"Rabatt","resultType":"Integer","line":3,' +
    '"truncated":false,"mutant":"Zeile 6: >= durch >","kind":"values",' +
    '"parameters":[{"name":"ABetrag","type":"Integer","kind":"ordinal","neutral":"0"}],' +
    '"cases":[{"parameter":0,"value":"100","reason":"ABetrag >= 100","line":6,"testCase":true,"values":["100"]}]}';
  cScaffold = '{"uri":"file:///C:/P/Rabatt.pas","routine":"Rabatt","resultType":"","line":3,"truncated":false,' +
    '"mutant":"Zeile 8: Aufruf entfernt","kind":"scaffold","hint":"Kein Wert bestimmbar: Gerüst mit neutralen Werten.",' +
    '"parameters":[{"name":"AMenge","type":"Integer","kind":"ordinal","neutral":"0"}],' +
    '"cases":[{"parameter":0,"value":"0","reason":"Gerüst","line":8,"testCase":true,"values":["0"]}]}';

function Outcome(AStatus: TAtlasMutationStatus; const AOriginal, AReplacement: string): TAtlasMutationOutcome;
begin
  Result := Default(TAtlasMutationOutcome);
  Result.OperatorId := 'boundary';
  Result.Original := AOriginal;
  Result.Replacement := AReplacement;
  Result.Status := AStatus;
end;

function Mark(ALine: Integer; const AOutcomes: TArray<TAtlasMutationOutcome>): TAtlasMutationLineMark;
begin
  Result := Default(TAtlasMutationLineMark);
  Result.Line := ALine;
  Result.Outcomes := AOutcomes;
end;

{ TAtlasMutantSuggestTests }

procedure TAtlasMutantSuggestTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasMutantSuggestTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasMutantSuggestTests.PicksTheSurvivorOfTheLine;
var
  mMarks: TArray<TAtlasMutationLineMark>;
  mPicked: TAtlasMutationOutcome;
begin
  mMarks := [Mark(4, [Outcome(TAtlasMutationStatus.Survived, '<', '<=')]),
    Mark(6, [Outcome(TAtlasMutationStatus.Killed, '>=', '<'), Outcome(TAtlasMutationStatus.Survived, '>=', '>')])];
  Assert.IsTrue(TAtlasMutantSuggest.Pick(mMarks, 6, mPicked));
  Assert.AreEqual('>', mPicked.Replacement);
end;

procedure TAtlasMutantSuggestTests.SurvivorBeatsUncovered;
var
  mMarks: TArray<TAtlasMutationLineMark>;
  mPicked: TAtlasMutationOutcome;
begin
  mMarks := [Mark(6, [Outcome(TAtlasMutationStatus.NoCoverage, '>=', '<'),
    Outcome(TAtlasMutationStatus.Survived, '>=', '>')])];
  Assert.IsTrue(TAtlasMutantSuggest.Pick(mMarks, 6, mPicked));
  Assert.AreEqual('>', mPicked.Replacement, 'überlebt geht vor ohne Abdeckung');
end;

procedure TAtlasMutantSuggestTests.UncoveredWhenNothingSurvived;
var
  mMarks: TArray<TAtlasMutationLineMark>;
  mPicked: TAtlasMutationOutcome;
begin
  mMarks := [Mark(6, [Outcome(TAtlasMutationStatus.Killed, '>=', '>'),
    Outcome(TAtlasMutationStatus.NoCoverage, '>=', '<'), Outcome(TAtlasMutationStatus.NoCoverage, '>=', '=')])];
  Assert.IsTrue(TAtlasMutantSuggest.Pick(mMarks, 6, mPicked));
  Assert.AreEqual('<', mPicked.Replacement, 'die erste ohne Abdeckung');
end;

procedure TAtlasMutantSuggestTests.KilledAndOtherLinesGiveNothing;
var
  mMarks: TArray<TAtlasMutationLineMark>;
  mPicked: TAtlasMutationOutcome;
begin
  mMarks := [Mark(6, [Outcome(TAtlasMutationStatus.Killed, '>=', '>'),
    Outcome(TAtlasMutationStatus.TimedOut, '>=', '<')]), Mark(9, [Outcome(TAtlasMutationStatus.Survived, '<', '<=')])];
  Assert.IsFalse(TAtlasMutantSuggest.Pick(mMarks, 6, mPicked), 'alle erkannt');
  Assert.AreEqual('', mPicked.Original, 'leer, wenn nichts gewählt');
  Assert.IsFalse(TAtlasMutantSuggest.Pick(mMarks, 3, mPicked), 'keine Marke in der Zeile');
  Assert.IsFalse(TAtlasMutantSuggest.Pick(nil, 6, mPicked), 'ohne Marken');
end;

procedure TAtlasMutantSuggestTests.RequestHasUriAndMutant;
var
  mArguments: TJSONArray;
  mMutant: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue(TAtlasMutantSuggest.RequestJson('file:///C:/P/Rabatt.pas',
    Outcome(TAtlasMutationStatus.Survived, '>=', '>'), 6)) as TJSONArray;
  try
    Assert.AreEqual(2, Integer(mArguments.Count));
    Assert.AreEqual('file:///C:/P/Rabatt.pas', mArguments.Items[0].Value);
    mMutant := mArguments.Items[1] as TJSONObject;
    Assert.AreEqual('boundary', mMutant.GetValue('operator').Value);
    Assert.AreEqual('>=', mMutant.GetValue('original').Value);
    Assert.AreEqual('>', mMutant.GetValue('replacement').Value);
    Assert.AreEqual('6', mMutant.GetValue('line').Value);
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasMutantSuggestTests.ParsesValuesWithTitle;
var
  mSuggestion: TAtlasBoundarySuggestion;
begin
  Assert.IsTrue(TAtlasMutantSuggest.Parse(cValues, mSuggestion));
  Assert.AreEqual('Rabatt', mSuggestion.Routine);
  Assert.AreEqual('Test für überlebende Mutante: Zeile 6: >= durch >', mSuggestion.Title);
  Assert.AreEqual('', mSuggestion.Hint);
  Assert.AreEqual(1, Integer(Length(mSuggestion.Cases)));
end;

procedure TAtlasMutantSuggestTests.ParsesScaffoldWithHint;
var
  mSuggestion: TAtlasBoundarySuggestion;
begin
  Assert.IsTrue(TAtlasMutantSuggest.Parse(cScaffold, mSuggestion));
  Assert.AreEqual('Kein Wert bestimmbar: Gerüst mit neutralen Werten.', mSuggestion.Hint);
  Assert.AreEqual('Test für überlebende Mutante: Zeile 8: Aufruf entfernt', mSuggestion.Title);
end;

procedure TAtlasMutantSuggestTests.NullIsNoSuggestion;
var
  mSuggestion: TAtlasBoundarySuggestion;
begin
  Assert.IsFalse(TAtlasMutantSuggest.Parse('null', mSuggestion), 'die Mutante gibt es nicht mehr');
  Assert.IsFalse(TAtlasMutantSuggest.Parse('', mSuggestion));
end;

end.
