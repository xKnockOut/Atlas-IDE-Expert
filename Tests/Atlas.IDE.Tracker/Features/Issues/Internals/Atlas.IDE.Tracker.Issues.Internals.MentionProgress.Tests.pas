/// <summary>Tests der Reihenfolge, in der die Nennungen offener Issues entstehen (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionProgress.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.MentionStore,
  Atlas.IDE.Tracker.Issues.Internals.MentionProgress;

type
  /// <summary>Welcher Schritt als nächster dran ist.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionProgressTests = class
  private
    /// <summary>Zeitpunkt der Tests, AMinutes später.</summary>
    function Later(AMinutes: Integer): TDateTime;
    /// <summary>Issues, geholt nach AMinutes.</summary>
    function Fetched(AMinutes: Integer): TAtlasOpenIssues;
    /// <summary>Nächster Schritt nach AMinutes für das Projekt AProject.</summary>
    procedure Expect(AStep: TAtlasMentionStep; const AProgress: TAtlasMentionProgress; AMinutes: Integer;
      const AProject: string);
  public
    /// <summary>Datei lesen, holen, Namen zuordnen, dann eine Stunde Ruhe.</summary>
    [Test]
    procedure FirstRound;
    /// <summary>Ein frischer Stand von der Platte wird nicht neu geholt.</summary>
    [Test]
    procedure FreshFileSkipsFetch;
    /// <summary>Ein alter Stand von der Platte wird erst einmal zugeordnet, dann neu geholt; ohne Stand gleich
    /// geholt.</summary>
    [Test]
    procedure OldFileIsShownBeforeFetch;
    /// <summary>Nach einem Fehler bleibt der alte Stand; der nächste Versuch wartet.</summary>
    [Test]
    procedure FailureKeepsIssuesAndWaits;
    /// <summary>Unfertiger Index und fehlender Server: bald noch einmal fragen.</summary>
    [Test]
    procedure IncompleteNamesAreAskedAgain;
    /// <summary>Anderes Projekt am selben Tracker: Namen neu zuordnen, nichts neu holen.</summary>
    [Test]
    procedure OtherProjectAsksNamesOnly;
    /// <summary>Nach dem Projektwechsel gilt die Wartezeit des vorigen Projekts nicht.</summary>
    [Test]
    procedure OtherProjectDoesNotWait;
    /// <summary>„Jetzt abfragen“ holt sofort neu, auch in der Wartezeit nach einem Fehler.</summary>
    [Test]
    procedure ExpireFetchesNow;
    /// <summary>„Jetzt abfragen“ lässt den Zeitpunkt des Stands stehen; scheitert es, läuft die Zuordnung weiter.
    /// </summary>
    [Test]
    procedure ExpireKeepsFetched;
    /// <summary>Bleibt die Antwort des Servers unvollständig, werden die Abstände länger; ein anderes Projekt
    /// beginnt von vorn.</summary>
    [Test]
    procedure RetriesOfNamesGetRarer;
    /// <summary>Kommentare eingeschaltet: neu holen.</summary>
    [Test]
    procedure CommentsWantedLater;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract;

const
  /// <summary>Aktives Projekt.</summary>
  cProject = 'C:/P/Shop.dproj';

{ TAtlasMentionProgressTests }

function TAtlasMentionProgressTests.Later(AMinutes: Integer): TDateTime;
begin
  Result := IncMinute(EncodeDate(2026, 12, 22) + EncodeTime(8, 0, 0, 0), AMinutes);
end;

function TAtlasMentionProgressTests.Fetched(AMinutes: Integer): TAtlasOpenIssues;
begin
  Result := TAtlasOpenIssues.Empty;
  Result.Fetched := Later(AMinutes);
end;

procedure TAtlasMentionProgressTests.Expect(AStep: TAtlasMentionStep; const AProgress: TAtlasMentionProgress;
  AMinutes: Integer; const AProject: string);
begin
  Assert.AreEqual(Ord(AStep), Ord(AProgress.Next(Later(AMinutes), AProject, False)));
end;

procedure TAtlasMentionProgressTests.FirstRound;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  Expect(TAtlasMentionStep.Load, mProgress, 0, cProject);
  mProgress.TakeStored(TAtlasOpenIssues.Empty);
  Expect(TAtlasMentionStep.Fetch, mProgress, 0, cProject);
  mProgress.TakeFetched(Fetched(0));
  Expect(TAtlasMentionStep.Names, mProgress, 0, cProject);
  mProgress.TakeNames(cProject, True, Later(0));
  Expect(TAtlasMentionStep.None, mProgress, 0, cProject);
  Expect(TAtlasMentionStep.None, mProgress, 59, cProject);
  Expect(TAtlasMentionStep.Fetch, mProgress, 61, cProject);
end;

procedure TAtlasMentionProgressTests.FreshFileSkipsFetch;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(-30));
  Expect(TAtlasMentionStep.Names, mProgress, 0, cProject);
end;

