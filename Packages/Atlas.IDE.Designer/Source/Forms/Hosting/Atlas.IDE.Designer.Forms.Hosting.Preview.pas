/// <summary>Gemeinsame Grundlage der Vorschaufenster in der Designer-Leiste.</summary>
/// <remarks>
/// Gemeinsame Grundlage der Vorschaufenster in der Designer-Leiste (#606,
/// #607): ein Knopf, der gedrückt ist, solange das Fenster offen ist; ein
/// zweiter Klick oder Esc schließt es. Gelesen wird das Formular des aktiven
/// Designers; die Komponenten werden nicht verschoben, die DFM bleibt
/// unverändert, das Formular wird nicht als geändert markiert.
/// - FormData: Knoten, Client, Constraints (auf den Client umgerechnet) und
///   die Einstellungen der Probegröße, alles in Pixeln der DFM.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Preview;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.Hosting.BarView,
  Atlas.IDE.Designer.Forms.Hosting.FormPreview;

type
  TAtlasIdePreviewTool = class
  private
    FOnMessage: TProc<string>;
    FWindow: TAtlasFormPreviewWindow;
    /// <summary>Öffnet das Fenster für das aktuelle Formular.</summary>
    procedure Open;
    /// <summary>Schließt das Fenster.</summary>
    procedure CloseWindow;
  protected
    /// <summary>Kennung des Knopfs.</summary>
    function Id: string; virtual; abstract;
    /// <summary>Symbol des Knopfs.</summary>
    function Icon: TAtlasToolbarIcon; virtual; abstract;
    /// <summary>Hinweis des Knopfs.</summary>
    function HintText: string; virtual; abstract;
    /// <summary>Ist das Werkzeug nach ASettings eingeschaltet?</summary>
    function Enabled(const ASettings: TAtlasPluginSettings): Boolean; virtual; abstract;
    /// <summary>Fenster für das Formular ARoot (Besitzer nil, wird hier freigegeben).</summary>
    function CreateWindow(ARoot: TWinControl): TAtlasFormPreviewWindow; virtual; abstract;
  public
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Formular ARoot als Daten für das Vorschaufenster, in Pixeln der DFM.</summary>
    class function FormData(ARoot: TWinControl): TAtlasFormPreviewData; static;
    /// <summary>Rahmen und Titel (ganze Größe minus Client) in Pixeln der DFM.</summary>
    class function FrameOf(ARoot: TWinControl): TSize; static;
    /// <summary>Knopf nach den Einstellungen; Id leer, wenn ausgeschaltet.</summary>
    function Button(const ASettings: TAtlasPluginSettings): TAtlasDesignerButton;
    /// <summary>Klick: Fenster öffnen bzw. schließen.</summary>
    procedure Toggle;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.IDE.Designer.Forms.Hosting.Model,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Designer.Forms.Hosting.LayoutLogic;

/// <summary>Grenze der Constraints (ganzes Fenster) als Client in Pixeln der DFM; 0 bleibt 0.</summary>
function ClientLimit(AValue, AFrame: Integer; const AScale: TAtlasDesignScale): Integer;
begin
  Result := 0;
  if AValue > 0 then
  begin
    Result := AScale.ToDesign(AValue - AFrame);
  end;
end;

{ TAtlasIdePreviewTool }

constructor TAtlasIdePreviewTool.Create(const AOnMessage: TProc<string>);
begin
  inherited Create;
  FOnMessage := AOnMessage;
end;

destructor TAtlasIdePreviewTool.Destroy;
begin
  CloseWindow;
  inherited Destroy;
end;

procedure TAtlasIdePreviewTool.Open;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
begin
  CloseWindow;
  if not TAtlasDesignerAccess.Current(mEditor, mRoot) or not (mRoot is TWinControl) then
  begin
    FOnMessage(TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.ToolNoForm));
    Exit;
  end;
  // Thema und Farben holt das Fenster selbst (TAtlasDialog), auch bei einem Wechsel.
  FWindow := CreateWindow(TWinControl(mRoot));
  FWindow.Show;
end;

procedure TAtlasIdePreviewTool.CloseWindow;
var
  mWindow: TAtlasFormPreviewWindow;
begin
  if FWindow = nil then
  begin
    Exit;
  end;
  mWindow := FWindow;
  FWindow := nil;
  mWindow.OnClosed := nil;
  mWindow.Free;
end;

class function TAtlasIdePreviewTool.FormData(ARoot: TWinControl): TAtlasFormPreviewData;
var
  mControls: TArray<TControl>;
  mScale: TAtlasDesignScale;
  mFrameX, mFrameY: Integer;
begin
  Result := Default(TAtlasFormPreviewData);
  Result.FormName := ARoot.Name;
  Result.Nodes := TAtlasDesignerModel.LayoutNodes(ARoot, mControls);
  Result.Design := TAtlasDesignerModel.ClientOf(ARoot);
  Result.Quick := TAtlasLayoutLogic.FormLayout.ParseSizes(TAtlasSettings.Current.DesignerResizePreviewSizes);
  Result.ShowAnchors := TAtlasSettings.Current.DesignerResizePreviewShowAnchors;
  mScale := TAtlasDesignScale.ForRoot(ARoot);
  // Constraints gelten für das ganze Fenster: Rahmen und Titel abziehen.
  mFrameX := ARoot.Width - ARoot.ClientWidth;
  mFrameY := ARoot.Height - ARoot.ClientHeight;
  Result.MinClient := TSize.Create(ClientLimit(ARoot.Constraints.MinWidth, mFrameX, mScale),
    ClientLimit(ARoot.Constraints.MinHeight, mFrameY, mScale));
  Result.MaxClient := TSize.Create(ClientLimit(ARoot.Constraints.MaxWidth, mFrameX, mScale),
    ClientLimit(ARoot.Constraints.MaxHeight, mFrameY, mScale));
end;

class function TAtlasIdePreviewTool.FrameOf(ARoot: TWinControl): TSize;
var
  mScale: TAtlasDesignScale;
begin
  mScale := TAtlasDesignScale.ForRoot(ARoot);
  Result := TSize.Create(mScale.ToDesign(ARoot.Width - ARoot.ClientWidth),
    mScale.ToDesign(ARoot.Height - ARoot.ClientHeight));
end;

function TAtlasIdePreviewTool.Button(const ASettings: TAtlasPluginSettings): TAtlasDesignerButton;
begin
  if not Enabled(ASettings) then
  begin
    CloseWindow;
    Exit(Default(TAtlasDesignerButton));
  end;
  Result := TAtlasDesignerButton.Create(Id, Icon, HintText);
  Result.Pressed := (FWindow <> nil) and FWindow.Visible;
end;

procedure TAtlasIdePreviewTool.Toggle;
begin
  if (FWindow <> nil) and FWindow.Visible then
  begin
    CloseWindow;
  end
  else
  begin
    Open;
  end;
end;

end.
