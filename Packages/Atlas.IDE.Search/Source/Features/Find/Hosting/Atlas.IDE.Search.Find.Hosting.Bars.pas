/// <summary>Leisten der Atlas-Suche je Editorfenster: anlegen, einhängen, zeigen und überwachen.</summary>
/// <remarks>
/// Anlegen je Editorfenster (auf Abruf, EnsureFor), Wächter, Freigabe nach der Sperre durch die IDE und Abbau übernimmt
/// TAtlasEditorBarHost (#1248). Die Leisten sind verborgen, bis TAtlasIdeSearch sie öffnet; deshalb kein Guard.
/// Solange die Leiste offen ist, prüft ein Takt (Probe) den Fokus und das Fenster unter der Maus. Die Ereignisse
/// verbindet der Besitzer über den Rückruf im Konstruktor. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Bars;

interface

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Session;

type
  /// <summary>Leisten der Suche in allen Editorfenstern mit ihrem Takt; gehört TAtlasIdeSearch.</summary>
  TAtlasIdeSearchBars = class
  private
    /// <summary>Gilt bis zur Freigabe; Ereignisse der Leisten prüfen sie zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    FSession: TAtlasIdeSearchSession;
    FWire: TProc<TAtlasSearchBar>;
    FHost: TAtlasEditorBarHost;
    /// <summary>Takt bei offener Leiste: Fokus und Fenster unter der Maus (Probe).</summary>
    FProbe: TTimer;
    FProbed: HWND;
    FEntered: TWinControl;
    FEnteredAt: UInt64;
    /// <summary>Legt den Halter der Leisten je Editorfenster an.</summary>
    procedure CreateHost;
    /// <summary>Neue, noch verborgene Leiste, vom Besitzer verbunden.</summary>
    function CreateBar: TAtlasSearchBar;
    /// <summary>Merkt das Steuerelement von ABar, das den Fokus bekam (RestoreFocus). Eigene Methode: Jede Leiste
    /// braucht ihre eigene gefangene Variable.</summary>
    function ControlEntered(ABar: TAtlasSearchBar): TProc<TWinControl>;
    /// <summary>Hängt ABar unten in AParent ein, wenn sie dort noch nicht steht.</summary>
    procedure Place(ABar: TAtlasSearchBar; AParent: TWinControl);
    /// <summary>Eine Leiste wurde entfernt: vergisst sie als aktuelle Leiste und hält die Prüfung an.</summary>
    procedure Removed(ABar: TControl);
    /// <summary>Takt bei offener Leiste: ruft Probe geschützt auf.</summary>
    procedure ProbeTick(Sender: TObject);
    /// <summary>Prüft regelmäßig die offene Leiste: Freigaben, Fokus und Wechsel des Editors.</summary>
    procedure Probe;
    /// <summary>Kurz nach dem Klick in die Leiste wieder im Editor: Die IDE hat den Fokus zurückgeholt; einmal
    /// zurück.</summary>
    procedure RestoreFocus(ABar: TAtlasSearchBar);
  public
    /// <summary>Leisten zur Sitzung ASession (gehört dem Aufrufer); AWire verbindet jede neue Leiste.</summary>
    constructor Create(ASession: TAtlasIdeSearchSession; const AWire: TProc<TAtlasSearchBar>);
    /// <summary>Entfernt alle Leisten und hält den Takt an.</summary>
    destructor Destroy; override;
    /// <summary>Leiste des Editorfensters AWindow; legt sie beim ersten Mal an.</summary>
    function BarFor(const AWindow: INTAEditWindow): TAtlasSearchBar;
    /// <summary>Schaltflächen, Tasten und Freigaben von ABar nach den Einstellungen.</summary>
    class procedure ApplyOptions(ABar: TAtlasSearchBar); static;
    /// <summary>Vorbereitete Leiste zeigen, nach vorn holen, Fokus ins Suchfeld und den Takt starten.</summary>
    procedure ShowPrepared(ABar: TAtlasSearchBar);
    /// <summary>Hält die Prüfung an und vergisst den gemerkten Stand.</summary>
    procedure StopProbe;
    /// <summary>Von der IDE gesperrte Leisten wieder freigeben (Projektwechsel).</summary>
    procedure Enable;
    /// <summary>Übernimmt die Einstellungen in die Schaltflächen aller Leisten; die Freigaben gelten ab dem nächsten
    /// Öffnen (ApplyOptions).</summary>
    procedure ApplySettings;
    /// <summary>Gibt allen Leisten das Thema der IDE.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  System.Types,
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.Search.Find.Hosting.Keep,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.Services;

