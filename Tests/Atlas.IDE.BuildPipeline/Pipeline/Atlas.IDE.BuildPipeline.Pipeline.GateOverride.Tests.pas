unit Atlas.IDE.BuildPipeline.Pipeline.GateOverride.Tests;

// Einmaliges Übersteuern eines blockierten Builds (#2639) ohne IDE: wann der Dialog erscheint, die Befundarten, der
// Eintrag mit Grund und die Erlaubnis für genau einen Build, alles ohne Fenster.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasGateOverrideTests = class
  public
    /// <summary>Der Dialog erscheint nur für Builds des Benutzers (make, build) und nur mit build.gateOverride.
    /// </summary>
    [Test]
    procedure OfferedOnlyForUserBuildsWithTheSettingOn;
    /// <summary>Befundarten der Prüfung: je Regel eine mit Zahl, die häufigste zuerst, Syntaxfehler ohne Regel als
    /// "syntax".</summary>
    [Test]
    procedure KindsOfGateGroupByRule;
    /// <summary>Befundarten des Release-Wächters: je Regel-ID eine.</summary>
    [Test]
    procedure KindsOfReleaseGroupByRule;
    /// <summary>#2659: Befundarten der Prüfung von SDK und Bereitstellung, Quelle im Eintrag.</summary>
    [Test]
    procedure KindsAndEntryOfDelivery;
    /// <summary>#2659: Derselbe Befund zweimal binnen 10 s lässt den zweiten Build laufen, einmal.</summary>
    [Test]
    procedure RepeatPassesOnlyTheSecondTimeWithinTheWindow;
    /// <summary>Der Eintrag trägt Zeit, Quelle, Branch, Commit, Befundarten und den bereinigten Grund.</summary>
    [Test]
    procedure EntryCarriesTheDecision;
    /// <summary>Die Frage trägt, was der Dialog zeigt: Quelle, Projekt, Zahl, Befundarten und Stufe.</summary>
    [Test]
    procedure AskCarriesWhatTheDialogShows;
    /// <summary>Eine Erlaubnis gilt für das eine Projekt (Groß- und Kleinschreibung egal), bis sie zurückgenommen
    /// wird oder abläuft.</summary>
    [Test]
    procedure GrantCoversOneProjectUntilRevokedOrExpired;
    /// <summary>Die Frage geht nach dem Abbruch genau einmal an den Empfänger, und nur für das Projekt, das sie
    /// gestellt hat.</summary>
    [Test]
    procedure TicketDeliversTheQuestionOnce;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride;

const
  cProjectFile = 'C:\P\Kasse.dproj';

