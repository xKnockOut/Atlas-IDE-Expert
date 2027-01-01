/// <summary>Gezeichnete Elemente für die Editor-Funktionen über IAtlasEditorElements aus Base.</summary>
/// <remarks>
/// Gezeichnete Elemente für die Editor-Funktionen (#2929): meldet und fragt über IAtlasEditorElements, das Base
/// bereitstellt; die Quelle kommt im Konstruktor, Atlas.IDE.Editor.Shell.Workbench hält die Verbindung und trennt sie
/// beim Abbau. Ohne Quelle ist nichts ausgeblendet, Painted, Reset und SetOverlayMenu tun nichts. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Editor.Adapters.EditorElements;

interface

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Adapters.Link;

type
  /// <summary>Gezeichnete Elemente über Base; ohne Quelle keine.</summary>
  TAtlasEditorElementsLink = class(TAtlasWorkbenchLink, IAtlasEditorElements)
  private
    FSource: IAtlasEditorElements;
  public
    /// <summary>Verbindung zu ASource; nil: ohne Quelle.</summary>
    constructor Create(const ASource: IAtlasEditorElements);
    /// <inheritdoc/>
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    /// <inheritdoc/>
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    /// <inheritdoc/>
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    /// <inheritdoc/>
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
    /// <inheritdoc/>
    procedure Detach; override;
  end;

implementation

{ TAtlasEditorElementsLink }

constructor TAtlasEditorElementsLink.Create(const ASource: IAtlasEditorElements);
begin
  inherited Create;
  FSource := ASource;
end;

procedure TAtlasEditorElementsLink.Detach;
begin
  FSource := nil;
end;

procedure TAtlasEditorElementsLink.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  if FSource <> nil then
  begin
    FSource.Painted(ATarget, ARect, ATopRow, ALineHeight);
  end;
end;

function TAtlasEditorElementsLink.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := (FSource <> nil) and FSource.Hidden(AElement, AFileName, AAnchor);
end;

function TAtlasEditorElementsLink.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := (FSource <> nil) and FSource.FileHidden(AElement, AFileName);
end;

function TAtlasEditorElementsLink.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.OnLine(AFileName, ALine);
  end;
end;

function TAtlasEditorElementsLink.TakeClick(const AFileName: string;
  out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  ATargets := nil;
  Result := (FSource <> nil) and FSource.TakeClick(AFileName, ATargets);
end;

procedure TAtlasEditorElementsLink.Reset;
begin
  if FSource <> nil then
  begin
    FSource.Reset;
  end;
end;

procedure TAtlasEditorElementsLink.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  if FSource <> nil then
  begin
    FSource.SetOverlayMenu(AProc);
  end;
end;

end.