const
  /// <summary>Takt bei offener Leiste.</summary>
  cProbeMs = 100;

/// <summary>Festhalten (#2292): Schaltfläche und Taste nach search.keptResults und keys.searchKeepResults.</summary>
procedure ApplyKeep(ABar: TAtlasSearchBar);
begin
  // Festhalten (#2292): Schaltfläche und Taste.
  ABar.Parts.KeepButton.Visible := TAtlasIdeSearchKeep.Enabled;
  ABar.Parts.KeepButton.Tag := Word(TAtlasSettings.Current.SearchKeepResultsKey);
end;

/// <summary>Alle markieren (#2284): Knopf und Taste nach search.selectAll und keys.searchSelectAll.</summary>
procedure ApplySelectAll(ABar: TAtlasSearchBar);
begin
  ABar.Parts.SelectAllButton.Visible := TAtlasSettings.Current.SearchSelectAll;
  ABar.Parts.SelectAllButton.Tag := Word(TAtlasSettings.Current.SearchSelectAllKey);
end;

/// <summary>Schaltflächen „Liste“, „Festhalten“ und „Alle markieren“ der Leiste nach den Einstellungen.</summary>
procedure ApplyButtons(ABar: TAtlasSearchBar);
begin
  ABar.SetListVisible(TAtlasSettings.Current.SearchResultsInMessages);
  ApplyKeep(ABar);
  ApplySelectAll(ABar);
end;

/// <summary>Freigaben der Leiste aus den aktuellen Einstellungen.</summary>
function BarFeatures: TAtlasSearchBarFeatures;
var
  mFind: TAtlasFindValues;
begin
  mFind := TAtlasFindSettings.Current;
  Result := TAtlasSearchBarFeatures.Create(TAtlasSettings.Current.SearchReplace, mFind.SearchRegex,
    mFind.SearchMultiFile, mFind.SearchFileMasks);
  Result.PreserveCase := mFind.SearchPreserveCase;
  Result.Value := mFind.SearchValue;
  // Die Commits stehen nur im Reiter „Atlas-Suche“ (#2289).
  Result.VcsHistory := mFind.SearchHistoryVcs and TAtlasSettings.Current.SearchResultsInMessages;
  Result.RegexSnippets := mFind.SearchRegexSnippets;
end;

/// <summary>Klasse und Name des Fensters AWindow für das Protokoll.</summary>
function WindowName(AWindow: HWND): string;
const
  cNoWindow = 'kein Fenster';
var
  mWindowClass: array[0..255] of Char;
  mControl: TWinControl;
begin
  if AWindow = 0 then
  begin
    Exit(cNoWindow);
  end;
  mWindowClass[0] := #0;
  GetClassName(AWindow, mWindowClass, Length(mWindowClass));
  Result := string(mWindowClass);
  mControl := FindControl(AWindow);
  if mControl <> nil then
  begin
    Result := Result + ', ' + mControl.ClassName + ' ' + mControl.Name;
  end;
end;

/// <summary>Einmal je Leiste: Lage von Editor und Leiste im gemeinsamen Eltern-Steuerelement (Diagnose).</summary>
procedure LogLayout(ABar: TAtlasSearchBar);
const
  // Ein Steuerelement neben der Suchleiste im Protokoll.
  cPartFormat = ' [%s %s Align %d, %d,%d %dx%d, sichtbar %s]';
