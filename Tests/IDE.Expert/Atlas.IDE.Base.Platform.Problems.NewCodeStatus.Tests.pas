unit Atlas.IDE.Base.Platform.Problems.NewCodeStatus.Tests;

// Tests für die Statuszeile und die Sperren von „Nur neuer Code“ (#2374): Zähler „n neu · m gesamt“, Basis aus der
// Antwort von atlas/changedLines (Abzweig, nicht übertragen, letzte Tage, ersatzweise Basis) und der Grund, warum
// der Schalter oder die Basis „Abzweig“ gesperrt ist (ohne Versionsverwaltung, SVN).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNewCodeStatusTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CounterNamesNewAndAll;
    [Test]
    procedure CounterFollowsLanguage;
    [Test]
    procedure BranchBaseNamesMainBranch;
    [Test]
    procedure UncommittedBaseIsNamed;
    [Test]
    procedure DaysBaseNamesDays;
    [Test]
    procedure SubstitutedBaseSaysSo;
    [Test]
    procedure StatusJoinsCounterAndBase;
    [Test]
    procedure WithoutVcsTheSwitchIsBlocked;
    [Test]
    procedure BranchUnderSvnIsBlocked;
    [Test]
    procedure OtherBasesAreOpen;
    [Test]
    procedure EveryBlockHasAReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

function Answer(const AVcs, ABase, ARef: string; ADays: Integer; ASubstituted: Boolean): TAtlasChangedAnswer;
begin
  Result := Default(TAtlasChangedAnswer);
  Result.Vcs := AVcs;
  Result.Base := ABase;
  Result.Ref := ARef;
  Result.Days := ADays;
  Result.Substituted := ASubstituted;
end;

{ TAtlasNewCodeStatusTests }

procedure TAtlasNewCodeStatusTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasNewCodeStatusTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasNewCodeStatusTests.CounterNamesNewAndAll;
begin
  Assert.AreEqual('12 neu · 1846 gesamt', TAtlasNewCodeStatus.Counter(12, 1846));
end;

procedure TAtlasNewCodeStatusTests.CounterFollowsLanguage;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('12 new · 1846 total', TAtlasNewCodeStatus.Counter(12, 1846));
end;

procedure TAtlasNewCodeStatusTests.BranchBaseNamesMainBranch;
begin
  Assert.AreEqual('Basis: Abzweig von main', TAtlasNewCodeStatus.BaseText(Answer('Git', 'branch', 'main', 0, False)));
end;

procedure TAtlasNewCodeStatusTests.UncommittedBaseIsNamed;
begin
  Assert.AreEqual('Basis: nicht übertragene Änderungen',
    TAtlasNewCodeStatus.BaseText(Answer('Git', 'uncommitted', 'HEAD', 0, False)));
end;

procedure TAtlasNewCodeStatusTests.DaysBaseNamesDays;
begin
  Assert.AreEqual('Basis: letzte 30 Tage',
    TAtlasNewCodeStatus.BaseText(Answer('Git', 'days', 'a7340db2', 30, False)));
end;

procedure TAtlasNewCodeStatusTests.SubstitutedBaseSaysSo;
begin
  // SVN kennt keinen Abzweig: Der Server vergleicht dann mit dem nicht Übertragenen und sagt es.
  Assert.AreEqual('Basis: nicht übertragene Änderungen (SVN kennt die gewählte Basis nicht)',
    TAtlasNewCodeStatus.BaseText(Answer('SVN', 'uncommitted', 'BASE', 0, True)));
end;

procedure TAtlasNewCodeStatusTests.StatusJoinsCounterAndBase;
begin
  Assert.AreEqual('3 neu · 40 gesamt · Basis: Abzweig von main',
    TAtlasNewCodeStatus.Status(3, 40, Answer('Git', 'branch', 'main', 0, False)));
end;

procedure TAtlasNewCodeStatusTests.WithoutVcsTheSwitchIsBlocked;
begin
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(TAtlasNewCodeStatus.Block('', 'uncommitted')));
end;

procedure TAtlasNewCodeStatusTests.BranchUnderSvnIsBlocked;
begin
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.BranchNeedsGit), Ord(TAtlasNewCodeStatus.Block('SVN', 'branch')));
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.BranchNeedsGit), Ord(TAtlasNewCodeStatus.Block('svn', 'Branch')),
    'Schreibweise egal');
end;

procedure TAtlasNewCodeStatusTests.OtherBasesAreOpen;
begin
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(TAtlasNewCodeStatus.Block('Git', 'branch')));
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(TAtlasNewCodeStatus.Block('SVN', 'uncommitted')));
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(TAtlasNewCodeStatus.Block('SVN', 'days')));
end;

procedure TAtlasNewCodeStatusTests.EveryBlockHasAReason;
var
  mBlock: TAtlasNewCodeBlock;
begin
  Assert.AreEqual('', TAtlasNewCodeStatus.Reason(TAtlasNewCodeBlock.None), 'ohne Sperre kein Grund');
  for mBlock := Succ(Low(TAtlasNewCodeBlock)) to High(TAtlasNewCodeBlock) do
  begin
    Assert.AreNotEqual('', TAtlasNewCodeStatus.Reason(mBlock), 'Grund fehlt');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewCodeStatusTests);

end.
