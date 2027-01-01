/// <summary>Regionen beim Öffnen auf- oder zuklappen und die Befehle zum Zu- und Aufklappen aller Regionen.</summary>
/// <remarks>
/// Regionen ({$REGION} … {$ENDREGION}) beim Öffnen auf- oder zuklappen (#1814, editor.regionFolds) und die Befehle
/// „Alle Regionen zuklappen“ / „Alle Regionen aufklappen“. Welche Regionen in welcher Reihenfolge, rechnet
/// IAtlasRegionFolds (Contract, von der Composition des Features); hier bleiben Notifier, Zeitgeber und die Open
/// Tools API.
/// - Die ToolsAPI kennt nur „nächsten Block zu-/aufklappen“ an der Schreibmarke (IOTAElideActions an der
///   Editoransicht). Atlas setzt die Marke deshalb nacheinander auf die Kopfzeile jeder Region, klappt dort und
///   stellt Marke und sichtbaren Ausschnitt danach wieder her.
/// - Beim Öffnen: Ein IDE-Notifier merkt sich jede frisch geöffnete Pascal-Datei (ofnFileOpened, auch beim Laden
///   des Desktops). Wird sie zum ersten Mal die aktive Ansicht, klappt Atlas nach einer kurzen Pause (die IDE
///   kennt die Faltbereiche erst nach dem Aufbau der Ansicht) nach editor.regionFolds. Die Region mit der
///   Schreibmarke bleibt offen. Spätere Wechsel zwischen Reitern lassen die Faltung, wie sie ist.
/// - editor.regionFolds = off oder Atlas aus: nichts beim Öffnen, Befehle ausgeblendet und ohne Wirkung.
/// Gesichert über TAtlasFeature.RegionFolds (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Folds.Hosting.Regions;

interface

uses
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Editor.Folds.Contract;

type
  /// <summary>Notifier, Zeitgeber und Befehle für „Regionen beim Öffnen“ in der IDE.</summary>
  TAtlasIdeRegionFolds = class
  private const
    /// <summary>Pause nach dem Wechsel der Ansicht, bis die IDE die Faltbereiche kennt.</summary>
    cDelayMs = 400;
  private type
    TIdeNotifier = class(TNotifierObject, IOTAIDENotifier)
    private
      FOwner: TAtlasIdeRegionFolds;
    public
      /// <inheritdoc/>
      procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
      /// <inheritdoc/>
      procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
      /// <inheritdoc/>
      procedure AfterCompile(Succeeded: Boolean); overload;
    end;
  private
    FFolds: IAtlasRegionFolds;
    FNotifier: TIdeNotifier;
    FNotifierRef: IOTAIDENotifier;
    FNotifierIndex: Integer;
    /// <summary>Geöffnete Dateien (klein geschrieben), deren erste Anzeige noch aussteht.</summary>
    FPending: TDictionary<string, Boolean>;
    FTimer: TTimer;
    /// <summary>Merkt die geöffnete Pascal-Datei AFileName zum Klappen vor und startet die Pause.</summary>
    procedure Opened(const AFileName: string);
    /// <summary>Pause vorbei: vorgemerkte Datei der aktiven Ansicht klappen, abgesichert.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Klappt die aktive Ansicht, wenn ihre Datei vorgemerkt ist, und streicht sie.</summary>
    procedure ApplyPending;
    /// <summary>Modus aus der Einstellung editor.regionFolds.</summary>
    function Mode: TAtlasRegionFoldMode;
    /// <summary>Klappt in AView nach AMode; AKeepCursor: Regionen um die Marke bleiben offen (beim Öffnen),
    /// sonst wandert die Marke auf die Kopfzeile der äußersten zugeklappten Region um sie.</summary>
    procedure Apply(const AView: IOTAEditView; AMode: TAtlasRegionFoldMode; AKeepCursor: Boolean);
    /// <summary>Klappt alle Regionen der aktiven Ansicht nach AMode (Befehl).</summary>
    procedure RunCommand(AMode: TAtlasRegionFoldMode);
  public
    /// <summary>Legt Notifier und angehaltenen Zeitgeber an; AFolds rechnet die Regionen.</summary>
    constructor Create(const AFolds: IAtlasRegionFolds);
    /// <summary>Meldet den Notifier ab und gibt alles frei.</summary>
    destructor Destroy; override;
    /// <summary>editor.regionFolds nicht off und Atlas an?</summary>
    function Enabled: Boolean;
    /// <summary>Aus EditorViewActivated: eine frisch geöffnete Datei nach der Pause klappen.</summary>
    procedure ViewActivated;
    /// <summary>Befehl Atlas.CollapseRegions.</summary>
    procedure CollapseAll;
    /// <summary>Befehl Atlas.ExpandRegions.</summary>
    procedure ExpandAll;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Folds.Hosting.Settings;

{ TAtlasIdeRegionFolds.TIdeNotifier }

procedure TAtlasIdeRegionFolds.TIdeNotifier.FileNotification(NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean);
var
  mOwner: TAtlasIdeRegionFolds;
  mName: string;
