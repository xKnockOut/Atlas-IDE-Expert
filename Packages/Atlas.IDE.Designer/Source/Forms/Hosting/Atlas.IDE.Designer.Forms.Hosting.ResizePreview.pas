/// <summary>Knopf „Größe ausprobieren“ der Designer-Leiste in der IDE.</summary>
/// <remarks>
/// Knopf „Größe ausprobieren“ der Designer-Leiste (#606) in der IDE: zeigt das
/// Formular des aktiven Designers im Fenster TAtlasFormPreviewWindow bei einer
/// Probegröße (Grundlage TAtlasIdePreviewTool).
/// - Minimum aus Constraints.MinWidth/MinHeight des Formulars (auf den Client
///   umgerechnet), Schnellwerte aus designer.resizePreviewSizes, Nadeln und
///   Align-Flächen nach designer.resizePreviewShowAnchors.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ResizePreview;

interface

uses
  Vcl.Controls,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.IDE.Designer.Forms.Hosting.FormPreview,
  Atlas.IDE.Designer.Forms.Hosting.Preview,
  Atlas.IDE.Designer.Forms.Hosting.Settings;

type
  TAtlasIdeResizePreview = class(TAtlasIdePreviewTool)
  public const
    cId = 'resizePreview';
  protected
    function Id: string; override;
    function Icon: TAtlasToolbarIcon; override;
    function HintText: string; override;
    function Enabled(const ASettings: TAtlasDesignerValues): Boolean; override;
    function CreateWindow(ARoot: TWinControl): TAtlasFormPreviewWindow; override;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.ToolsApi.Theme.Style;

{ TAtlasIdeResizePreview }

function TAtlasIdeResizePreview.Id: string;
begin
  Result := cId;
end;

function TAtlasIdeResizePreview.Icon: TAtlasToolbarIcon;
begin
  Result := TAtlasToolbarIcon.ResizePreview;
end;

function TAtlasIdeResizePreview.HintText: string;
begin
  Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.ResizeHint);
end;

function TAtlasIdeResizePreview.Enabled(const ASettings: TAtlasDesignerValues): Boolean;
begin
  Result := ASettings.DesignerResizePreview;
end;

function TAtlasIdeResizePreview.CreateWindow(ARoot: TWinControl): TAtlasFormPreviewWindow;
begin
  Result := TAtlasFormPreviewWindow.CreatePreview(nil, FormData(ARoot), TAtlasIdeStyle.Colors);
end;

end.
