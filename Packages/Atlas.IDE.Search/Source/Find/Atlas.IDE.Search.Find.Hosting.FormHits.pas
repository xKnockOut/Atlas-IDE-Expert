unit Atlas.IDE.Search.Find.Hosting.FormHits;

// Treffer in Formulardateien (#2291) im Reiter „Atlas-Suche“: Je Treffer in einer .dfm/.fmx eine eigene Meldung
// „Kunden.dfm(17): grdDaten · Columns[1].FieldName = 'Kunde'“ (Komponente und Eigenschaft aus IAtlasFormPlaces).
// Doppelklick zeigt die Komponente im Designer über IAtlasFormLocate (Atlas.IDE.Base.Foundation.FormLocate, stellt
// das Modul Designer bereit); Umschalt+Doppelklick, ohne Modul oder wenn der Designer sie nicht findet, öffnet die IDE
// den Text an der Zeile wie bisher. Abschaltbar über search.formHitsInDesigner. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasIdeSearchFormHits = class
  public
    /// <summary>Treffer von AFileName als Formular-Treffer listen? Einstellung an und .dfm/.fmx.</summary>
    class function Applies(const AFileName: string): Boolean; static;
    /// <summary>Treffer einer Formulardatei als eigene Meldungen in den Reiter „Atlas-Suche“.</summary>
    class procedure AddFile(const AHits: TAtlasFileHits; const AEntries: TArray<TAtlasSearchEntry>); static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Search.Find.Contract.FormPlaces,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.Services;

type
  /// <summary>Meldung eines Treffers in einer Formulardatei; GotoSource zeigt ihn im Designer.</summary>
  TFormHitMessage = class(TInterfacedObject, IOTACustomMessage, IOTACustomMessage50, IOTACustomMessage100)
  private
    FFileName: string;
    FLine: Integer;
    FColumn: Integer;
    FText: string;
    FPlace: TAtlasFormPlace;
  public
    constructor Create(const AFileName: string; ALine, AColumn: Integer; const AText: string;
      const APlace: TAtlasFormPlace);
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

{ TFormHitMessage }

constructor TFormHitMessage.Create(const AFileName: string; ALine, AColumn: Integer; const AText: string;
  const APlace: TAtlasFormPlace);
begin
  inherited Create;
  FFileName := AFileName;
  FLine := ALine;
  FColumn := AColumn;
  FText := AText;
  FPlace := APlace;
end;

function TFormHitMessage.GetColumnNumber: Integer;
begin
  Result := FColumn;
end;

function TFormHitMessage.GetFileName: string;
begin
  Result := FFileName;
end;

function TFormHitMessage.GetLineNumber: Integer;
begin
  Result := FLine;
end;

function TFormHitMessage.GetLineText: string;
begin
  Result := FText;
end;

procedure TFormHitMessage.ShowHelp;
begin
  // Keine Hilfe zu einem Suchtreffer.
end;

function TFormHitMessage.GetChildCount: Integer;
begin
  Result := 0;
end;

function TFormHitMessage.GetChild(Index: Integer): IOTACustomMessage50;
begin
  Result := nil;
end;

function TFormHitMessage.CanGotoSource(var DefaultHandling: Boolean): Boolean;
begin
  DefaultHandling := False;
  Result := True;
end;

procedure TFormHitMessage.TrackSource(var DefaultHandling: Boolean);
begin
  // Einfacher Klick: wie eine Werkzeugmeldung der IDE.
  DefaultHandling := True;
end;

procedure TFormHitMessage.GotoSource(var DefaultHandling: Boolean);
var
  mLocate: IAtlasFormLocate;
begin
  DefaultHandling := False;
  mLocate := FindFormLocate;
  // Umschalt+Doppelklick, ohne Designer oder ohne Komponente: den Text an der Zeile öffnen. Über die Navigation
  // von Atlas, nicht die der IDE: Diese öffnet eine Formulardatei aus den Meldungen nicht.
  if (GetKeyState(VK_SHIFT) < 0) or (mLocate = nil) or
    not mLocate.ShowFormHit(FFileName, FPlace.ComponentPath, FPlace.PropertyPath) then
  begin
    TAtlasIdeNavigation.GoToLocation(FFileName, FLine, 0);
  end;
end;

{ TAtlasIdeSearchFormHits }

class function TAtlasIdeSearchFormHits.Applies(const AFileName: string): Boolean;
begin
  Result := TAtlasSettings.Current.SearchFormHitsInDesigner and (FindFormPlaces <> nil) and
    FindFormPlaces.IsFormFile(AFileName);
end;

class procedure TAtlasIdeSearchFormHits.AddFile(const AHits: TAtlasFileHits;
  const AEntries: TArray<TAtlasSearchEntry>);
var
  mEntry: TAtlasSearchEntry;
  mPlace: TAtlasFormPlace;
  mLineText, mText: string;
begin
  for mEntry in AEntries do
  begin
    mPlace := FindFormPlaces.PlaceAt(AHits.Lines, mEntry.Line);
    mLineText := mEntry.Text;
    if (mEntry.Line >= 1) and (mEntry.Line <= Length(AHits.Lines)) then
    begin
      mLineText := AHits.Lines[mEntry.Line - 1];
    end;
    mText := FindFormPlaces.HitText(mPlace, mLineText);
    TAtlasIdeSearchMessages.AddCustom(TFormHitMessage.Create(AHits.FileName, mEntry.Line, mEntry.Column,
      Format('%s(%d): %s', [ExtractFileName(AHits.FileName), mEntry.Line, mText]), mPlace) as IOTACustomMessage,
      TAtlasSearchListLine.Hit(AHits.FileName, mText, mEntry.Line, mEntry.Column, -1));
  end;
end;

end.
