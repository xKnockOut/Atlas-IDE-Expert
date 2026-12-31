unit Atlas.IDE.Welcome.Page.Internals.Greeting.Tests;

// Grußzeile der Willkommensseite: Tageszeit und Vorname.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeGreetingTests = class
  public
    [Test]
    procedure DayTimeByHour;
    [Test]
    procedure FirstNameFromDisplayName;
    [Test]
    procedure FirstNameFromLastCommaFirst;
    [Test]
    procedure FirstNameFromUserName;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.Greeting,
  Atlas.IDE.Welcome.Page.Contract.Views;

{ TAtlasWelcomeGreetingTests }

procedure TAtlasWelcomeGreetingTests.DayTimeByHour;
begin
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Night, TAtlasWelcomeGreeting.DayTimeOf(0));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Night, TAtlasWelcomeGreeting.DayTimeOf(4));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Morning, TAtlasWelcomeGreeting.DayTimeOf(5));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Morning, TAtlasWelcomeGreeting.DayTimeOf(10));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Day, TAtlasWelcomeGreeting.DayTimeOf(11));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Day, TAtlasWelcomeGreeting.DayTimeOf(17));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Evening, TAtlasWelcomeGreeting.DayTimeOf(18));
  Assert.AreEqual<TAtlasDayTime>(TAtlasDayTime.Evening, TAtlasWelcomeGreeting.DayTimeOf(23));
end;

procedure TAtlasWelcomeGreetingTests.FirstNameFromDisplayName;
begin
  Assert.AreEqual('Marco', TAtlasWelcomeGreeting.FirstName('Marco Beispiel', 'mbeispiel'));
  Assert.AreEqual('Marco', TAtlasWelcomeGreeting.FirstName('  Marco  ', ''));
end;

procedure TAtlasWelcomeGreetingTests.FirstNameFromLastCommaFirst;
begin
  Assert.AreEqual('Marco', TAtlasWelcomeGreeting.FirstName('Beispiel, Marco', 'mbeispiel'));
  Assert.AreEqual('Anna', TAtlasWelcomeGreeting.FirstName('Muster-Frau, Anna Lena', ''));
end;

procedure TAtlasWelcomeGreetingTests.FirstNameFromUserName;
begin
  Assert.AreEqual('Marco', TAtlasWelcomeGreeting.FirstName('', 'marco.beispiel'));
  Assert.AreEqual('Marco', TAtlasWelcomeGreeting.FirstName('', 'FIRMA\marco_beispiel'));
  Assert.AreEqual('Marco', TAtlasWelcomeGreeting.FirstName('', 'marco@example.com'));
  Assert.AreEqual('Dev', TAtlasWelcomeGreeting.FirstName('', 'dev'));
  Assert.AreEqual('', TAtlasWelcomeGreeting.FirstName('', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeGreetingTests);

end.