function Project(AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := cProjectFile;
  Result.Kind := AKind;
  Result.Configuration := 'Release';
  Result.Platform := 'Win32';
end;

function Finding(const ACode: string): TAtlasGateFinding;
begin
  Result := Default(TAtlasGateFinding);
  Result.FileName := 'C:\P\Main.pas';
  Result.Problem := Default(TAtlasProblem);
  Result.Problem.Code := ACode;
end;

procedure TAtlasGateOverrideTests.OfferedOnlyForUserBuildsWithTheSettingOn;
var
  mInfo: TAtlasCompileProject;
begin
  Assert.IsTrue(TAtlasGateOverride.Offered(True, Project(TAtlasCompileKind.Make)));
  Assert.IsTrue(TAtlasGateOverride.Offered(True, Project(TAtlasCompileKind.Build)));
  Assert.IsFalse(TAtlasGateOverride.Offered(False, Project(TAtlasCompileKind.Make)), 'build.gateOverride aus');
  Assert.IsFalse(TAtlasGateOverride.Offered(True, Project(TAtlasCompileKind.Check)), 'Syntaxprüfung');
  mInfo := Project(TAtlasCompileKind.Make);
  mInfo.RequestedBy := 'mcp';
  Assert.IsFalse(TAtlasGateOverride.Offered(True, mInfo), 'Auftrag ohne Benutzer');
  mInfo := Project(TAtlasCompileKind.Make);
  mInfo.Background := True;
  Assert.IsFalse(TAtlasGateOverride.Offered(True, mInfo), 'Hintergrundprüfung');
end;

procedure TAtlasGateOverrideTests.KindsOfGateGroupByRule;
var
  mKinds: TArray<TAtlasProjectGateKind>;
begin
  mKinds := TAtlasGateOverride.KindsOfGate([Finding('unused-uses'), Finding('metric-method-length'),
    Finding(''), Finding('metric-method-length')]);
  Assert.AreEqual(3, Integer(Length(mKinds)));
  Assert.AreEqual('metric-method-length', mKinds[0].Rule, 'häufigste zuerst');
  Assert.AreEqual(2, mKinds[0].Count);
  Assert.AreEqual('syntax', mKinds[1].Rule, 'ohne Regel = Syntaxfehler, bei Gleichstand nach Name');
  Assert.AreEqual('unused-uses', mKinds[2].Rule);
  Assert.AreEqual(0, Integer(Length(TAtlasGateOverride.KindsOfGate(nil))));
end;

procedure TAtlasGateOverrideTests.KindsOfReleaseGroupByRule;
var
  mFindings: TAtlasReleaseFindings;
  mKinds: TArray<TAtlasProjectGateKind>;
begin
  SetLength(mFindings, 3);
  mFindings[0].Rule := 'release-debug-define';
  mFindings[1].Rule := 'release-assertions';
  mFindings[2].Rule := 'release-debug-define';
  mKinds := TAtlasGateOverride.KindsOfRelease(mFindings);
  Assert.AreEqual(2, Integer(Length(mKinds)));
  Assert.AreEqual('release-debug-define', mKinds[0].Rule);
  Assert.AreEqual(2, mKinds[0].Count);
  Assert.AreEqual('release-assertions', mKinds[1].Rule);
end;

procedure TAtlasGateOverrideTests.KindsAndEntryOfDelivery;
var
  mFindings: TAtlasDeliveryFindings;
  mKinds: TArray<TAtlasProjectGateKind>;
  mEntry: TAtlasProjectGateOverride;
begin
  SetLength(mFindings, 3);
  mFindings[0].Rule := 'delivery-files';
  mFindings[1].Rule := 'delivery-sdk';
  mFindings[2].Rule := 'delivery-files';
  mKinds := TAtlasGateOverride.KindsOfDelivery(mFindings);
  Assert.AreEqual(2, Integer(Length(mKinds)));
  Assert.AreEqual('delivery-files', mKinds[0].Rule);
  Assert.AreEqual(2, mKinds[0].Count);
  Assert.AreEqual('delivery-sdk', mKinds[1].Rule);
  mEntry := TAtlasGateOverride.Entry(TAtlasGateOverrideSource.Delivery, Now, 'main', 'a1b2c3d', mKinds, 'Notfall');
  Assert.AreEqual('delivery', mEntry.Source);
end;

procedure TAtlasGateOverrideTests.RepeatPassesOnlyTheSecondTimeWithinTheWindow;
var
  mRepeat: TAtlasGateRepeat;
begin
  mRepeat := Default(TAtlasGateRepeat);
  Assert.IsFalse(mRepeat.Passes('a', 1000), 'der erste Build mit dem Befund wird blockiert');
  Assert.IsTrue(mRepeat.Passes('a', 1000 + TAtlasGateRepeat.cRepeatMs), 'der zweite binnen 10 s läuft');
  Assert.IsFalse(mRepeat.Passes('a', 1000 + TAtlasGateRepeat.cRepeatMs), 'danach wird wieder geprüft');
  Assert.IsFalse(mRepeat.Passes('b', 2000), 'ein anderer Befund');
  Assert.IsFalse(mRepeat.Passes('a', 3000), 'der Befund davor ist vergessen');
  Assert.IsFalse(mRepeat.Passes('a', 3000 + TAtlasGateRepeat.cRepeatMs + 1), 'nach Ablauf der Frist wird blockiert');
end;

procedure TAtlasGateOverrideTests.EntryCarriesTheDecision;
var
  mEntry: TAtlasProjectGateOverride;
  mAt: TDateTime;
begin
  mAt := EncodeDate(2026, 12, 9) + EncodeTime(8, 30, 0, 0);
  mEntry := TAtlasGateOverride.Entry(TAtlasGateOverrideSource.Release, mAt, 'main', 'a1b2c3d',
    [TAtlasProjectGateKind.Create('release-debug-define', 2)], '  Notfall' + #13#10 + 'Auslieferung ');
  Assert.AreEqual('release', mEntry.Source);
  Assert.AreEqual(mAt, mEntry.At);
  Assert.AreEqual('main', mEntry.Branch);
  Assert.AreEqual('a1b2c3d', mEntry.Commit);
  Assert.AreEqual(1, Integer(Length(mEntry.Kinds)));
  Assert.AreEqual('Notfall Auslieferung', mEntry.Reason);
  Assert.AreEqual('gate', TAtlasGateOverride.Entry(TAtlasGateOverrideSource.Gate, mAt, '', '', nil, 'x').Source);
end;

procedure TAtlasGateOverrideTests.AskCarriesWhatTheDialogShows;
var
  mAsk: TAtlasGateOverrideAsk;
begin
  mAsk := TAtlasGateOverride.Ask(TAtlasGateOverrideSource.Release, Project(TAtlasCompileKind.Build), 3,
    [TAtlasProjectGateKind.Create('release-debug-define', 3)]);
  Assert.AreEqual<TAtlasGateOverrideSource>(TAtlasGateOverrideSource.Release, mAsk.Source);
  Assert.AreEqual(cProjectFile, mAsk.Project.FileName);
  Assert.AreEqual(3, Integer(mAsk.Count));
  Assert.AreEqual('release-debug-define', mAsk.Kinds[0].Rule);
end;

procedure TAtlasGateOverrideTests.GrantCoversOneProjectUntilRevokedOrExpired;
var
  mClock: Int64;
  mGrants: TAtlasGateOverrideGrants;
begin
  mClock := 1000;
  mGrants := TAtlasGateOverrideGrants.Create(
    function: Int64
    begin
      Result := mClock;
    end);
  try
    Assert.IsFalse(mGrants.Active(cProjectFile), 'ohne Erlaubnis');
    mGrants.Grant(cProjectFile);
    Assert.IsTrue(mGrants.Active(cProjectFile));
    Assert.IsTrue(mGrants.Active(LowerCase(cProjectFile)), 'Groß- und Kleinschreibung egal');
    Assert.IsFalse(mGrants.Active('C:\P\Andere.dproj'), 'anderes Projekt');
    mGrants.Revoke(cProjectFile);
    Assert.IsFalse(mGrants.Active(cProjectFile), 'zurückgenommen');
    mGrants.Grant(cProjectFile);
    Inc(mClock, TAtlasGateOverrideGrants.cGrantMs);
    Assert.IsTrue(mGrants.Active(cProjectFile), 'genau am Ende der Frist');
    Inc(mClock);
    Assert.IsFalse(mGrants.Active(cProjectFile), 'abgelaufen');
  finally
    mGrants.Free;
  end;
end;

procedure TAtlasGateOverrideTests.TicketDeliversTheQuestionOnce;
var
  mTicket: TAtlasGateOverrideTicket;
  mAsk: TAtlasGateOverrideAsk;
  mCalls: Integer;
  mCount: Integer;
  mOther: TAtlasCompileProject;
  mProc: TAtlasGateOverrideAskProc;
begin
  mCalls := 0;
  mCount := 0;
  mProc :=
    procedure(const AAsk: TAtlasGateOverrideAsk)
    begin
      Inc(mCalls);
      mCount := AAsk.Count;
    end;
  mAsk := Default(TAtlasGateOverrideAsk);
  mAsk.Project := Project(TAtlasCompileKind.Make);
  mAsk.Count := 3;
  mTicket := Default(TAtlasGateOverrideTicket);
  mTicket.Deliver(mAsk.Project, mProc);
  Assert.AreEqual(0, mCalls, 'ohne Frage nichts');
  mTicket.Put(mAsk);
  mTicket.Deliver(mAsk.Project, nil);
  Assert.AreEqual(0, mCalls, 'ohne Empfänger nichts');
  mTicket.Put(mAsk);
  mOther := Project(TAtlasCompileKind.Make);
  mOther.FileName := 'C:\P\Andere.dproj';
  mTicket.Deliver(mOther, mProc);
  Assert.AreEqual(0, mCalls, 'anderes Projekt');
  mTicket.Put(mAsk);
  mTicket.Deliver(mAsk.Project, mProc);
  mTicket.Deliver(mAsk.Project, mProc);
  Assert.AreEqual(1, mCalls, 'genau einmal');
  Assert.AreEqual(3, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateOverrideTests);

end.
