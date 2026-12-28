unit Atlas.IDE.Base.Core.Session.Sources.Tests;

// Tests zu TAtlasCodeInsightSources (#2935): Vervollständigung, Parameter-Hint und Einsetzen von Vorlagen kommen
// bei jedem Aufruf frisch aus der Registry; ohne Anmeldung nil bzw. False, nach dem Zurückziehen ebenso.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCodeInsightSourcesTests = class
  public
    [Test]
    procedure WithoutSourcesNothingIsFound;
    [Test]
    procedure ProvidedCompletionIsFoundUntilRevoked;
    [Test]
    procedure ProvidedSignatureAndSnippetEditingAreFound;
  end;

implementation

uses
  Atlas.Plugin.Completion.Snippets,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Snippets,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Session.Sources;

type
  TFakeCompletion = class(TInterfacedObject, IAtlasEditorCompletion)
  public
    function Open(AAutomatic: Boolean): Boolean;
    function Visible: Boolean;
    function PlaceholdersActive: Boolean;
    function GuardPending: Boolean;
  end;

  TFakeSignature = class(TInterfacedObject, IAtlasEditorSignature)
  public
    function Open: Boolean;
  end;

  TFakeSnippetEditing = class(TInterfacedObject, IAtlasSnippetEditing)
  public
    procedure Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
    procedure StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
      const AExpansion: TAtlasSnippetExpansion);
  end;

{ TFakeCompletion }

function TFakeCompletion.Open(AAutomatic: Boolean): Boolean;
begin
  Result := AAutomatic;
end;

function TFakeCompletion.Visible: Boolean;
begin
  Result := True;
end;

function TFakeCompletion.PlaceholdersActive: Boolean;
begin
  Result := True;
end;

function TFakeCompletion.GuardPending: Boolean;
begin
  Result := False;
end;

{ TFakeSignature }

function TFakeSignature.Open: Boolean;
begin
  Result := True;
end;

{ TFakeSnippetEditing }

procedure TFakeSnippetEditing.Insert(const AFileName: string; const ASnippet: TAtlasSnippet);
begin
end;

procedure TFakeSnippetEditing.StartPlaceholders(const AFileName, ABefore: string; AOffset: Integer;
  const AExpansion: TAtlasSnippetExpansion);
begin
end;

{ TCodeInsightSourcesTests }

procedure TCodeInsightSourcesTests.WithoutSourcesNothingIsFound;
begin
  Assert.IsTrue(TAtlasCodeInsightSources.Completion = nil, 'Vervollständigung');
  Assert.IsTrue(TAtlasCodeInsightSources.Signature = nil, 'Parameter-Hint');
  Assert.IsTrue(TAtlasCodeInsightSources.SnippetEditing = nil, 'Vorlagen');
  Assert.IsFalse(TAtlasCodeInsightSources.CompletionVisible, 'offen');
  Assert.IsFalse(TAtlasCodeInsightSources.PlaceholdersActive, 'Platzhalter');
end;

procedure TCodeInsightSourcesTests.ProvidedCompletionIsFoundUntilRevoked;
var
  mCompletion: IAtlasEditorCompletion;
  mRegistration: IAtlasRegistration;
begin
  mCompletion := TFakeCompletion.Create;
  mRegistration := AtlasModuleRegistry.Provide(IAtlasEditorCompletion, mCompletion);
  try
    Assert.IsTrue(TAtlasCodeInsightSources.Completion = mCompletion, 'angemeldete Quelle');
    Assert.IsTrue(TAtlasCodeInsightSources.CompletionVisible, 'offen');
    Assert.IsTrue(TAtlasCodeInsightSources.PlaceholdersActive, 'Platzhalter');
  finally
    mRegistration.Revoke;
  end;
  Assert.IsTrue(TAtlasCodeInsightSources.Completion = nil, 'nach dem Zurückziehen');
  Assert.IsFalse(TAtlasCodeInsightSources.CompletionVisible, 'nach dem Zurückziehen nicht offen');
end;

procedure TCodeInsightSourcesTests.ProvidedSignatureAndSnippetEditingAreFound;
var
  mSignature: IAtlasEditorSignature;
  mEditing: IAtlasSnippetEditing;
  mSignatureRegistration: IAtlasRegistration;
  mEditingRegistration: IAtlasRegistration;
begin
  mSignature := TFakeSignature.Create;
  mEditing := TFakeSnippetEditing.Create;
  mSignatureRegistration := AtlasModuleRegistry.Provide(IAtlasEditorSignature, mSignature);
  mEditingRegistration := AtlasModuleRegistry.Provide(IAtlasSnippetEditing, mEditing);
  try
    Assert.IsTrue(TAtlasCodeInsightSources.Signature = mSignature, 'Parameter-Hint');
    Assert.IsTrue(TAtlasCodeInsightSources.SnippetEditing = mEditing, 'Vorlagen');
    Assert.IsTrue(TAtlasCodeInsightSources.Completion = nil, 'keine Vervollständigung');
  finally
    mEditingRegistration.Revoke;
    mSignatureRegistration.Revoke;
  end;
  Assert.IsTrue(TAtlasCodeInsightSources.Signature = nil, 'Parameter-Hint zurückgezogen');
  Assert.IsTrue(TAtlasCodeInsightSources.SnippetEditing = nil, 'Vorlagen zurückgezogen');
end;

initialization
  TDUnitX.RegisterTestFixture(TCodeInsightSourcesTests);

end.
