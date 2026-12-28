/// <summary>IAtlasTrackerHost in der IDE: Takt, aktive Anwendung, Debugger, Kontextmenü und Commit-Dialog.</summary>
/// <remarks>
/// IAtlasTrackerHost in der IDE: Takt über TTimer, Application.Active, laufender Prozess des Debuggers (Open Tools
/// API) und Kontextmenü als TPopupMenu. Ein Menü für die ganze Sitzung: Die Klicks kommen erst nach Popup an.
/// Den Commit-Dialog der IDE erkennt Atlas.ToolsApi.Windows.CommitDialog.
/// Ohne Open Tools API (#3536): Ob der Debugger einen Prozess hat, reicht die Shell herein; die Klasse ist so ohne IDE
/// prüfbar (Atlas.Tests).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Host;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Menus,
  Atlas.Text.TestSeam,
  Atlas.ToolsApi.Windows.CommitDialog,
  Atlas.IDE.Tracker.Issues.Contract.Host;

type
  TAtlasTrackerHost = class(TInterfacedObject, IAtlasTrackerHost)
  private
    FMenu: TPopupMenu;
    FEntries: TAtlasTrackerMenuEntries;
    /// <summary>Commit-Dialoge der IDE; jeder bekommt den Präfix nur einmal.</summary>
    FCommitDialogs: TAtlasCommitDialogWatch;
    FDebuggerRunning: TFunc<Boolean>;
    /// <summary>Eintrag des Menüs gewählt.</summary>
    procedure EntryClick(Sender: TObject);
  public
    /// <summary>ADebuggerRunning: Hat der Debugger der IDE einen Prozess? Ohne Angabe gilt: nein.</summary>
    constructor Create(const ADebuggerRunning: TFunc<Boolean>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    /// <inheritdoc/>
    function AppActive: Boolean;
    /// <inheritdoc/>
    function DebuggerRunning: Boolean;
    /// <inheritdoc/>
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    /// <inheritdoc/>
    function EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
    /// <summary>Das zuletzt gezeigte Menü (für Tests); nil vor dem ersten.</summary>
    [TestSeam]
    property Menu: TPopupMenu read FMenu;
  end;

implementation

uses
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Takt bis zur Freigabe, jeder Takt geschützt über TAtlasGuard; der Timer gehört dem Takt.</summary>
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
  // Ausnahmen eines Takts melden, statt sie bei jedem Takt als Fehlerdialog der IDE zu zeigen.
  if Assigned(FOnTick) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Tracker, FOnTick);
  end;
end;

{ TAtlasTrackerHost }

constructor TAtlasTrackerHost.Create(const ADebuggerRunning: TFunc<Boolean>);
begin
  inherited Create;
  FDebuggerRunning := ADebuggerRunning;
  FCommitDialogs := TAtlasCommitDialogWatch.Create;
end;

destructor TAtlasTrackerHost.Destroy;
begin
  FreeAndNil(FMenu);
  FreeAndNil(FCommitDialogs);
  FEntries := nil;
  FDebuggerRunning := nil;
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
begin
  Result := Assigned(FDebuggerRunning) and FDebuggerRunning();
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

function TAtlasTrackerHost.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
var
  mMemo: TCustomMemo;
  mText: string;
begin
  Result := False;
  if not Assigned(AEdit) then
  begin
    Exit;
  end;
  // Einmal je Dialog: Was der Benutzer danach ändert, bleibt.
  mMemo := FCommitDialogs.Take(Screen.ActiveForm);
  if mMemo = nil then
  begin
    Exit;
  end;
  mText := AEdit(TAtlasCommitDialog.TextOf(mMemo));
  if mText <> TAtlasCommitDialog.TextOf(mMemo) then
  begin
    TAtlasCommitDialog.SetText(mMemo, mText);
    Result := True;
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
