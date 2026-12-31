unit Atlas.IDE.Welcome.Core.IdeLayout.Tests;

// „Atlas“ auf der Willkommensseite der IDE: sichern und oben einsetzen, exakt zurückschreiben, aufräumen und den
// gewünschten Stand nach dem Start wiederholen. Registry im Speicher, Dateien im Testordner.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Foundation.Registry,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Welcome.Core.IdeLayout;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIdeLayoutTests = class
  private
    FFolder: string;
    FRegistry: IAtlasRegistryAccess;
    FLayout: TAtlasIdeWelcomeIdeLayout;
    FAvailable: Boolean;
    FWanted: Boolean;
    FMessages: Integer;
    /// <summary>Layout der IDE als Text zum Vergleichen.</summary>
    function Snapshot: string;
    /// <summary>Steht „Atlas“ oben?</summary>
    function AtlasOnTop: Boolean;
    /// <summary>Gibt es die Datei AName im Testordner?</summary>
    function HasFile(const AName: string): Boolean;
    /// <summary>Umgebung, die Registry, Ordner und Schalter des Tests liest.</summary>
    function Host: TAtlasIdeLayoutHost;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PlaceBacksUpOnceAndPutsAtlasOnTop;
    [Test]
    procedure PlaceNeedsAWelcomePage;
    [Test]
    procedure UnplaceRestoresExactly;
    [Test]
    procedure UnplaceWithoutBackupOnlyReports;
    [Test]
    procedure PendingAtlasIsRepeatedUntilTheIdeKeepsIt;
    [Test]
    procedure PendingAtlasEndsWhenNoLongerWanted;
    [Test]
    procedure RetireUsesUpTheBackup;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.MemoryRegistry,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Core.IdePlugins,
  Atlas.IDE.Welcome.Core.HostLayout,
  Atlas.IDE.Welcome.Core.RegistryBackup,
  Atlas.IDE.Welcome.Core.HostLayout.TestSupport;

const
  cBaseKey = '\Software\Embarcadero\BDS\23.0';
  cPending = 'welcomepage-layout-pending';

{ TAtlasIdeLayoutTests }

procedure TAtlasIdeLayoutTests.Setup;
var
  mKey: TAtlasRegKey;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-idelayout-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  FRegistry := TAtlasMemoryRegistry.Create;
  mKey := Delphi12Export;
  try
    TAtlasRegistryKeys.Replace(FRegistry, cWelcomePath, mKey);
  finally
    mKey.Free;
  end;
  FAvailable := True;
  FWanted := True;
  FMessages := 0;
  FLayout := TAtlasIdeWelcomeIdeLayout.Create(Host);
end;

procedure TAtlasIdeLayoutTests.TearDown;
begin
  FreeAndNil(FLayout);
  FRegistry := nil;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TAtlasIdeLayoutTests.Host: TAtlasIdeLayoutHost;
begin
  Result := Default(TAtlasIdeLayoutHost);
  Result.Registry := FRegistry;
  Result.BaseKey := cBaseKey;
  Result.Folder := FFolder;
  Result.Available :=
    function: Boolean
    begin
      Result := FAvailable;
    end;
  Result.AtlasWanted :=
    function: Boolean
    begin
      Result := FWanted;
    end;
  Result.Message := TAtlasMessageSink.Create(
    procedure(AText: string)
    begin
      Inc(FMessages);
    end);
end;

function TAtlasIdeLayoutTests.Snapshot: string;
begin
  Result := TAtlasWelcomeBackup.Snapshot(FRegistry, cWelcomePath);
end;

function TAtlasIdeLayoutTests.AtlasOnTop: Boolean;
var
  mLayout: TAtlasHostLayout;
begin
  mLayout := ReadLayout(TAtlasRegistryKeys.Read(FRegistry, cWelcomePath));
  Result := mLayout.HasAtlasOnTop(TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cBoard),
    TAtlasWelcomeIds.cPluginPrefix);
end;

function TAtlasIdeLayoutTests.HasFile(const AName: string): Boolean;
begin
  Result := FileExists(TPath.Combine(FFolder, AName));
