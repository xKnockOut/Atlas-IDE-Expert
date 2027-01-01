unit Atlas.IDE.Base.Core.SettingsSection.Tests;

// Grundklasse der Abschnitte der Module (#1456): Fabrik je Seite, einmal bauen, nach Close nichts mehr, Schalter
// des Moduls mit der Beschriftung aus dem Katalog.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsSectionTests = class
  public
    /// <summary>Die Fabrik liefert je Aufruf einen neuen Abschnitt der Klasse.</summary>
    [Test]
    procedure FactoryCreatesNewSection;
    /// <summary>Die Quelle fragt je Optionsseite die übergebene Routine.</summary>
    [Test]
    procedure SourceAsksItsRoutine;
    /// <summary>Ein Abschnitt baut seine Zeilen einmal; nach Close baut er nicht mehr.</summary>
    [Test]
    procedure BuildsOnceAndNotAfterClose;
    /// <summary>Der Schalter des Moduls heißt wie im Katalog, ein Schalter mit eigener Beschriftung wie übergeben.
    /// </summary>
    [Test]
    procedure ModuleSwitchUsesCatalogCaption;
    /// <summary>Beitrag zu einem anderen Modul (#1903): nur mit Gastgeber gebaut, steht in dessen Knoten.</summary>
    [Test]
    procedure ContributionNeedsHostAndShowsThere;
    /// <summary>Der Adapter reicht jeden Aufruf der Seite an den Abschnitt des Features weiter.</summary>
    [Test]
    procedure AdapterForwardsToSection;
    /// <summary>Der Abschnitt lebt so lange wie der Adapter.</summary>
    [Test]
    procedure AdapterFreesSection;
    /// <summary>ProvideIn und ProvideFrom melden über den Scope an: Besitzer ist das Modul, je Seite ein neuer
    /// Abschnitt.</summary>
    [Test]
    procedure AdapterIsProvidedByScope;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.Plugin.Registration.Contract;

type
  TTestSection = class(TAtlasSettingsSection)
  private
    FBuilds: Integer;
    FModule: TCheckBox;
    FNotes: TCheckBox;
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Close; override;
    property Builds: Integer read FBuilds;
    property ModuleCheck: TCheckBox read FModule;
    property NotesCheck: TCheckBox read FNotes;
  end;

  /// <summary>Vertrag des Gastgebers im Test.</summary>
  ITestHost = interface
    ['{5D1E7A30-2B44-4C8E-9F61-3A7B0C2E9D15}']
  end;

  TTestHost = class(TInterfacedObject, ITestHost)
  end;

  TTestContribution = class(TTestSection, IAtlasSettingsContribution)
  public
    function HostContract: TGUID;
  end;

  /// <summary>Abschnitt eines Features: zählt mit, was die Seite ruft.</summary>
  TFeatureSection = class(TAtlasOptionsSection)
  private
    FCalls: string;
  protected
    procedure BuildRows; override;
  public
    class var
      /// <summary>Lebende Abschnitte.</summary>
      Living: Integer;
    constructor Create; override;
    destructor Destroy; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure WindowReady; override;
    function Show(const AKey, AArgument: string): Boolean; override;
    procedure Close; override;
    property Calls: string read FCalls;
  end;

  /// <summary>Scope des Moduls atlas.help, der nur festhält, was er bereitstellen soll.</summary>
  TRecordingScope = class(TInterfacedObject, IAtlasModuleScope)
  private
    FProvided: TArray<IInterface>;
  public
    function ModuleId: string;
    function IsOpen: Boolean;
    procedure Own(const ARegistration: IAtlasRegistration);
    function Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
    function Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
    property Provided: TArray<IInterface> read FProvided;
  end;

const
  cNotesCaption = 'Notizen im Test';

/// <summary>Sichtbar samt aller Eltern bis zum Reiter (nicht gewählte Reiter sind selbst unsichtbar).</summary>
function Shown(AControl: TControl; APage: TControl): Boolean;
begin
  Result := True;
  while (AControl <> nil) and (AControl <> APage) and not (AControl is TTabSheet) do
  begin
    Result := Result and AControl.Visible;
    AControl := AControl.Parent;
  end;
end;

{ TFeatureSection }

constructor TFeatureSection.Create;
begin
  inherited Create;
  Inc(Living);
end;

destructor TFeatureSection.Destroy;
begin
  Dec(Living);
  inherited Destroy;
end;

function TFeatureSection.AreaId: string;
begin
  Result := 'Editor';
end;

procedure TFeatureSection.BuildRows;
begin
  FCalls := FCalls + 'Build ';
end;

procedure TFeatureSection.Load(const AValues: IAtlasSettingsValues);
begin
  FCalls := FCalls + 'Load ';
end;

procedure TFeatureSection.Save(const AValues: IAtlasSettingsValues);
begin
  FCalls := FCalls + 'Save ';
end;

procedure TFeatureSection.WindowReady;
begin
  FCalls := FCalls + 'WindowReady ';
end;

function TFeatureSection.Show(const AKey, AArgument: string): Boolean;
begin
  FCalls := FCalls + AKey + '=' + AArgument + ' ';
  Result := True;
