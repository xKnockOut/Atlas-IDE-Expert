/// <summary>Atlas-Statusleiste in der IDE: je Editorfenster eine Leiste unter dem Editor.</summary>
/// <remarks>
/// Atlas-Statusleiste (#1155) in der IDE:
/// - Unter dem Eltern-Steuerelement des Editors jedes Editorfensters (daneben,
///   nicht darin, DockBottom des Leisten-Hosts: im Designer lag sonst die
///   Bildlaufleiste der Designfläche darüber) steht eine Leiste
///   (TAtlasEditorStatusBar), direkt über der Statuszeile der IDE und unter
///   einer offenen Atlas-Suchleiste (#878) und der Brotkrumenleiste der
///   Datenbindung; Fenster, die später aufgehen, bekommen sie beim nächsten
///   Takt.
/// - Ein Zeitgeber (250 ms) setzt den Inhalt: Status aus dem Atlas-Feld
///   (TAtlasStatusFieldFlow, Text, Zustand, Tooltip), Meldungen dieser Unit aus dem
///   Speicher der Probleme (TAtlasProblemsController.Current), Live-Prüfung
///   (problems.live, Checking, LastCheck) und die Methode am Cursor aus der
///   Gliederung (TAtlasIdeOutlineCache) mit Zeilen und CC aus
///   atlas.server.metrics (Hook Metrics; die Leiste meldet über WantMetrics,
///   dass sie Metriken braucht). Die oberste Leiste bekommt alles, die anderen
///   nur den Status.
/// - Zeigt die Leiste das Element status, hat die Statuszeile kein Atlas-Feld
///   (TAtlasStatusFieldFlow.Relocated); Klick und Rechtsklick öffnen dort
///   wie bisher Statusfenster und Schnellschalter, nur über der Leiste.
///   Doppelklick auf den Status öffnet das Fenster „Atlas-Server“ (#1356,
///   nur mit server.statusWindow).
/// - Mit eingeschalteten Benachrichtigungen steht immer eine Plakette mit der
///   Zahl der ungelesenen (auch 0) hinter dem Status (#1234, aus dem
///   Atlas-Feld, das dann nicht in der Statuszeile steht); Klick öffnet die Liste.
///   Dahinter stehen die Zusatzfelder des Atlas-Felds (z. B. „interface-Änderung“
///   der Unit-Beziehungen); ein Klick ruft dort ihren Klick, in der Statuszeile
///   stehen sie dann nicht. Rechtsklick auf ein Zusatzfeld mit eigenem
///   Rechtsklick ruft diesen (#1777).
/// - Klick auf einen Zähler springt zum nächsten Befund dieser Art in der
///   Unit (Umlauf), Doppelklick öffnet „Atlas-Prüfung“ für die Unit, Klick auf
///   die Live-Prüfung prüft alle Units neu (Hook Recheck, atlas.server.recheck,
///   #1231), Klick auf die Methode springt zum Methodenkopf. Aktionen laufen
///   erst nach dem Klick
///   (die IDE holt den Fokus in den Editor), wie bei der Editorleiste.
/// - Menü „Leiste anpassen“: Elemente ein- und ausblenden
///   (editor.statusBar.items), „Statusleiste ausblenden“ (editor.statusBar).
/// - Eigene Sicherung TAtlasFeature.StatusBar: Löst sie aus, verschwinden die
///   Leisten (mit Zeile im Protokoll, den Aufrufer nennt der Bericht der
///   Sicherung), und das Atlas-Feld kehrt in die Statuszeile zurück.
/// - editor.statusBar aus: Leisten weg, das Atlas-Feld bleibt in der
///   Statuszeile; Elemente gelten ohne Neustart.
/// - Anlegen je Editorfenster, Wächter, Freigabe nach der Sperre durch die
///   IDE, Protokoll des Sperrenden und Abbau übernimmt TAtlasEditorBarHost
///   (#1248), samt Einordnen (DockBottom); hier steht nur der Inhalt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.StatusBar.Service;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Status.FieldFlow,
  Atlas.IDE.Base.Platform.StatusBar.View,
  Atlas.ToolsApi.EditorBars.Host;

