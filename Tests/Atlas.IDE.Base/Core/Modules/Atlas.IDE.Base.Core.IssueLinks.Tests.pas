unit Atlas.IDE.Base.Core.IssueLinks.Tests;

// Tests zu TAtlasIssueLinks (#1123): Die Adresse kommt vom laufenden Tracker und verschwindet mit ihm.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIssueLinksTests = class
  public
    [Test]
    procedure WithoutTrackerEmpty;
    [Test]
    procedure UrlFollowsTheModule;
    /// <summary>Resolver fragt die Registry von Base; ohne Tracker leer statt Fehler.</summary>
    [Test]
    procedure ResolverWithoutTrackerEmpty;
  end;

implementation

uses
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Base.Foundation.IssueLinks,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.IssueLinks,
  Atlas.IDE.Base.Core.Modules.Registry;

type
  /// <summary>Modul „tracker“, läuft bis Stop.</summary>
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  private
    FStopped: Boolean;
  public
    /// <summary>Nur mit Kennung.</summary>
    function Info: TAtlasModuleInfo;
    /// <summary>Läuft.</summary>
    procedure Start;
    /// <summary>Läuft nicht mehr.</summary>
    procedure Stop;
    /// <summary>Läuft bis Stop.</summary>
    function IsActive: Boolean;
  end;

  /// <summary>Adressen mit fester Basis.</summary>
  TFakeLinks = class(TInterfacedObject, IAtlasIssueLinks)
  public
    /// <summary>Beispieladresse mit AKey.</summary>
    function Url(const AKey: string): string;
  end;

{ TFakeModule }

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'tracker';
end;

procedure TFakeModule.Start;
begin
  FStopped := False;
end;

procedure TFakeModule.Stop;
begin
  FStopped := True;
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := not FStopped;
end;

{ TFakeLinks }

function TFakeLinks.Url(const AKey: string): string;
begin
  Result := 'https://tracker.example/' + AKey;
end;

{ TAtlasIssueLinksTests }

procedure TAtlasIssueLinksTests.WithoutTrackerEmpty;
var
  mRegistry: IAtlasModuleRegistry;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  Assert.AreEqual('', TAtlasIssueLinks.Url(mRegistry, '312'));
  Assert.AreEqual('', TAtlasIssueLinks.Url(nil, '312'));
end;

procedure TAtlasIssueLinksTests.UrlFollowsTheModule;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: IAtlasModule;
  mScope: IAtlasModuleScope;
  mLinks: IAtlasIssueLinks;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mModule := TFakeModule.Create;
  mScope := mRegistry.RegisterModule(mModule);
  mLinks := TFakeLinks.Create;
  mScope.Provide(IAtlasIssueLinks, mLinks);
  Assert.AreEqual('https://tracker.example/312', TAtlasIssueLinks.Url(mRegistry, '312'));
  mModule.Stop;
  Assert.AreEqual('', TAtlasIssueLinks.Url(mRegistry, '312'));
end;

procedure TAtlasIssueLinksTests.ResolverWithoutTrackerEmpty;
var
  mUrl: TAtlasDocIssueUrl;
begin
  mUrl := TAtlasIssueLinks.Resolver();
  Assert.AreEqual('', mUrl('312'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueLinksTests);

end.
