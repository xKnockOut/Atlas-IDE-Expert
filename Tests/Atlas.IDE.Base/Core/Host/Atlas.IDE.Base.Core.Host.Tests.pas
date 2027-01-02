unit Atlas.IDE.Base.Core.Host.Tests;

// Tests zu TAtlasIdeHost (#1455, #3093): Meldungen und Registrierungsschlüssel über den Zugang zur IDE, den die
// Kompositionswurzel setzt; Dienste vor Install und nach Uninstall leer, Warnungen ohne Dienst in die Meldungsansicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeHostTests = class
  private
    FLines: string;
    procedure UseRecordingIde;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutIdeMessagesAndKeyAreEmpty;
    [Test]
    procedure MessagesGoToTheIde;
    [Test]
    procedure WarningWithoutServicesIsAMessage;
    [Test]
    procedure InstalledServicesAreUsedUntilUninstall;
    /// <summary>Den Abbruch fragt ein Faden von Base ab, der das Modul überlebt: Nach dem Abmelden erreicht er dessen
    /// Rückruf nicht mehr.</summary>
    [Test]
    procedure CancelCallbackEndsWithTheModule;
    /// <summary>Fehler beim Beobachten zählen für das Feature, das beobachtet, nicht für die Willkommensseite
    /// (#4627).</summary>
    [Test]
    procedure WatchFilesNamesTheFeature;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Host;

type
  /// <summary>Modul, das nur angemeldet ist.</summary>
  TIdleModule = class(TInterfacedObject, IAtlasModule)
  public
    /// <summary>Nur die Id.</summary>
    function Info: TAtlasModuleInfo;
    /// <summary>Wirkungslos.</summary>
    procedure Start;
    /// <summary>Wirkungslos.</summary>
    procedure Stop;
    /// <summary>False.</summary>
    function IsActive: Boolean;
  end;

{ TIdleModule }

function TIdleModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'atlas.a';
end;

procedure TIdleModule.Start;
begin
end;

procedure TIdleModule.Stop;
begin
end;

function TIdleModule.IsActive: Boolean;
begin
  Result := False;
end;

{ TIdeHostTests }

procedure TIdeHostTests.UseRecordingIde;
var
  mIde: TAtlasHostIde;
begin
  mIde := Default(TAtlasHostIde);
  mIde.Message :=
    procedure(AText: string)
    begin
      FLines := FLines + AText + '|';
    end;
  mIde.RegistryKey :=
    function: string
    begin
      Result := 'Software\Test\BDS';
    end;
  TAtlasHostIdeAccess.Use(mIde);
end;

procedure TIdeHostTests.TearDown;
begin
  TAtlasHostIdeAccess.Use(Default(TAtlasHostIde));
  TAtlasIdeHost.Uninstall;
  FLines := '';
end;

procedure TIdeHostTests.WithoutIdeMessagesAndKeyAreEmpty;
begin
  TAtlasIdeHost.Message('verloren');
  TAtlasIdeHost.Messages()('verloren');
  Assert.AreEqual('', TAtlasIdeHost.BaseRegistryKey);
  Assert.AreEqual('', FLines);
end;

procedure TIdeHostTests.MessagesGoToTheIde;
begin
  UseRecordingIde;
  TAtlasIdeHost.Message('eins');
  TAtlasIdeHost.Messages()('zwei');
  Assert.AreEqual('eins|zwei|', FLines);
  Assert.AreEqual('Software\Test\BDS', TAtlasIdeHost.BaseRegistryKey);
end;

procedure TIdeHostTests.WarningWithoutServicesIsAMessage;
begin
  UseRecordingIde;
  TAtlasIdeHost.Warning('achtung');
  Assert.AreEqual('achtung|', FLines);
  Assert.IsTrue(TAtlasIdeHost.RunningSession = nil, 'keine Sitzung');
  Assert.AreEqual(-1, TAtlasIdeHost.IndexedUnits);
end;

procedure TIdeHostTests.InstalledServicesAreUsedUntilUninstall;
var
  mServices: TAtlasHostServices;
begin
  UseRecordingIde;
  mServices := Default(TAtlasHostServices);
  mServices.Warning :=
    procedure(AText: string)
    begin
      FLines := FLines + 'W:' + AText + '|';
    end;
  mServices.IndexedUnits :=
    function: Integer
    begin
      Result := 42;
    end;
  TAtlasIdeHost.Install(mServices);
  TAtlasIdeHost.Warning('a');
  Assert.AreEqual(42, TAtlasIdeHost.IndexedUnits);
  TAtlasIdeHost.Uninstall;
  TAtlasIdeHost.Warning('b');
  Assert.AreEqual('W:a|b|', FLines);
  Assert.AreEqual(-1, TAtlasIdeHost.IndexedUnits);
end;

procedure TIdeHostTests.CancelCallbackEndsWithTheModule;
var
  mServices: TAtlasHostServices;
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mAsked: TFunc<Boolean>;
  mCalls: Integer;
begin
  mCalls := 0;
  mServices := Default(TAtlasHostServices);
  mServices.RunRequest :=
    function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean
    begin
      mAsked := ACancelled;
      Result := True;
    end;
  TAtlasIdeHost.Install(mServices);
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TIdleModule.Create as IAtlasModule);
  Assert.IsTrue(TAtlasIdeHost.RunRequestAsync(mScope, TAtlasFeature.Server, TAtlasServerRequest.Create('atlas/x', '{}',
    1000,
    function: Boolean
    begin
      Inc(mCalls);
      Result := False;
    end),
    procedure(AJson: string)
    begin
      Inc(mCalls, 100);
    end));
  Assert.IsFalse(mAsked());
  Assert.AreEqual(1, mCalls);
  mScope := nil;
  mRegistry.UnregisterModule('atlas.a');
  Assert.IsTrue(mAsked(), 'abgemeldet = abgebrochen');
  Assert.AreEqual(1, mCalls, 'das Modul nicht mehr gefragt');
  // Den gemeinsamen Rahmen der anonymen Methoden auflösen.
  mAsked := nil;
  mRegistry := nil;
end;

procedure TIdeHostTests.WatchFilesNamesTheFeature;
var
  mIde: TAtlasHostIde;
  mFeature: TAtlasFeature;
begin
  mFeature := TAtlasFeature.WelcomePage;
  mIde := Default(TAtlasHostIde);
  mIde.WatchFiles :=
    function(AFeature: TAtlasFeature; const AOpened, AClosing: TProc<string>): TProc
    begin
      mFeature := AFeature;
      Result := nil;
    end;
  TAtlasHostIdeAccess.Use(mIde);
  TAtlasHostIdeAccess.WatchFiles(TAtlasFeature.Conflicts, nil, nil);
  Assert.IsTrue(mFeature = TAtlasFeature.Conflicts);
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeHostTests);

end.
