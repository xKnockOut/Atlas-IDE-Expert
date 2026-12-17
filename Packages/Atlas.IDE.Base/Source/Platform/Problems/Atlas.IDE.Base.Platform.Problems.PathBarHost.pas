/// <summary>Leiste des Wegs zu einem Datenflussbefund oben im Code-Editor jedes Editorfensters.</summary>
/// <remarks>
/// Leiste des Wegs zu einem Datenflussbefund (#2574) über TAtlasEscapeBar: oben im Code-Editor jedes
/// Editorfensters, solange ein Weg gezeigt wird. Show zeigt bzw. frischt sie auf, Hide entfernt sie. Klicks gehen
/// eingereiht an den Rückruf (der Klick kann die Leiste entfernen, sie steht aber noch in ihrem MouseUp). Solange
/// die Leiste im aktiven Fenster steht, gehört Esc ihr (blendet den Weg aus); sonst berührt sie keine Taste.</remarks>
unit Atlas.IDE.Base.Platform.Problems.PathBarHost;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.ToolsApi.EditorBars.Escape,
  Atlas.IDE.Base.Platform.Problems.PathBar;

type
  TAtlasIdePathBar = class
  private
    FBar: TAtlasEscapeBar;
    FView: TAtlasPathBarView;
    FOnButton: TProc<TAtlasPathBarButton>;
    /// <summary>Neue Leiste mit Farben und Stand für ein Editorfenster.</summary>
    function CreateBar: TControl;
    /// <summary>Reicht den Klick auf AButton eingereiht an den Rückruf weiter.</summary>
    procedure Clicked(AButton: TAtlasPathBarButton);
  public
    /// <summary>Leiste, noch nicht gezeigt.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Zeigt die Leiste mit AView oder frischt sie auf; Klicks gehen an AOnButton.</summary>
    procedure Show(const AView: TAtlasPathBarView; const AOnButton: TProc<TAtlasPathBarButton>);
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

{ TAtlasIdePathBar }

constructor TAtlasIdePathBar.Create;
begin
  inherited Create;
  FBar := TAtlasEscapeBar.Create('Befundweg', TAtlasFeature.Problems,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end,
    procedure
    begin
      Clicked(TAtlasPathBarButton.Close);
    end);
end;

destructor TAtlasIdePathBar.Destroy;
begin
  FOnButton := nil;
  FreeAndNil(FBar);
  inherited Destroy;
end;

function TAtlasIdePathBar.CreateBar: TControl;
var
  mBar: TAtlasPathBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasPathBar.Create(nil);
  mHost := FBar.Host;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.SetView(FView);
  mBar.OnButton :=
    procedure(AButton: TAtlasPathBarButton)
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

procedure TAtlasIdePathBar.Clicked(AButton: TAtlasPathBarButton);
var
  mButton: TAtlasPathBarButton;
begin
  // Der Klick läuft erst nach der Nachrichtenverarbeitung; der Rückruf wird dann gelesen (Hide nimmt ihn weg).
  mButton := AButton;
  FBar.Post(
    procedure
    begin
      if Assigned(FOnButton) then
      begin
        FOnButton(mButton);
      end;
    end);
end;

procedure TAtlasIdePathBar.Show(const AView: TAtlasPathBarView; const AOnButton: TProc<TAtlasPathBarButton>);
var
  mView: TAtlasPathBarView;
begin
  FView := AView;
  FOnButton := AOnButton;
  mView := AView;
  FBar.Show(
    procedure(ABar: TControl)
    begin
      TAtlasPathBar(ABar).SetView(mView);
    end);
end;

procedure TAtlasIdePathBar.Hide;
begin
  FOnButton := nil;
  FView := Default(TAtlasPathBarView);
  FBar.Hide;
end;

function TAtlasIdePathBar.Showing: Boolean;
begin
  Result := FBar.Showing;
end;

end.
