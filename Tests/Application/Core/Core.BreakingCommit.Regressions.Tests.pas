/// <summary>Weitere Tests von Core.BreakingCommit: gute Vorgabe, Wurzel hinter einer Verknüpfung und Zahlen des
/// Berichts.</summary>
/// <remarks>
/// git ist nachgestellt: Die Commits c1 bis c4 folgen auf c0; geprüft wird, welcher Stand als guter dient und was der
/// Bericht nennt.</remarks>
unit Core.BreakingCommit.Regressions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Core.BreakingCommit,
  Core.GitCall;

type
  /// <summary>Tests der Suche nach dem verursachenden Commit mit nachgestelltem git.</summary>
  [TestFixture]
  TBreakingCommitRegressionTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TTextLanguage;
    /// <summary>Tag, das auf dem schlechten Stand liegt; '' = keins.</summary>
    FTagOnBad: string;
    /// <summary>Tag vor dem schlechten Stand; '' = keins.</summary>
    FTagBefore: string;
    /// <summary>Stand, den git nicht kennt.</summary>
    FUnknown: string;
    /// <summary>Commits mit Quelltext, neuester zuerst, je Zeile einer.</summary>
    FTouching: string;
    /// <summary>Erster roter Commit.</summary>
    FFirstRed: string;
    /// <summary>Wurzel, die die Probe zuletzt bekam.</summary>
    FRoot: string;
    /// <summary>Ist der Ordner der Anfrage eine Verknüpfung auf das Repository?</summary>
    FLinked: Boolean;
    /// <summary>Antwort auf eine Frage nach Wurzel, Tag oder Commit; False, wenn git scheitert. AKnown: Der Aufruf
    /// gehört dazu.</summary>
    function AnswerRef(const AFolder, ACall: string; out AOutput: string; out AKnown: Boolean): Boolean;
    /// <summary>Nachgestelltes git.</summary>
    function Git: TGitCall;
    /// <summary>Suche ohne guten Stand vom schlechten Stand ABad aus.</summary>
    function Search(const ABad: string): TBreakingCommitResult;
  public
    /// <summary>Deutsche Texte; Tag v1.0 vor den Commits, c3 ist der erste rote.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache wieder her und leert die Texte.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Liegt auf dem schlechten Stand selbst ein Tag, gilt das Tag davor als guter Stand.</summary>
    [Test]
    procedure TagOnBadIsNotGood;
    /// <summary>Nur auf dem schlechten Stand liegt ein Tag: Die Meldung verlangt good.</summary>
    [Test]
    procedure OnlyTagOnBadAsksForGood;
    /// <summary>Kennt git den schlechten Stand nicht, sagt die Meldung das statt nach good zu fragen.</summary>
    [Test]
    procedure UnknownBadIsNamed;
    /// <summary>Hinter einer Verknüpfung bekommt die Probe die Wurzel in der Schreibweise der Anfrage.</summary>
    [Test]
    procedure LinkedFolderReachesProbe;
    /// <summary>Gebaute Stände samt gutem Stand sind keine Zahl von Commits; übersprungen ist nur, was weder Quelltext
    /// ändert noch gebaut wurde.</summary>
    [Test]
    procedure StepsLineCountsBuiltStates;
    /// <summary>Scheiterte die Suche nach den Symbolen, steht der Grund auch im JSON.</summary>
    [Test]
    procedure JsonNamesSymbolsError;
    /// <summary>Pull Request aus dem Titel wie in der Zeilenhistorie: Merge-Commit von GitHub, Azure DevOps,
    /// Bitbucket; eine Nummer mitten im Titel ist kein Pull Request.</summary>
    [Test]
    [TestCase('Merge', 'Merge pull request #418 from x/y,418')]
    [TestCase('Squash', 'Kasse runden (#419),419')]
    [TestCase('Azure', 'Merged PR 420: Kasse,420')]
    [TestCase('Bitbucket', 'Merged in kasse (pull request #12),12')]
    [TestCase('Mitten', 'Fehler (#7) behoben,0')]
    procedure PrNumberOfMergeCommits(const ATitle: string; AExpected: Integer);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Tests.FakeGit,
  Atlas.Tests.FakeWorktreeGit,
  Core.BreakingCommit.Search;

const
  /// <summary>Alle Commits nach v1.0: Kennung, Eltern, Titel.</summary>
  cAll = 'c1'#9'c0'#9'Eins'#10'c2'#9'c1'#9'Daten'#10'c3'#9'c2'#9'Drei'#10'c4'#9'c3'#9'Vier'#10;

{ TBreakingCommitRegressionTests }

procedure TBreakingCommitRegressionTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  FTagOnBad := '';
  FTagBefore := 'v1.0';
  FUnknown := '';
  FTouching := 'c4'#10'c3'#10'c1'#10;
  FFirstRed := 'c3';
  FRoot := '';
  FLinked := False;
end;

procedure TBreakingCommitRegressionTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
  FTagOnBad := '';
  FTagBefore := '';
  FUnknown := '';
  FTouching := '';
  FFirstRed := '';
  FRoot := '';
end;

/// <summary>Antwort AText auf einen Aufruf von git: ohne Text scheitert er.</summary>
function Reply(const AText: string; out AOutput: string): Boolean;
begin
  Result := AText <> '';
  AOutput := AText + #10;
end;

function TBreakingCommitRegressionTests.AnswerRef(const AFolder, ACall: string; out AOutput: string;
  out AKnown: Boolean): Boolean;
