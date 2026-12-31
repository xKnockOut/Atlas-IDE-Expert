/// <summary>Tests der Fragen nach dem Ursprung einer Zeile (#2588) ohne Editor, git und svn.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Origins.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineOriginsTests = class
  public
    /// <summary>Erst unbekannt, nach der Antwort gemerkt; je Zeile läuft git bzw. svn einmal.</summary>
    [Test]
    procedure AsksOncePerLine;
    /// <summary>Die Zeile kommt 0-basiert an und geht 1-basiert an die Versionsverwaltung.</summary>
    [Test]
    procedure LineIsOneBasedForVcs;
    /// <summary>Ohne Merge bleibt der Hover, wie er ist: kein Neuaufbau, keine zweite Frage.</summary>
    [Test]
    procedure WithoutMergeStaysQuiet;
    /// <summary>Ein Fehler zählt wie „ohne Merge“ und wird nicht bei jedem Überfahren wiederholt.</summary>
    [Test]
    procedure FailureStaysQuiet;
    /// <summary>Nur eine Frage zur Zeit; wer dazwischen kam, bekommt danach den Neuaufbau.</summary>
    [Test]
    procedure SecondLineWaitsForFirst;
    /// <summary>Erst fragt ein Klick ohne Rückruf, dann der Hover derselben Zeile mit einem: Er wird neu aufgebaut, und
    /// eine weitere Frage ohne Rückruf ändert daran nichts.</summary>
    [Test]
    procedure HoverAfterClickIsRebuilt;
    /// <summary>Wie oben, wenn der Hover inzwischen auf einer anderen Zeile steht.</summary>
    [Test]
    procedure HoverOfOtherLineAfterClickAsksAgain;
    /// <summary>Nach Forget verfällt eine laufende Antwort, und die Zeile wird neu gefragt.</summary>
    [Test]
    procedure ForgetDropsRunningAnswer;
    /// <summary>Startet nichts (Versionsverwaltung beendet), fragt das nächste Überfahren wieder.</summary>
    [Test]
    procedure NotStartedAsksAgain;
    /// <summary>Eine Versionsverwaltung ohne diese Fähigkeit wird nicht gefragt.</summary>
    [Test]
    procedure WithoutCapabilityNoRun;
    /// <summary>Hinter einem Merge zeigt der Hover den Commit, der die Zeile geändert hat (#2588).</summary>
    [Test]
    procedure EntryOfReplacesMerge;
    /// <summary>Git nennt den Commit schon in blame: Der Eintrag bleibt.</summary>
    [Test]
    procedure EntryOfKeepsCommitFromBlame;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Null,
  Atlas.IDE.VersionControl.LineChanges.Internals.Origins;

type
  /// <summary>Versionsverwaltung, die nur den Ursprung kennt.</summary>
  TFakeOriginVcs = class(TAtlasNullVersionControl, IAtlasVcsLineOrigin)
  public
    /// <summary>Antwort auf LineOrigin.</summary>
    Origin: TAtlasVcsLineOrigin;
    /// <summary>Ergebnis von LineOrigin.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>„Datei:Zeile:Revision“ je Aufruf.</summary>
    Calls: TArray<string>;
    /// <inheritdoc/>
    function LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
      out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
  end;

  /// <summary>Hintergrund von Hand: Der Test bestimmt, wann die Arbeit läuft.</summary>
  TFakeRun = class
  public
    /// <summary>Wartende Arbeit und ihr Ende im Hauptthread.</summary>
    Work, Done: TArray<TProc>;
    /// <summary>Startet nichts.</summary>
    Refuse: Boolean;
    /// <summary>So oft wurde der Hover neu aufgebaut.</summary>
    Changed: Integer;
    /// <summary>Reiht AWork und ADone ein.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Führt die älteste Arbeit samt Ende aus.</summary>
    procedure Step;
    /// <summary>Fragen über diesen Hintergrund.</summary>
    function Origins: IAtlasLineOrigins;
    /// <summary>Zählt den Neuaufbau.</summary>
    function OnChanged: TProc;
  end;

{ TFakeOriginVcs }

function TFakeOriginVcs.LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
  out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
begin
  Calls := Calls + [AFileName + ':' + IntToStr(ALine) + ':' + ARevision];
  AOrigin := Origin;
  Result := Outcome;
end;

{ TFakeRun }

function TFakeRun.Run(const AWork, ADone: TProc): Boolean;
var
  mCount: Integer;
