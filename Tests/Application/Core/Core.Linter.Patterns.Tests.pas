unit Core.Linter.Patterns.Tests;

// Tests von --suppression-patterns (#2614): Prüfung der Optionen, Vorschläge nach dem Regelkatalog des Laufs,
// Mindestgröße aus --min-pattern-size und die Zählung von Kommentaren und Baseline-Treffern.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TLinterPatternsTests = class
  strict private
    FLanguage: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne --suppression-patterns und mit gültigem Wert ist alles in Ordnung.</summary>
    [Test]
    procedure ValidOptionsHaveNoError;
    /// <summary>Mit --suppression-stats, --metrics oder --todos zusammen ist es ein Fehler.</summary>
    [Test]
    procedure ExclusiveWithOtherReports;
    /// <summary>--min-pattern-size braucht eine ganze Zahl ab 1.</summary>
    [Test]
    procedure MinSizeNeedsAWholeNumber;
    /// <summary>Eine Option, die der Regelkatalog kennt, macht den Vorschlag anwendbar.</summary>
    [Test]
    procedure SuggestionUsesTheCatalogOptions;
    /// <summary>Ohne die Option bleibt ein Vorschlag, die Muster als Fehlalarm zu melden.</summary>
    [Test]
    procedure SuggestionFallsBackToAFalseAlarmReport;
    /// <summary>Eine Pfadausnahme gibt es für jede Regel.</summary>
    [Test]
    procedure ExcludeExistsForEveryRule;
    /// <summary>Die Mindestgröße aus --min-pattern-size gilt; sonst zehn.</summary>
    [Test]
    procedure MinSizeComesFromTheOption;
    /// <summary>Treffer aus der Baseline zählen mit, neue nicht.</summary>
    [Test]
    procedure OnlyUnchangedMarksCount;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Core.CommandLine,
  Atlas.Tests.SourceText,
  Core.Linter.Patterns;

function SetBoundsText: string;
begin
  Result := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin',
    '  SetBounds(Left, Top, 640, 480); // lsp-ignore: magic-number', 'end;', 'end.']);
end;

function RulesWithAllowed: TArray<TFindingRuleInfo>;
begin
  SetLength(Result, 1);
  Result[0] := Default(TFindingRuleInfo);
  Result[0].Id := 'magic-number';
  SetLength(Result[0].Options, 1);
  Result[0].Options[0].Name := 'allowed';
  Result[0].Options[0].DefaultJson := '[0, 1]';
end;

function Options(const AMinSize: string): TCommandLineOptions;
begin
  Result := Default(TCommandLineOptions);
  Result.SuppressionPatterns := True;
  Result.MinPatternSizeText := AMinSize;
end;

function RenderAfter(const AOptions: TCommandLineOptions; const ARules: TArray<TFindingRuleInfo>;
  ACount: Integer): string;
var
  mPatterns: TLinterPatterns;
  I: Integer;
begin
  mPatterns := TLinterPatterns.Create(AOptions, ARules);
  try
    for I := 1 to ACount do
    begin
      mPatterns.Add(Format('Application/Source/Forms/F%d.pas', [I]), SetBoundsText, nil);
    end;
    Result := mPatterns.Render(TFindingsFormat.Json);
  finally
    mPatterns.Free;
  end;
end;

{ TLinterPatternsTests }

procedure TLinterPatternsTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
end;

procedure TLinterPatternsTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

procedure TLinterPatternsTests.ValidOptionsHaveNoError;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := Default(TCommandLineOptions);
  Assert.AreEqual('', TLinterPatterns.OptionError(mOptions));
  Assert.AreEqual('', TLinterPatterns.OptionError(Options('')));
  Assert.AreEqual('', TLinterPatterns.OptionError(Options('3')));
end;

