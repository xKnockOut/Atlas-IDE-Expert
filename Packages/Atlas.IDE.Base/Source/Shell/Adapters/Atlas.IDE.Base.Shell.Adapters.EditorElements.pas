/// <summary>Gezeichnete und ausgeblendete Elemente für die Editor-Funktionen.</summary>
/// <remarks>
/// IAtlasEditorElements (#2929) über TAtlasIdeElements: So melden die Editor-Funktionen gezeichnete Elemente und
/// fragen nach ausgeblendeten, ohne Atlas.IDE.Base.Platform.Elements einzubinden. Erzeugt nur die Kompositionswurzel
/// (Atlas.IDE.Base.Shell.Composition.IdeAdapters).</remarks>
unit Atlas.IDE.Base.Shell.Adapters.EditorElements;

interface

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide,
  Atlas.IDE.Base.Foundation.EditorElements;

type
  TAtlasIdeEditorElements = class(TInterfacedObject, IAtlasEditorElements)
  public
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
  end;

implementation

uses
  Atlas.IDE.Base.Platform.Elements;

{ TAtlasIdeEditorElements }

procedure TAtlasIdeEditorElements.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  TAtlasIdeElements.Painted(ATarget, ARect, ATopRow, ALineHeight);
end;

function TAtlasIdeEditorElements.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := TAtlasIdeElements.Hidden(AElement, AFileName, AAnchor);
end;

function TAtlasIdeEditorElements.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := TAtlasIdeElements.FileHidden(AElement, AFileName);
end;

function TAtlasIdeEditorElements.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := TAtlasIdeElements.OnLine(AFileName, ALine);
end;

function TAtlasIdeEditorElements.TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  Result := TAtlasIdeElements.TakeClick(AFileName, ATargets);
end;

procedure TAtlasIdeEditorElements.Reset;
begin
  TAtlasIdeElements.Reset;
end;

procedure TAtlasIdeEditorElements.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  TAtlasIdeElements.OnOverlayMenu := AProc;
end;

end.
