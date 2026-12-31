/// <summary>Eigene Meldung der Atlas-Suche im Fenster Meldungen: Text, bei Doppelklick eine eigene Aktion.</summary>
/// <remarks>
/// Eigene Meldung im Reiter „Atlas-Suche“. Die IDE zeigt nur den Text und überlässt den Doppelklick der Meldung:
/// Commits der Suche im Verlauf (#2289) öffnen ihren Unterschied, Treffer in Formulardateien (Ableitung
/// TAtlasSearchFormHitMessage, #2291) den Designer. Die Meldungen sind Code dieses Moduls: Beim Abmelden verschwindet
/// der Reiter (TAtlasIdeSearchMessages.Clear). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.CustomMessage;

interface

uses
  System.SysUtils,
  ToolsAPI;

type
  TAtlasSearchCustomMessage = class(TInterfacedObject, IOTACustomMessage, IOTACustomMessage50, IOTACustomMessage100)
  private
    FText: string;
    FOnOpen: TProc;
  protected
    /// <summary>Doppelklick auf die Meldung: ruft die Aktion aus dem Konstruktor.</summary>
    procedure Open; virtual;
  public
    /// <summary>Meldung mit dem Text AText; AOnOpen folgt dem Doppelklick (nil = nichts).</summary>
    constructor Create(const AText: string; const AOnOpen: TProc);
    { IOTACustomMessage }
    /// <summary>Spalte (1-basiert); 0 ohne Ort.</summary>
    function GetColumnNumber: Integer; virtual;
    /// <summary>Datei der Meldung; '' ohne Ort.</summary>
    function GetFileName: string; virtual;
    /// <summary>Zeile (1-basiert); 0 ohne Ort.</summary>
    function GetLineNumber: Integer; virtual;
    /// <summary>Text der Meldung.</summary>
    function GetLineText: string;
    /// <summary>Keine Hilfe zu einem Suchtreffer.</summary>
    procedure ShowHelp;
    { IOTACustomMessage50 }
    /// <summary>Ein Suchtreffer hat keine Untermeldungen.</summary>
    function GetChildCount: Integer;
    /// <summary>Ein Suchtreffer hat keine Untermeldungen; liefert nil.</summary>
    function GetChild(Index: Integer): IOTACustomMessage50;
    { IOTACustomMessage100 }
    /// <summary>Die Meldung kann immer springen; die IDE soll es nicht selbst tun.</summary>
    function CanGotoSource(var DefaultHandling: Boolean): Boolean;
    /// <summary>Einfacher Klick: wie eine Werkzeugmeldung der IDE.</summary>
    procedure TrackSource(var DefaultHandling: Boolean);
    /// <summary>Doppelklick: führt Open aus.</summary>
    procedure GotoSource(var DefaultHandling: Boolean);
  end;

implementation

{ TAtlasSearchCustomMessage }

constructor TAtlasSearchCustomMessage.Create(const AText: string; const AOnOpen: TProc);
begin
  inherited Create;
  FText := AText;
  FOnOpen := AOnOpen;
end;

procedure TAtlasSearchCustomMessage.Open;
begin
  if Assigned(FOnOpen) then
  begin
    FOnOpen();
  end;
end;

function TAtlasSearchCustomMessage.GetColumnNumber: Integer;
begin
  Result := 0;
end;

function TAtlasSearchCustomMessage.GetFileName: string;
begin
  Result := '';
end;

function TAtlasSearchCustomMessage.GetLineNumber: Integer;
begin
  Result := 0;
end;

function TAtlasSearchCustomMessage.GetLineText: string;
begin
  Result := FText;
end;

procedure TAtlasSearchCustomMessage.ShowHelp;
begin
  // Keine Hilfe zu einem Suchtreffer.
end;

function TAtlasSearchCustomMessage.GetChildCount: Integer;
begin
  Result := 0;
end;

function TAtlasSearchCustomMessage.GetChild(Index: Integer): IOTACustomMessage50;
begin
  Result := nil;
end;

function TAtlasSearchCustomMessage.CanGotoSource(var DefaultHandling: Boolean): Boolean;
begin
  DefaultHandling := False;
  Result := True;
end;

procedure TAtlasSearchCustomMessage.TrackSource(var DefaultHandling: Boolean);
begin
  // Einfacher Klick: wie eine Werkzeugmeldung der IDE.
  DefaultHandling := True;
end;

procedure TAtlasSearchCustomMessage.GotoSource(var DefaultHandling: Boolean);
begin
  DefaultHandling := False;
  Open;
end;

end.
