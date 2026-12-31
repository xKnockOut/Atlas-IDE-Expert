unit Atlas.Common.History.CoChange.Tests;

// Tests der Begleitänderungen (#3921): Eine geänderte Datei, auf die "when" passt, verlangt eine geänderte Datei je
// Muster aus "then" (match all) bzw. eine zu irgendeinem Muster (match any). Treffer, Gegenbeispiele und Grenzfälle
// (Platzhalter, mehrere Auslöser, Dateien außerhalb der Wurzel, Meldung mit Grund).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoChangeTests = class
  public
    [Test]
    procedure MissingPartnerIsReported;
    [Test]
    procedure ChangedPartnerIsSilent;
    [Test]
    procedure UnrelatedChangeIsSilent;
    [Test]
    procedure WildcardsMatchAcrossFolders;
    [Test]
    procedure AnyNeedsOnePartner;
    [Test]
    procedure AllNeedsEveryPartner;
    [Test]
    procedure EachTriggeringFileIsReported;
    [Test]
    procedure MessageNamesPartnerIndexAndReason;
    [Test]
    procedure FindingsStandAtTheTriggeringFile;
    [Test]
    procedure FilesOutsideTheRootAreIgnored;
    [Test]
    procedure NoBaseNoticeNamesTheOptions;
    [Test]
    procedure RuleSettingSetsSeverityOrTurnsOff;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.History.CoChange,
  Atlas.Common.Severity.Contract,
  Atlas.Common.History.Internals.CoChange.Settings;

function Rule(const AWhen: string; const APartners: array of string; AMatchAll: Boolean = False;
  const AWhy: string = ''): TCoChangeRule;
var
  mIndex: Integer;
begin
  Result := Default(TCoChangeRule);
  Result.When := AWhen;
  SetLength(Result.Partners, Length(APartners));
  for mIndex := 0 to High(APartners) do
  begin
    Result.Partners[mIndex] := APartners[mIndex];
  end;
  Result.MatchAll := AMatchAll;
  Result.Why := AWhy;
end;

/// <summary>ARules mit fortlaufendem Index, wie der Leser der atlas.json ihn setzt.</summary>
function Numbered(const ARules: TArray<TCoChangeRule>): TArray<TCoChangeRule>;
var
  mIndex: Integer;
begin
  Result := Copy(ARules);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex].Index := mIndex;
  end;
end;

/// <summary>Einstellungen mit ARules und dem Schweregrad ASeverity für co-change-missing ('' = Vorgabe).</summary>
function SettingsWith(const ARules: TArray<TCoChangeRule>; const ASeverity: string): TServerSettings;
var
  mCoChange: TCoChangeSettings;
  mRule: TRuleSetting;
begin
  Result := TServerSettings.Default;
  mCoChange := TCoChangeSettings.From(Result);
  mCoChange.Rules := Numbered(ARules);
  mCoChange.StoreIn(Result);
  if ASeverity <> '' then
  begin
    mRule := Default(TRuleSetting);
    mRule.Id := TCoChange.cRuleId;
    mRule.Severity := TRuleSeverity.Off;
    if ASeverity = 'error' then
    begin
      mRule.Severity := TRuleSeverity.Error;
    end;
    Result.Rules := [mRule];
  end;
end;

function Paths(const APaths: array of string): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(APaths));
  for mIndex := 0 to High(APaths) do
  begin
    Result[mIndex] := APaths[mIndex];
  end;
end;

procedure TCoChangeTests.MissingPartnerIsReported;
var
  mMisses: TArray<TCoChangeMiss>;
begin
  mMisses := TCoChange.Misses([Rule('README.md', ['README_DE.md'])], Paths(['README.md', 'a.pas']));
  Assert.AreEqual(1, Integer(Length(mMisses)));
  Assert.AreEqual('README.md', mMisses[0].Path);
  Assert.AreEqual(0, mMisses[0].RuleIndex);
  Assert.AreEqual(1, Integer(Length(mMisses[0].Missing)));
  Assert.AreEqual('README_DE.md', mMisses[0].Missing[0]);