type
  TAtlasIdeStatusBar = class
  public type
    THooks = record
      /// <summary>Atlas-Feld der Statuszeile; nil ohne.</summary>
      Field: TFunc<TAtlasStatusFieldFlow>;
      /// <summary>Metriken aus atlas.server.metrics (Abruf in Atlas.IDE.Base.Platform.MetricsSource, #66).</summary>
      Metrics: TAtlasStatusMetricsFunc;
      /// <summary>Metriken auch ohne Lens holen (True) bzw. nicht mehr (False).</summary>
      WantMetrics: TProc<Boolean>;
      /// <summary>Zeile in der Meldungsansicht.</summary>
      Message: TProc<string>;
      /// <summary>Alle Units neu prüfen lassen (atlas.server.recheck, #1231); im Hintergrund.</summary>
      Recheck: TProc;
    end;
  private class var
    FState: TAtlasEditorBarState;
    FHooks: THooks;
    /// <summary>Meldet AText im Meldungsfenster.</summary>
    class procedure Say(const AText: string); static;
  public
    /// <summary>Legt den Zustand an und merkt die Haken AHooks.</summary>
    class procedure Install(const AHooks: THooks); static;
    /// <summary>Gibt den Zustand frei und vergisst die Haken.</summary>
    class procedure Uninstall; static;
    /// <summary>Baut die Leisten nach den Einstellungen neu.</summary>
    class procedure ApplySettings; static;
    /// <summary>Übernimmt das IDE-Thema in die Leisten.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Ist die Leiste eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Linke Oberkante des Elements status in der Leiste des obersten Editorfensters (Bildschirm).
    /// </summary>
    class function Anchor(out APoint: TPoint): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.StatusBarItems,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.StatusBar.Content,
  Atlas.ToolsApi.EditorBars.Order,
  Atlas.IDE.Base.Platform.StatusBar.Texts,
  Atlas.IDE.Base.Platform.StatusBar.Bar,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Problems.Service,
  Atlas.IDE.Base.Platform.Status.ServerWindow,
  Atlas.Plugin.Notifications.MessageSink;

const
  cTickMs = 250;
  /// <summary>Takt ohne Quelltext-Editor: Die Leiste zeigt dann nur Status und Plakette (auch auf der
  /// Willkommensseite); dafür reicht eine Sekunde.</summary>
  cIdleTickMs = 1000;
  cLogPrefix = 'Atlas-Statusleiste: ';
  // Protokollzeilen der Klicks.
  cLogStatus = 'Klick auf Status';
  cLogBadge = 'Klick auf Benachrichtigungen';
  cLogLiveCheck = 'Klick auf Live-Prüfung';
  cLogMethod = 'Klick auf Methode';

type
  TFieldAction = reference to procedure(AField: TAtlasStatusFieldFlow; const APoint: TPoint);

  TStatusBarState = class(TAtlasEditorBarState)
  private
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    FWanted: Boolean;
    // Methode der obersten Leiste beim letzten Takt: Ziel des Klicks.
    FTarget: TAtlasStatusBarMethodTarget;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Quelltext-Editor langsamerer Takt.</summary>
    FOpenHandle: Integer;
    procedure OpenChanged;
    procedure Tick(Sender: TObject);
    function CreateBar: TAtlasEditorStatusBar;
    /// <summary>Klicks auf Status (auch doppelt, Fenster „Atlas-Server“), Schnellschalter und Plakette.</summary>
    procedure WireStatus(ABar: TAtlasEditorStatusBar);
    /// <summary>Klicks auf Zähler, Live-Prüfung, Methode und das Menü „Leiste anpassen“.</summary>
    procedure WireItems(ABar: TAtlasEditorStatusBar);
    procedure Want(AOn: Boolean);
    procedure Later(const AAction: TProc);
    /// <summary>Klick auf ein Element des Atlas-Felds: AAction mit dem Feld nach dem Klick; ALog ins Protokoll.
    /// </summary>
    function FieldClick(const ALog: string; const AAction: TFieldAction): TProc<TPoint>;
    /// <summary>Klick (AContext: Rechtsklick, #1777) auf ein Zusatzfeld: dessen Klick am Atlas-Feld nach dem
    /// Klick.</summary>
    function ExtraClick: TAtlasStatusBarExtraEvent;
    /// <summary>AAction nach dem Klick; ALog ('' = nichts) ins Protokoll.</summary>
    function Deferred(const ALog: string; const AAction: TProc): TProc;
    class procedure RefreshField; static;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Reset; override;
    procedure ApplyTheme; override;
    function TopBar: TAtlasEditorStatusBar;
    class procedure JumpToFinding(AKind: TAtlasFindingKind); static;
    procedure JumpToMethod;
    class procedure Recheck; static;
    class procedure ToggleItem(const AId: string); static;
    class procedure HideBar; static;
  end;

