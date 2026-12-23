unit Atlas.IDE.Tracker.Issues.BugDraft.Tests;

// Tests des Fehler-Issues aus einer Exception, einem Absturz- oder einem Leckbericht (#2643) ohne VCL: Angaben des
// Debuggers in den Entwurf übernehmen, Verweise ins Repository, Vorwahl von Typ und Vorlage, ähnliche Issues.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBugDraftsTests = class
  public
    /// <summary>Der Halt des Debuggers wird mit allen Rahmen zur Angabe für den Entwurf.</summary>
    [Test]
    procedure SourceFromExceptionStop;
    /// <summary>Ohne Rahmen (alter Halt ohne Stapel) bleibt der gezeigte Ort als einziger eigener Rahmen.</summary>
    [Test]
    procedure SourceWithoutFramesNamesShownPlace;
    [Test]
    procedure InputCarriesFramesAndEnvironment;
    [Test]
    procedure InputWithoutFactsIsEmpty;
    /// <summary>Branch und Commit des Programms gehen vor denen der Arbeitskopie.</summary>
    [Test]
    procedure BuildInfoWinsOverWorkingCopy;
    /// <summary>Mit Änderungen gebaut: Der Entwurf sagt es, und die Zeilen passen nicht zum Commit.</summary>
    [Test]
    procedure ModifiedBuildIsNamedAndHasNoLinks;
    [Test]
    procedure LinksOnlyForPushedGitHubCommit;
    /// <summary>Verweise nur, wenn der Tracker zum Repository der Arbeitskopie gehört; ein eigenes
    /// Issue-Repository kennt den Commit nicht.</summary>
    [Test]
    procedure NoLinksIntoOtherRepository;
    /// <summary>Fehlt der Remote, liest ihn der Entwurf aus .git/config der Arbeitskopie.</summary>
    [Test]
    procedure FillReadsOriginOfWorkingCopy;
    [Test]
    procedure BugTypeAndFormAreFound;
    /// <summary>„Bug report“ (Standardvorlage von GitHub) ist ein Fehler, vorgewählt wird sie nicht.</summary>
    [Test]
    procedure FormNameIsReadByWords;
    /// <summary>Vorbelegung des Dialogs: Titel, Beschreibung, Befund und Stapel für Vorlagen, Vorwahl „Fehler“.
    /// </summary>
    [Test]
    procedure FillPresetsDialog;
    [Test]
    procedure SimilarQueryNamesClassAndTopOwnRoutine;
    [Test]
    procedure SimilarListsAtMostThreeWithPage;
    /// <summary>Ohne Netz, ohne Transport und ohne Suchtext gibt es keine ähnlichen Issues.</summary>
    [Test]
    procedure SimilarIsEmptyOnErrorAndWithoutQuery;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Text.IssueDraft,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.IssueDrafts.Contract,
  Atlas.Plugin.KnownErrors.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.BugDraft,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.Core.Tracker.TestSupport;

const
  cCommit = '1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b';
  /// <summary>Remote origin zum Repository von GitHubTarget.</summary>
  cOrigin = 'https://github.com/beispiel/atlas.git';

function DraftFrame(const ARoutine, AFileName: string; ALine: Integer; AOwn: Boolean): TAtlasIssueDraftFrame;
begin
  Result := Default(TAtlasIssueDraftFrame);
  Result.Routine := ARoutine;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Own := AOwn;
end;

