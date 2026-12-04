unit Atlas.IDE.Search.Find.Hosting.FormHitMessage;

// Meldung eines Suchtreffers in einer Formulardatei (.dfm/.fmx) im Fenster Meldungen. Die IDE öffnet eine
// Formulardatei aus einer Werkzeugmeldung nicht (Doppelklick tat nichts); diese Meldung springt über die Navigation
// von Atlas. Mit Ort im Formular (#2291, search.formHitsInDesigner) zeigt der Doppelklick die Komponente im Designer
// über IAtlasFormLocate; Umschalt+Doppelklick, ohne Modul Designer oder wenn er sie nicht findet: den Text an der
// Zeile. Nur im Hauptthread.

interface

uses
  ToolsAPI,
  Atlas.IDE.Search.Find.Contract.FormPlaces;

type
  TAtlasSearchFormHitMessage = class(TInterfacedObject, IOTACustomMessage, IOTACustomMessage50,
    IOTACustomMessage100)
  private
    FFileName: string;
    FLine: Integer;
    FColumn: Integer;
    FText: string;
    FPlace: TAtlasFormPlace;
    FInDesigner: Boolean;
    function ShowInDesigner: Boolean;
  public
    /// <summary>Treffer an ALine/AColumn (1-basiert); Doppelklick öffnet den Text an der Zeile.</summary>
    constructor Create(const AFileName: string; ALine, AColumn: Integer; const AText: string); overload;
    /// <summary>Wie Create; Doppelklick zeigt die Komponente von APlace im Designer.</summary>
    constructor Create(const AFileName: string; ALine, AColumn: Integer; const AText: string;
      const APlace: TAtlasFormPlace); overload;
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
  Winapi.Windows,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Search.Find.Hosting.Services;

{ TAtlasSearchFormHitMessage }

constructor TAtlasSearchFormHitMessage.Create(const AFileName: string; ALine, AColumn: Integer;
  const AText: string);
begin
  inherited Create;
  FFileName := AFileName;
  FLine := ALine;
  FColumn := AColumn;
  FText := AText;
  FInDesigner := False;
end;

constructor TAtlasSearchFormHitMessage.Create(const AFileName: string; ALine, AColumn: Integer;
  const AText: string; const APlace: TAtlasFormPlace);
begin
  Create(AFileName, ALine, AColumn, AText);
  FPlace := APlace;
  FInDesigner := True;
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

function TAtlasSearchFormHitMessage.ShowInDesigner: Boolean;
var
  mLocate: IAtlasFormLocate;
begin
  Result := False;
  if FInDesigner and (GetKeyState(VK_SHIFT) >= 0) then
  begin
    mLocate := FindFormLocate;
    Result := (mLocate <> nil) and mLocate.ShowFormHit(FFileName, FPlace.ComponentPath, FPlace.PropertyPath);
  end;
end;

procedure TAtlasSearchFormHitMessage.GotoSource(var DefaultHandling: Boolean);
begin
  DefaultHandling := False;
  if not ShowInDesigner then
  begin
    // Zeile und Spalte der Meldung sind 1-basiert, die Navigation zählt ab 0.
    TAtlasIdeNavigation.GoToLocation(FFileName, Max(FLine - 1, 0), Max(FColumn - 1, 0));
  end;
end;

end.