var
  mParent: TWinControl;
  mIndex: Integer;
  mChild: TControl;
  mParts: TStringBuilder;
begin
  if ABar.Tag <> 0 then
  begin
    Exit;
  end;
  ABar.Tag := 1;
  mParent := ABar.Parent;
  if mParent = nil then
  begin
    Exit;
  end;
  mParts := TStringBuilder.Create;
  try
    for mIndex := 0 to mParent.ControlCount - 1 do
    begin
      mChild := mParent.Controls[mIndex];
      mParts.AppendFormat(cPartFormat, [mChild.ClassName, mChild.Name, Ord(mChild.Align), mChild.Left, mChild.Top,
        mChild.Width, mChild.Height, BoolToStr(mChild.Visible, True)]);
    end;
    TAtlasGuard.Log(Format('Suchleiste: in %s %s (%dx%d):%s', [mParent.ClassName, mParent.Name,
      mParent.ClientWidth, mParent.ClientHeight, mParts.ToString]));
  finally
    mParts.Free;
  end;
end;

{ TAtlasIdeSearchBars }

constructor TAtlasIdeSearchBars.Create(ASession: TAtlasIdeSearchSession; const AWire: TProc<TAtlasSearchBar>);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FSession := ASession;
  FWire := AWire;
  CreateHost;
  FProbe := TTimer.Create(nil);
  FProbe.Enabled := False;
  FProbe.Interval := cProbeMs;
  FProbe.OnTimer := ProbeTick;
end;

destructor TAtlasIdeSearchBars.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  // Erst die Leisten: Removed hält dabei den Takt an.
  FreeAndNil(FHost);
  FreeAndNil(FProbe);
  inherited Destroy;
end;

procedure TAtlasIdeSearchBars.CreateHost;
begin
  FHost := TAtlasEditorBarHost.Create('Suchleiste', TAtlasFeature.Search,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end,
    procedure(ABar: TControl; AEditorParent: TWinControl)
    begin
      Place(TAtlasSearchBar(ABar), AEditorParent);
    end);
  FHost.OnRemoved :=
    procedure(ABar: TControl)
    begin
      Removed(ABar);
    end;
end;

function TAtlasIdeSearchBars.CreateBar: TAtlasSearchBar;
begin
  Result := TAtlasSearchBar.Create(nil);
  Result.Visible := False;
  FWire(Result);
  Result.Events.OnControlEnter := ControlEntered(Result);
  // Verlauf und Teile nach den Einstellungen (#893); Platz und Farben setzt Place über den Host (#1248).
  Result.SetHistories(FSession.Histories.Search, FSession.Histories.Replace, FSession.Histories.Masks);
  Result.Features := BarFeatures;
end;

function TAtlasIdeSearchBars.ControlEntered(ABar: TAtlasSearchBar): TProc<TWinControl>;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result :=
    procedure(AControl: TWinControl)
    begin
      if mAlive.Alive and (ABar = FSession.Bar) then
      begin
        FEntered := AControl;
        FEnteredAt := TThread.GetTickCount64;
      end;
    end;
end;

procedure TAtlasIdeSearchBars.Place(ABar: TAtlasSearchBar; AParent: TWinControl);
begin
  if ABar.Parent = AParent then
  begin
    Exit;
  end;
  // Unter dem Editor: zuerst ganz unten einhängen, dann unten ausrichten.
  ABar.Top := AParent.ClientHeight;
  ABar.Align := alBottom;
  ABar.Parent := AParent;
  TAtlasIdeDockWindow.ApplyIdeTheme(ABar);
end;

procedure TAtlasIdeSearchBars.Removed(ABar: TControl);
begin
  if FSession.Bar = ABar then
  begin
    FSession.Bar := nil;
    StopProbe;
  end;