begin
  AKnown := True;
  Result := True;
  if ACall = 'rev-parse --show-toplevel' then
  begin
    AOutput := '/repo'#10;
  end
  else if ACall = 'rev-parse --show-cdup' then
  begin
    AOutput := '../'#10;
  end
  else if ACall = 'rev-parse --show-toplevel --show-cdup' then
  begin
    AOutput := '/repo'#10#10;
  end
  else if ACall = 'rev-parse --verify ' + FUnknown + '^{commit}' then
  begin
    Result := Reply('', AOutput);
  end
  else if ACall = 'rev-parse --verify v1.0^{commit}' then
  begin
    AOutput := 'c0'#10;
  end
  else if ACall = 'describe --tags --exact-match HEAD' then
  begin
    Result := Reply(FTagOnBad, AOutput);
  end
  else if ACall.StartsWith('describe --tags') and (FTagOnBad <> '') and ACall.EndsWith(' HEAD') then
  begin
    Result := Reply(FTagOnBad, AOutput);
  end
  else if ACall.StartsWith('describe --tags') then
  begin
    Result := (FUnknown = '') and Reply(FTagBefore, AOutput);
  end
  else
  begin
    AKnown := False;
  end;
end;

function TBreakingCommitRegressionTests.Git: TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
      mKnown: Boolean;
    begin
      mCall := string.Join(' ', TFakeWorktreeGit.WithoutConfig(AArgs));
      AOutput := '';
      Result := AnswerRef(ARoot, mCall, AOutput, mKnown);
      if mKnown then
      begin
        Exit;
      end;
      Result := True;
      if mCall.StartsWith('log --first-parent --reverse') then
      begin
        AOutput := cAll;
      end
      else if mCall.StartsWith('log --first-parent --format=%H ') then
      begin
        AOutput := FTouching;
      end;
    end);
end;

function TBreakingCommitRegressionTests.Search(const ABad: string): TBreakingCommitResult;
var
  mHost: TBreakingCommitHost;
  mRequest: TBreakingCommitRequest;
begin
  mHost := Default(TBreakingCommitHost);
  mHost.Git := Git();
  mHost.Worktree :=
    function: string
    begin
      Result := '/tmp/atlas-wt';
    end;
  mHost.Probe :=
    function(const AState: TBreakingCommitState; out ADetail: string): TBreakingCommitOutcome
    begin
      FRoot := AState.Root;
      ADetail := '';
      Result := TBreakingCommitOutcome.Good;
      if (AState.Commit <> 'v1.0') and (AState.Commit >= FFirstRed) then
      begin
        Result := TBreakingCommitOutcome.Bad;
      end;
    end;
  mRequest := Default(TBreakingCommitRequest);
  mRequest.Folder := '/repo/Tests';
  if FLinked then
  begin
    mRequest.Folder := '/link/Tests';
  end;
  mRequest.Tests := ['Unit.Fixture.Methode'];
  mRequest.Bad := ABad;
  Result := TBreakingCommits.Run(mRequest, mHost);
end;

procedure TBreakingCommitRegressionTests.TagOnBadIsNotGood;
var
  mResult: TBreakingCommitResult;
begin
  FTagOnBad := 'v1.1';
  mResult := Search('');
  Assert.AreEqual('v1.0', mResult.Good, mResult.Error);
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Found, mResult.Status, mResult.Error);
end;

procedure TBreakingCommitRegressionTests.OnlyTagOnBadAsksForGood;
var
  mResult: TBreakingCommitResult;
begin
  FTagOnBad := 'v1.1';
  FTagBefore := '';
  mResult := Search('');
  Assert.AreEqual<TBreakingCommitStatus>(TBreakingCommitStatus.Failed, mResult.Status);
  Assert.AreEqual('Kein Tag vor HEAD gefunden; good angeben.', TBreakingCommits.Text(mResult));
end;

procedure TBreakingCommitRegressionTests.UnknownBadIsNamed;
begin
  FUnknown := 'mian';
  Assert.AreEqual('Kein Stand: mian', TBreakingCommits.Text(Search('mian')));
end;

procedure TBreakingCommitRegressionTests.LinkedFolderReachesProbe;
begin
  Search('');
  Assert.AreEqual('/repo', FRoot);
  FLinked := True;
  Search('');
  Assert.AreEqual('/link', FRoot);
end;

procedure TBreakingCommitRegressionTests.StepsLineCountsBuiltStates;
var
  mResult: TBreakingCommitResult;
begin
  // Gebaut: v1.0, c4, c1, c3 und das übersprungene c2 dazwischen.
  mResult := Search('');
  Assert.AreEqual(5, Integer(Length(mResult.Steps)));
  Assert.Contains(TBreakingCommits.Text(mResult), 'Schritte: 5 Stände gebaut (4 Commits im Bereich) · 0 s · 0 ohne ' +
    'Quelltext übersprungen');
  FTouching := 'c4'#10'c3'#10;
  mResult := Search('');
  Assert.Contains(TBreakingCommits.Text(mResult), ' · 1 ohne Quelltext übersprungen', 'c1 wurde nie gebaut');
end;

procedure TBreakingCommitRegressionTests.JsonNamesSymbolsError;
var
  mResult: TBreakingCommitResult;
begin
  mResult := Default(TBreakingCommitResult);
  mResult.Status := TBreakingCommitStatus.Found;
  Assert.DoesNotContain(TBreakingCommits.Json(mResult), 'symbolsError');
  mResult.SymbolsError := 'Index kaputt';
  Assert.Contains(TBreakingCommits.Json(mResult), '"symbolsError":"Index kaputt"');
end;

procedure TBreakingCommitRegressionTests.PrNumberOfMergeCommits(const ATitle: string; AExpected: Integer);
begin
  Assert.AreEqual(AExpected, TBreakingCommits.PrOf(ATitle));
end;

initialization
  TDUnitX.RegisterTestFixture(TBreakingCommitRegressionTests);

end.
