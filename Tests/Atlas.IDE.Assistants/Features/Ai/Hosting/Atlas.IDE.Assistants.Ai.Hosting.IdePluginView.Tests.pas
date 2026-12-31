unit Atlas.IDE.Assistants.Ai.Hosting.IdePluginView.Tests;

// Zeilen der Seite „Atlas (…)“ unter Smart CodeInsight ohne Rahmen (#2745, #3990): Anbieter oder der Hinweis, dass
// keiner eingerichtet ist, und die Anfragen heute.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasIdePluginViewTests = class
  public
    [Test]
    procedure NamesTheProvider;
    [Test]
    procedure WithoutProviderSaysSo;
    [Test]
    procedure CountsTodaysRequests;
  end;

implementation

uses
  Atlas.IDE.Assistants.Ai.Hosting.Texts,
  Atlas.IDE.Assistants.Ai.Hosting.IdePluginView;

function Sample(const AProvider: string; AToday, ALimit: Integer): TAtlasIdePluginFrameView;
begin
  Result := Default(TAtlasIdePluginFrameView);
  Result.Provider := AProvider;
  Result.Today := AToday;
  Result.Limit := ALimit;
end;

{ TAtlasIdePluginViewTests }

procedure TAtlasIdePluginViewTests.NamesTheProvider;
begin
  Assert.AreEqual(TAtlasAiViewStrings.Fmt(TAtlasAiViewTextId.FrameProvider, ['Ollama, llama3.1']),
    TAtlasIdePluginTexts.ProviderText(Sample('Ollama, llama3.1', 0, 0)));
end;

procedure TAtlasIdePluginViewTests.WithoutProviderSaysSo;
begin
  Assert.AreEqual(TAtlasAiViewStrings.Text(TAtlasAiViewTextId.BridgeNotReady),
    TAtlasIdePluginTexts.ProviderText(Sample('', 3, 300)));
end;

procedure TAtlasIdePluginViewTests.CountsTodaysRequests;
begin
  Assert.AreEqual(TAtlasAiViewStrings.Fmt(TAtlasAiViewTextId.FrameToday, [42, 300]),
    TAtlasIdePluginTexts.TodayText(Sample('Ollama', 42, 300)));
  Assert.AreNotEqual(TAtlasIdePluginTexts.TodayText(Sample('Ollama', 300, 42)),
    TAtlasIdePluginTexts.TodayText(Sample('Ollama', 42, 300)), 'heute vor Grenze');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdePluginViewTests);

end.
