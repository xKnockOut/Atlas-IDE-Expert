unit Lsp.Internals.DirectiveContexts.Tests;

// Kontexte für Direktiven und Compilerschalter aus der Quelle des Hosts: Schalter "directives", Herkunft der Symbole
// aus .dproj, Projektoptionen und Vorgabe des Compilers.

interface

uses
  DUnitX.TestFramework,
  Lsp.Contract.Editor;

type
  [TestFixture]
  TDirectiveContextsTests = class
  private
    FSource: TLspDirectiveSource;
    FAsked: Integer;
    /// <summary>Quelle FSource; zählt die Fragen.</summary>
    function SourceFor(const AUri: string): TLspDirectiveSource;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Symbole nennt der Kontext die Datei und hat einen Include-Resolver.</summary>
    [Test]
    procedure ConditionalWithoutDefines;
    /// <summary>Symbole mit Herkunft; Vorgaben des Compilers und Schalterstände sind keine Projektsymbole.</summary>
    [Test]
    procedure ConditionalNamesOrigins;
    /// <summary>Sind beide Schalter aus, fragt der Kontext nicht nach den Symbolen.</summary>
    [Test]
    procedure DisabledDirectivesAskNothing;
    /// <summary>Schalterkontext ohne Projekt nennt die Datei und keine Herkunft.</summary>
    [Test]
    procedure SwitchesWithoutProject;
    /// <summary>Schalterkontext mit Herkunft Projekt und Vorgabe.</summary>
    [Test]
    procedure SwitchesNameOrigins;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.CompilerSwitches,
  Atlas.Common.Pascal.Preprocessor,
  Lsp.Internals.CompilerSwitchAnswer,
  Lsp.Internals.ConditionalSymbols,
  Lsp.Internals.DirectiveContexts;

const
  cFile = 'C:\Projekt\A.pas';

function DefaultSettings(const AUri: string): TServerSettings;
begin
  Result := TServerSettings.Default;
end;

function DirectivesOff(const AUri: string): TServerSettings;
begin
  Result := SettingsOf('{"directives": {"completion": false, "hover": false}}');
end;

/// <summary>Namen der Symbole mit Herkunft, durch Leerzeichen getrennt.</summary>
function NamesOf(const ASources: TArray<TSymbolSource>): string;
var
  mSource: TSymbolSource;
begin
  Result := ' ';
  for mSource in ASources do
  begin
    Result := Result + mSource.Name + ' ';
  end;
end;

{ TDirectiveContextsTests }

procedure TDirectiveContextsTests.Setup;
begin
  FAsked := 0;
  FSource := Default(TLspDirectiveSource);
end;

procedure TDirectiveContextsTests.TearDown;
begin
  FSource := Default(TLspDirectiveSource);
end;

function TDirectiveContextsTests.SourceFor(const AUri: string): TLspDirectiveSource;
begin
  Inc(FAsked);
  Result := FSource;
end;

procedure TDirectiveContextsTests.ConditionalWithoutDefines;
var
  mContext: TConditionalContext;
begin
  mContext := TDirectiveContexts.ConditionalFor(DefaultSettings, SourceFor)(TDocumentUris.FromPath(cFile));
  Assert.AreEqual(TDocumentUris.ToPath(TDocumentUris.FromPath(cFile)), mContext.FileName);
  Assert.IsFalse(mContext.HasDefines);
  Assert.AreEqual(0, Integer(Length(mContext.Sources)));
  Assert.IsTrue(Assigned(mContext.ResolveInclude));
end;

procedure TDirectiveContextsTests.ConditionalNamesOrigins;
var
  mContext: TConditionalContext;
begin
  FSource.HasProject := True;
  FSource.Project.Config := 'Debug';
  FSource.Project.Platform := 'Win64';
  FSource.HasDefines := True;
  FSource.Defines := TArray<string>.Create('EIGENES', '$R+');
  mContext := TDirectiveContexts.Conditional(TDocumentUris.FromPath(cFile), DefaultSettings, SourceFor);
  Assert.IsTrue(mContext.HasDefines);
  Assert.AreEqual('Debug', mContext.Config);
  Assert.AreEqual('Win64', mContext.Platform);
  Assert.IsTrue(NamesOf(mContext.Sources).Contains(' EIGENES '), NamesOf(mContext.Sources));
  Assert.IsTrue(NamesOf(mContext.Sources).Contains(' WIN64 '), NamesOf(mContext.Sources));
  Assert.IsFalse(NamesOf(mContext.Sources).Contains('$R+'), NamesOf(mContext.Sources));
end;

procedure TDirectiveContextsTests.DisabledDirectivesAskNothing;
var
  mContext: TConditionalContext;
begin
  mContext := TDirectiveContexts.Conditional(TDocumentUris.FromPath(cFile), DirectivesOff, SourceFor);
  Assert.IsFalse(mContext.HoverEnabled);
  Assert.IsFalse(mContext.CompletionEnabled);
  Assert.AreEqual(0, FAsked);
end;

procedure TDirectiveContextsTests.SwitchesWithoutProject;
var
  mContext: TCompilerSwitchContext;
begin
  mContext := TDirectiveContexts.Switches(TDocumentUris.FromPath(cFile), SourceFor);
  Assert.AreEqual(TDocumentUris.ToPath(TDocumentUris.FromPath(cFile)), mContext.FileName);
  Assert.IsFalse(mContext.HasProject);
  Assert.AreEqual(0, Integer(Length(mContext.Input.DefineOrigins)));
  mContext := TDirectiveContexts.Switches(TDocumentUris.FromPath(cFile), nil);
  Assert.AreEqual('', mContext.FileName, 'ohne Quelle nur die Vorgaben');
end;

procedure TDirectiveContextsTests.SwitchesNameOrigins;
var
  mContext: TCompilerSwitchContext;
  mOrigin: TSwitchDefineOrigin;
  mKinds: string;
begin
  FSource.HasProject := True;
  FSource.Project.Platform := 'Win64';
  FSource.HasDefines := True;
  FSource.Defines := TArray<string>.Create('EIGENES', 'WIN64');
  mContext := TDirectiveContexts.Switches(TDocumentUris.FromPath(cFile), SourceFor);
  mKinds := '';
  for mOrigin in mContext.Input.DefineOrigins do
  begin
    if SameText(mOrigin.Name, 'EIGENES') or SameText(mOrigin.Name, 'WIN64') then
    begin
      mKinds := mKinds + UpperCase(mOrigin.Name) + '=' + IntToStr(Ord(mOrigin.Origin.Kind)) + ' ';
    end;
  end;
  Assert.AreEqual('EIGENES=' + IntToStr(Ord(TSwitchOriginKind.Project)) + ' WIN64=' +
    IntToStr(Ord(TSwitchOriginKind.Default)) + ' ', mKinds);
end;

initialization
  TDUnitX.RegisterTestFixture(TDirectiveContextsTests);

end.
