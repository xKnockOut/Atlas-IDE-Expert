unit Atlas.IDE.Bookmarks.Marks.Hosting.TourBar;

// Leiste eines Code-Rundgangs (#2551) über TAtlasEscapeBar: oben im Code-Editor jedes Editorfensters, solange
// ein Rundgang läuft. Show zeigt bzw. frischt sie auf, Hide entfernt sie. Klicks gehen eingereiht an den Rückruf
// (der Klick kann die Leiste entfernen, sie steht aber noch in ihrem MouseUp). Solange die Leiste im aktiven Fenster
// steht, gehört Esc ihr (beendet den Rundgang); sonst berührt sie keine Taste.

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
    function CreateBar: TControl;
    procedure Clicked(AButton: TAtlasTourButton);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Show(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    procedure Hide;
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