end;

procedure TCoChangeTests.ChangedPartnerIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses([Rule('README.md', ['README_DE.md'])],
    Paths(['readme_de.md', 'README.md'])))), 'ohne Groß-/Kleinschreibung');
end;

procedure TCoChangeTests.UnrelatedChangeIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses([Rule('README.md', ['README_DE.md'])],
    Paths(['docs/README.md', 'README_DE.md'])))), 'nur der Partner geändert, A im Unterordner');
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses(nil, Paths(['README.md'])))), 'ohne Regeln');
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses([Rule('README.md', ['README_DE.md'])], nil))),
    'ohne Änderungen');
end;

procedure TCoChangeTests.WildcardsMatchAcrossFolders;
var
  mRules: TArray<TCoChangeRule>;
begin
  mRules := [Rule('Packages/*/Source/**/*.pas', ['docs/**/*.md'])];
  Assert.AreEqual(1, Integer(Length(TCoChange.Misses(mRules, Paths(['Packages/Core/Source/A/B/x.pas'])))),
    '** über Ordner');
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses(mRules, Paths(['Packages/Core/Sub/Source/x.pas'])))),
    '* nur innerhalb eines Ordners');
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses(mRules,
    Paths(['Packages/Core/Source/x.pas', 'docs/de/Seite.md'])))), 'Partner mit Platzhalter geändert');
end;

procedure TCoChangeTests.AnyNeedsOnePartner;
var
  mRules: TArray<TCoChangeRule>;
  mMisses: TArray<TCoChangeMiss>;
begin
  mRules := [Rule('a.pas', ['b.pas', 'c.pas'])];
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses(mRules, Paths(['a.pas', 'c.pas'])))), 'einer genügt');
  mMisses := TCoChange.Misses(mRules, Paths(['a.pas']));
  Assert.AreEqual(1, Integer(Length(mMisses)));
  Assert.AreEqual(2, Integer(Length(mMisses[0].Missing)), 'beide fehlen');
end;

procedure TCoChangeTests.AllNeedsEveryPartner;
var
  mRules: TArray<TCoChangeRule>;
  mMisses: TArray<TCoChangeMiss>;
begin
  mRules := [Rule('a.pas', ['b.pas', 'c.pas'], True)];
  mMisses := TCoChange.Misses(mRules, Paths(['a.pas', 'c.pas']));
  Assert.AreEqual(1, Integer(Length(mMisses)));
  Assert.AreEqual(1, Integer(Length(mMisses[0].Missing)));
  Assert.AreEqual('b.pas', mMisses[0].Missing[0]);
  Assert.AreEqual(0, Integer(Length(TCoChange.Misses(mRules, Paths(['a.pas', 'b.pas', 'c.pas'])))), 'alle da');
end;

procedure TCoChangeTests.EachTriggeringFileIsReported;
var
  mRules: TArray<TCoChangeRule>;
  mMisses: TArray<TCoChangeMiss>;
begin
  mRules := [Rule('x.md', ['y.md']), Rule('*.pas', ['CHANGELOG.md'])];
  mRules[1].Index := 4;
  mMisses := TCoChange.Misses(mRules, Paths(['a.pas', 'b.pas', 'x.md']));
  Assert.AreEqual(3, Integer(Length(mMisses)));
  Assert.AreEqual('x.md', mMisses[0].Path, 'Reihenfolge der Regeln');
  Assert.AreEqual(4, mMisses[1].RuleIndex, 'Platz in atlas.json, nicht unter den gültigen Regeln');
  Assert.AreEqual('a.pas', mMisses[1].Path);
  Assert.AreEqual('b.pas', mMisses[2].Path);
end;

procedure TCoChangeTests.MessageNamesPartnerIndexAndReason;
var
  mText: string;