function State: TStatusBarState;
begin
  Result := TStatusBarState(TAtlasIdeStatusBar.FState);
end;

function BarColors: TAtlasColors;
begin
  // Wie Brotkrumen- und Editorleiste.
  if TAtlasSettings.Current.BreadcrumbsIdeColors then
  begin
    Result := TAtlasIdeStyle.ChromeColors;
  end
  else
  begin
    Result := TAtlasIdeStyle.Colors;
  end;
end;

function ItemCaptions: TArray<string>;
begin
  // Reihenfolge wie TAtlasStatusBarItems.All.
  Result := TArray<string>.Create(TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarItemStatus),
    TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarItemFindings),
    TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarItemLiveCheck),
    TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarItemMethod));
end;

/// <summary>Atlas-Feld der Statuszeile; nil ohne.</summary>
function CurrentField: TAtlasStatusFieldFlow;
begin
  Result := nil;
  if Assigned(TAtlasIdeStatusBar.FHooks.Field) then
  begin
    Result := TAtlasIdeStatusBar.FHooks.Field();
  end;
end;

{ TStatusBarState }

constructor TStatusBarState.Create;
begin
  inherited Create;
  FHost := TAtlasEditorBarHost.Create('Atlas-Statusleiste', TAtlasFeature.StatusBar,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end, nil);
  // Am weitesten unten von den Leisten neben dem Editor-Bereich, direkt über der Statuszeile der IDE.
  FHost.Placement.DockBottom(TAtlasBarDock.cOrderStatusBar);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  // Nicht ganz ruhen: Ohne Editor steht die Leiste unter der Willkommensseite und zeigt Serverstatus und
  // Benachrichtigungen, die sich ohne Ereignis ändern. Nur langsamer.
  FOpenHandle := TAtlasIdeOpenWatch.Register(OpenChanged);
  OpenChanged;
  FTimer.Enabled := True;
end;

destructor TStatusBarState.Destroy;
begin
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FTimer.Free;
  Want(False);
  FHost.Free;
  inherited Destroy;
end;

procedure TStatusBarState.OpenChanged;
begin
  if TAtlasIdeOpenWatch.EditorOpen then
  begin
    FTimer.Interval := cTickMs;
  end
  else
  begin
    FTimer.Interval := cIdleTickMs;
  end;
end;

procedure TStatusBarState.Tick(Sender: TObject);
var
  mOn_, mWasHidden: Boolean;