begin
  Result := not Refuse;
  if Result then
  begin
    mCount := Length(Work);
    SetLength(Work, mCount + 1);
    SetLength(Done, mCount + 1);
    Work[mCount] := AWork;
    Done[mCount] := ADone;
  end;
end;

procedure TFakeRun.Step;
var
  mWork, mDone: TProc;
begin
  mWork := Work[0];
  mDone := Done[0];
  Delete(Work, 0, 1);
  Delete(Done, 0, 1);
  mWork();
  mDone();
end;

function TFakeRun.Origins: IAtlasLineOrigins;
begin
  Result := TAtlasLineOrigins.Create(
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := Run(AWork, ADone);
    end);
end;

function TFakeRun.OnChanged: TProc;
begin
  Result :=
    procedure
    begin
      Inc(Changed);
    end;
end;

/// <summary>Versionsverwaltung mit dem Ursprung ARevision hinter dem Merge r90.</summary>
function NewVcs(const ARevision: string): TFakeOriginVcs;
begin
  Result := TFakeOriginVcs.Create;
  Result.Outcome := TAtlasVcsOutcome.Ok;
  Result.Origin.Revision := ARevision;
  if ARevision <> '' then
  begin
    Result.Origin.Merge := '90';
  end;
end;

/// <summary>Frage nach Zeile ALine (0-basiert) von A.pas in Revision 90.</summary>
function Ask(const AVcs: IAtlasVersionControl; ALine: Integer): TAtlasLineOriginAsk;
begin
  Result.Vcs := AVcs;
  Result.FileName := 'A.pas';
  Result.Line := ALine;
  Result.Revision := '90';
end;

/// <summary>Eintrag von blame zu Revision abc1234.</summary>
function BlameEntry(const AAuthor, ASummary: string; ADate: TDateTime): TAtlasVcsBlameLine;
begin
  Result := Default(TAtlasVcsBlameLine);
  Result.Line := 1;
  Result.Revision := 'abc1234';
  Result.Author := AAuthor;
  Result.Summary := ASummary;
  Result.Date := ADate;
end;

{ TAtlasLineOriginsTests }

procedure TAtlasLineOriginsTests.AsksOncePerLine;
var
  mRun: TFakeRun;
  mVcs: TFakeOriginVcs;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcs := NewVcs('85');
    mVcsRef := mVcs;
    mOrigins := mRun.Origins;
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin), 'läuft noch');
    Assert.AreEqual(1, Integer(Length(mRun.Work)));
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed);
    Assert.IsTrue(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    Assert.AreEqual('85', mOrigin.Revision);
    Assert.AreEqual('90', mOrigin.Merge);
    Assert.AreEqual(1, Integer(Length(mVcs.Calls)));
    Assert.AreEqual(0, Integer(Length(mRun.Work)));
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.LineIsOneBasedForVcs;
var
  mRun: TFakeRun;
  mVcs: TFakeOriginVcs;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcs := NewVcs('85');
    mVcsRef := mVcs;
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 0), mRun.OnChanged(), mOrigin);
    mRun.Step;
    Assert.AreEqual('A.pas:1:90', mVcs.Calls[0]);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.WithoutMergeStaysQuiet;
