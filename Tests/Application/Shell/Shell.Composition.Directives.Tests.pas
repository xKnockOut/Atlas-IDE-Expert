unit Shell.Composition.Directives.Tests;

// Direktiven je Datei: ohne Arbeitsbereich keine Symbole und kein Build-Ziel, Includes im Ordner der Datei.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Registry,
  Shell.Composition.Directives;

type
  [TestFixture]
  TShellDirectivesTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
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
    /// <summary>Die Quelle des Parsers nennt die Datei und fragt für Declared bei jedem Aufruf den aktuellen Index.
    /// </summary>
    [Test]
    procedure SourcesAskTheCurrentIndex;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  System.SysUtils,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Documents.Uris,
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

function NoIndex: ISymbolIndex;
begin
  Result := nil;
end;

{ TShellDirectivesTests }

procedure TShellDirectivesTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FDirectives := TShellDirectives.Create(FRegistry, NoIndex);
end;

procedure TShellDirectivesTests.TearDown;
begin
  FreeAndNil(FDirectives);
  FreeAndNil(FRegistry);
end;

procedure TShellDirectivesTests.NoWorkspaceNoDefines;
var
  mDefines: TArray<string>;
  mSource: TPascalSource;
begin
  Assert.IsFalse(FDirectives.Defines()(TDocumentUris.FromPath(cFile), mDefines));
  Assert.AreEqual(0, Integer(Length(mDefines)));
  mSource := FDirectives.Sources()(cFile);
  Assert.AreEqual(0, Integer(Length(mSource.Defines)));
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
  mParserSource: TPascalSource;
begin
  mSource := FDirectives.Source()(TDocumentUris.FromPath(cFile));
  Assert.IsFalse(mSource.HasProject);
  Assert.IsFalse(mSource.HasDefines);
  Assert.AreEqual(0, Integer(Length(mSource.Defines)));
  mParserSource := FDirectives.Sources()(cFile);
  Assert.IsTrue(Assigned(mParserSource.ResolveInclude));
end;

procedure TShellDirectivesTests.SourcesAskTheCurrentIndex;
var
  mDirectives: TShellDirectives;
  mIndex: ISymbolIndex;
  mSource: TPascalSource;
  mSourceOf: TPascalSourceFunc;
begin
  mIndex := nil;
  mDirectives := TShellDirectives.Create(FRegistry,
    function: ISymbolIndex
    begin
      Result := mIndex;
    end);
  try
    mSourceOf := mDirectives.Sources();
    mSource := mSourceOf(cFile);
    Assert.AreEqual(cFile, mSource.FileName);
    Assert.IsFalse(Assigned(mSource.Declared), 'ohne Index unbekannt');
    mIndex := TSymbolIndex.Create;
    mIndex.AddUnit(TIndexExtractor.ExtractText('unit Lib;'#10'interface'#10'type TFoo = class end;'#10 +
      'implementation'#10'end.', 'C:\Projekt\Lib.pas', nil));
    mSource := mSourceOf(cFile);
    Assert.IsTrue(mSource.Declared('TFoo'));
    Assert.IsFalse(mSource.Declared('TBar'));
  finally
    mSourceOf := nil;
    mDirectives.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellDirectivesTests);

end.