begin
  mOn_ := TAtlasIdeStatusBar.Enabled;
  mWasHidden := FHost.Hidden;
  if not FHost.Guard then
  begin
    // Sicherung ausgelöst: Leisten weg (Host), das Atlas-Feld zurück in die Statuszeile.
    if not mWasHidden then
    begin
      Want(False);
      RefreshField;
    end;
    Exit;
  end;
  if mWasHidden then
  begin
    RefreshField;
  end;
  if not mOn_ then
  begin
    Want(False);
    if FHost.Count > 0 then
    begin
      FHost.Clear;
    end;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.StatusBar,
    procedure
    var
      Items: TArray<string>;
      Top, Bar: TAtlasEditorStatusBar;
      Control: TControl;
      View: TAtlasStatusBarView;
    begin
      Items := TAtlasStatusBarItems.Parse(TAtlasSettings.Current.EditorStatusBarItems);
      Want(TAtlasStatusBarItems.Contains(Items, TAtlasStatusBarItems.cMethod));
      // Ensure gibt auch die von der IDE gesperrten Leisten frei, sobald ein Editor aktiv ist.
      FHost.Ensure;
      Top := TopBar;
      for Control in FHost.Bars do
      begin
        Bar := TAtlasEditorStatusBar(Control);
        if Bar = Top then
        begin
          Continue;
        end;
        // Andere Fenster: nur Status und Belegung, der Rest bleibt vom letzten Mal, als sie oben waren.
        View := Bar.View;
        View.Items := Items;
        TAtlasStatusBarViews.StatusInto(CurrentField, View);
        Bar.SetView(View);
      end;
      if Top <> nil then
      begin
        Top.SetView(TAtlasStatusBarViews.ViewFor(TAtlasEditorBuffer.ActiveView, Items, CurrentField,
          TAtlasIdeStatusBar.FHooks.Metrics, FTarget));
      end;
    end);
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable. Einordnen und Wächter: Host.</summary>
function TStatusBarState.CreateBar: TAtlasEditorStatusBar;
var
  mBar: TAtlasEditorStatusBar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasEditorStatusBar.Create(nil);
  mHost := FHost;
  mBar.SetColors(BarColors);
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  mBar.Texts := TAtlasStatusBarTexts.Create(ItemCaptions,
    TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarCustomize),
    TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarHide));
  WireStatus(mBar);
  WireItems(mBar);
  Result := mBar;
end;

procedure TStatusBarState.WireStatus(ABar: TAtlasEditorStatusBar);
begin
  ABar.OnStatus := FieldClick(cLogStatus,
    procedure(AField: TAtlasStatusFieldFlow; const APoint: TPoint)
    begin
      AField.OpenWindowAt(APoint);
    end);
  ABar.OnStatusContext := FieldClick('',
    procedure(AField: TAtlasStatusFieldFlow; const APoint: TPoint)
    begin
      AField.ContextAt(APoint);
    end);
  ABar.OnBadge := FieldClick(cLogBadge,
    procedure(AField: TAtlasStatusFieldFlow; const APoint: TPoint)
    begin
      AField.ClickBadge(APoint);
    end);
  ABar.OnExtra := ExtraClick();
  ABar.OnStatusOpen :=
    procedure
    begin
      // Fenster „Atlas-Server“ (#1356); mit server.statusWindow aus tut der Doppelklick nichts.
      if not TAtlasIdeServerWindow.Enabled then
      begin
        Exit;
      end;
      TAtlasGuard.Log(cLogPrefix + 'Doppelklick auf Status');
      Later(
        procedure
        begin
          TAtlasIdeServerWindow.Show;
        end);
    end;
end;

procedure TStatusBarState.WireItems(ABar: TAtlasEditorStatusBar);
begin
  ABar.OnFinding :=
    procedure(AKind: TAtlasFindingKind)
    var
      Kind: TAtlasFindingKind;
    begin
      Kind := AKind;
      TAtlasGuard.Log(cLogPrefix + 'Klick auf Zähler ' + IntToStr(Ord(Kind)));
      Later(
        procedure
        begin
          JumpToFinding(Kind);
        end);
    end;
  ABar.OnFindingsOpen := Deferred('',
    procedure
    begin
      TAtlasIdeProblems.ShowCurrentFile;
    end);
  ABar.OnLiveCheck := Deferred(cLogLiveCheck,
    procedure
    begin
      Recheck;
    end);
  ABar.OnMethod := Deferred(cLogMethod,
    procedure
    begin
      JumpToMethod;
    end);
  ABar.OnToggleItem :=
    procedure(const AId: string)
    var
      Id: string;
    begin
      Id := AId;
      Later(
        procedure
        begin
          ToggleItem(Id);
        end);
    end;
  ABar.OnHide := Deferred('',
    procedure
    begin
      HideBar;
    end);