end;

procedure TAtlasIdeSearchBars.ProbeTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Search, Probe);
end;

procedure TAtlasIdeSearchBars.Probe;
var
  mBar: TAtlasSearchBar;
  mCursor: TPoint;
  mWindow: HWND;
begin
  Enable;
  mBar := FSession.Bar;
  if (mBar = nil) or not mBar.HandleAllocated or not mBar.Showing then
  begin
    Exit;
  end;
  RestoreFocus(mBar);
  // Liegt über der Leiste ein anderes Fenster, bekommt sie keine Klicks: protokollieren, nach vorn holen.
  if not GetCursorPos(mCursor) or not PtInRect(mBar.ClientRect, mBar.ScreenToClient(mCursor)) then
  begin
    Exit;
  end;
  mWindow := WindowFromPoint(mCursor);
  if (mWindow = FProbed) or (mWindow = mBar.Handle) or IsChild(mBar.Handle, mWindow) then
  begin
    FProbed := mWindow;
    Exit;
  end;
  FProbed := mWindow;
  TAtlasGuard.Log(Format('Suchleiste: Über der Leiste liegt ein anderes Fenster (%s); hole die Leiste nach vorn',
    [WindowName(mWindow)]));
  mBar.BringToFront;
end;

procedure TAtlasIdeSearchBars.RestoreFocus(ABar: TAtlasSearchBar);
begin
  if (FEntered = nil) or ABar.HasFocus then
  begin
    Exit;
  end;
  if FindLogic.WithinFocusGrace(FEnteredAt, TThread.GetTickCount64) then
  begin
    TAtlasGuard.Log(Format('Suchleiste: Fokus nach dem Klick an %s %s verloren (an %s); hole ihn zurück',
      [FEntered.ClassName, FEntered.Name, WindowName(Winapi.Windows.GetFocus)]));
    if FEntered.CanFocus then
    begin
      FEntered.SetFocus;
    end;
  end;
  FEntered := nil;
end;

function TAtlasIdeSearchBars.BarFor(const AWindow: INTAEditWindow): TAtlasSearchBar;
begin
  Result := TAtlasSearchBar(FHost.EnsureFor(AWindow));
end;

class procedure TAtlasIdeSearchBars.ApplyOptions(ABar: TAtlasSearchBar);
begin
  ApplyButtons(ABar);
  ABar.Features := BarFeatures;
end;

procedure TAtlasIdeSearchBars.ShowPrepared(ABar: TAtlasSearchBar);
begin
  ABar.Visible := True;
  // Vor alle Geschwister: Kein Fenster der IDE soll über der Leiste liegen.
  ABar.BringToFront;
  // Das Editorpanel ordnete beim ersten Einhängen nicht neu: Die Leiste stand über 90 px leerer Fläche statt
  // ganz unten (erstes Strg+F wirkte zu hoch).
  if ABar.Parent <> nil then
  begin
    ABar.Parent.Realign;
  end;
  LogLayout(ABar);
  ABar.FocusText;
  FProbed := 0;
  FEntered := nil;
  FProbe.Enabled := True;
end;

procedure TAtlasIdeSearchBars.StopProbe;
begin
  FProbe.Enabled := False;
  FEntered := nil;
  FProbed := 0;
end;

procedure TAtlasIdeSearchBars.Enable;
begin
  // Beim Schließen aller Editoren (Projektwechsel) sperrt die IDE jedes Steuerelement im Editor-Panel und gibt danach
  // nur ihre eigenen wieder frei; die Suchleiste flackerte dann beim Klick nur kurz und blieb taub.
  FHost.Enable;
end;

procedure TAtlasIdeSearchBars.ApplySettings;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      ApplyButtons(TAtlasSearchBar(ABar));
    end);
end;

procedure TAtlasIdeSearchBars.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasIdeDockWindow.ApplyIdeTheme(TAtlasSearchBar(ABar));
    end);
end;

end.
