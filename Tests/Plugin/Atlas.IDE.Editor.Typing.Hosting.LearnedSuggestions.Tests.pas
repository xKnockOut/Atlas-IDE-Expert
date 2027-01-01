/// <summary>Gelernte Vorschläge (#1890) ohne IDE: Anbieter an- und abmelden, Meldung ohne Server.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE; Vorschläge und Liste rechnen
/// Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions.Tests.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions;

type
  /// <summary>Gelernte Vorschläge mit einer Anbieterliste und einer Meldungszeile, die mitschreiben.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasLearnedSuggestionsHostingTests = class
  private
    FLearned: TAtlasIdeLearnedSuggestions;
    FProviders: TArray<IAtlasGhostProvider>;
    FSaid: TArray<string>;
    /// <summary>Legt die gelernten Vorschläge an, ohne Sitzung und Lernzähler; AAccess: mit Anbieterliste.</summary>
    procedure CreateLearned(AAccess: Boolean);
  public
    /// <summary>Gibt das Objekt frei und leert die Felder.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Anbieter steht in der Liste, solange das Objekt lebt.</summary>
    [Test]
    procedure ProviderLivesWithObject;
    /// <summary>Ohne Liste gibt es nichts an- oder abzumelden.</summary>
    [Test]
    procedure WithoutListNothingHappens;
    /// <summary>Ohne Server sagt der Befehl, dass er fehlt.</summary>
    [Test]
    procedure WithoutServerSaysSo;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.GhostProviders,
  Atlas.IDE.Editor.Typing.Hosting.Texts;

type
  /// <summary>Anbieter, der nie etwas vorschlägt.</summary>
  TSilentProvider = class(TInterfacedObject, IAtlasGhostProvider)
  public
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    function Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
    /// <inheritdoc/>
    procedure Accepted(const AProposal: TAtlasGhostProposal);
    /// <inheritdoc/>
    procedure Rejected(const AProposal: TAtlasGhostProposal);
  end;

{ TSilentProvider }

function TSilentProvider.Enabled: Boolean;
begin
  Result := False;
end;

function TSilentProvider.Prepare(const AContext: TAtlasGhostContext): TAtlasGhostWork;
begin
  Result := nil;
end;

procedure TSilentProvider.Accepted(const AProposal: TAtlasGhostProposal);
begin
end;

procedure TSilentProvider.Rejected(const AProposal: TAtlasGhostProposal);
begin
end;

{ TAtlasLearnedSuggestionsHostingTests }

procedure TAtlasLearnedSuggestionsHostingTests.CreateLearned(AAccess: Boolean);
var
  mAccess: TAtlasGhostProviderAccess;
  mProvider: IAtlasGhostProvider;
begin
  mAccess := Default(TAtlasGhostProviderAccess);
  if AAccess then
  begin
    mAccess.Add :=
      procedure(const AProvider: IAtlasGhostProvider)
      begin
        SetLength(FProviders, Length(FProviders) + 1);
        FProviders[High(FProviders)] := AProvider;
      end;
    mAccess.Remove :=
      procedure(const AProvider: IAtlasGhostProvider)
      begin
        Assert.IsTrue((Length(FProviders) = 1) and (FProviders[0] = AProvider));
        FProviders := nil;
      end;
  end;
  mProvider := TSilentProvider.Create;
  FLearned := TAtlasIdeLearnedSuggestions.Create(
    function: TLspSession
    begin
      Result := nil;
    end,
    procedure(AText: string)
    begin
      FSaid := FSaid + TArray<string>.Create(AText);
    end, mProvider, mAccess, nil, nil);
end;

procedure TAtlasLearnedSuggestionsHostingTests.TearDown;
begin
  FreeAndNil(FLearned);
  FProviders := nil;
  FSaid := nil;
end;

procedure TAtlasLearnedSuggestionsHostingTests.ProviderLivesWithObject;
begin
  CreateLearned(True);
  Assert.AreEqual(1, Integer(Length(FProviders)));
  FreeAndNil(FLearned);
  Assert.AreEqual(0, Integer(Length(FProviders)));
end;

procedure TAtlasLearnedSuggestionsHostingTests.WithoutListNothingHappens;
begin
  CreateLearned(False);
  FreeAndNil(FLearned);
  Assert.AreEqual(0, Integer(Length(FProviders)));
  Assert.AreEqual(0, Integer(Length(FSaid)));
end;

procedure TAtlasLearnedSuggestionsHostingTests.WithoutServerSaysSo;
begin
  CreateLearned(True);
  FLearned.ShowPatterns;
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.AreEqual(TAtlasLearnedTexts.Text(TAtlasLearnedText.NoServer), FSaid[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLearnedSuggestionsHostingTests);

end.