end;

procedure TStatusBarState.Want(AOn: Boolean);
begin
  if AOn = FWanted then
  begin
    Exit;
  end;
  FWanted := AOn;
  if Assigned(TAtlasIdeStatusBar.FHooks.WantMetrics) then
  begin
    TAtlasIdeStatusBar.FHooks.WantMetrics(AOn);
  end;
end;

/// <summary>Erst nach dem Klick ausführen; nur, wenn der Zustand dann noch lebt.</summary>
procedure TStatusBarState.Later(const AAction: TProc);
var
  mOwner: TStatusBarState;
  mAction: TProc;
begin
  mOwner := Self;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.StatusBar,
    procedure
    begin
      if TAtlasIdeStatusBar.FState <> mOwner then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.StatusBar, mAction);
    end);
end;

function TStatusBarState.FieldClick(const ALog: string; const AAction: TFieldAction): TProc<TPoint>;
var
  mOwner: TStatusBarState;
  mLog: string;
  mAction: TFieldAction;
begin
  mOwner := Self;
  mLog := ALog;
  mAction := AAction;
  Result :=
    procedure(APoint: TPoint)
    var
      mCorner: TPoint;
    begin
      mCorner := APoint;
      if mLog <> '' then
      begin
        TAtlasGuard.Log(cLogPrefix + mLog);
      end;
      mOwner.Later(
        procedure
        var
          mField: TAtlasStatusFieldFlow;
        begin
          mField := CurrentField;
          if mField <> nil then
          begin
            mAction(mField, mCorner);
          end;
        end);
    end;
end;

function TStatusBarState.ExtraClick: TAtlasStatusBarExtraEvent;
var
  mOwner: TStatusBarState;
begin
  mOwner := Self;
  Result :=
    procedure(const AId: string; const APoint: TPoint; AContext: Boolean)
    var
      mId: string;
      mContext: Boolean;
      mClick: TProc<TPoint>;
    begin
      mId := AId;
      mContext := AContext;
      TAtlasGuard.Log(cLogPrefix + 'Klick auf Zusatzfeld ' + mId);
      mClick := mOwner.FieldClick('',
        procedure(AField: TAtlasStatusFieldFlow; const ACorner: TPoint)
        begin
          AField.ClickExtra(mId, ACorner, mContext);
        end);
      mClick(APoint);
    end;
end;

function TStatusBarState.Deferred(const ALog: string; const AAction: TProc): TProc;
var
  mOwner: TStatusBarState;
  mLog: string;
  mAction: TProc;
begin
  mOwner := Self;
  mLog := ALog;
  mAction := AAction;
  Result :=
    procedure
    begin
      if mLog <> '' then
      begin
        TAtlasGuard.Log(cLogPrefix + mLog);
      end;
      mOwner.Later(mAction);
    end;
end;

class procedure TStatusBarState.RefreshField;
var
  mField: TAtlasStatusFieldFlow;
begin
  mField := CurrentField;
  if mField <> nil then
  begin
    mField.RequestRefresh;
  end;
end;

procedure TStatusBarState.Reset;
begin
  ApplyTheme;
  // Umzug des Atlas-Felds folgt editor.statusBar und dem Element status.
  RefreshField;
end;

procedure TStatusBarState.ApplyTheme;
var
  mColors: TAtlasColors;
begin
  mColors := BarColors;
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasEditorStatusBar(ABar).SetColors(mColors);
    end);
end;

function TStatusBarState.TopBar: TAtlasEditorStatusBar;
begin
  Result := TAtlasEditorStatusBar(FHost.ActiveBar);
end;

