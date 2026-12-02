unit Atlas.IDE.Base.Platform.Messages;

// Meldungen der Host-Rolle Platform von Base (#3093) in der Meldungsansicht der IDE (Gruppe Atlas): Platform kennt
// TAtlasIdeHost nicht, die Shell setzt OnMessage beim Start und nimmt es beim Abbau zurück. Ohne OnMessage geht
// eine Meldung verloren. Nur im Hauptthread.

interface

uses
  System.SysUtils;

type
  TAtlasPlatformMessages = class
  private class var
    FOnMessage: TProc<string>;
  public
    /// <summary>AText in der Meldungsansicht; nichts ohne OnMessage.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Meldungsansicht der IDE (TAtlasIdeHost.Message); setzt die Shell.</summary>
    class property OnMessage: TProc<string> read FOnMessage write FOnMessage;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional;

class procedure TAtlasPlatformMessages.Say(const AText: string);
begin
  TAtlasCalls.Send(FOnMessage, AText);
end;

end.
