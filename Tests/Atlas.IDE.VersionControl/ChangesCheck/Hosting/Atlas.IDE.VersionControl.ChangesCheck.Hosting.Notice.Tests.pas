unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Notice.Tests;

// Hinweis „Änderungen vor dem Commit“ (#2585): „Anzeigen“, Verhalten und Schwere in der Benachrichtigungszentrale,
// Warten auf die IDE, Wegnehmen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Notice;

type
  /// <summary>TAtlasChangesCheckNotice auf Deutsch.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasChangesCheckNoticeTests = class
  private
    FNotice: TAtlasChangesCheckNotice;
    FShows: Integer;
    FActive: Boolean;
    /// <summary>Steht ein Hinweis auf dem Bildschirm?</summary>
    function Shown: Boolean;
  public
    /// <summary>Hinweis mit Attrappen; die IDE liegt vorn.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt den Hinweis frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Überschrift, Text und eine Antwort „Anzeigen“, die das Ergebnis zeigt.</summary>
    [Test]
    procedure ShowOpensTheResult;
    /// <summary>Die Zentrale bekommt die Schwere und bestimmt, ob eingeblendet wird.</summary>
    [Test]
    procedure CenterKeepsSeverityAndMode;
    /// <summary>Steht ein anderes Programm vorn, wartet der Hinweis: Er blendet sich sonst ungesehen aus.</summary>
    [Test]
    procedure WaitsForTheIde;
    /// <summary>Gilt das Ergebnis nicht mehr, verschwindet der Hinweis, auch ein wartender.</summary>
    [Test]
    procedure DismissTakesTheNoticeAway;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Style.Palette;

const
  /// <summary>Text des Hinweises.</summary>
  cText = 'Atlas meldet 2 Befunde in 1 Datei.';

{ TAtlasChangesCheckNoticeTests }

procedure TAtlasChangesCheckNoticeTests.SetUp;
var
  mServices: TAtlasChangesCheckNoticeServices;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  FShows := 0;
  FActive := True;
  mServices.Active :=
    function: Boolean
    begin
      Result := FActive;
    end;
  mServices.Colors :=
    function: TAtlasColors
    begin
      Result := TAtlasColors.Light;
    end;
  mServices.Show :=
    procedure
    begin
      Inc(FShows);
    end;
  FNotice := TAtlasChangesCheckNotice.Create(mServices);
end;

procedure TAtlasChangesCheckNoticeTests.TearDown;
begin
  FreeAndNil(FNotice);
  TAtlasNotificationCenter.ReleaseDefault;
end;

function TAtlasChangesCheckNoticeTests.Shown: Boolean;
begin
  Result := (FNotice.Toast <> nil) and FNotice.Toast.IsShown;
end;

procedure TAtlasChangesCheckNoticeTests.ShowOpensTheResult;
begin
  FNotice.Notify(cText, False);
  Assert.IsTrue(Shown, 'Hinweis zu sehen');
  Assert.AreEqual('Änderungen vor dem Commit', FNotice.Toast.Title);
  Assert.AreEqual(cText, FNotice.Toast.Text);
  Assert.AreEqual(1, Integer(Length(FNotice.Toast.Actions)));
  Assert.AreEqual('Anzeigen', FNotice.Toast.Actions[0]);
  FNotice.Toast.ClickAction(0);
  Assert.AreEqual(1, FShows);
  Assert.IsFalse(Shown, 'nach der Antwort weg');
end;

procedure TAtlasChangesCheckNoticeTests.CenterKeepsSeverityAndMode;
var
  mCenter: TAtlasNotificationCenter;
  mEnabled: Boolean;
  mItems: TArray<IAtlasNotification>;
begin
  mCenter := TAtlasNotificationCenter.DefaultCenter;
  mEnabled := mCenter.Enabled;
  mCenter.Enabled := True;
  mCenter.SetMode(TAtlasNotificationSources.cChangesCheck, TAtlasNotificationMode.Collect);
  try
    FNotice.Notify(cText, True);
    Assert.IsFalse(Shown, 'nur sammeln');
    mItems := mCenter.Items(TAtlasNotificationSources.cChangesCheck);
    Assert.AreEqual(1, Integer(Length(mItems)));
    Assert.IsTrue(mItems[0].Severity = TAtlasNotificationSeverity.Error, 'mit Fehlern');
    mCenter.Clear;
    FNotice.Notify(cText, False);
    mItems := mCenter.Items(TAtlasNotificationSources.cChangesCheck);
    Assert.IsTrue(mItems[0].Severity = TAtlasNotificationSeverity.Warning, 'ohne Fehler');
  finally
    mItems := nil;
    mCenter.SetMode(TAtlasNotificationSources.cChangesCheck, TAtlasNotificationMode.Show);
    mCenter.Clear;
    mCenter.Enabled := mEnabled;
  end;
end;

procedure TAtlasChangesCheckNoticeTests.WaitsForTheIde;
begin
  FActive := False;
  FNotice.Notify(cText, False);
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'die IDE liegt hinten');
  FActive := True;
  FNotice.ShowWaiting;
  Assert.IsTrue(Shown);
  FNotice.Toast.ClickAction(0);
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'nur einmal');
end;

procedure TAtlasChangesCheckNoticeTests.DismissTakesTheNoticeAway;
begin
  FNotice.Dismiss;
  Assert.IsFalse(Shown, 'noch keiner gezeigt');
  FNotice.Notify(cText, False);
  FNotice.Dismiss;
  Assert.IsFalse(Shown);
  FActive := False;
  FNotice.Notify(cText, False);
  FNotice.Dismiss;
  FActive := True;
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'auch ein wartender');
  Assert.AreEqual(0, FShows, 'keine Antwort');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChangesCheckNoticeTests);

end.