procedure TAtlasMentionProgressTests.OldFileIsShownBeforeFetch;
var
  mProgress, mWanted: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(-120));
  Expect(TAtlasMentionStep.Names, mProgress, 0, cProject);
  mWanted := mProgress;
  mWanted.Expire;
  Expect(TAtlasMentionStep.Names, mWanted, 0, cProject);
  mWanted.TakeNames(cProject, True, Later(0));
  Expect(TAtlasMentionStep.Fetch, mWanted, 0, cProject);
  // Ohne Antwort des Servers wartet der Abruf nicht auf einen zweiten Versuch.
  mProgress.TakeNames(cProject, False, Later(0));
  Expect(TAtlasMentionStep.Fetch, mProgress, 0, cProject);
end;

procedure TAtlasMentionProgressTests.FailureKeepsIssuesAndWaits;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(-120));
  mProgress.TakeNames(cProject, True, Later(0));
  Expect(TAtlasMentionStep.Fetch, mProgress, 0, cProject);
  mProgress.TakeFailure(TAtlasCiFetchError.Unauthorized, Later(0));
  Assert.AreEqual(Ord(TAtlasCiFetchError.Unauthorized), Ord(mProgress.Error));
  Assert.IsTrue(SameDateTime(Later(-120), mProgress.Issues.Fetched));
  Expect(TAtlasMentionStep.None, mProgress, 9, cProject);
  Expect(TAtlasMentionStep.Fetch, mProgress, 11, cProject);
  mProgress.TakeFetched(Fetched(11));
  Assert.AreEqual(Ord(TAtlasCiFetchError.None), Ord(mProgress.Error));
end;

procedure TAtlasMentionProgressTests.IncompleteNamesAreAskedAgain;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(0));
  mProgress.TakeNames(cProject, False, Later(0));
  Expect(TAtlasMentionStep.None, mProgress, 0, cProject);
  Expect(TAtlasMentionStep.Names, mProgress, 1, cProject);
end;

procedure TAtlasMentionProgressTests.OtherProjectAsksNamesOnly;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(0));
  mProgress.TakeNames(cProject, True, Later(0));
  Expect(TAtlasMentionStep.None, mProgress, 0, 'c:/p/SHOP.dproj');
  Expect(TAtlasMentionStep.Names, mProgress, 0, 'C:/P/Anderes.dproj');
end;

procedure TAtlasMentionProgressTests.OtherProjectDoesNotWait;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(0));
  mProgress.TakeNames(cProject, False, Later(0));
  Expect(TAtlasMentionStep.None, mProgress, 0, cProject);
  Expect(TAtlasMentionStep.Names, mProgress, 0, 'C:/P/Anderes.dproj');
  mProgress.TakeNames('C:/P/Anderes.dproj', False, Later(0));
  Expect(TAtlasMentionStep.None, mProgress, 0, 'C:/P/Anderes.dproj');
end;

procedure TAtlasMentionProgressTests.ExpireFetchesNow;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(0));
  mProgress.TakeNames(cProject, True, Later(0));
  mProgress.TakeFailure(TAtlasCiFetchError.Network, Later(0));
  mProgress.Expire;
  Expect(TAtlasMentionStep.Fetch, mProgress, 0, cProject);
end;

procedure TAtlasMentionProgressTests.ExpireKeepsFetched;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(-5));
  mProgress.Expire;
  Assert.IsTrue(SameDateTime(Later(-5), mProgress.Issues.Fetched));
  mProgress.TakeFailure(TAtlasCiFetchError.Network, Later(0));
  Expect(TAtlasMentionStep.Names, mProgress, 0, cProject);
  mProgress.TakeNames(cProject, True, Later(0));
  Expect(TAtlasMentionStep.Fetch, mProgress, 11, cProject);
  mProgress.TakeFetched(Fetched(11));
  mProgress.TakeNames(cProject, True, Later(11));
  Expect(TAtlasMentionStep.None, mProgress, 11, cProject);
end;

procedure TAtlasMentionProgressTests.RetriesOfNamesGetRarer;
var
  mProgress: TAtlasMentionProgress;
  mRound: Integer;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(0));
  for mRound := 1 to 10 do
  begin
    mProgress.TakeNames(cProject, False, Later(0));
  end;
  Expect(TAtlasMentionStep.None, mProgress, 5, cProject);
  Expect(TAtlasMentionStep.Names, mProgress, 6, cProject);
  mProgress.TakeNames('C:/P/Anderes.dproj', False, Later(0));
  Expect(TAtlasMentionStep.Names, mProgress, 1, 'C:/P/Anderes.dproj');
end;

procedure TAtlasMentionProgressTests.CommentsWantedLater;
var
  mProgress: TAtlasMentionProgress;
begin
  mProgress := TAtlasMentionProgress.Start;
  mProgress.TakeStored(Fetched(0));
  mProgress.TakeNames(cProject, True, Later(0));
  Assert.AreEqual(Ord(TAtlasMentionStep.Fetch), Ord(mProgress.Next(Later(0), cProject, True)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionProgressTests);

end.