end;

procedure TAtlasIdeLayoutTests.PlaceBacksUpOnceAndPutsAtlasOnTop;
var
  mBefore: string;
begin
  mBefore := Snapshot;
  Assert.IsTrue(FLayout.Place(True));
  Assert.IsTrue(AtlasOnTop);
  Assert.AreEqual(1, FMessages, 'mit Meldung');
  Assert.IsTrue(FLayout.Place(False));
  Assert.AreEqual(1, FMessages, 'ohne Meldung');
  // Die zweite Sicherung enthielte schon Atlas; es zählt die erste.
  Assert.IsTrue(FLayout.Unplace(False));
  Assert.AreEqual(mBefore, Snapshot);
end;

procedure TAtlasIdeLayoutTests.PlaceNeedsAWelcomePage;
var
  mBefore: string;
begin
  mBefore := Snapshot;
  FAvailable := False;
  Assert.IsFalse(FLayout.Place(True));
  Assert.AreEqual(mBefore, Snapshot);
  Assert.IsFalse(HasFile(TAtlasWelcomeBackup.cFileName));
  Assert.AreEqual(0, FMessages);
end;

procedure TAtlasIdeLayoutTests.UnplaceRestoresExactly;
var
  mBefore: string;
begin
  mBefore := Snapshot;
  FLayout.Place(False);
  Assert.IsTrue(FLayout.Unplace(True));
  Assert.AreEqual(mBefore, Snapshot);
  Assert.IsFalse(HasFile(TAtlasWelcomeBackup.cFileName), 'die Sicherung ist verbraucht');
  Assert.IsTrue(HasFile(cPending), 'bis die IDE den Stand übernimmt');
  Assert.AreEqual(1, FMessages);
  FLayout.CheckPending;
  Assert.IsFalse(HasFile(cPending), 'der Stand gilt schon');
end;

procedure TAtlasIdeLayoutTests.UnplaceWithoutBackupOnlyReports;
var
  mBefore: string;
begin
  mBefore := Snapshot;
  Assert.IsFalse(FLayout.Unplace(True));
  Assert.AreEqual(1, FMessages);
  Assert.IsFalse(FLayout.Unplace(False));
  Assert.AreEqual(1, FMessages);
  Assert.AreEqual(mBefore, Snapshot);
end;

procedure TAtlasIdeLayoutTests.PendingAtlasIsRepeatedUntilTheIdeKeepsIt;
var
  mBefore: TAtlasRegKey;
begin
  mBefore := TAtlasRegistryKeys.Read(FRegistry, cWelcomePath);
  try
    FLayout.Place(False);
    // Die IDE schreibt beim Beenden ihr Layout aus dem Speicher zurück.
    TAtlasRegistryKeys.Replace(FRegistry, cWelcomePath, mBefore);
  finally
    mBefore.Free;
  end;
  FLayout.CheckPending;
  Assert.IsTrue(AtlasOnTop, 'wiederholt');
  Assert.IsTrue(HasFile(cPending), 'noch nicht von der IDE übernommen');
  FLayout.CheckPending;
  Assert.IsFalse(HasFile(cPending), 'übernommen');
end;

procedure TAtlasIdeLayoutTests.PendingAtlasEndsWhenNoLongerWanted;
begin
  FLayout.Place(False);
  FWanted := False;
  FLayout.CheckPending;
  Assert.IsFalse(HasFile(cPending));
end;

procedure TAtlasIdeLayoutTests.RetireUsesUpTheBackup;
var
  mBefore: string;
begin
  mBefore := Snapshot;
  FLayout.Place(False);
  FLayout.Retire;
  Assert.AreEqual(mBefore, Snapshot);
  Assert.IsFalse(HasFile(TAtlasWelcomeBackup.cFileName));
  Assert.AreEqual(1, FMessages);
  FLayout.ClearPending;
  Assert.IsFalse(HasFile(cPending));
  FLayout.Retire;
  Assert.AreEqual(1, FMessages, 'nichts mehr zu tun');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeLayoutTests);

end.
