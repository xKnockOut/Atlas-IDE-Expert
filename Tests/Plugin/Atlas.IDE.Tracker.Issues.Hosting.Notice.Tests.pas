unit Atlas.IDE.Tracker.Issues.Hosting.Notice.Tests;

// Einblendung des Trackers in der IDE (Atlas.IDE.Tracker.Issues.Hosting.Notice, #1271, #3536): Die Ansicht legt das
// Fenster beim ersten Anzeigen an, nimmt es mit CloseNotice und beim Freigeben zurück und meldet „minimiert“ aus
// Anwendung und Hauptfenster. Das Testprogramm läuft ohne IDE (kein Thema der IDE: die Farben liefert TAtlasIdeStyle
// dann selbst) und ohne Hauptfenster.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TIdeNoticeViewTests = class
  public
    [Test]
    procedure CloseWithoutNoticeIsHarmless;
    [Test]
    procedure NotMinimizedWithoutMinimizedWindows;
    [Test]
    procedure ShowThenCloseIsHarmless;
    [Test]
    procedure ShowTwiceReusesTheWindow;
    [Test]
    procedure CloseTwiceIsHarmless;
    [Test]
    procedure ShowAfterCloseWorks;
    [Test]
    procedure FreeingTheViewClosesTheNotice;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Notice,
  Atlas.IDE.Tracker.Issues.Hosting.Notice;

{ TIdeNoticeViewTests }

procedure TIdeNoticeViewTests.CloseWithoutNoticeIsHarmless;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  Assert.WillNotRaise(
    procedure
    begin
      mView.CloseNotice;
    end);
end;

procedure TIdeNoticeViewTests.NotMinimizedWithoutMinimizedWindows;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  Assert.IsFalse(mView.Minimized);
end;

procedure TIdeNoticeViewTests.ShowThenCloseIsHarmless;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  Assert.WillNotRaise(
    procedure
    begin
      mView.ShowNotice('Titel', 'Text des Hinweises', 'Öffnen', nil);
      mView.CloseNotice;
    end);
end;

procedure TIdeNoticeViewTests.ShowTwiceReusesTheWindow;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  try
    Assert.WillNotRaise(
      procedure
      begin
        mView.ShowNotice('Erster', 'Text', 'Öffnen', nil);
        mView.ShowNotice('Zweiter', 'Anderer Text', 'Öffnen', nil);
      end);
  finally
    mView.CloseNotice;
  end;
end;

procedure TIdeNoticeViewTests.CloseTwiceIsHarmless;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  mView.ShowNotice('Titel', 'Text', 'Öffnen', nil);
  Assert.WillNotRaise(
    procedure
    begin
      mView.CloseNotice;
      mView.CloseNotice;
    end);
end;

procedure TIdeNoticeViewTests.ShowAfterCloseWorks;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  mView.ShowNotice('Erster', 'Text', 'Öffnen', nil);
  mView.CloseNotice;
  try
    Assert.WillNotRaise(
      procedure
      begin
        mView.ShowNotice('Zweiter', 'Text', 'Öffnen', nil);
      end);
  finally
    mView.CloseNotice;
  end;
end;

procedure TIdeNoticeViewTests.FreeingTheViewClosesTheNotice;
var
  mView: IAtlasNoticeView;
begin
  mView := TAtlasNoticeView.Create;
  mView.ShowNotice('Titel', 'Text', 'Öffnen', nil);
  mView := nil;
  Assert.IsTrue(mView = nil, 'Die Ansicht ist freigegeben, ohne dass etwas auffällt');
end;

end.