/// <summary>Exception mit einem fremden und einem eigenen Rahmen im Projekt C:\Repo\Kasse.dproj.</summary>
function Crash: TAtlasIssueDraftSource;
begin
  Result := Default(TAtlasIssueDraftSource);
  Result.Project := 'C:\Repo\Kasse.dproj';
  Result.ExceptionClass := 'EConvertError';
  Result.ExceptionMessage := '''12,5 kg'' is not a valid floating point value';
  Result.Frames := [DraftFrame('System.SysUtils.StrToFloat', '', 0, False),
    DraftFrame('Kasse.Gewicht.TGewicht.Parse', 'C:\Repo\Src\Kasse.Gewicht.pas', 42, True)];
end;

/// <summary>Arbeitskopie C:\Repo auf main, HEAD liegt auf dem Server.</summary>
function Facts: TAtlasBugDraftFacts;
begin
  Result := Default(TAtlasBugDraftFacts);
  Result.AtlasVersion := '2.6.0';
  Result.Ide := 'Delphi 13 (64-Bit-IDE)';
  Result.Identity := ['anna'];
  Result.Head.Root := 'C:\Repo';
  Result.Head.Branch := 'main';
  Result.Head.Commit := cCommit;
  Result.Head.Pushed := True;
  Result.Head.Origin := cOrigin;
end;

function Form(const AName, AIssueType: string; const ALabels: TArray<string>): TAtlasIssueForm;
begin
  Result := TAtlasIssueForm.Empty;
  Result.Name := AName;
  Result.IssueType := AIssueType;
  Result.Labels := ALabels;
end;

{ TAtlasBugDraftsTests }

procedure TAtlasBugDraftsTests.SourceFromExceptionStop;
var
  mReport: TAtlasDebugExceptionReport;
  mSource: TAtlasIssueDraftSource;
begin
  mReport := Default(TAtlasDebugExceptionReport);
  mReport.Project := 'C:\Repo\Kasse.dproj';
  mReport.ExceptionClass := 'EKasse';
  mReport.ExceptionMessage := 'Lade leer';
  mReport.Frames := Crash.Frames;
  mSource := TAtlasBugDrafts.SourceOf(mReport);
  Assert.AreEqual('C:\Repo\Kasse.dproj', mSource.Project);
  Assert.AreEqual('EKasse', mSource.ExceptionClass);
  Assert.AreEqual('Lade leer', mSource.ExceptionMessage);
  Assert.AreEqual(2, Integer(Length(mSource.Frames)));
  Assert.IsTrue(mSource.Frames[1].Own);
end;

procedure TAtlasBugDraftsTests.SourceWithoutFramesNamesShownPlace;
var
  mReport: TAtlasDebugExceptionReport;
  mSource: TAtlasIssueDraftSource;
begin
  mReport := Default(TAtlasDebugExceptionReport);
  mReport.ExceptionClass := 'EKasse';
  mReport.OwnMethods := ['Kasse.Main.TMain.Click'];
  mReport.FileName := 'C:\Repo\Kasse.Main.pas';
  mReport.Line := 88;
  mSource := TAtlasBugDrafts.SourceOf(mReport);
  Assert.AreEqual(1, Integer(Length(mSource.Frames)));
  Assert.AreEqual('Kasse.Main.TMain.Click', mSource.Frames[0].Routine);
  Assert.AreEqual('C:\Repo\Kasse.Main.pas', mSource.Frames[0].FileName);
  Assert.AreEqual(88, mSource.Frames[0].Line);
  Assert.IsTrue(mSource.Frames[0].Own);
  Assert.AreEqual(0, Integer(Length(TAtlasBugDrafts.SourceOf(Default(TAtlasDebugExceptionReport)).Frames)));
end;

procedure TAtlasBugDraftsTests.InputCarriesFramesAndEnvironment;
var
  mSource: TAtlasIssueDraftSource;
  mInput: TIssueDraftInput;
  mDraft: TIssueDraft;
begin
  mSource := Crash;
  mSource.Platform := 'Win32';
  mInput := TAtlasBugDrafts.InputOf(mSource, Facts, YouTrackTarget);
  mDraft := TIssueDrafts.Build(mInput);
  Assert.AreEqual('EConvertError in TGewicht.Parse: ''' + #$2026 + ',' + #$2026 +
    ' kg'' is not a valid floating point value', mDraft.Title);
  Assert.Contains(mDraft.Markdown, '- `Kasse.Gewicht.pas:42` TGewicht.Parse');
  Assert.Contains(mDraft.Markdown, 'Atlas 2.6.0 ' + #$00B7 + ' Delphi 13 Win32 ' + #$00B7 + ' main ' + #$00B7 +
    ' 1a2b3c4d');
  Assert.AreEqual('anna', mInput.Identity[0]);
  Assert.AreEqual('C:\Repo', mInput.Roots[0]);
end;

procedure TAtlasBugDraftsTests.InputWithoutFactsIsEmpty;
var
  mInput: TIssueDraftInput;
begin
  mInput := TAtlasBugDrafts.InputOf(Default(TAtlasIssueDraftSource), Default(TAtlasBugDraftFacts), GitHubTarget);
  Assert.AreEqual('', mInput.DelphiVersion);
  Assert.AreEqual('', mInput.LinkBase);
  Assert.AreEqual('', TIssueDrafts.Title(mInput));
end;

procedure TAtlasBugDraftsTests.BuildInfoWinsOverWorkingCopy;
var
  mSource: TAtlasIssueDraftSource;
  mInput: TIssueDraftInput;
