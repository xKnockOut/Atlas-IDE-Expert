/// <summary>Leiste eines Code-Rundgangs über TAtlasEscapeBar oben im Code-Editor, solange ein Rundgang läuft.</summary>
/// <remarks>
/// Leiste eines Code-Rundgangs (#2551) über TAtlasEscapeBar: oben im Code-Editor jedes Editorfensters, solange
/// ein Rundgang läuft. Show zeigt bzw. frischt sie auf, Hide entfernt sie. Klicks gehen eingereiht an den Rückruf
/// (der Klick kann die Leiste entfernen, sie steht aber noch in ihrem MouseUp). Solange die Leiste im aktiven Fenster
/// steht, gehört Esc ihr (beendet den Rundgang); sonst berührt sie keine Taste.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.TourBar;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.ToolsApi.EditorBars.Escape,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasIdeTourBar = class
  private
    FBar: TAtlasEscapeBar;
    FView: TAtlasTourBarView;
    FOnButton: TProc<TAtlasTourButton>;
    /// <summary>Legt die Leiste für ein Editorfenster mit Farben und Stand an.</summary>
    function CreateBar: TControl;
    /// <summary>Klick auf einen Knopf: reicht ihn eingereiht an den Rückruf.</summary>
    procedure Clicked(AButton: TAtlasTourButton);
  public
    /// <summary>Legt die Leiste über TAtlasEscapeBar an; Esc beendet den Rundgang.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Zeigt die Leiste mit dem Stand AView bzw. frischt sie auf; AOnButton nimmt die Klicks.</summary>
    procedure Show(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    /// <summary>Entfernt die Leiste und vergisst Stand und Rückruf.</summary>
    procedure Hide;
    /// <summary>True, solange die Leiste steht.</summary>
    function Showing: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Hosting.TourBarView;

{ TAtlasIdeTourBar }

constructor TAtlasIdeTourBar.Create;
begin
  inherited Create;
  FBar := TAtlasEscapeBar.Create('Rundgang', TAtlasFeature.Bookmarks,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end,
    procedure
    begin
      Clicked(TAtlasTourButton.Close);
    end);
end;

destructor TAtlasIdeTourBar.Destroy;
begin
  FOnButton := nil;
  FreeAndNil(FBar);
  inherited Destroy;
end;

function TAtlasIdeTourBar.CreateBar: TControl;
var
  mBar: TAtlasTourBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasTourBar.Create(nil);
  mHost := FBar.Host;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.SetView(FView);
  mBar.OnButton :=
    procedure(AButton: TAtlasTourButton)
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

procedure TAtlasIdeTourBar.Clicked(AButton: TAtlasTourButton);
var
  mButton: TAtlasTourButton;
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

procedure TAtlasIdeTourBar.Show(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
var
  mView: TAtlasTourBarView;
begin
  FView := AView;
  FOnButton := AOnButton;
  mView := AView;
  FBar.Show(
    procedure(ABar: TControl)
    begin
      TAtlasTourBar(ABar).SetView(mView);
    end);
end;

procedure TAtlasIdeTourBar.Hide;
begin
  FOnButton := nil;
  FView := Default(TAtlasTourBarView);
  FBar.Hide;
end;

function TAtlasIdeTourBar.Showing: Boolean;
begin
  Result := FBar.Showing;
end;

end.
