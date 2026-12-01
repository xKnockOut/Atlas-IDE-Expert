unit Atlas.IDE.Tracker.Issues.Hosting.Host;

// IAtlasTrackerHost in der IDE: Takt über TTimer, Application.Active, laufender Prozess des Debuggers (Open Tools
// API) und Kontextmenü als TPopupMenu. Ein Menü für die ganze Sitzung: Die Klicks kommen erst nach Popup an.

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Contract.Host;

type
  TAtlasTrackerHost = class(TInterfacedObject, IAtlasTrackerHost)
  private
    FMenu: TPopupMenu;
    FEntries: TAtlasTrackerMenuEntries;
    procedure EntryClick(Sender: TObject);
  public
    destructor Destroy; override;
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    function AppActive: Boolean;
    function DebuggerRunning: Boolean;
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    /// <summary>Das zuletzt gezeigte Menü (für Tests); nil vor dem ersten.</summary>
    property Menu: TPopupMenu read FMenu;
  end;

implementation

uses
  Vcl.ExtCtrls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Takt bis zur Freigabe; der Timer gehört dem Takt.</summary>
  TTicker = class(TInterfacedObject)
  private
    FTimer: TTimer;
    FOnTick: TProc;
    procedure TimerTick(Sender: TObject);
  public
    constructor Create(AIntervalMs: Integer; const AOnTick: TProc);
    destructor Destroy; override;
  end;

{ TTicker }

constructor TTicker.Create(AIntervalMs: Integer; const AOnTick: TProc);
begin
  inherited Create;
  FOnTick := AOnTick;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := TimerTick;
  FTimer.Enabled := True;
end;

destructor TTicker.Destroy;
begin
  FreeAndNil(FTimer);
  FOnTick := nil;
  inherited;
end;

procedure TTicker.TimerTick(Sender: TObject);
begin
  if Assigned(FOnTick) then
  begin
    FOnTick();
  end;
end;

{ TAtlasTrackerHost }

destructor TAtlasTrackerHost.Destroy;
begin
  FreeAndNil(FMenu);
  FEntries := nil;
  inherited;
end;

function TAtlasTrackerHost.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  Result := TTicker.Create(AIntervalMs, AOnTick);
end;

function TAtlasTrackerHost.AppActive: Boolean;
begin
  Result := Application.Active;
end;

function TAtlasTrackerHost.DebuggerRunning: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

procedure TAtlasTrackerHost.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
var
  mIndex: Integer;
  mItem: TMenuItem;
begin
  if FMenu = nil then
  begin
    FMenu := TPopupMenu.Create(nil);
  end;
  FMenu.Items.Clear;
  FEntries := Copy(AEntries);
  for mIndex := 0 to High(FEntries) do
  begin
    mItem := TMenuItem.Create(FMenu.Items);
    mItem.Caption := FEntries[mIndex].Caption;
    mItem.Tag := mIndex;
    mItem.OnClick := EntryClick;
    mItem.Enabled := Assigned(FEntries[mIndex].OnClick);
    FMenu.Items.Add(mItem);
  end;
  if FMenu.Items.Count > 0 then
  begin
    FMenu.Popup(APoint.X, APoint.Y);
  end;
end;

procedure TAtlasTrackerHost.EntryClick(Sender: TObject);
var
  mIndex: Integer;
  mClick: TProc;
begin
  mIndex := (Sender as TMenuItem).Tag;
  if (mIndex < 0) or (mIndex > High(FEntries)) then
  begin
    Exit;
  end;
  mClick := FEntries[mIndex].OnClick;
  if not Assigned(mClick) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      mClick();
    end);
end;

end.
