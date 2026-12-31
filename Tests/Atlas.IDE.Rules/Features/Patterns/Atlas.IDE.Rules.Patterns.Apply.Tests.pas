unit Atlas.IDE.Rules.Patterns.Apply.Tests;

// Tests zu „Übernehmen“ im Dialog „Muster in Unterdrückungen“ (#2614): Zahlen kommen zu der Option, Pfadmuster zu
// exclude, beides ohne Doppelte und nur, wo die Regel die Option schon hat; ohne Projekt und bei Schreibfehlern
// bleibt atlas.json unberührt, und die Meldung sagt, warum.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.Patterns.Contract,
  Atlas.IDE.Rules.Patterns.Apply;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasPatternApplyTests = class
  private
    FLanguage: TAtlasLanguage;
    FFile: string;
    FRules: string;
    FWriteResult: Boolean;
    FWrites: TList<TPair<string, string>>;
    function Services: TAtlasPatternApplyServices;
    class function OptionGroup: TAtlasPatternGroup; static;
    class function ExcludeGroup: TAtlasPatternGroup; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OptionAddsNumbersToTheCurrentValue;
    [Test]
    procedure OptionStartsFromTheDefault;
    [Test]
    procedure OptionKeepsEachNumberOnce;
    [Test]
    procedure ExcludeAddsPatternsToTheRule;
    [Test]
    procedure RuleWithoutOptionIsNotApplied;
    [Test]
    procedure SuggestionsWithoutValuesAreNotApplied;
    [Test]
    procedure WithoutProjectNothingIsWritten;
    [Test]
    procedure FailedWriteIsReported;
    [Test]
    procedure ActionAppliesWithTheGivenServices;
  end;

implementation

uses
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Providers.Table;

const
  cRule = 'catch-all-without-raise';

function Table: IAtlasRuleTable;
begin
  Result := TAtlasRuleTableProvider.Create;
end;

function Pair(const AKey, AValue: string): TPair<string, string>;
begin
  Result := TPair<string, string>.Create(AKey, AValue);
end;

{ TAtlasPatternApplyTests }

procedure TAtlasPatternApplyTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFile := 'C:\Demo\atlas.json';
  FRules := '{"' + cRule + '":{"severity":"warning","allowed":[1]}}';
  FWriteResult := True;
  FWrites := TList<TPair<string, string>>.Create;
end;

procedure TAtlasPatternApplyTests.TearDown;
begin
  FWrites.Free;
  FWrites := nil;
  FFile := '';
  FRules := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasPatternApplyTests.Services: TAtlasPatternApplyServices;
begin
  Result := Default(TAtlasPatternApplyServices);
  Result.ProjectFile :=
    function: string
    begin
      Result := FFile;
    end;
  Result.ProjectRules :=
    function: string
    begin
      Result := FRules;
    end;
  Result.WriteProject :=
    function(const APath, AJson: string): Boolean
    begin
      FWrites.Add(Pair(APath, AJson));
      Result := FWriteResult;
    end;
  Result.SetOption :=
    function(const ARulesJson, AId, AOption, AValueJson: string): string
    begin
      Result := Table.WithOption(ARulesJson, AId, AOption, AValueJson);
    end;
  Result.SetExclude :=
    function(const ARulesJson, AId: string; const AExclude: TArray<string>): string
    begin
      Result := Table.WithExclude(ARulesJson, AId, AExclude);
    end;
  Result.Changes :=
    function(const AOldJson, ANewJson: string): TArray<TPair<string, string>>
    begin
      Result := Table.Changes(AOldJson, ANewJson);
    end;
end;

class function TAtlasPatternApplyTests.OptionGroup: TAtlasPatternGroup;
begin
  Result := Default(TAtlasPatternGroup);
  Result.Rule := cRule;
  Result.Suggestion := TAtlasPatternSuggestion.Option;
  Result.Option := 'allowed';
  Result.Values := TArray<string>.Create('0', '3');
  Result.Applicable := True;
  Result.DefaultJson := '[9]';
end;

class function TAtlasPatternApplyTests.ExcludeGroup: TAtlasPatternGroup;
begin
  Result := Default(TAtlasPatternGroup);
  Result.Rule := cRule;
  Result.Suggestion := TAtlasPatternSuggestion.Exclude;
  Result.Option := 'exclude';
  Result.Values := TArray<string>.Create('Legacy/**', 'Tests/**');
  Result.Applicable := True;
end;

procedure TAtlasPatternApplyTests.OptionAddsNumbersToTheCurrentValue;
var
  mMessage: string;
