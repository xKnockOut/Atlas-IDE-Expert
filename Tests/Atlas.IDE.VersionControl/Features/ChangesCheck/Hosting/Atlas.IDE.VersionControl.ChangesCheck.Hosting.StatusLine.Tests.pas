/// <summary>Statuszeile zur Prüfung der Änderungen (#2585): Texte, Farben und Klick.</summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.StatusLine.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow;

type
  /// <summary>TAtlasChangesCheckStatusLine in einer eigenen Registry.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckStatusLineTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    FRegistry: IAtlasStatusRegistry;
    FLine: IAtlasChangesCheckStatusLine;
    FClicks: Integer;
    /// <summary>Zeigt den Stand AState und liefert die Zeile; nil ohne.</summary>
    function Shown(AState: TAtlasChangesCheckState; APosition, ATotal, AFindings: Integer;
      AHasErrors: Boolean): IAtlasStatusItem;
  public
    /// <summary>Deutsche Texte, leere Registry.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Zeile und Registry frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vor der ersten Antwort ohne Zahlen, danach „n von m“, neutral.</summary>
    [Test]
    procedure RunningShowsProgress;
    /// <summary>Beim Warten steht da, worauf.</summary>
    [Test]
    procedure WaitingNamesReason;
    /// <summary>Sauber ist grün und steht nicht neben „Atlas“.</summary>
    [Test]
    procedure CleanIsGreen;
    /// <summary>Befunde sind gelb, mit einem Fehler rot, und stehen auch neben „Atlas“.</summary>
    [Test]
    procedure FindingsAreYellowOrRed;
    /// <summary>Ohne gültiges Ergebnis gibt es keine Zeile, auch nach dem Freigeben.</summary>
    [Test]
    procedure IdleRemovesLine;
    /// <summary>Ein Klick ruft die Aktion.</summary>
    [Test]
    procedure ClickRunsAction;
  end;

implementation

uses
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.StatusLine;

{ TAtlasChangesCheckStatusLineTests }

procedure TAtlasChangesCheckStatusLineTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FClicks := 0;
  FRegistry := TAtlasStatusRegistry.Create;
  FLine := TAtlasChangesCheckStatusLine.Create(FRegistry,
    procedure
    begin
      Inc(FClicks);
    end);
end;

procedure TAtlasChangesCheckStatusLineTests.TearDown;
begin
  FLine := nil;
  FRegistry := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasChangesCheckStatusLineTests.Shown(AState: TAtlasChangesCheckState; APosition, ATotal,
  AFindings: Integer; AHasErrors: Boolean): IAtlasStatusItem;
var
  mStatus: TAtlasChangesCheckStatus;
begin
  mStatus.State := AState;
  mStatus.Position := APosition;
  mStatus.Total := ATotal;
  mStatus.Findings := AFindings;
  mStatus.HasErrors := AHasErrors;
  FLine.Show(mStatus);
  Result := FRegistry.Find('atlas.vcs.changes');
end;

procedure TAtlasChangesCheckStatusLineTests.RunningShowsProgress;
var
  mItem: IAtlasStatusItem;
begin
  mItem := Shown(TAtlasChangesCheckState.Running, 0, 0, 0, False);
  Assert.IsNotNull(mItem, 'Zeile');
  Assert.AreEqual('Änderungen werden geprüft …', mItem.Text);
  mItem := Shown(TAtlasChangesCheckState.Running, 3, 8, 0, False);
  Assert.AreEqual('Änderungen werden geprüft: 3 von 8', mItem.Text);
  Assert.IsTrue(mItem.State = TAtlasStatusState.Neutral, 'neutral');
  Assert.AreEqual('', mItem.Summary, 'nicht neben „Atlas“');
  Assert.AreEqual(35, mItem.Order, 'Reihenfolge');
end;

procedure TAtlasChangesCheckStatusLineTests.WaitingNamesReason;
begin
  Assert.AreEqual('Änderungen prüfen: wartet auf den Atlas-Server',
    Shown(TAtlasChangesCheckState.WaitingForServer, 0, 0, 0, False).Text);
  Assert.AreEqual('Änderungen prüfen: wartet auf den Index',
    Shown(TAtlasChangesCheckState.WaitingForIndex, 0, 0, 0, False).Text);
end;

procedure TAtlasChangesCheckStatusLineTests.CleanIsGreen;
var
  mItem: IAtlasStatusItem;
begin
  mItem := Shown(TAtlasChangesCheckState.Clean, 2, 2, 0, False);
  Assert.IsNotNull(mItem, 'Zeile');
  Assert.AreEqual('✓ Änderungen sauber', mItem.Text);
  Assert.IsTrue(mItem.State = TAtlasStatusState.Green, 'grün');
  Assert.AreEqual('', mItem.Summary, 'nicht neben „Atlas“');
end;

procedure TAtlasChangesCheckStatusLineTests.FindingsAreYellowOrRed;
var
  mItem: IAtlasStatusItem;
begin
  mItem := Shown(TAtlasChangesCheckState.Findings, 2, 2, 1, False);
  Assert.IsNotNull(mItem, 'Zeile');
  Assert.AreEqual('1 Befund in Änderungen', mItem.Text);
  Assert.IsTrue(mItem.State = TAtlasStatusState.Yellow, 'gelb');
  mItem := Shown(TAtlasChangesCheckState.Findings, 2, 2, 3, True);
  Assert.AreEqual('3 Befunde in Änderungen', mItem.Text);
  Assert.AreEqual('3 Befunde in Änderungen', mItem.Summary);
  Assert.IsTrue(mItem.State = TAtlasStatusState.Red, 'rot');
end;

procedure TAtlasChangesCheckStatusLineTests.IdleRemovesLine;
begin
  Assert.IsNotNull(Shown(TAtlasChangesCheckState.Clean, 1, 1, 0, False), 'Zeile');
  Assert.IsNull(Shown(TAtlasChangesCheckState.Idle, 0, 0, 0, False), 'zurückgesetzt');
  Assert.IsNotNull(Shown(TAtlasChangesCheckState.Clean, 1, 1, 0, False), 'wieder da');
  FLine := nil;
  Assert.IsNull(FRegistry.Find('atlas.vcs.changes'), 'freigegeben');
end;

procedure TAtlasChangesCheckStatusLineTests.ClickRunsAction;
var
  mItem: IAtlasStatusItem;
begin
  mItem := Shown(TAtlasChangesCheckState.Running, 0, 0, 0, False);
  Assert.IsNotNull(mItem, 'Zeile');
  mItem.Execute;
  Assert.AreEqual(1, FClicks);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckStatusLineTests);

end.
