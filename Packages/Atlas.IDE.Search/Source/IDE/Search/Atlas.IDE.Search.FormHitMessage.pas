unit Atlas.IDE.Search.FormHitMessage;

// Meldung eines Suchtreffers in einer Formulardatei (.dfm/.fmx) im Fenster Meldungen. Die IDE öffnet eine
// Formulardatei aus einer Werkzeugmeldung nicht (Doppelklick tat nichts); diese Meldung springt über die Navigation
// von Atlas: als Text an der Zeile, ist die Formular-Unit offen, ihr Designer. Nur im Hauptthread.

interface

uses
  ToolsAPI;

type
  TAtlasSearchFormHitMessage = class(TInterfacedObject, IOTACustomMessage, IOTACustomMessage50,
    IOTACustomMessage100)
  private
    FFileName: string;
    FLine: Integer;
    FColumn: Integer;
    FText: string;
  public
    /// <summary>Treffer an ALine/AColumn (1-basiert); Doppelklick öffnet den Text an der Zeile.</summary>
    constructor Create(const AFileName: string; ALine, AColumn: Integer; const AText: string);
    /// <summary>Text der Meldung „Kunden.dfm(17): AText“; die IDE zeigt bei eigenen Meldungen nur ihn.</summary>
    class function Caption(const AFileName: string; ALine: Integer; const AText: string): string; static;
    { IOTACustomMessage }
    function GetColumnNumber: Integer;
    function GetFileName: string;
    function GetLineNumber: Integer;
    function GetLineText: string;
    procedure ShowHelp;
    { IOTACustomMessage50 }
    function GetChildCount: Integer;
    function GetChild(Index: Integer): IOTACustomMessage50;
    { IOTACustomMessage100 }
    function CanGotoSource(var DefaultHandling: Boolean): Boolean;
    procedure TrackSource(var DefaultHandling: Boolean);
    procedure GotoSource(var DefaultHandling: Boolean);
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.IDE.Foundation.Navigation;

{ TAtlasSearchFormHitMessage }

constructor TAtlasSearchFormHitMessage.Create(const AFileName: string; ALine, AColumn: Integer;
  const AText: string);
begin
  inherited Create;
  FFileName := AFileName;
  FLine := ALine;
  FColumn := AColumn;
  FText := AText;
end;

class function TAtlasSearchFormHitMessage.Caption(const AFileName: string; ALine: Integer;
  const AText: string): string;
begin
  Result := Format('%s(%d): %s', [ExtractFileName(AFileName), ALine, AText]);
end;

function TAtlasSearchFormHitMessage.GetColumnNumber: Integer;
begin
  Result := FColumn;
end;

function TAtlasSearchFormHitMessage.GetFileName: string;
begin
  Result := FFileName;
end;

function TAtlasSearchFormHitMessage.GetLineNumber: Integer;
begin
  Result := FLine;
end;

function TAtlasSearchFormHitMessage.GetLineText: string;
begin
  Result := FText;
end;

procedure TAtlasSearchFormHitMessage.ShowHelp;
begin
  // Keine Hilfe zu einem Suchtreffer.
end;

function TAtlasSearchFormHitMessage.GetChildCount: Integer;
begin
  Result := 0;
end;

function TAtlasSearchFormHitMessage.GetChild(Index: Integer): IOTACustomMessage50;
begin
  Result := nil;
end;

function TAtlasSearchFormHitMessage.CanGotoSource(var DefaultHandling: Boolean): Boolean;
begin
  DefaultHandling := False;
  Result := True;
end;

procedure TAtlasSearchFormHitMessage.TrackSource(var DefaultHandling: Boolean);
begin
  // Einfacher Klick: wie eine Werkzeugmeldung der IDE.
  DefaultHandling := True;
end;

procedure TAtlasSearchFormHitMessage.GotoSource(var DefaultHandling: Boolean);
begin
  DefaultHandling := False;
  // Zeile und Spalte der Meldung sind 1-basiert, die Navigation zählt ab 0.
  TAtlasIdeNavigation.GoToLocation(FFileName, Max(FLine - 1, 0), Max(FColumn - 1, 0));
end;

end.