begin
  mText := TCoChange.MessageOf(TCoChange.Misses([Rule('a.pas', ['b.pas', 'c.pas'], False, 'Skript ausführen')],
    Paths(['a.pas']))[0]);
  Assert.IsTrue(mText.Contains('a.pas'), mText);
  Assert.IsTrue(mText.Contains('b.pas'), mText);
  Assert.IsTrue(mText.Contains('c.pas'), mText);
  Assert.IsTrue(mText.Contains('coChange[0]'), mText);
  Assert.IsTrue(mText.Contains('Skript ausführen'), mText);
  mText := TCoChange.MessageOf(TCoChange.Misses(Numbered([Rule('x', ['y']), Rule('a.pas', ['b.pas'])]),
    Paths(['a.pas']))[0]);
  Assert.IsTrue(mText.Contains('coChange[1]'), mText);
end;

procedure TCoChangeTests.FindingsStandAtTheTriggeringFile;
var
  mRoot: string;
  mFiles: TArray<TCheckedFile>;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'cochange');
  mFiles := TCoChange.CheckedFiles(SettingsWith(Numbered([Rule('README.md', ['README_DE.md']),
    Rule('*.md', ['docs'])]), ''), mRoot, Paths([TPath.Combine(mRoot, 'README.md')]));
  Assert.AreEqual(1, Integer(Length(mFiles)), 'eine Datei, zwei Befunde');
  Assert.AreEqual('README.md', mFiles[0].Path);
  Assert.AreEqual(TPath.Combine(mRoot, 'README.md'), mFiles[0].FullPath);
  Assert.AreEqual(2, Integer(Length(mFiles[0].Findings)));
  Assert.AreEqual(TCoChange.cRuleId, mFiles[0].Findings[0].RuleId);
  Assert.AreEqual('co-change-missing', TCoChange.cRuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFiles[0].Findings[0].Severity));
  Assert.AreEqual(0, mFiles[0].Findings[0].Range.StartPos.Line);
  Assert.IsTrue(mFiles[0].Findings[1].Message.Contains('coChange[1]'), mFiles[0].Findings[1].Message);
end;

procedure TCoChangeTests.FilesOutsideTheRootAreIgnored;
var
  mRoot: string;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'cochange');
  Assert.AreEqual(0, Integer(Length(TCoChange.CheckedFiles(SettingsWith([Rule('**', ['nie.txt'])], ''), mRoot,
    Paths([TPath.Combine(TPath.GetTempPath, 'anders.pas')])))));
end;

procedure TCoChangeTests.RuleSettingSetsSeverityOrTurnsOff;
var
  mRoot: string;
  mFiles: TArray<TCheckedFile>;
begin
  mRoot := TPath.Combine(TPath.GetTempPath, 'cochange');
  mFiles := TCoChange.CheckedFiles(SettingsWith([Rule('a.pas', ['b.pas'])], 'error'), mRoot,
    Paths([TPath.Combine(mRoot, 'a.pas')]));
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFiles[0].Findings[0].Severity));
  Assert.AreEqual(0, Integer(Length(TCoChange.CheckedFiles(SettingsWith([Rule('a.pas', ['b.pas'])], 'off'), mRoot,
    Paths([TPath.Combine(mRoot, 'a.pas')])))), 'Regel aus');
  Assert.IsFalse(TCoChange.HasRules(SettingsWith([Rule('a.pas', ['b.pas'])], 'off')), 'Regel aus');
  Assert.IsFalse(TCoChange.HasRules(SettingsWith(nil, '')), 'ohne Regeln');
  Assert.IsTrue(TCoChange.HasRules(SettingsWith([Rule('a.pas', ['b.pas'])], 'error')));
end;

procedure TCoChangeTests.NoBaseNoticeNamesTheOptions;
begin
  Assert.IsTrue(TCoChange.NoBaseNotice.Contains('--changed'), TCoChange.NoBaseNotice);
  Assert.IsTrue(TCoChange.NoBaseNotice.Contains('coChange'), TCoChange.NoBaseNotice);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoChangeTests);

end.
