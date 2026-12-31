unit Atlas.IDE.Build.Tasks.Providers.SetupOffer.Tests;

// Gemerkte Antworten auf die Frage, ob „Projektaufgaben einrichten“ (#2298) angeboten wird; Uhr und Suche stellt der
// Test.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupOfferTests = class
  private
    FOffer: IAtlasTaskSetupOffer;
    FNow: UInt64;
    /// <summary>Antwort der Suche.</summary>
    FFound: Boolean;
    /// <summary>So oft wurde gesucht.</summary>
    FSearches: Integer;
    FSearched: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswerIsKeptForAWhile;
    [Test]
    procedure AgedAnswerIsAskedAnew;
    [Test]
    procedure NoIsKeptToo;
    [Test]
    procedure EveryProjectHasItsOwnAnswer;
    [Test]
    procedure ProjectNameIgnoresCase;
    [Test]
    procedure ForgetAsksAnew;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Providers.SetupOffer;

{ TAtlasTaskSetupOfferTests }

procedure TAtlasTaskSetupOfferTests.SetUp;
var
  mHost: TAtlasTaskSetupOfferHost;
begin
  FNow := 1000;
  FFound := True;
  FSearches := 0;
  FSearched := '';
  mHost := Default(TAtlasTaskSetupOfferHost);
  mHost.Compute :=
    function(AProject: string): Boolean
    begin
      Inc(FSearches);
      FSearched := AProject;
      Result := FFound;
    end;
  mHost.Clock :=
    function: UInt64
    begin
      Result := FNow;
    end;
  FOffer := TAtlasTaskSetupOffer.Create(mHost);
end;

procedure TAtlasTaskSetupOfferTests.TearDown;
begin
  FOffer := nil;
  FSearched := '';
end;

procedure TAtlasTaskSetupOfferTests.AnswerIsKeptForAWhile;
begin
  Assert.IsTrue(FOffer.Offered('A.dproj'));
  Assert.AreEqual('A.dproj', FSearched);
  FFound := False;
  FNow := FNow + TAtlasTaskSetupOffer.cKeepMs - 1;
  Assert.IsTrue(FOffer.Offered('A.dproj'));
  Assert.AreEqual(1, FSearches);
end;

procedure TAtlasTaskSetupOfferTests.AgedAnswerIsAskedAnew;
begin
  FOffer.Offered('A.dproj');
  FFound := False;
  FNow := FNow + TAtlasTaskSetupOffer.cKeepMs;
  Assert.IsFalse(FOffer.Offered('A.dproj'));
  Assert.AreEqual(2, FSearches);
  FNow := FNow + TAtlasTaskSetupOffer.cKeepMs - 1;
  Assert.IsFalse(FOffer.Offered('A.dproj'), 'die Frist zählt ab der neuen Antwort');
  Assert.AreEqual(2, FSearches);
end;

procedure TAtlasTaskSetupOfferTests.NoIsKeptToo;
begin
  FFound := False;
  Assert.IsFalse(FOffer.Offered('A.dproj'));
  FFound := True;
  Assert.IsFalse(FOffer.Offered('A.dproj'));
  Assert.AreEqual(1, FSearches);
end;

procedure TAtlasTaskSetupOfferTests.EveryProjectHasItsOwnAnswer;
begin
  Assert.IsTrue(FOffer.Offered('A.dproj'));
  FFound := False;
  Assert.IsFalse(FOffer.Offered('B.dproj'));
  Assert.IsTrue(FOffer.Offered('A.dproj'));
  Assert.AreEqual(2, FSearches);
end;

procedure TAtlasTaskSetupOfferTests.ProjectNameIgnoresCase;
begin
  FOffer.Offered('A.dproj');
  FOffer.Offered('a.DPROJ');
  Assert.AreEqual(1, FSearches);
end;

procedure TAtlasTaskSetupOfferTests.ForgetAsksAnew;
begin
  FOffer.Offered('A.dproj');
  FFound := False;
  FOffer.Forget;
  Assert.IsFalse(FOffer.Offered('A.dproj'));
  Assert.AreEqual(2, FSearches);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskSetupOfferTests);

end.