begin
  mSource := Crash;
  mSource.Branch := 'release';
  mSource.Commit := 'ffff0000';
  mInput := TAtlasBugDrafts.InputOf(mSource, Facts, GitHubTarget);
  Assert.AreEqual('release', mInput.Branch);
  Assert.AreEqual('ffff0000', mInput.Commit);
  Assert.AreEqual('', mInput.LinkBase, 'anderer Commit als HEAD: ob er auf dem Server liegt, ist unbekannt');
end;

procedure TAtlasBugDraftsTests.ModifiedBuildIsNamedAndHasNoLinks;
var
  mSource: TAtlasIssueDraftSource;
  mInput: TIssueDraftInput;
begin
  mSource := Crash;
  mSource.Commit := cCommit;
  Assert.Contains(TIssueDrafts.Environment(TAtlasBugDrafts.InputOf(mSource, Facts, GitHubTarget)),
    '1a2b3c4d (letzter lokaler Build)');
  mSource.Dirty := True;
  mInput := TAtlasBugDrafts.InputOf(mSource, Facts, GitHubTarget);
  Assert.AreEqual('', mInput.LinkBase);
  Assert.Contains(TIssueDrafts.Environment(mInput), '1a2b3c4d (letzter lokaler Build, geändert)');
  mInput := TAtlasBugDrafts.InputOf(Crash, Facts, GitHubTarget);
  Assert.IsFalse(mInput.LastBuild or mInput.Dirty, 'ohne Stand des Builds gilt die Arbeitskopie');
end;

procedure TAtlasBugDraftsTests.LinksOnlyForPushedGitHubCommit;
const
  cBase = 'https://github.com/beispiel/atlas/blob/' + cCommit + '/';
var
  mSource: TAtlasIssueDraftSource;
  mFacts: TAtlasBugDraftFacts;
begin
  mSource := Crash;
  Assert.AreEqual(cBase, TAtlasBugDrafts.InputOf(mSource, Facts, GitHubTarget).LinkBase);
  Assert.AreEqual('C:\Repo', TAtlasBugDrafts.InputOf(mSource, Facts, GitHubTarget).LinkRoot);
  mSource.Commit := '1a2b3c4d';
  Assert.AreEqual(cBase, TAtlasBugDrafts.InputOf(mSource, Facts, GitHubTarget).LinkBase, 'Kurzform von HEAD');
  Assert.AreEqual('', TAtlasBugDrafts.InputOf(mSource, Facts, YouTrackTarget).LinkBase, 'YouTrack');
  mFacts := Facts;
  mFacts.Head.Pushed := False;
  Assert.AreEqual('', TAtlasBugDrafts.InputOf(mSource, mFacts, GitHubTarget).LinkBase, 'nicht auf dem Server');
  mFacts := Facts;
  mFacts.Head.Commit := '';
  Assert.AreEqual('', TAtlasBugDrafts.InputOf(mSource, mFacts, GitHubTarget).LinkBase, 'ohne Commit');
end;

procedure TAtlasBugDraftsTests.NoLinksIntoOtherRepository;
var
  mFacts: TAtlasBugDraftFacts;
begin
  mFacts := Facts;
  mFacts.Head.Origin := 'git@github.com:Beispiel/Atlas.git';
  Assert.AreNotEqual('', TAtlasBugDrafts.InputOf(Crash, mFacts, GitHubTarget).LinkBase, 'über SSH geklont');
  mFacts.Head.Origin := 'https://github.com/beispiel/kunden.git';
  Assert.AreEqual('', TAtlasBugDrafts.InputOf(Crash, mFacts, GitHubTarget).LinkBase, 'eigenes Issue-Repository');
  mFacts.Head.Origin := '';
  Assert.AreEqual('', TAtlasBugDrafts.InputOf(Crash, mFacts, GitHubTarget).LinkBase, 'ohne Remote');
end;