begin
  mOwner := FOwner;
  if (mOwner = nil) or (NotifyCode <> ofnFileOpened) or not mOwner.FFolds.IsPascal(FileName) then
  begin
    Exit;
  end;
  mName := FileName;
  // Keine Exception an die IDE (#493).
  TAtlasGuard.Run(TAtlasFeature.RegionFolds,
    procedure
    begin
      mOwner.Opened(mName);
    end);
end;

procedure TAtlasIdeRegionFolds.TIdeNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TAtlasIdeRegionFolds.TIdeNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdeRegionFolds }

constructor TAtlasIdeRegionFolds.Create(const AFolds: IAtlasRegionFolds);
var
  mServices: IOTAServices;
begin
  inherited Create;
  FFolds := AFolds;
  FPending := TDictionary<string, Boolean>.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cDelayMs;
  FTimer.OnTimer := TimerTick;
  FNotifierIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FNotifier := TIdeNotifier.Create;
    FNotifier.FOwner := Self;
    FNotifierRef := FNotifier;
    FNotifierIndex := mServices.AddNotifier(FNotifierRef);
  end;
end;

destructor TAtlasIdeRegionFolds.Destroy;
var
  mServices: IOTAServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FNotifierIndex);
  end;
  FNotifierRef := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FPending);
  inherited;
end;

procedure TAtlasIdeRegionFolds.Opened(const AFileName: string);
begin
  if Enabled and (Mode in [TAtlasRegionFoldMode.Collapse, TAtlasRegionFoldMode.Expand]) then
  begin
    FPending.AddOrSetValue(TPathKeys.KeyOf(AFileName), True);
    // Die geöffnete Datei ist meist gleich die aktive Ansicht.
    FTimer.Enabled := False;
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeRegionFolds.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  TAtlasGuard.Run(TAtlasFeature.RegionFolds, ApplyPending);
end;

procedure TAtlasIdeRegionFolds.ApplyPending;
var
  mView: IOTAEditView;
  mName: string;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mName := TPathKeys.KeyOf(mView.Buffer.FileName);
  if not FPending.ContainsKey(mName) then
  begin
    Exit;
  end;
  FPending.Remove(mName);
  if Enabled then
  begin
    Apply(mView, Mode, True);
  end;
end;

function TAtlasIdeRegionFolds.Mode: TAtlasRegionFoldMode;
begin
  Result := FFolds.ModeOf(TAtlasFoldsSettings.Current.RegionFolds);
end;

procedure TAtlasIdeRegionFolds.Apply(const AView: IOTAEditView; AMode: TAtlasRegionFoldMode;
  AKeepCursor: Boolean);
var
  mElide: IOTAElideActions;
  mRegions: TArray<TAtlasRegion>;
  mCursor, mPos: TOTAEditPos;
  mLine, mKeep: Integer;
begin
  if not Supports(AView, IOTAElideActions, mElide) then
  begin
    Exit;
  end;
  mRegions := FFolds.Find(TAtlasEditorBuffer.Text(AView.Buffer));
  mCursor := AView.CursorPos;
  mKeep := 0;
  if AKeepCursor then
  begin
    mKeep := mCursor.Line;
  end;
  for mLine in FFolds.Order(mRegions, AMode, mKeep) do
  begin
    mPos.Col := 1;
    mPos.Line := mLine;
    AView.CursorPos := mPos;
    if AMode = TAtlasRegionFoldMode.Collapse then
    begin
      mElide.ElideNearestBlock;
    end
    else
    begin
      mElide.UnElideNearestBlock;
    end;
  end;
  if (AMode = TAtlasRegionFoldMode.Collapse) and not AKeepCursor then
  begin
    mPos.Col := 1;
    mPos.Line := FFolds.VisibleLine(mRegions, mCursor.Line);
    if mPos.Line <> mCursor.Line then
    begin
      mCursor := mPos;
    end;
  end;
  AView.CursorPos := mCursor;
  AView.MoveViewToCursor;
end;

procedure TAtlasIdeRegionFolds.RunCommand(AMode: TAtlasRegionFoldMode);
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if Enabled and (mView <> nil) and (mView.Buffer <> nil) then
  begin
    Apply(mView, AMode, False);
  end;
end;

function TAtlasIdeRegionFolds.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasEditorSettings.Current;
  Result := mSettings.Enabled and (FFolds.ModeOf(TAtlasFoldsSettings.From(mSettings).RegionFolds) <>
    TAtlasRegionFoldMode.Off);
end;

procedure TAtlasIdeRegionFolds.ViewActivated;
begin
  if FPending.Count > 0 then
  begin
    FTimer.Enabled := False;
    FTimer.Enabled := True;
  end;
end;

procedure TAtlasIdeRegionFolds.CollapseAll;
begin
  RunCommand(TAtlasRegionFoldMode.Collapse);
end;

procedure TAtlasIdeRegionFolds.ExpandAll;
begin
  RunCommand(TAtlasRegionFoldMode.Expand);
end;

end.
