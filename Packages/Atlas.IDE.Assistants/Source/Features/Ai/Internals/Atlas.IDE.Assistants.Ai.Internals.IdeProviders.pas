/// <summary>KI-Anbieter der IDE, wie das Modul KI-Assistenten sie sieht: welcher Anbieter einfache Aufgaben
/// übernimmt.</summary>
/// <remarks>
/// KI-Anbieter der IDE (Smart CodeInsight, #2744), wie das Modul KI-Assistenten sie sieht: Name, aktiv und die
/// Funktionen, die Atlas braucht (Records und Vertrag in Atlas.IDE.Assistants.Ai.Contract.IdeAi). Hier steht nur,
/// welcher Anbieter einfache Aufgaben übernimmt.
/// - Der eigene Eintrag von Atlas in der Liste der IDE (#2745, „Atlas (…)“) wird nie gewählt: Sonst ginge eine
///   Anfrage im Kreis.
/// - Gewünschter Name leer: der erste aktive Anbieter mit Anweisung oder Chat.
/// - Gewünschter Name gesetzt: nur dieser, ohne Rücksicht auf Groß- und Kleinschreibung; fehlt er oder ist er aus,
///   gibt es keine Quelle (kein stiller Wechsel zu einem anderen Dienst).</remarks>
unit Atlas.IDE.Assistants.Ai.Internals.IdeProviders;

interface

uses
  Atlas.IDE.Assistants.Ai.Contract.IdeAi;

type
  TAtlasIdeAiProviders = class
  public
    /// <summary>Anbieter für einfache Aufgaben nach dem gewünschten Namen; False ohne passenden.</summary>
    class function Pick(const AProviders: TArray<TAtlasIdeAiProvider>; const AWanted: string;
      out AProvider: TAtlasIdeAiProvider): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIdeAiProviders }

class function TAtlasIdeAiProviders.Pick(const AProviders: TArray<TAtlasIdeAiProvider>; const AWanted: string;
  out AProvider: TAtlasIdeAiProvider): Boolean;
var
  mProvider: TAtlasIdeAiProvider;
  mWanted: string;
begin
  AProvider := Default(TAtlasIdeAiProvider);
  mWanted := Trim(AWanted);
  for mProvider in AProviders do
  begin
    if mProvider.IsOwn or not mProvider.Usable then
    begin
      Continue;
    end;
    if (mWanted = '') or SameText(mProvider.Name, mWanted) then
    begin
      AProvider := mProvider;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