procedure TLinterPatternsTests.ExclusiveWithOtherReports;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := Options('');
  mOptions.SuppressionStats := True;
  Assert.AreNotEqual('', TLinterPatterns.OptionError(mOptions));
  mOptions := Options('');
  mOptions.Metrics := True;
  Assert.AreNotEqual('', TLinterPatterns.OptionError(mOptions));
  mOptions := Options('');
  mOptions.Todos := True;
  Assert.AreNotEqual('', TLinterPatterns.OptionError(mOptions));
end;

procedure TLinterPatternsTests.MinSizeNeedsAWholeNumber;
begin
  Assert.AreEqual('--min-pattern-size needs a whole number from 1; "abc" is not one',
    TLinterPatterns.OptionError(Options('abc')));
  Assert.AreNotEqual('', TLinterPatterns.OptionError(Options('0')));
  Assert.AreNotEqual('', TLinterPatterns.OptionError(Options('-4')));
end;

procedure TLinterPatternsTests.SuggestionUsesTheCatalogOptions;
var
  mJson: string;
begin
  mJson := RenderAfter(Options('3'), RulesWithAllowed, 4);
  Assert.IsTrue(Pos('"kind":"option","option":"allowed","default":"[0, 1]","values":["640"],"applicable":true',
    mJson) > 0, mJson);
end;

procedure TLinterPatternsTests.SuggestionFallsBackToAFalseAlarmReport;
var
  mJson: string;
begin
  mJson := RenderAfter(Options('3'), nil, 4);
  Assert.IsTrue(Pos('"kind":"reportFalseAlarm"', mJson) > 0, mJson);
  Assert.IsTrue(Pos('"applicable":false', mJson) > 0, mJson);
end;

procedure TLinterPatternsTests.ExcludeExistsForEveryRule;
var
  mPatterns: TLinterPatterns;
  mText: string;
  I: Integer;
begin
  mPatterns := TLinterPatterns.Create(Options('3'), nil);
  try
    mText := TTestSource.Lines(['unit U;', 'interface', 'implementation', 'procedure Run;', 'begin',
      '  Work; // lsp-ignore: x', 'end;', 'end.']);
    for I := 1 to 4 do
    begin
      mPatterns.Add(Format('Tests/Unit/T%d.pas', [I]), mText, nil);
    end;
    Assert.IsTrue(Pos('"kind":"exclude","option":"exclude","default":"","values":["Tests/Unit/**"],"applicable":true',
      mPatterns.Render(TFindingsFormat.Json)) > 0);
  finally
    mPatterns.Free;
  end;
end;

procedure TLinterPatternsTests.MinSizeComesFromTheOption;
begin
  Assert.IsTrue(Pos('"minSize":3', RenderAfter(Options('3'), nil, 3)) > 0);
  Assert.IsTrue(Pos('"minSize":10', RenderAfter(Options(''), nil, 3)) > 0);
  // Drei Fälle sind unter der Vorgabe zu wenige für einen Eintrag.
  Assert.IsTrue(Pos('"patterns":[]', RenderAfter(Options(''), nil, 3)) > 0);
end;

procedure TLinterPatternsTests.OnlyUnchangedMarksCount;
var
  mPatterns: TLinterPatterns;
  mMarks: TArray<TBaselineMark>;
  mJson: string;
begin
  SetLength(mMarks, 2);
  mMarks[0] := Default(TBaselineMark);
  mMarks[0].Finding.RuleId := 'magic-number';
  mMarks[0].Finding.Range := TTextRange.Create(5, 2, 5, 5);
  mMarks[0].State := TBaselineState.Unchanged;
  mMarks[1] := mMarks[0];
  mMarks[1].State := TBaselineState.New;
  mPatterns := TLinterPatterns.Create(Options('2'), nil);
  try
    mPatterns.Add('Application/Source/A.pas', SetBoundsText, mMarks);
    mJson := mPatterns.Render(TFindingsFormat.Json);
    // Ein Kommentar und ein Baseline-Treffer; der neue Treffer zählt nicht.
    Assert.IsTrue(Pos('"total":2,"suppressions":1,"baselined":1', mJson) > 0, mJson);
  finally
    mPatterns.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterPatternsTests);

end.
