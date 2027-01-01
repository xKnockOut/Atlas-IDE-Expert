/// <summary>Tests der Lebensdauer von „Issues zu dieser Methode“ und der Issue-Kennungen in der Zeilenhistorie.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BlameScope.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkHooks;

type
  /// <summary>Haken, die noch jemand hält, erreichen ein freigegebenes Objekt nicht mehr (Modulregel 3).</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeBlameScopeTests = class
  private
    /// <summary>Zuletzt gesetzte Aktionen der Ergebnisliste: Issue öffnen.</summary>
    FOpen: TAtlasCodeLinksListAction;
    /// <summary>Zuletzt gesetzte Aktionen der Ergebnisliste: Commit zeigen.</summary>
    FCommit: TAtlasCodeLinksListAction;
    /// <summary>So oft wurden die Aktionen gesetzt oder gelöst.</summary>
    FChanges: Integer;
    /// <summary>Haken des Prüflings; nur die Aktionen sind belegt.</summary>
    function Hooks: TAtlasCodeLinksHooks;
  public
    /// <summary>Zähler zurücksetzen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gehaltene Aktionen leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Anlegen setzt die Aktionen, Freigeben löst sie.</summary>
    [Test]
    procedure SetsAndReleasesTheListActions;
    /// <summary>Gehaltene Aktionen tun nach dem Freigeben nichts.</summary>
    [Test]
    procedure KeptActionsAreSilentAfterwards;
    /// <summary>Gehaltene Haken der Zeilenhistorie antworten nach dem Freigeben leer.</summary>
    [Test]
    procedure KeptLineHooksAreSilentAfterwards;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Tracker.Issues.Hosting.BlameLinks,
  Atlas.IDE.Tracker.Issues.Hosting.BlameScope;

{ TAtlasIdeBlameScopeTests }

procedure TAtlasIdeBlameScopeTests.Setup;
begin
  FChanges := 0;
end;

procedure TAtlasIdeBlameScopeTests.TearDown;
begin
  FOpen := nil;
  FCommit := nil;
end;

function TAtlasIdeBlameScopeTests.Hooks: TAtlasCodeLinksHooks;
begin
  Result := Default(TAtlasCodeLinksHooks);
  Result.IssueActions :=
    procedure(const AOpen, ACommit: TAtlasCodeLinksListAction)
    begin
      Inc(FChanges);
      FOpen := AOpen;
      FCommit := ACommit;
    end;
end;

procedure TAtlasIdeBlameScopeTests.SetsAndReleasesTheListActions;
var
  mScope: TAtlasIdeBlameScope;
begin
  mScope := TAtlasIdeBlameScope.Create(Hooks);
  try
    Assert.AreEqual(1, FChanges, 'gesetzt');
    Assert.IsTrue(Assigned(FOpen) and Assigned(FCommit), 'belegt');
    // Keine Liste: Die Nummern passen zu nichts.
    FOpen(0, 0);
    FCommit(0, 0);
  finally
    mScope.Free;
  end;
  Assert.AreEqual(2, FChanges, 'gelöst');
  Assert.IsFalse(Assigned(FOpen) or Assigned(FCommit), 'leer');
end;

procedure TAtlasIdeBlameScopeTests.KeptActionsAreSilentAfterwards;
var
  mScope: TAtlasIdeBlameScope;
  mOpen, mCommit: TAtlasCodeLinksListAction;
begin
  mScope := TAtlasIdeBlameScope.Create(Hooks);
  try
    mOpen := FOpen;
    mCommit := FCommit;
  finally
    mScope.Free;
  end;
  mOpen(0, 0);
  mCommit(0, 0);
  Assert.AreEqual(2, FChanges);
end;

procedure TAtlasIdeBlameScopeTests.KeptLineHooksAreSilentAfterwards;
var
  mLinks: TAtlasIdeBlameLinks;
  mHooks: TAtlasBlameHooks;
  mCommit: TAtlasBlameCommit;
  mText: string;
  mTargets: TArray<string>;
begin
  mLinks := TAtlasIdeBlameLinks.Create(Hooks);
  try
    mHooks := mLinks.LineHooks;
  finally
    mLinks.Free;
  end;
  mCommit := Default(TAtlasBlameCommit);
  mText := 'ATL-1';
  Assert.IsFalse(mHooks.Wanted(), 'nicht gewünscht');
  Assert.AreEqual('', mHooks.Suffix('ATL-1'), 'kein Zusatz');
  Assert.IsFalse(mHooks.Describe(mCommit, mText, mTargets), 'kein Hover');
  mHooks.Link(mCommit, 0);
  Assert.AreEqual('ATL-1', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBlameScopeTests);

end.
