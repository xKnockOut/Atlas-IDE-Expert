/// <summary>Leiste „KI-Assistent debuggt“ im Editorfenster über TAtlasEditorBarHost.</summary>
/// <remarks>
/// Leiste „KI-Assistent debuggt“ im Editorfenster (#1874) über TAtlasEditorBarHost: oben neben dem Code-Editor,
/// solange ein KI-Assistent eine Sitzung steuert oder „Pause für KI“ gilt und debug.mcp.banner an ist
/// (IAtlasDebugBarSource.Shown). Stand und Knöpfe gehen über die Quelle an den Eingang. Refresh ruft der Eingang bei
/// jeder Änderung, das Modul nach Einstellungen und Thema.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.DebugBar;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.ToolsApi.EditorBars.Host;

type
  TAtlasIdeAssistantDebugBar = class
  private
    FHost: TAtlasEditorBarHost;
    FSource: IAtlasDebugBarSource;
    FBanner: TFunc<Boolean>;
    /// <summary>Neue Leiste mit Farben, Stand und Knöpfen der Quelle anlegen.</summary>
    function CreateBar: TControl;
    /// <summary>Knopf AButton gedrückt: an die Quelle melden, eingereiht nach dem Klick.</summary>
    procedure Clicked(AButton: TAtlasAssistantDebugButton);
  public
    /// <summary>ASource liefert Stand und nimmt Klicks (Eingang), ABanner die Einstellung debug.mcp.banner.
    /// </summary>
    constructor Create(const ASource: IAtlasDebugBarSource; const ABanner: TFunc<Boolean>);
    destructor Destroy; override;
    /// <summary>Leisten zeigen, auffrischen oder entfernen.</summary>
    procedure Refresh;
    /// <summary>Farben des IDE-Themas an alle Leisten geben und neu zeichnen.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Assistants.Access.Hosting.DebugBarView;

var
  /// <summary>Die lebende Leiste; eingereihte Klicks prüfen, ob es sie noch gibt.</summary>
  GCurrent: TAtlasIdeAssistantDebugBar;

{ TAtlasIdeAssistantDebugBar }

constructor TAtlasIdeAssistantDebugBar.Create(const ASource: IAtlasDebugBarSource; const ABanner: TFunc<Boolean>);
begin
  inherited Create;
  FSource := ASource;
  FBanner := ABanner;
  FHost := TAtlasEditorBarHost.Create('KI-Debuggen', TAtlasFeature.Debugger,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  FHost.Placement.DockTop;
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  GCurrent := Self;
end;

destructor TAtlasIdeAssistantDebugBar.Destroy;
begin
  if GCurrent = Self then
  begin
    GCurrent := nil;
  end;
  FreeAndNil(FHost);
  FSource := nil;
  FBanner := nil;
  inherited Destroy;
end;

function TAtlasIdeAssistantDebugBar.CreateBar: TControl;
var
  mBar: TAtlasAssistantDebugBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasAssistantDebugBar.Create(nil);
  mHost := FHost;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.SetView(FSource.View);
  mBar.OnButton :=
    procedure(AButton: TAtlasAssistantDebugButton)
    begin
      Clicked(AButton);
    end;
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  Result := mBar;
end;

procedure TAtlasIdeAssistantDebugBar.Clicked(AButton: TAtlasAssistantDebugButton);
var
  mOwner: TAtlasIdeAssistantDebugBar;
begin
  // Eingereiht: Der Klick kann die Leiste entfernen (Übernehmen), sie steht aber noch in ihrem MouseUp.
  mOwner := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Debugger,
    procedure
    begin
      if GCurrent = mOwner then
      begin
        mOwner.FSource.Press(AButton);
      end;
    end);
end;

procedure TAtlasIdeAssistantDebugBar.Refresh;
var
  mView: TAtlasAssistantDebugView;
begin
  if not FSource.Shown(FBanner()) then
  begin
    FHost.Clear;
    Exit;
  end;
  if not FHost.Guard then
  begin
    Exit;
  end;
  FHost.Ensure;
  mView := FSource.View;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasAssistantDebugBar(ABar).SetView(mView);
    end);
end;

procedure TAtlasIdeAssistantDebugBar.ApplyTheme;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors);
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasAssistantDebugBar(ABar).SetColors(mColors);
      ABar.Invalidate;
    end);
end;

end.
