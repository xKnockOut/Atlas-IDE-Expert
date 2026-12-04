unit Atlas.IDE.Bookmarks.Marks.Hosting.TourBar;

// Leiste eines Code-Rundgangs (#2551) über TAtlasEditorBarHost: oben im Code-Editor jedes Editorfensters, solange
// ein Rundgang läuft. Show zeigt bzw. frischt sie auf, Hide entfernt sie. Klicks gehen eingereiht an den Rückruf
// (der Klick kann die Leiste entfernen, sie steht aber noch in ihrem MouseUp). Solange die Leiste im aktiven Fenster
// steht, gehört Esc ihr (TAtlasKeyHook, beendet den Rundgang); sonst berührt sie keine Taste.

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.ToolsApi.Keys.Hook,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasIdeTourBar = class
  private type
    TKeys = class(TAtlasKeyClient)
    private
      FOwner: TAtlasIdeTourBar;
    protected
      function WantsKey(AKey: Word; AShift: TShiftState): Boolean; override;
      procedure HandleKey(AKey: Word; AShift: TShiftState); override;
    end;
  private const
    /// <summary>Nach Vervollständigung, Peek und Leisten des Debuggers.</summary>
    cKeyPriority = 60;
  private
    FHost: TAtlasEditorBarHost;
    FKeys: TKeys;
    FView: TAtlasTourBarView;
    FOnButton: TProc<TAtlasTourButton>;
    function CreateBar: TControl;
    procedure Clicked(AButton: TAtlasTourButton);
    function InActiveForm: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Show(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
    procedure Hide;
    function Showing: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Bookmarks.Marks.Hosting.TourBarView;

var
  /// <summary>Die lebende Leiste; eingereihte Klicks und Tasten prüfen, ob es sie noch gibt.</summary>
  GCurrent: TAtlasIdeTourBar;

{ TAtlasIdeTourBar.TKeys }

function TAtlasIdeTourBar.TKeys.WantsKey(AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := (AKey = VK_ESCAPE) and (AShift = []) and (FOwner <> nil) and FOwner.InActiveForm;
end;

procedure TAtlasIdeTourBar.TKeys.HandleKey(AKey: Word; AShift: TShiftState);
begin
  if (FOwner <> nil) and (GCurrent = FOwner) then
  begin
    FOwner.Clicked(TAtlasTourButton.Close);
  end;
end;

{ TAtlasIdeTourBar }

constructor TAtlasIdeTourBar.Create;
begin
  inherited Create;
  FHost := TAtlasEditorBarHost.Create('Rundgang', TAtlasFeature.Bookmarks,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  FHost.Placement.DockTop;
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  FKeys := TKeys.Create(cKeyPriority);
  FKeys.FOwner := Self;
  GCurrent := Self;
end;

destructor TAtlasIdeTourBar.Destroy;
begin
  if GCurrent = Self then
  begin
    GCurrent := nil;
  end;
  if FKeys <> nil then
  begin
    if TAtlasKeyHook.Contains(FKeys) then
    begin
      TAtlasKeyHook.Remove(FKeys);
    end;
    FKeys.FOwner := nil;
  end;
  FreeAndNil(FKeys);
  FreeAndNil(FHost);
  FOnButton := nil;
  inherited Destroy;
end;

function TAtlasIdeTourBar.CreateBar: TControl;
var
  mBar: TAtlasTourBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasTourBar.Create(nil);
  mHost := FHost;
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
  mOwner: TAtlasIdeTourBar;
begin
  mOwner := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Bookmarks,
    procedure
    begin
      if (GCurrent = mOwner) and Assigned(mOwner.FOnButton) then
      begin
        mOwner.FOnButton(AButton);
      end;
    end);
end;

function TAtlasIdeTourBar.InActiveForm: Boolean;
var
  mForm: TCustomForm;
  mFound: Boolean;
begin
  mForm := Screen.ActiveCustomForm;
  mFound := False;
  if mForm <> nil then
  begin
    FHost.ForEach(
      procedure(ABar: TControl)
      begin
        if ABar.Visible and (GetParentForm(ABar) = mForm) then
        begin
          mFound := True;
        end;
      end);
  end;
  Result := mFound;
end;

procedure TAtlasIdeTourBar.Show(const AView: TAtlasTourBarView; const AOnButton: TProc<TAtlasTourButton>);
var
  mView: TAtlasTourBarView;
begin
  FView := AView;
  FOnButton := AOnButton;
  if not FHost.Guard then
  begin
    Exit;
  end;
  FHost.Ensure;
  mView := AView;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasTourBar(ABar).SetView(mView);
    end);
  if not TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Add(FKeys);
  end;
end;

procedure TAtlasIdeTourBar.Hide;
begin
  FOnButton := nil;
  FView := Default(TAtlasTourBarView);
  if TAtlasKeyHook.Contains(FKeys) then
  begin
    TAtlasKeyHook.Remove(FKeys);
  end;
  FHost.Clear;
end;

function TAtlasIdeTourBar.Showing: Boolean;
begin
  Result := TAtlasKeyHook.Contains(FKeys);
end;

end.
