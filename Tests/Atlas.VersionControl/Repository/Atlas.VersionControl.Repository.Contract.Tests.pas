unit Atlas.VersionControl.Repository.Contract.Tests;

// Tests der Einstellungswerte und Wertetypen im Contract der Versionsverwaltung (#1290, #1291, #3990): SVN-Quelle
// und -Ablauf, Umgang mit Externals (gelesen und geschrieben), leerer Projektzustand und Kurzform einer Revision im
// Verlauf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasVcsContractTests = class
  public
    /// <summary>vcs.branch.svn.source und .after: Groß-/Kleinschreibung und Leerraum egal, sonst die Vorgabe.
    /// </summary>
    [Test]
    procedure SvnSourceAndAfterFallBackToDefault;
    /// <summary>vcs.externals.onBranch hin und zurück; Unbekanntes wird Pin.</summary>
    [Test]
    procedure ExternalActionRoundTrips;
    /// <summary>vcs.externals.suggestBranch; Unbekanntes wird Modified.</summary>
    [Test]
    procedure ExternalSuggestFallsBackToModified;
    [Test]
    procedure EmptyProjectStateHasNoWorkingCopy;
    /// <summary>Kurzform im Verlauf: SVN "r42", Git die ersten Zeichen des Hashs, ohne Revision leer.</summary>
    [Test]
    procedure LogEntryShortRevisionFollowsKind;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract;

{ TAtlasVcsContractTests }

procedure TAtlasVcsContractTests.SvnSourceAndAfterFallBackToDefault;
begin
  Assert.AreEqual<TAtlasVcsSvnSource>(TAtlasVcsSvnSource.WorkingCopy, AtlasVcsSvnSourceOf(' WORKINGCOPY '));
  Assert.AreEqual<TAtlasVcsSvnSource>(TAtlasVcsSvnSource.Head, AtlasVcsSvnSourceOf('head'));
  Assert.AreEqual<TAtlasVcsSvnSource>(TAtlasVcsSvnSource.Head, AtlasVcsSvnSourceOf(''));
  Assert.AreEqual<TAtlasVcsSvnAfter>(TAtlasVcsSvnAfter.Checkout, AtlasVcsSvnAfterOf('Checkout'));
  Assert.AreEqual<TAtlasVcsSvnAfter>(TAtlasVcsSvnAfter.None, AtlasVcsSvnAfterOf(' none'));
  Assert.AreEqual<TAtlasVcsSvnAfter>(TAtlasVcsSvnAfter.Switch, AtlasVcsSvnAfterOf('switch'));
  Assert.AreEqual<TAtlasVcsSvnAfter>(TAtlasVcsSvnAfter.Switch, AtlasVcsSvnAfterOf('später'));
end;

procedure TAtlasVcsContractTests.ExternalActionRoundTrips;
var
  mAction: TAtlasVcsExternalAction;
begin
  for mAction := Low(TAtlasVcsExternalAction) to High(TAtlasVcsExternalAction) do
  begin
    Assert.AreEqual<TAtlasVcsExternalAction>(mAction, AtlasVcsExternalActionOf(AtlasVcsExternalActionText(mAction)),
      AtlasVcsExternalActionText(mAction));
  end;
  Assert.AreEqual('ask', AtlasVcsExternalActionText(TAtlasVcsExternalAction.Ask));
  Assert.AreEqual('pin', AtlasVcsExternalActionText(TAtlasVcsExternalAction.Pin));
  Assert.AreEqual('keep', AtlasVcsExternalActionText(TAtlasVcsExternalAction.Keep));
  Assert.AreEqual('branch', AtlasVcsExternalActionText(TAtlasVcsExternalAction.Branch));
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Keep, AtlasVcsExternalActionOf(' KEEP '));
  Assert.AreEqual<TAtlasVcsExternalAction>(TAtlasVcsExternalAction.Pin, AtlasVcsExternalActionOf('irgendwas'));
end;

procedure TAtlasVcsContractTests.ExternalSuggestFallsBackToModified;
begin
  Assert.AreEqual<TAtlasVcsExternalSuggest>(TAtlasVcsExternalSuggest.Never, AtlasVcsExternalSuggestOf('Never'));
  Assert.AreEqual<TAtlasVcsExternalSuggest>(TAtlasVcsExternalSuggest.Always, AtlasVcsExternalSuggestOf(' always '));
  Assert.AreEqual<TAtlasVcsExternalSuggest>(TAtlasVcsExternalSuggest.Modified, AtlasVcsExternalSuggestOf('modified'));
  Assert.AreEqual<TAtlasVcsExternalSuggest>(TAtlasVcsExternalSuggest.Modified, AtlasVcsExternalSuggestOf(''));
end;

procedure TAtlasVcsContractTests.EmptyProjectStateHasNoWorkingCopy;
var
  mState: TAtlasVcsProjectState;
begin
  mState.ProjectFile := 'C:\P\Alt.dproj';
  mState.MainBranch := 'main';
  mState.SourceMatch := 'C:\P\*';
  mState.Outcome := TAtlasVcsOutcome.Ok;
  mState.Provider := TAtlasVcsProvider.Git;
  mState.Source := TAtlasVcsProviderSource.TeamFile;
  mState.Head.Branch := 'feature/x';
  mState.Head.Revision := '42';
  mState := TAtlasVcsProjectState.Empty;
  Assert.AreEqual('', mState.ProjectFile);
  Assert.AreEqual('', mState.MainBranch);
  Assert.AreEqual('', mState.SourceMatch);
  Assert.AreEqual<TAtlasVcsProvider>(TAtlasVcsProvider.Auto, mState.Provider);
  Assert.AreEqual<TAtlasVcsProviderSource>(TAtlasVcsProviderSource.Setting, mState.Source);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.NoWorkingCopy, mState.Outcome);
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.None, mState.WorkingCopy.Kind);
  Assert.AreEqual('', mState.WorkingCopy.Root);
  Assert.AreEqual('', mState.Head.Branch + mState.Head.Revision);
end;

procedure TAtlasVcsContractTests.LogEntryShortRevisionFollowsKind;
var
  mEntry: TAtlasVcsLogEntry;
  mText: string;
begin
  mEntry := Default(TAtlasVcsLogEntry);
  mText := 'alt';
  mText := mEntry.ShortRevision(TAtlasVcsKind.Svn);
  Assert.AreEqual('', mText);
  mEntry.Revision := '42';
  Assert.AreEqual('r42', mEntry.ShortRevision(TAtlasVcsKind.Svn));
  mEntry.Revision := '28358feaf94440dbfe2fcc3aa2cb742e2d972f37';
  Assert.AreEqual(Copy(mEntry.Revision, 1, cAtlasVcsShortHashLength), mEntry.ShortRevision(TAtlasVcsKind.Git));
  Assert.AreEqual(7, cAtlasVcsShortHashLength);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsContractTests);

end.