end;

procedure TFeatureSection.Close;
begin
  FCalls := FCalls + 'Close';
  inherited Close;
end;

{ TRecordingScope }

function TRecordingScope.ModuleId: string;
begin
  Result := 'atlas.help';
end;

function TRecordingScope.IsOpen: Boolean;
begin
  Result := True;
end;

procedure TRecordingScope.Own(const ARegistration: IAtlasRegistration);
begin
  // Im Test meldet niemand etwas an.
end;

function TRecordingScope.Provide(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration;
begin
  Assert.IsTrue(IsEqualGUID(AIID, IAtlasSettingsSectionProvider), 'Vertrag');
  FProvided := FProvided + [AObject];
  Result := nil;
end;

function TRecordingScope.Subscribe(const AListener: IAtlasRegistryListener): IAtlasRegistration;
begin
  Result := nil;
end;

{ TTestContribution }

function TTestContribution.HostContract: TGUID;
begin
  Result := ITestHost;
end;

{ TTestSection }

procedure TTestSection.BuildRows;
begin
  Inc(FBuilds);
  FModule := ModuleSwitch('bookmarks.enabled');
  FNotes := Switch('notes.enabled', cNotesCaption);
end;

function TTestSection.OwnerId: string;
begin
  Result := 'atlas.test';
end;

function TTestSection.AreaId: string;
begin
  Result := 'Editor';
end;

procedure TTestSection.Close;
begin
  FModule := nil;
  FNotes := nil;
  inherited Close;
end;

{ TAtlasSettingsSectionTests }

procedure TAtlasSettingsSectionTests.FactoryCreatesNewSection;
var
  mProvider: IAtlasSettingsSectionProvider;
  mFirst, mSecond: IAtlasSettingsSection;
begin
  mProvider := TAtlasSettingsSectionFactory.Create(TTestSection);
  mFirst := mProvider.CreateSection;
  mSecond := mProvider.CreateSection;
  Assert.AreNotSame(mFirst, mSecond, 'je Seite ein neuer Abschnitt');
  Assert.AreEqual('Editor', mFirst.AreaId);
end;

procedure TAtlasSettingsSectionTests.SourceAsksItsRoutine;
var
  mProvider: IAtlasSettingsSectionProvider;
  mFirst, mSecond: IAtlasSettingsSection;
  mCalls: Integer;
begin
  mCalls := 0;
  mProvider := TAtlasSettingsSectionSource.Create(
    function: IAtlasSettingsSection
    begin
      Inc(mCalls);
      Result := TTestSection.Create;
    end);
  mFirst := mProvider.CreateSection;
  mSecond := mProvider.CreateSection;
  Assert.AreEqual(2, mCalls);
  Assert.AreNotSame(mFirst, mSecond, 'je Seite ein neuer Abschnitt');
end;

procedure TAtlasSettingsSectionTests.BuildsOnceAndNotAfterClose;
var
  mSection: TTestSection;
  mSectionRef: IAtlasSettingsSection;
  mRegistration: IAtlasRegistration;
  mPage: TAtlasSettingsPage;
begin
  mSection := TTestSection.Create;
  mSectionRef := mSection;
  mRegistration := ProvideSection(mSectionRef);
  try
    mPage := TAtlasSettingsPage.Create(nil);
    try
      Assert.AreEqual(1, mSection.Builds);
      Assert.IsFalse(mSection.Closed);
      mSectionRef.Build(nil);
      Assert.AreEqual(1, mSection.Builds, 'nur einmal');
    finally
      mPage.Free;
    end;
    Assert.IsTrue(mSection.Closed, 'die Seite schließt den Abschnitt');
    Assert.IsNull(mSection.NotesCheck);
    // Eine weitere Seite bekommt denselben, geschlossenen Abschnitt: Er baut nicht mehr.
    mPage := TAtlasSettingsPage.Create(nil);
    mPage.Free;
    Assert.AreEqual(1, mSection.Builds, 'nach Close nichts mehr');
  finally
    mRegistration.Revoke;
  end;
end;

procedure TAtlasSettingsSectionTests.ModuleSwitchUsesCatalogCaption;
var
  mSection: TTestSection;
  mSectionRef: IAtlasSettingsSection;
  mRegistration: IAtlasRegistration;
  mPage: TAtlasSettingsPage;
  mIndex: Integer;
  mExpected: string;
begin
  mSection := TTestSection.Create;
  mSectionRef := mSection;
  mRegistration := ProvideSection(mSectionRef);
  try
    mPage := TAtlasSettingsPage.Create(nil);
    try
      mPage.LoadFrom(TAtlasPluginSettings.Defaults);
      mIndex := mPage.Catalog.IndexOfName('BookmarksEnabled');
      Assert.IsTrue(mIndex >= 0);
      Assert.AreSame(CheckOf(mPage, 'BookmarksEnabled'), mSection.ModuleCheck, 'an den Schlüssel gebunden');
      mExpected := mPage.Catalog[mIndex].Caption;
      if TAtlasStrings.Language = TAtlasLanguage.English then
      begin
        mExpected := mPage.Catalog[mIndex].CaptionEn;
      end;
      Assert.AreEqual(mExpected, string(mSection.ModuleCheck.Caption));
      Assert.AreEqual(cNotesCaption, string(mSection.NotesCheck.Caption));
    finally
      mPage.Free;
    end;
  finally
    mRegistration.Revoke;
  end;
end;

procedure TAtlasSettingsSectionTests.ContributionNeedsHostAndShowsThere;
var
  mSection: TTestContribution;
  mSectionRef: IAtlasSettingsSection;
  mRegistration, mHost: IAtlasRegistration;
  mPage: TAtlasSettingsPage;
begin
  mSection := TTestContribution.Create;
  mSectionRef := mSection;
  mRegistration := ProvideSection(mSectionRef);
  try
    // Ohne Gastgeber: nicht gebaut.
    mPage := TAtlasSettingsPage.Create(nil);
    mPage.Free;
    Assert.AreEqual(0, mSection.Builds, 'ohne Gastgeber kein Abschnitt');
  finally
    mRegistration.Revoke;
  end;
  mSection := TTestContribution.Create;
  mSectionRef := mSection;
  mRegistration := ProvideSection(mSectionRef);
  // Gastgeber ist Base (Besitzer ''): Der Abschnitt steht im Knoten Base, nicht in dem seines Besitzers.
  mHost := AtlasModuleRegistry.Provide(ITestHost, TTestHost.Create as ITestHost);
  try
    mPage := TAtlasSettingsPage.Create(nil);
    try
      Assert.AreEqual(1, mSection.Builds, 'mit Gastgeber gebaut');
      mPage.ApplyScope(TAtlasSettingsNodeScope.Module('atlas.test', ''));
      Assert.IsFalse(Shown(mSection.NotesCheck, mPage), 'nicht beim Besitzer');
    finally
      mPage.Free;
    end;
    mSection := TTestContribution.Create;
    mSectionRef := mSection;
    mRegistration.Revoke;
    mRegistration := ProvideSection(mSectionRef);
    mPage := TAtlasSettingsPage.Create(nil);
    try
      mPage.ApplyScope(TAtlasSettingsNodeScope.Base);
      Assert.IsTrue(mPage.ScopeHasContent);
      Assert.IsTrue(Shown(mSection.NotesCheck, mPage), 'beim Gastgeber');
    finally
      mPage.Free;
    end;
  finally
    mHost.Revoke;
    mRegistration.Revoke;
  end;
end;

procedure TAtlasSettingsSectionTests.AdapterForwardsToSection;
var
  mSection: TFeatureSection;
  mAdapter: IAtlasSettingsSection;
begin
  mSection := TFeatureSection.Create;
  mAdapter := TAtlasSettingsSectionAdapter.Create('atlas.help', mSection);
  Assert.AreEqual('atlas.help', mAdapter.OwnerId);
  Assert.AreEqual('Editor', mAdapter.AreaId);
  mAdapter.Build(nil);
  mAdapter.Load(nil);
  mAdapter.Save(nil);
  mAdapter.WindowReady;
  Assert.IsTrue(mAdapter.Show('a', 'b'));
  mAdapter.Close;
  Assert.AreEqual('Build Load Save WindowReady a=b Close', mSection.Calls);
  Assert.IsTrue(mSection.Closed);
end;

procedure TAtlasSettingsSectionTests.AdapterFreesSection;
var
  mAdapter: IAtlasSettingsSection;
  mLiving: Integer;
begin
  mLiving := TFeatureSection.Living;
  mAdapter := TAtlasSettingsSectionAdapter.Create('atlas.help', TFeatureSection.Create);
  Assert.AreEqual(mLiving + 1, TFeatureSection.Living);
  mAdapter := nil;
  Assert.AreEqual(mLiving, TFeatureSection.Living);
end;

procedure TAtlasSettingsSectionTests.AdapterIsProvidedByScope;
var
  mScope: TRecordingScope;
  mScopeRef: IAtlasModuleScope;
  mFirst, mSecond: IAtlasSettingsSection;
  mItem: IInterface;
  mLiving: Integer;
begin
  mLiving := TFeatureSection.Living;
  mScope := TRecordingScope.Create;
  mScopeRef := mScope;
  TAtlasSettingsSectionAdapter.ProvideIn(mScopeRef, TFeatureSection);
  TAtlasSettingsSectionAdapter.ProvideFrom(mScopeRef,
    function: TAtlasOptionsSection
    begin
      Result := TFeatureSection.Create;
    end);
  Assert.AreEqual(2, Integer(Length(mScope.Provided)));
  Assert.AreEqual(mLiving, TFeatureSection.Living, 'Abschnitte erst für eine Seite');
  for mItem in mScope.Provided do
  begin
    mFirst := (mItem as IAtlasSettingsSectionProvider).CreateSection;
    mSecond := (mItem as IAtlasSettingsSectionProvider).CreateSection;
    Assert.AreEqual('atlas.help', mFirst.OwnerId);
    Assert.AreEqual(mLiving + 2, TFeatureSection.Living, 'je Seite ein neuer Abschnitt');
    mFirst := nil;
    mSecond := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsSectionTests);

end.
