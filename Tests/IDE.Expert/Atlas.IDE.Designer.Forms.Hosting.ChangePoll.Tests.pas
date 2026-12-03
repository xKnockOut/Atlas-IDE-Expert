unit Atlas.IDE.Designer.Forms.Hosting.ChangePoll.Tests;

// Tests für den Takt nach Änderungen (Ereignis-Karte #612, Atlas-Struktur
// #609): erster Aufruf, Schlüssel, Zählerstand, Rückfall nach Zeit, Reset.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerChangePollTests = class
  public
    [Test]
    procedure FirstCallIsDue;
    [Test]
    procedure UnchangedIsNotDue;
    [Test]
    procedure KeyOrRevisionMakesDue;
    [Test]
    procedure FallbackAfterTime;
    [Test]
    procedure ResetMakesDue;
    [Test]
    procedure ChangedWithoutTimeFallback;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Hosting.ChangePoll;

const
  cFull = 3000;

procedure TAtlasDesignerChangePollTests.FirstCallIsDue;
var
  mPoll: TAtlasDesignerChangePoll;
begin
  mPoll := Default(TAtlasDesignerChangePoll);
  Assert.IsTrue(mPoll.Due('Form1', 0, 100, cFull));
end;

procedure TAtlasDesignerChangePollTests.UnchangedIsNotDue;
var
  mPoll: TAtlasDesignerChangePoll;
begin
  mPoll := Default(TAtlasDesignerChangePoll);
  mPoll.Due('Form1', 4, 100, cFull);
  Assert.IsFalse(mPoll.Due('Form1', 4, 1100, cFull));
  Assert.IsFalse(mPoll.Due('Form1', 4, 3099, cFull));
end;

procedure TAtlasDesignerChangePollTests.KeyOrRevisionMakesDue;
var
  mPoll: TAtlasDesignerChangePoll;
begin
  mPoll := Default(TAtlasDesignerChangePoll);
  mPoll.Due('Form1', 4, 100, cFull);
  Assert.IsTrue(mPoll.Due('Form1', 5, 200, cFull), 'Designer meldet eine Änderung');
  Assert.IsFalse(mPoll.Due('Form1', 5, 300, cFull));
  Assert.IsTrue(mPoll.Due('Form2', 5, 400, cFull), 'anderes Formular');
end;

procedure TAtlasDesignerChangePollTests.FallbackAfterTime;
var
  mPoll: TAtlasDesignerChangePoll;
begin
  mPoll := Default(TAtlasDesignerChangePoll);
  mPoll.Due('Form1', 4, 100, cFull);
  Assert.IsTrue(mPoll.Due('Form1', 4, 3100, cFull), 'Rückfall nach der vollen Zeit');
  Assert.IsFalse(mPoll.Due('Form1', 4, 3200, cFull), 'danach wieder ab dem letzten Durchlauf');
  Assert.IsTrue(mPoll.Due('Form1', 4, 50, cFull), 'Uhr zurückgesprungen');
end;

procedure TAtlasDesignerChangePollTests.ResetMakesDue;
var
  mPoll: TAtlasDesignerChangePoll;
begin
  mPoll := Default(TAtlasDesignerChangePoll);
  mPoll.Due('Form1', 4, 100, cFull);
  mPoll.Reset;
  Assert.IsTrue(mPoll.Due('Form1', 4, 200, cFull));
end;

procedure TAtlasDesignerChangePollTests.ChangedWithoutTimeFallback;
var
  mPoll: TAtlasDesignerChangePoll;
begin
  // Designer-Leiste (#3504): Ohne Meldung des Designers bleibt die Arbeit aus, auch nach langer Zeit.
  mPoll := Default(TAtlasDesignerChangePoll);
  Assert.IsTrue(mPoll.Changed('Form1', 4), 'erster Aufruf');
  Assert.IsFalse(mPoll.Changed('Form1', 4), 'unverändert');
  Assert.IsTrue(mPoll.Changed('Form1', 5), 'Meldung des Designers');
  Assert.IsTrue(mPoll.Changed('Form2', 5), 'anderes Formular');
  Assert.IsFalse(mPoll.Changed('Form2', 5));
  mPoll.Reset;
  Assert.IsTrue(mPoll.Changed('Form2', 5), 'nach Reset');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerChangePollTests);

end.
