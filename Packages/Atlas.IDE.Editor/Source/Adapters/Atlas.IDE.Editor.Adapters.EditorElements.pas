/// <summary>Gezeichnete Elemente für die Editor-Funktionen über IAtlasEditorElements aus Base.</summary>
/// <remarks>
/// Gezeichnete Elemente für die Editor-Funktionen (#2929): meldet und fragt über IAtlasEditorElements, das Base
/// bereitstellt; Atlas.IDE.Editor.Shell.Composition.Start setzt die Quelle beim Start (Use) und nimmt sie beim Abbau
/// zurück. Ohne Quelle ist nichts ausgeblendet, Painted, Reset und SetOverlayMenu tun nichts. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Adapters.EditorElements;

interface

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.IDE.Base.Foundation.EditorElements;

type
  TAtlasEditorElements = class
  private class var
    FSource: IAtlasEditorElements;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasEditorElements); static;
    /// <summary>ATarget mit ARect (Koordinaten des Editors) gezeichnet; ATopRow die oberste Zeile der Ansicht,
    /// ALineHeight die Zeilenhöhe in Pixeln.</summary>
    class procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
      static;
    /// <summary>Ziel für Painted: AElement an ALine (0-basiert) von AFileName mit dem Rohtext AAnchor.</summary>
    class function Target(AElement: TAtlasDrawnElement; const AFileName: string; ALine: Integer;
      const AAnchor: string): TAtlasHideTarget; static;
    /// <summary>Element an AAnchor (Rohtext, wird normalisiert) per .atlas ausgeblendet?</summary>
    class function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean; static;
    /// <summary>Element in der ganzen Datei per .atlas ausgeblendet?</summary>
    class function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean; static;
    /// <summary>Zuletzt an ALine (0-basiert) gezeichnete Elemente, je Element einmal.</summary>
    class function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>; static;
    /// <summary>Elemente des letzten Rechtsklicks in AFileName; vergisst ihn.</summary>
    class function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean; static;
    /// <summary>Alle Treffer vergessen und den Editor neu zeichnen lassen (nach dem Ausblenden).</summary>
    class procedure Reset; static;
    /// <summary>Ziel für den Rechtsklick auf überlagerte Elemente setzen; nil nimmt es zurück.</summary>
    class procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc); static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter (ohne
    /// Quelle nichts).</summary>
    class function Proxy: IAtlasEditorElements; static;
  end;

implementation

type
  TElementsProxy = class(TInterfacedObject, IAtlasEditorElements)
  public
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    procedure Reset;
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
  end;

{ TElementsProxy }

procedure TElementsProxy.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
begin
  TAtlasEditorElements.Painted(ATarget, ARect, ATopRow, ALineHeight);
end;

function TElementsProxy.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := TAtlasEditorElements.Hidden(AElement, AFileName, AAnchor);
end;

function TElementsProxy.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := TAtlasEditorElements.FileHidden(AElement, AFileName);
end;

function TElementsProxy.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := TAtlasEditorElements.OnLine(AFileName, ALine);
end;

function TElementsProxy.TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  Result := TAtlasEditorElements.TakeClick(AFileName, ATargets);
end;

procedure TElementsProxy.Reset;
begin
  TAtlasEditorElements.Reset;
end;

procedure TElementsProxy.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  TAtlasEditorElements.SetOverlayMenu(AProc);
end;

{ TAtlasEditorElements }

class function TAtlasEditorElements.Proxy: IAtlasEditorElements;
begin
  Result := TElementsProxy.Create;
end;

class procedure TAtlasEditorElements.Use(const ASource: IAtlasEditorElements);
begin
  FSource := ASource;
end;

class procedure TAtlasEditorElements.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  if FSource <> nil then
  begin
    FSource.Painted(ATarget, ARect, ATopRow, ALineHeight);
  end;
end;

class function TAtlasEditorElements.Target(AElement: TAtlasDrawnElement; const AFileName: string; ALine: Integer;
  const AAnchor: string): TAtlasHideTarget;
begin
  Result := TAtlasHideTarget.Create(AElement, AFileName, ALine, AAnchor);
end;

class function TAtlasEditorElements.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := (FSource <> nil) and FSource.Hidden(AElement, AFileName, AAnchor);
end;

class function TAtlasEditorElements.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := (FSource <> nil) and FSource.FileHidden(AElement, AFileName);
end;

class function TAtlasEditorElements.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.OnLine(AFileName, ALine);
  end;
end;

class function TAtlasEditorElements.TakeClick(const AFileName: string;
  out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  ATargets := nil;
  Result := (FSource <> nil) and FSource.TakeClick(AFileName, ATargets);
end;

class procedure TAtlasEditorElements.Reset;
begin
  if FSource <> nil then
  begin
    FSource.Reset;
  end;
end;

class procedure TAtlasEditorElements.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  if FSource <> nil then
  begin
    FSource.SetOverlayMenu(AProc);
  end;
end;

end.
