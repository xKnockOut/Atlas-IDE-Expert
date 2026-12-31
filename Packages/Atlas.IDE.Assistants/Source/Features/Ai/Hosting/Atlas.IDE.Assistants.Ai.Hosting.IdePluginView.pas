/// <summary>Inhalt der Seite „Atlas (…)“ unter Smart CodeInsight ohne Rahmen.</summary>
/// <remarks>
/// Inhalt der Seite „Atlas (…)“ unter Tools › Optionen › Smart CodeInsight (#2745) ohne Rahmen (#3990): was die Seite
/// zeigt und ihre Zeilen. Der Rahmen (Atlas.IDE.Assistants.Ai.Hosting.IdePluginFrame) setzt sie nur in seine
/// Labels.</remarks>
unit Atlas.IDE.Assistants.Ai.Hosting.IdePluginView;

interface

type
  /// <summary>Was die Seite zeigt.</summary>
  TAtlasIdePluginFrameView = record
    /// <summary>Anbieter und Modell („Anthropic-API, claude-haiku-5-5“); '' = keiner eingerichtet.</summary>
    Provider: string;
    Today: Integer;
    Limit: Integer;
  end;

  TAtlasIdePluginTexts = class
  public
    /// <summary>Zeile „Anbieter: …“; ohne Anbieter der Hinweis, dass keiner eingerichtet ist.</summary>
    class function ProviderText(const AView: TAtlasIdePluginFrameView): string; static;
    /// <summary>Zeile „Heute n von m Anfragen“.</summary>
    class function TodayText(const AView: TAtlasIdePluginFrameView): string; static;
  end;

implementation

uses
  Atlas.IDE.Assistants.Ai.Hosting.Texts;

{ TAtlasIdePluginTexts }

class function TAtlasIdePluginTexts.ProviderText(const AView: TAtlasIdePluginFrameView): string;
begin
  if AView.Provider = '' then
  begin
    Exit(TAtlasAiViewStrings.Text(TAtlasAiViewTextId.BridgeNotReady));
  end;
  Result := TAtlasAiViewStrings.Fmt(TAtlasAiViewTextId.FrameProvider, [AView.Provider]);
end;

class function TAtlasIdePluginTexts.TodayText(const AView: TAtlasIdePluginFrameView): string;
begin
  Result := TAtlasAiViewStrings.Fmt(TAtlasAiViewTextId.FrameToday, [AView.Today, AView.Limit]);
end;

end.
