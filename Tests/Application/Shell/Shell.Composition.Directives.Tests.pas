unit Shell.Composition.Directives.Tests;

// Direktiven je Datei: ohne Arbeitsbereich keine Symbole und kein Build-Ziel, Includes im Ordner der Datei.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Workspaces,
  Shell.Composition.Directives;

type
  [TestFixture]
  TShellDirectivesTests = class
  private
    FRegistry: TShellWorkspaceRegistry;
    FDirectives: TShellDirectives;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich: keine Symbole, auch nicht für die uses-Suche.</summary>
    [Test]
    procedure NoWorkspaceNoDefines;
    /// <summary>Ohne Projekt kein Build-Ziel.</summary>
    [Test]
    procedure NoProjectNoBuildTarget;
    /// <summary>Quelle ohne Projekt ist leer; Includes sucht der Resolver im Ordner der Datei.</summary>
    [Test]
    procedure SourceWithoutProject;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.Preprocessor,
  Lsp.Contract.Editor;

const
  cFile = 'C:\Projekt\A.pas';

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TShellDirectivesTests }

procedure TShellDirectivesTests.Setup;
var
  mRegistry: TShellWorkspaceRegistryServices;
begin
  mRegistry := Default(TShellWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TShellWorkspaceRegistry.Create(mRegistry);
  FDirectives := TShellDirectives.Create(FRegistry);
end;

procedure TShellDirectivesTests.TearDown;
begin
  FreeAndNil(FDirectives);
  FreeAndNil(FRegistry);
end;

procedure TShellDirectivesTests.NoWorkspaceNoDefines;
var
  mDefines: TArray<string>;
begin
  Assert.IsFalse(FDirectives.Defines()(TDocumentUris.FromPath(cFile), mDefines));
  Assert.AreEqual(0, Integer(Length(mDefines)));
  Assert.IsFalse(FDirectives.TreeDefines()(TDocumentUris.FromPath(cFile), mDefines));
  Assert.AreEqual(0, Integer(Length(FDirectives.UsesDefines()(cFile))));
end;

procedure TShellDirectivesTests.NoProjectNoBuildTarget;
var
  mPlatform, mConfig: string;
begin
  Assert.IsFalse(FDirectives.BuildTarget()(TDocumentUris.FromPath(cFile), mPlatform, mConfig));
  Assert.AreEqual('', mPlatform);
  Assert.AreEqual('', mConfig);
end;

procedure TShellDirectivesTests.SourceWithoutProject;
var
  mSource: TLspDirectiveSource;
  mResolver: TIncludeResolver;
begin
  mSource := FDirectives.Source()(TDocumentUris.FromPath(cFile));
  Assert.IsFalse(mSource.HasProject);
  Assert.IsFalse(mSource.HasDefines);
  Assert.AreEqual(0, Integer(Length(mSource.Defines)));
  mResolver := FDirectives.IncludeResolver(TDocumentUris.FromPath(cFile));
  Assert.IsTrue(Assigned(mResolver));
  Assert.IsTrue(Assigned(FDirectives.TreeIncludes()(TDocumentUris.FromPath(cFile))));
end;

initialization
  TDUnitX.RegisterTestFixture(TShellDirectivesTests);

end.