procedure TAtlasBugDraftsTests.FillReadsOriginOfWorkingCopy;
var
  mSetup: TAtlasNewIssueSetup;
  mFacts: TAtlasBugDraftFacts;
  mSource: TAtlasIssueDraftSource;
  mFolder: string;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBugDraft-' + TGUID.NewGuid.ToString);
  ForceDirectories(TPath.Combine(mFolder, '.git'));
  try
    TFile.WriteAllText(TPath.Combine(TPath.Combine(mFolder, '.git'), 'config'),
      '[remote "origin"]'#10#9'url = ' + cOrigin + #10);
    mSetup := TAtlasNewIssueSetup.Empty;
    mSetup.Trackers := [TAtlasNewIssueTracker.Create('GitHub', GitHubTarget)];
    mSetup.TrackerIndex := 0;
    mFacts := Facts;
    mFacts.Head.Root := mFolder;
    mFacts.Head.Origin := '';
    mSource := Crash;
    mSource.Frames[1].FileName := TPath.Combine(mFolder, 'Kasse.Gewicht.pas');
    TAtlasBugDrafts.Fill(mSetup, mSource, mFacts);
    Assert.IsTrue(mSetup.Description.Contains('/beispiel/atlas/blob/' + cCommit + '/Kasse.Gewicht.pas#L42'),
      mSetup.Description);
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

procedure TAtlasBugDraftsTests.FormNameIsReadByWords;
begin
  Assert.IsTrue(TAtlasBugDrafts.IsBug('', Form('Bug report', '', nil)));
  Assert.IsTrue(TAtlasBugDrafts.IsBug('', Form('Fehler melden', '', nil)));
  Assert.IsTrue(TAtlasBugDrafts.IsBug('', Form('Report a bug', '', nil)));
  Assert.IsFalse(TAtlasBugDrafts.IsBug('', Form('Debugging', '', nil)), 'kein ganzes Wort');
  Assert.IsFalse(TAtlasBugDrafts.IsBug('', Form('Wunsch', '', ['no bug'])), 'Labels nur ganz');
  Assert.AreEqual(-1, TAtlasBugDrafts.BugFormOf([Form('Bug report', '', nil)]), 'keine Vorwahl');
end;

procedure TAtlasBugDraftsTests.BugTypeAndFormAreFound;
begin
  Assert.AreEqual('Bug', TAtlasBugDrafts.BugTypeOf(['Task', 'Bug', 'Feature']));
  Assert.AreEqual('Fehler', TAtlasBugDrafts.BugTypeOf(['Aufgabe', 'Fehler']));
  Assert.AreEqual('', TAtlasBugDrafts.BugTypeOf(['Task']));
  Assert.AreEqual(1, TAtlasBugDrafts.BugFormOf([Form('Wunsch', '', ['enhancement']), Form('Report', '', ['bug'])]));
  Assert.AreEqual(0, TAtlasBugDrafts.BugFormOf([Form('Report', 'Bug', nil)]));
  Assert.AreEqual(0, TAtlasBugDrafts.BugFormOf([Form('Fehler', '', nil)]), 'Name der Vorlage');
  Assert.AreEqual(-1, TAtlasBugDrafts.BugFormOf([Form('Wunsch', '', nil)]));
end;

procedure TAtlasBugDraftsTests.FillPresetsDialog;
var
  mSetup: TAtlasNewIssueSetup;
  mFacts: TAtlasBugDraftFacts;
begin
  mSetup := TAtlasNewIssueSetup.Empty;
  mSetup.Trackers := [TAtlasNewIssueTracker.Create('Firma', YouTrackTarget),
    TAtlasNewIssueTracker.Create('GitHub', GitHubTarget)];
  mSetup.TrackerIndex := 1;
  mSetup.Facts.Version := '2.6.0';
  mSetup.Facts.Ide := 'Delphi 13 (64-Bit-IDE)';
  mFacts := Default(TAtlasBugDraftFacts);
  mFacts.Head.Root := 'C:\Repo';
  mFacts.Head.Commit := cCommit;
  mFacts.Head.Pushed := True;
  mFacts.Head.Origin := cOrigin;
  TAtlasBugDrafts.Fill(mSetup, Crash, mFacts);
  Assert.IsTrue(mSetup.Bug, 'Typ und Vorlage für Fehler');
  Assert.IsTrue(mSetup.Title.StartsWith('EConvertError in TGewicht.Parse: '), mSetup.Title);
  Assert.IsTrue(mSetup.Description.Contains('/blob/' + cCommit + '/'), 'Verweis zum vorgewählten Tracker');
  Assert.IsTrue(mSetup.Description.Contains('Atlas 2.6.0'), mSetup.Description);
  Assert.IsTrue(mSetup.Description.Contains('Delphi 13'), mSetup.Description);
  Assert.IsTrue(mSetup.Description.StartsWith(mSetup.Facts.Finding), 'Befund ohne die Abschnitte für die Schritte');
  Assert.IsTrue(Length(mSetup.Facts.Finding) < Length(mSetup.Description));
  Assert.IsTrue(mSetup.Facts.Stack.Contains('Kasse.Gewicht.pas:42'), mSetup.Facts.Stack);
  Assert.IsFalse(mSetup.Facts.Stack.Contains('blob'), 'Stapel ohne Markdown');
  Assert.AreEqual('', mSetup.Code);
  // Ohne Tracker keine Verweise, aber derselbe Entwurf.
  mSetup.Trackers := nil;
  mSetup.TrackerIndex := -1;
  TAtlasBugDrafts.Fill(mSetup, Crash, mFacts);
  Assert.IsFalse(mSetup.Description.Contains('/blob/'));
  Assert.IsTrue(mSetup.Description.Contains('Kasse.Gewicht.pas:42'), mSetup.Description);
end;

procedure TAtlasBugDraftsTests.SimilarQueryNamesClassAndTopOwnRoutine;
var
  mLeak: TAtlasIssueDraftSource;
begin
  Assert.AreEqual('"EConvertError" "TGewicht.Parse"', TAtlasBugDrafts.SimilarQuery(Crash));
  mLeak := Default(TAtlasIssueDraftSource);
  mLeak.LeakName := 'TKunde';
  mLeak.LeakCount := 3;
  mLeak.Frames := [DraftFrame('Kunden.TKundenModul.Start', 'C:\Repo\Kunden.pas', 88, True)];
  Assert.AreEqual('"TKunde" "TKundenModul.Start"', TAtlasBugDrafts.SimilarQuery(mLeak));
  mLeak.Frames := nil;
  Assert.AreEqual('', TAtlasBugDrafts.SimilarQuery(mLeak), 'nur der Name träfe zu viel');
end;

/// <summary>Antwort der GitHub-Suche mit ACount offenen Issues ab #11.</summary>
function SearchAnswer(ACount: Integer): string;
var
  mIndex: Integer;
  mItems: TArray<string>;
begin
  mItems := nil;
  for mIndex := 1 to ACount do
  begin
    mItems := mItems + [Format('{"number":%d,"title":"Absturz %d","state":"open"}', [10 + mIndex, mIndex])];
  end;
  Result := '{"total_count":' + IntToStr(ACount) + ',"items":[' + string.Join(',', mItems) + ']}';
end;

procedure TAtlasBugDraftsTests.SimilarListsAtMostThreeWithPage;
var
  mProvider: IAtlasTrackerProvider;
  mFake: TFakeTransport;
  mTransport: IAtlasCiTransport;
  mSimilar: TArray<TAtlasNewIssueSimilar>;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mFake := TFakeTransport.Create;
  mTransport := mFake;
  mFake.Answer('https://api.github.com/search/issues', 200, SearchAnswer(5));
  mSimilar := TAtlasBugDrafts.Similar(mProvider, TAtlasTrackerCall.Create(GitHubTarget, mTransport, 1000),
    TAtlasBugDrafts.SimilarQuery(Crash));
  Assert.AreEqual(3, Integer(Length(mSimilar)));
  Assert.AreEqual('#11', mSimilar[0].Key);
  Assert.AreEqual('Absturz 1', mSimilar[0].Title);
  Assert.AreEqual('open', mSimilar[0].State);
  Assert.AreEqual('https://github.com/beispiel/atlas/issues/11', mSimilar[0].Page);
  Assert.AreEqual(1, Integer(Length(mFake.Calls)), 'eine Anfrage');
  mFake.Calls := nil;
end;

procedure TAtlasBugDraftsTests.SimilarIsEmptyOnErrorAndWithoutQuery;
var
  mProvider: IAtlasTrackerProvider;
  mFake: TFakeTransport;
  mTransport: IAtlasCiTransport;
begin
  mProvider := TAtlasGitHubTracker.Create;
  mFake := TFakeTransport.Create;
  mTransport := mFake;
  Assert.AreEqual(0, Integer(Length(TAtlasBugDrafts.Similar(mProvider, TAtlasTrackerCall.Create(GitHubTarget,
    mTransport, 1000), ''))));
  Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'ohne Suchtext keine Anfrage');
  mFake.FailWith(TAtlasCiFetchError.Network);
  Assert.AreEqual(0, Integer(Length(TAtlasBugDrafts.Similar(mProvider, TAtlasTrackerCall.Create(GitHubTarget,
    mTransport, 1000), 'x'))));
  Assert.AreEqual(0, Integer(Length(TAtlasBugDrafts.Similar(mProvider, TAtlasTrackerCall.Create(GitHubTarget, nil,
    1000), 'x'))), 'ohne Token kein Transport');
  mFake.Calls := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBugDraftsTests);

end.
