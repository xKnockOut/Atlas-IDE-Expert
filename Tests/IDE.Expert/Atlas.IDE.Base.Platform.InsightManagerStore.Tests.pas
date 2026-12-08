unit Atlas.IDE.Base.Platform.InsightManagerStore.Tests;

// Tests für TAtlasInsightManagerStore mit eigenen Schlüsseln unter HKCU: Der Merker wird nur geschrieben, wenn der
// Manager danach so steht wie verlangt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasInsightManagerStoreTests = class
  private
    FRoot: string;
    function OptionsKey: string;
    function MarkerKey: string;
    /// <summary>Legt den Optionsschlüssel mit dem Manager AManager an.</summary>
    procedure CreateOptions(const AManager: string);
    /// <summary>Merker vorhanden?</summary>
    function HasMarker: Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Manager wird umgestellt, der Merker hält es fest; Read liefert beides.</summary>
    [Test]
    procedure WriteSwitchesManagerAndSetsMarker;
    /// <summary>Steht der Manager schon richtig, wird nur der Merker geschrieben (Ergebnis False).</summary>
    [Test]
    procedure SameManagerOnlyWritesMarker;
    /// <summary>Fehlt der Optionsschlüssel der IDE, wird nichts umgestellt: Auch der Merker bleibt aus.</summary>
    [Test]
    procedure MissingOptionsKeyLeavesMarkerAlone;
    /// <summary>Ein vorhandener Merker bleibt ohne Optionsschlüssel, wie er war.</summary>
    [Test]
    procedure MissingOptionsKeyKeepsExistingMarker;
    /// <summary>Ohne Wert des Managers liest Read nichts.</summary>
    [Test]
    procedure ReadWithoutValueFails;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Win.Registry,
  Atlas.IDE.Base.Platform.InsightManagerStore;

const
  cMarker = 'IdeInsightManagerSwitched 37.0';
  cAtlas = 'Atlas.CodeInsight';
  cIde = 'Borland.CodeInsight.LSP.Pascal';

{ TAtlasInsightManagerStoreTests }

procedure TAtlasInsightManagerStoreTests.Setup;
begin
  FRoot := 'Software\Atlas\Tests\InsightManager' + TGUID.NewGuid.ToString;
end;

procedure TAtlasInsightManagerStoreTests.TearDown;
var
  mRegistry: TRegistry;
begin
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    mRegistry.DeleteKey(OptionsKey);
    mRegistry.DeleteKey(MarkerKey);
    mRegistry.DeleteKey(FRoot);
  finally
    mRegistry.Free;
  end;
  FRoot := '';
end;

function TAtlasInsightManagerStoreTests.OptionsKey: string;
begin
  Result := FRoot + '\Options';
end;

function TAtlasInsightManagerStoreTests.MarkerKey: string;
begin
  Result := FRoot + '\Atlas';
end;

procedure TAtlasInsightManagerStoreTests.CreateOptions(const AManager: string);
var
  mRegistry: TRegistry;
begin
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    Assert.IsTrue(mRegistry.OpenKey(OptionsKey, True));
    mRegistry.WriteString(TAtlasInsightManagerStore.cManagerValue, AManager);
    mRegistry.CloseKey;
  finally
    mRegistry.Free;
  end;
end;

function TAtlasInsightManagerStoreTests.HasMarker: Boolean;
var
  mRegistry: TRegistry;
begin
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    Result := mRegistry.OpenKey(MarkerKey, False) and mRegistry.ValueExists(cMarker);
    mRegistry.CloseKey;
  finally
    mRegistry.Free;
  end;
end;

procedure TAtlasInsightManagerStoreTests.WriteSwitchesManagerAndSetsMarker;
var
  mManager: string;
  mSwitched: Boolean;
begin
  CreateOptions(cAtlas);
  Assert.IsTrue(TAtlasInsightManagerStore.Write(OptionsKey, MarkerKey, cMarker, cIde, True), 'Manager geschrieben');
  Assert.IsTrue(TAtlasInsightManagerStore.Read(OptionsKey, MarkerKey, cMarker, mManager, mSwitched));
  Assert.AreEqual(cIde, mManager);
  Assert.IsTrue(mSwitched, 'Merker gesetzt');
  mManager := '';
end;

procedure TAtlasInsightManagerStoreTests.SameManagerOnlyWritesMarker;
var
  mManager: string;
  mSwitched: Boolean;
begin
  CreateOptions(cIde);
  Assert.IsFalse(TAtlasInsightManagerStore.Write(OptionsKey, MarkerKey, cMarker, cIde, True), 'nichts umgestellt');
  Assert.IsTrue(TAtlasInsightManagerStore.Read(OptionsKey, MarkerKey, cMarker, mManager, mSwitched));
  Assert.IsTrue(mSwitched, 'der Manager steht wie verlangt: Merker geschrieben');
  Assert.IsFalse(TAtlasInsightManagerStore.Write(OptionsKey, MarkerKey, cMarker, cIde, False));
  Assert.IsTrue(TAtlasInsightManagerStore.Read(OptionsKey, MarkerKey, cMarker, mManager, mSwitched));
  Assert.IsFalse(mSwitched, 'Merker zurückgenommen');
  mManager := '';
end;

procedure TAtlasInsightManagerStoreTests.MissingOptionsKeyLeavesMarkerAlone;
begin
  Assert.IsFalse(TAtlasInsightManagerStore.Write(OptionsKey, MarkerKey, cMarker, cIde, True));
  Assert.IsFalse(HasMarker, 'kein Merker ohne Umstellung');
end;

procedure TAtlasInsightManagerStoreTests.MissingOptionsKeyKeepsExistingMarker;
var
  mManager: string;
  mSwitched: Boolean;
  mRegistry: TRegistry;
begin
  CreateOptions(cAtlas);
  Assert.IsTrue(TAtlasInsightManagerStore.Write(OptionsKey, MarkerKey, cMarker, cIde, True));
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    Assert.IsTrue(mRegistry.DeleteKey(OptionsKey));
  finally
    mRegistry.Free;
  end;
  Assert.IsFalse(TAtlasInsightManagerStore.Write(OptionsKey, MarkerKey, cMarker, cAtlas, False));
  Assert.IsFalse(TAtlasInsightManagerStore.Read(OptionsKey, MarkerKey, cMarker, mManager, mSwitched),
    'kein Manager lesbar');
  Assert.IsTrue(mSwitched, 'Merker unverändert');
  mManager := '';
end;

procedure TAtlasInsightManagerStoreTests.ReadWithoutValueFails;
var
  mManager: string;
  mSwitched: Boolean;
begin
  Assert.IsFalse(TAtlasInsightManagerStore.Read(OptionsKey, MarkerKey, cMarker, mManager, mSwitched));
  Assert.AreEqual('', mManager);
  Assert.IsFalse(mSwitched);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInsightManagerStoreTests);

end.
