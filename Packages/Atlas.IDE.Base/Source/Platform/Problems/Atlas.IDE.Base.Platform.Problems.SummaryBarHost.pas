/// <summary>Leiste mit den Befundzahlen der Unit oben im Code-Editor jedes Editorfensters.</summary>
/// <remarks>
/// Leiste mit den Befundzahlen der Unit (#2571) über TAtlasEscapeBar, ohne Esc: oben im Code-Editor jedes
/// Editorfensters, solange sie gezeigt wird. Show zeigt bzw. frischt sie auf, Hide entfernt sie. Klicks gehen
/// eingereiht an den Rückruf (der Klick kann die Leiste entfernen, sie steht aber noch in ihrem MouseUp). Die Leiste
/// steht weiter vom Editor entfernt als die kurzlebigen (Weg zum Befund, Rundgang), damit diese direkt am Editor
/// stehen und sie selbst nicht springt, wenn eine von ihnen erscheint oder verschwindet.</remarks>
unit Atlas.IDE.Base.Platform.Problems.SummaryBarHost;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.Plugin.Problems.UnitSummary,
  Atlas.ToolsApi.EditorBars.Escape,
  Atlas.IDE.Base.Platform.Problems.SummaryBar;

type
  TAtlasIdeSummaryBar = class
  public const
    /// <summary>Order im Platz oben: eine Stufe hinter den kurzlebigen Leisten (TAtlasBarDock.cOrderNearest).</summary>
    cDockOrder = 1;
  private
    FBar: TAtlasEscapeBar;
    FView: TAtlasUnitSummaryView;
    FOnPart: TProc<TAtlasSummaryPart>;
    /// <summary>Neue Leiste mit Farben und Stand für ein Editorfenster.</summary>
    function CreateBar: TControl;
    /// <summary>Reicht den Klick auf APart eingereiht an den Rückruf weiter.</summary>
    procedure Clicked(APart: TAtlasSummaryPart);
  public
    /// <summary>Leiste, noch nicht gezeigt.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Zeigt die Leiste mit AView oder frischt sie auf; Klicks gehen an AOnPart.</summary>
    procedure Show(const AView: TAtlasUnitSummaryView; const AOnPart: TProc<TAtlasSummaryPart>);
    /// <summary>Entfernt die Leiste und vergisst den Rückruf.</summary>
    procedure Hide;
    /// <summary>True, solange die Leiste gezeigt wird.</summary>
    function Showing: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access;

const
  /// <summary>Name der Leiste im Protokoll des Hosts.</summary>
  cBarName = 'Befundzahlen';

{ TAtlasIdeSummaryBar }

constructor TAtlasIdeSummaryBar.Create;
begin
  inherited Create;
  FBar := TAtlasEscapeBar.Create(cBarName, TAtlasFeature.Problems,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  FBar.Host.Placement.DockTop(cDockOrder);
end;

destructor TAtlasIdeSummaryBar.Destroy;
begin
  FOnPart := nil;
  FreeAndNil(FBar);
  inherited Destroy;
end;

function TAtlasIdeSummaryBar.CreateBar: TControl;
var
  mBar: TAtlasSummaryBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasSummaryBar.Create(nil);
  mHost := FBar.Host;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.SetView(FView);
  mBar.OnPart :=
    procedure(APart: TAtlasSummaryPart)
    begin
      Clicked(APart);
    end;
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  Result := mBar;
end;

procedure TAtlasIdeSummaryBar.Clicked(APart: TAtlasSummaryPart);
var
  mPart: TAtlasSummaryPart;
begin
  // Der Klick läuft erst nach der Nachrichtenverarbeitung; der Rückruf wird dann gelesen (Hide nimmt ihn weg).
  mPart := APart;
  FBar.Post(
    procedure
    begin
      if Assigned(FOnPart) then
      begin
        FOnPart(mPart);
      end;
    end);
end;

procedure TAtlasIdeSummaryBar.Show(const AView: TAtlasUnitSummaryView; const AOnPart: TProc<TAtlasSummaryPart>);
var
  mView: TAtlasUnitSummaryView;
begin
  FView := AView;
  FOnPart := AOnPart;
  mView := AView;
  FBar.Show(
    procedure(ABar: TControl)
    begin
      TAtlasSummaryBar(ABar).SetView(mView);
    end);
end;

procedure TAtlasIdeSummaryBar.Hide;
begin
  FOnPart := nil;
  FView := Default(TAtlasUnitSummaryView);
  FBar.Hide;
end;

function TAtlasIdeSummaryBar.Showing: Boolean;
begin
  Result := FBar.Showing;
end;

end.
