/// <summary>Meldung eines Suchtreffers in einer Formulardatei, die per Doppelklick in den Designer oder zur Zeile
/// führt.</summary>
/// <remarks>
/// Meldung eines Suchtreffers in einer Formulardatei (.dfm/.fmx) im Fenster Meldungen. Die IDE öffnet eine
/// Formulardatei aus einer Werkzeugmeldung nicht (Doppelklick tat nichts); diese Meldung springt über die Navigation
/// von Atlas. Mit Ort im Formular (#2291, search.formHitsInDesigner) zeigt der Doppelklick die Komponente im Designer
/// über IAtlasFormLocate; Umschalt+Doppelklick, ohne Modul Designer oder wenn er sie nicht findet: den Text an der
/// Zeile. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.FormHitMessage;

interface

uses
  Atlas.IDE.Search.Find.Contract.FormPlaces,
  Atlas.IDE.Search.Find.Hosting.CustomMessage;

type
  TAtlasSearchFormHitMessage = class(TAtlasSearchCustomMessage)
  private
    FFileName: string;
    FLine: Integer;
    FColumn: Integer;
    FPlace: TAtlasFormPlace;
    FInDesigner: Boolean;
    /// <summary>Zeigt den Treffer im Designer; False ohne Umschalt-Taste, ohne Designer oder wenn er ihn nicht
    /// findet.</summary>
    function ShowInDesigner: Boolean;
  protected
    /// <summary>Doppelklick: zeigt den Treffer im Designer, sonst den Text an der Zeile.</summary>
    procedure Open; override;
  public
    /// <summary>Treffer an ALine/AColumn (1-basiert); Doppelklick öffnet den Text an der Zeile.</summary>
    constructor Create(const AFileName: string; ALine, AColumn: Integer; const AText: string); overload;
    /// <summary>Wie Create; Doppelklick zeigt die Komponente von APlace im Designer.</summary>
    constructor Create(const AFileName: string; ALine, AColumn: Integer; const AText: string;
      const APlace: TAtlasFormPlace); overload;
    /// <summary>Text der Meldung „Kunden.dfm(17): AText“; die IDE zeigt bei eigenen Meldungen nur ihn.</summary>
    class function Caption(const AFileName: string; ALine: Integer; const AText: string): string; static;
    /// <summary>Spalte des Treffers (1-basiert).</summary>
    function GetColumnNumber: Integer; override;
    /// <summary>Formulardatei des Treffers.</summary>
    function GetFileName: string; override;
    /// <summary>Zeile des Treffers (1-basiert).</summary>
    function GetLineNumber: Integer; override;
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
  inherited Create(AText, nil);
  FFileName := AFileName;
  FLine := ALine;
  FColumn := AColumn;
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

procedure TAtlasSearchFormHitMessage.Open;
begin
  if not ShowInDesigner then
  begin
    // Zeile und Spalte der Meldung sind 1-basiert, die Navigation zählt ab 0.
    TAtlasIdeNavigation.GoToLocation(FFileName, Max(FLine - 1, 0), Max(FColumn - 1, 0));
  end;
end;

end.