var
  mRun: TFakeRun;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcsRef := NewVcs('');
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    mRun.Step;
    Assert.AreEqual(0, mRun.Changed);
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    Assert.AreEqual(0, Integer(Length(mRun.Work)), 'keine zweite Frage');
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.FailureStaysQuiet;
var
  mRun: TFakeRun;
  mVcs: TFakeOriginVcs;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcs := NewVcs('85');
    mVcsRef := mVcs;
    mVcs.Outcome := TAtlasVcsOutcome.Failed;
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    mRun.Step;
    Assert.AreEqual(0, mRun.Changed);
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    Assert.AreEqual(0, Integer(Length(mRun.Work)));
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.SecondLineWaitsForFirst;
var
  mRun: TFakeRun;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcsRef := NewVcs('');
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    mOrigins.Find(Ask(mVcsRef, 4), mRun.OnChanged(), mOrigin);
    Assert.AreEqual(1, Integer(Length(mRun.Work)), 'eine Frage zur Zeit');
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed, 'der Hover fragt jetzt nach Zeile 4');
    mOrigins.Find(Ask(mVcsRef, 4), mRun.OnChanged(), mOrigin);
    Assert.AreEqual(1, Integer(Length(mRun.Work)));
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.HoverAfterClickIsRebuilt;
var
  mRun: TFakeRun;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcsRef := NewVcs('85');
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 3), nil, mOrigin);
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    mOrigins.Find(Ask(mVcsRef, 3), nil, mOrigin);
    Assert.AreEqual(1, Integer(Length(mRun.Work)));
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed);
    // Die nächste Frage meldet sich nicht beim alten Hover.
    mOrigins.Find(Ask(mVcsRef, 4), nil, mOrigin);
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed);
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.HoverOfOtherLineAfterClickAsksAgain;
var
  mRun: TFakeRun;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcsRef := NewVcs('');
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 3), nil, mOrigin);
    mOrigins.Find(Ask(mVcsRef, 4), mRun.OnChanged(), mOrigin);
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed, 'der Hover fragt jetzt nach Zeile 4');
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.ForgetDropsRunningAnswer;
var
  mRun: TFakeRun;
  mVcs: TFakeOriginVcs;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcs := NewVcs('85');
    mVcsRef := mVcs;
    mOrigins := mRun.Origins;
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    mOrigins.Forget;
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    Assert.AreEqual(2, Integer(Length(mRun.Work)), 'neuer Stand: neue Frage');
    mRun.Step;
    Assert.AreEqual(0, mRun.Changed, 'alte Antwort verfällt');
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    mRun.Step;
    Assert.AreEqual(1, mRun.Changed);
    Assert.IsTrue(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.NotStartedAsksAgain;
var
  mRun: TFakeRun;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcsRef := NewVcs('85');
    mOrigins := mRun.Origins;
    mRun.Refuse := True;
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    mRun.Refuse := False;
    mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin);
    Assert.AreEqual(1, Integer(Length(mRun.Work)));
    mRun.Step;
    Assert.IsTrue(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.WithoutCapabilityNoRun;
var
  mRun: TFakeRun;
  mVcsRef: IAtlasVersionControl;
  mOrigins: IAtlasLineOrigins;
  mOrigin: TAtlasVcsLineOrigin;
begin
  mRun := TFakeRun.Create;
  try
    mVcsRef := TAtlasNullVersionControl.Create;
    mOrigins := mRun.Origins;
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, 3), mRun.OnChanged(), mOrigin));
    Assert.IsFalse(mOrigins.Find(Ask(nil, 3), mRun.OnChanged(), mOrigin));
    Assert.IsFalse(mOrigins.Find(Ask(mVcsRef, -1), mRun.OnChanged(), mOrigin));
    Assert.AreEqual(0, Integer(Length(mRun.Work)));
  finally
    mRun.Free;
  end;
end;

procedure TAtlasLineOriginsTests.EntryOfReplacesMerge;
var
  mOrigin: TAtlasVcsLineOrigin;
  mEntry: TAtlasVcsBlameLine;
begin
  mOrigin := Default(TAtlasVcsLineOrigin);
  mOrigin.Revision := '48291';
  mOrigin.Author := 'anna';
  mOrigin.Date := EncodeDateTime(2026, 12, 20, 8, 0, 0, 0);
  mOrigin.Message := #10'  Beleg: Kopie je Drucker '#13#10#13#10'Closes #412';
  mOrigin.Merge := '48302';
  mOrigin.Path := '/branches/beleg/src/Druck.pas';
  mEntry := TAtlasLineOrigins.EntryOf(BlameEntry('bert', '', EncodeDateTime(2026, 12, 21, 8, 0, 0, 0)),
    mOrigin);
  Assert.AreEqual('48291', mEntry.Revision);
  Assert.AreEqual('/branches/beleg/src/Druck.pas', mEntry.RepositoryPath);
  Assert.AreEqual('anna', mEntry.Author);
  Assert.AreEqual('Beleg: Kopie je Drucker', mEntry.Summary);
  Assert.IsTrue(SameDateTime(mOrigin.Date, mEntry.Date));
  Assert.AreEqual(1, mEntry.Line);
end;

procedure TAtlasLineOriginsTests.EntryOfKeepsCommitFromBlame;
var
  mOrigin: TAtlasVcsLineOrigin;
  mEntry: TAtlasVcsBlameLine;
begin
  mOrigin := Default(TAtlasVcsLineOrigin);
  mOrigin.Merge := '66dfddce01';
  mEntry := TAtlasLineOrigins.EntryOf(BlameEntry('bert', 'Betreff', EncodeDate(2026, 12, 21)), mOrigin);
  Assert.AreEqual('abc1234', mEntry.Revision);
  Assert.AreEqual('bert', mEntry.Author);
  Assert.AreEqual('Betreff', mEntry.Summary);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineOriginsTests);

end.