class procedure TStatusBarState.JumpToFinding(AKind: TAtlasFindingKind);
var
  mView: IOTAEditView;
  mLine, mCharacter: Integer;
  mTarget: TAtlasProblem;
  mFileName: string;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if not TAtlasStatusBarViews.CaretOf(mView, mLine, mCharacter) or
    not TAtlasStatusBarViews.ProblemsOn(TAtlasSettings.Current) then
  begin
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  if not TAtlasStatusBarContent.NextOf(TAtlasProblemsController.Current.ForFile(mFileName), AKind,
    TAtlasSettings.Current.ProblemsWindowCompiler, mLine, mCharacter, mTarget) then
  begin
    TAtlasIdeStatusBar.Say(TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarNoFindingOfKind));
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(mFileName, mTarget.StartLine, mTarget.StartCharacter);
end;

procedure TStatusBarState.JumpToMethod;
begin
  if (FTarget.FileName = '') or not FTarget.Method.Found then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(FTarget.FileName, FTarget.Method.Line, FTarget.Method.Character);
end;

class procedure TStatusBarState.Recheck;
begin
  // Der Server verwirft alle Ergebnis-Ids; geöffnete Units holt der Controller nach dem refresh neu, die übrigen
  // liefert workspace/diagnostic nach und nach.
  if not TAtlasStatusBarViews.ProblemsOn(TAtlasSettings.Current) then
  begin
    Exit;
  end;
  // Ohne Live-Prüfung prüft der Klick nur die offene Datei: Wer selbst bestimmt, wann geprüft wird, will nicht alle
  // Units neu prüfen lassen.
  if TAtlasStatusBarContent.ClickChecksFile(TAtlasIdeProblems.UpdateMode) then
  begin
    TAtlasIdeProblems.CheckFileNow;
    Exit;
  end;
  if not Assigned(TAtlasIdeStatusBar.FHooks.Recheck) then
  begin
    Exit;
  end;
  TAtlasIdeStatusBar.Say(TAtlasStatusBarStrings.Text(TAtlasStatusBarTextId.StatusBarRechecking));
  TAtlasIdeStatusBar.FHooks.Recheck();
end;

class procedure TStatusBarState.ToggleItem(const AId: string);
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.EditorStatusBarItems := TAtlasStatusBarItems.Format(TAtlasStatusBarItems.Toggle(
    TAtlasStatusBarItems.Parse(mNext.EditorStatusBarItems), AId));
  TAtlasSettings.Update(mNext);
  RefreshField;
end;

class procedure TStatusBarState.HideBar;
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mNext.EditorStatusBar := False;
  TAtlasSettings.Update(mNext);
  RefreshField;
end;

{ TAtlasIdeStatusBar }

class procedure TAtlasIdeStatusBar.Say(const AText: string);
begin
  TAtlasMessageSink.Create(FHooks.Message).Say(AText);
end;

class procedure TAtlasIdeStatusBar.Install(const AHooks: THooks);
begin
  FreeAndNil(FState);
  FHooks := AHooks;
  FState := TStatusBarState.Create;
  State.Reset;
end;

class procedure TAtlasIdeStatusBar.Uninstall;
begin
  FreeAndNil(FState);
  FHooks := Default(THooks);
end;

class procedure TAtlasIdeStatusBar.ApplySettings;
begin
  TAtlasEditorBarState.ResetOf(FState);
end;

class procedure TAtlasIdeStatusBar.ThemeChanged;
begin
  TAtlasEditorBarState.ThemeOf(FState);
end;

class function TAtlasIdeStatusBar.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.EditorStatusBar;
end;

class function TAtlasIdeStatusBar.Anchor(out APoint: TPoint): Boolean;
var
  mBar: TAtlasEditorStatusBar;
  mArea: TRect;
begin
  APoint := Point(0, 0);
  Result := False;
  if FState = nil then
  begin
    Exit;
  end;
  mBar := State.TopBar;
  if (mBar = nil) or not mBar.Visible or not mBar.HandleAllocated then
  begin
    Exit;
  end;
  mArea := mBar.PartRect(TAtlasStatusBarPart.Status);
  if mArea.IsEmpty then
  begin
    Exit;
  end;
  APoint := mBar.ClientToScreen(Point(mArea.Left, mArea.Top));
  Result := True;
end;

end.