begin
  mMessage := TAtlasIdePatternApply.Apply(Services, OptionGroup);
  Assert.AreEqual(1, Integer(FWrites.Count));
  Assert.AreEqual('rules.' + cRule, FWrites[0].Key);
  Assert.IsTrue(FWrites[0].Value.Contains('"allowed":[1,0,3]'), FWrites[0].Value);
  Assert.IsTrue(FWrites[0].Value.Contains('"severity":"warning"'), 'andere Schlüssel bleiben: ' + FWrites[0].Value);
  Assert.AreEqual('Übernommen: allowed der Regel ' + cRule + ' in atlas.json.', mMessage);
end;

procedure TAtlasPatternApplyTests.OptionStartsFromTheDefault;
begin
  FRules := '{"' + cRule + '":"warning"}';
  TAtlasIdePatternApply.Apply(Services, OptionGroup);
  Assert.AreEqual(1, Integer(FWrites.Count));
  Assert.IsTrue(FWrites[0].Value.Contains('"allowed":[9,0,3]'), FWrites[0].Value);
end;

procedure TAtlasPatternApplyTests.OptionKeepsEachNumberOnce;
var
  mGroup: TAtlasPatternGroup;
begin
  mGroup := OptionGroup;
  mGroup.Values := TArray<string>.Create('1', '3', '3');
  TAtlasIdePatternApply.Apply(Services, mGroup);
  Assert.IsTrue(FWrites[0].Value.Contains('"allowed":[1,3]'), FWrites[0].Value);
end;

procedure TAtlasPatternApplyTests.ExcludeAddsPatternsToTheRule;
var
  mMessage: string;
begin
  FRules := '{"' + cRule + '":{"exclude":["Tests/**"]}}';
  mMessage := TAtlasIdePatternApply.Apply(Services, ExcludeGroup);
  Assert.AreEqual(1, Integer(FWrites.Count));
  Assert.IsTrue(FWrites[0].Value.Contains('"exclude":["Tests/**","Legacy/**"]'), FWrites[0].Value);
  Assert.AreEqual('Übernommen: exclude der Regel ' + cRule + ' in atlas.json.', mMessage);
end;

procedure TAtlasPatternApplyTests.RuleWithoutOptionIsNotApplied;
var
  mGroup: TAtlasPatternGroup;
begin
  mGroup := OptionGroup;
  mGroup.Applicable := False;
  Assert.AreEqual('Dieser Vorschlag lässt sich nicht übernehmen: Die Regel hat die Option nicht. ' +
    'Der Issue-Text beschreibt ihn.',
    TAtlasIdePatternApply.Apply(Services, mGroup));
  Assert.AreEqual(0, Integer(FWrites.Count));
end;

procedure TAtlasPatternApplyTests.SuggestionsWithoutValuesAreNotApplied;
var
  mGroup: TAtlasPatternGroup;
  mKind: TAtlasPatternSuggestion;
begin
  for mKind in [TAtlasPatternSuggestion.None, TAtlasPatternSuggestion.NewOption,
    TAtlasPatternSuggestion.ReportFalseAlarm] do
  begin
    mGroup := OptionGroup;
    mGroup.Suggestion := mKind;
    TAtlasIdePatternApply.Apply(Services, mGroup);
  end;
  Assert.AreEqual(0, Integer(FWrites.Count), 'auch mit Applicable wird nur eine Option oder eine Ausnahme geschrieben');
end;

procedure TAtlasPatternApplyTests.WithoutProjectNothingIsWritten;
begin
  FFile := '';
  Assert.AreEqual('Kein Projekt geöffnet: atlas.json lässt sich nicht ändern.',
    TAtlasIdePatternApply.Apply(Services, OptionGroup));
  Assert.AreEqual(0, Integer(FWrites.Count));
  Assert.AreEqual('Kein Projekt geöffnet: atlas.json lässt sich nicht ändern.',
    TAtlasIdePatternApply.Apply(Default(TAtlasPatternApplyServices), OptionGroup), 'ohne Dienste');
end;

procedure TAtlasPatternApplyTests.FailedWriteIsReported;
begin
  FWriteResult := False;
  Assert.AreEqual('Die Datei atlas.json ließ sich nicht schreiben.',
    TAtlasIdePatternApply.Apply(Services, OptionGroup));
end;

procedure TAtlasPatternApplyTests.ActionAppliesWithTheGivenServices;
var
  mAction: TAtlasPatternApply;
begin
  mAction := TAtlasIdePatternApply.Action(Services);
  Assert.AreEqual('Übernommen: allowed der Regel ' + cRule + ' in atlas.json.', mAction(OptionGroup));
  Assert.AreEqual(1, Integer(FWrites.Count));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPatternApplyTests);

end.
