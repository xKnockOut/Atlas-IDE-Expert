/// <summary>Atlas-Editorleiste in der IDE: je Editorfenster eine Leiste über dem Editor.</summary>
/// <remarks>
/// Atlas-Editorleiste (#1101) in der IDE:
/// - Über dem Editor jedes Editorfensters steht eine Leiste
///   (TAtlasEditorToolbar) mit den Befehlen aus editor.toolbar.items; Fenster,
///   die später aufgehen, bekommen sie beim nächsten Takt. Position nach
///   editor.toolbar.position: unter bzw. über der Brotkrumenleiste (alTop im
///   Eltern-Steuerelement des Editors) oder rechts in der Brotkrumenzeile
///   (alRight in TAtlasBreadcrumbBar); ohne Brotkrumen steht sie oben.
/// - Ein Zeitgeber (150 ms) setzt für die aktive Ansicht den hervorgehobenen
///   Abschnitt, gesperrte Abschnittsknöpfe (Datei ohne interface/
///   implementation), den Punkt an „Probleme“ (Befunde der Datei), „Vor“ nur
///   mit Vorwärts-Verlauf und den Rücksprung-Knopf „↩ 214“. Abschnitte liest
///   TAtlasSectionScanner direkt aus dem Editortext (ohne Server).
/// - Abschnittssprünge (GotoInterface, GotoImplementation, GotoUses,
///   GotoInitialization) setzen die Zielzeile ins obere Drittel und merken die
///   Ausgangszeile (IAtlasReturnPoints, erster Ausgangspunkt bleibt); Zeilen
///   darüber verschieben sie, Rückkehr auf die Zeile (Knopf, Alt+← oder
///   von Hand) erledigt sie. Die Befehle arbeiten auch ohne Leiste (Palette,
///   Menü, Tasten).
/// - FindMethod: Atlas-Popup mit den Routinen der Datei aus der Gliederung
///   (TAtlasIdeOutlineCache), Enter zur Implementierung, Umschalt+Enter zur
///   Deklaration.
/// - Customize: Dialog „Leiste anpassen“; übernimmt Belegung, Text neben den
///   Symbolen und Position in die Einstellungen.
/// - Alles, was anderen Features gehört (Palette, Befunde, Verlauf,
///   Meldungsansicht), kommt über TAtlasToolbarHooks von der Composition; so entsteht kein
///   Feature-Zyklus.
/// - Eigene Sicherung TAtlasFeature.EditorToolbar: Löst sie aus, verschwinden
///   die Leisten, bis „Abgeschaltete Funktionen einschalten“.
/// - Anlegen je Editorfenster, Wächter, Freigabe nach der Sperre durch die
///   IDE, Protokoll des Sperrenden und Abbau übernimmt TAtlasEditorBarHost
///   (#1248); hier stehen nur Einordnen (Place) und Inhalt.
/// - editor.toolbar aus: Leisten weg, der Editor bekommt seine Höhe zurück;
///   Position, Text neben den Symbolen und Belegung gelten ohne Neustart.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Toolbar.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Sections,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Hosting.Customize,
  Atlas.ToolsApi.EditorBars.Host;

type
  TAtlasIdeEditorToolbar = class
  private class var
    FState: TAtlasEditorBarState;
    FHooks: TAtlasToolbarHooks;
    FPlan: IAtlasToolbarPlan;
    FPoints: IAtlasReturnPoints;
    /// <summary>AText in die Meldungsansicht schreiben, wenn der Dienst gesetzt ist.</summary>
    class procedure Say(const AText: string); static;
  public
    /// <summary>Leiste mit den Diensten des Moduls, der Rechnung und den Rücksprungpunkten anlegen; aus der
    /// Composition des Features.</summary>
    class procedure Install(const AHooks: TAtlasToolbarHooks; const APlan: IAtlasToolbarPlan;
      const APoints: IAtlasReturnPoints); static;
    /// <summary>Meldet die Leiste ab und vergisst Dienste, Rechnung und Rücksprungpunkte.</summary>
    class procedure Uninstall; static;
    /// <summary>Einstellungen übernehmen: die Leisten zurücksetzen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Leisten neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Ist die Leiste eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Zum Abschnitt ATarget der aktiven Datei springen und den Ausgangspunkt merken; ohne Abschnitt eine
    /// Meldung.</summary>
    class procedure GoToSection(ATarget: TAtlasSectionTarget); static;
    /// <summary>Zum interface springen.</summary>
    class procedure GotoInterface; static;
    /// <summary>Zur implementation springen.</summary>
    class procedure GotoImplementation; static;
    /// <summary>Zur uses-Klausel springen.</summary>
    class procedure GotoUses; static;
    /// <summary>Zur initialization springen.</summary>
    class procedure GotoInitialization; static;
    /// <summary>Zurück zum Ausgangspunkt des letzten Abschnittssprungs in der aktiven Datei.</summary>
    class procedure ReturnFromSection; static;
    /// <summary>„Methode suchen“ öffnen.</summary>
    class procedure FindMethod; static;
    /// <summary>Dialog „Leiste anpassen“ auf den gespeicherten Einstellungen; bei OK übernehmen.</summary>
    class procedure Customize; static;
    /// <summary>Befehle, die in die Leiste können: Atlas-Befehle der Palette und die Palette selbst.</summary>
    class function CommandInfos: TArray<TAtlasToolbarCommandInfo>; static;
  end;

implementation

uses
  Vcl.Forms,
  Winapi.Windows,
  System.Classes,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Commands.Palette,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Outline.Breadcrumbs,
  Atlas.IDE.Editor.Toolbar.Hosting.Bar,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Editor.Toolbar.Hosting.FindMethod,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings;

const
  cTickMs = 150;
  /// <summary>Befehlsliste und offene Dateien nur alle so viele Takte neu lesen (etwa 2 s).</summary>
  cSlowTicks = TAtlasToolbarLimits.cSlowTicks;

type
  TToolbarState = class(TAtlasEditorBarState)
  private
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    FPoints: IAtlasReturnPoints;
    FCommands: TArray<TAtlasCommand>;
    /// <summary>Tasten der Befehle, gelesen mit FCommands (Reset, SlowRefresh).</summary>
    FShortCuts: TFunc<string, string>;
    FSlow: Integer;
    /// <summary>Takte seit dem letzten Lauf ohne aktiven Editor.</summary>
    FIdle: Integer;
    // Abschnitte der zuletzt gelesenen Datei.
    FSectionsFile: string;
    FSectionsVersion: Cardinal;
    FSections: TAtlasUnitSections;
    // Zeilenzahl je Datei für das Verschieben der Rücksprungpunkte.
    FLineCounts: TDictionary<string, Integer>;
    FLastFile: string;
    FLastLine: Integer;
    procedure Tick(Sender: TObject);
    class function ToolbarOn: Boolean; static;
    class function CrumbsOf(AHost: TWinControl): TAtlasBreadcrumbBar; static;
    function CreateBar: TAtlasEditorToolbar;
    procedure Place(ABar: TAtlasEditorToolbar; AHost: TWinControl);
    procedure Track(const AView: IOTAEditView; const AFileName: string; ALine: Integer);
    procedure UpdateBar(ABar: TAtlasEditorToolbar; const AFileName: string;
      ALine, ACharacter: Integer);
    function ButtonsFor(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasToolbarButton>;
    function CaptionOf(const AId: string; out ACaption: string): Boolean;
    procedure MarkSection(var AButton: TAtlasToolbarButton; ATarget: TAtlasSectionTarget;
      ALine, ACharacter: Integer; ASection: TAtlasCodeSection);
    procedure Step(AOn: Boolean);
    procedure SlowRefresh;
    function CommandOf(const AId: string; out ACommand: TAtlasCommand): Boolean;
    procedure ForgetClosedFiles;
    procedure ReadCommands;
    procedure Later(const AAction: TProc);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Nach geänderten Einstellungen: Leisten neu anlegen (Position, Belegung), Befehle neu lesen.</summary>
    procedure Reset; override;
    procedure ApplyTheme; override;
    /// <summary>Abschnitte der Datei aus dem aktuellen Editortext.</summary>
    function SectionsOf(const AView: IOTAEditView; out AFileName: string): TAtlasUnitSections;
    property Points: IAtlasReturnPoints read FPoints;
  end;

function State: TToolbarState;
begin
  Result := TToolbarState(TAtlasIdeEditorToolbar.FState);
end;

function SectionCaption(ATarget: TAtlasSectionTarget): string;
begin
  case ATarget of
    TAtlasSectionTarget.InterfacePart:
      Result := TAtlasStrings.Text(TAtlasTextId.GotoInterfaceCommand);
    TAtlasSectionTarget.ImplementationPart:
      Result := TAtlasStrings.Text(TAtlasTextId.GotoImplementationCommand);
    TAtlasSectionTarget.UsesClause:
      Result := TAtlasStrings.Text(TAtlasTextId.GotoUsesCommand);
  else
    Result := TAtlasStrings.Text(TAtlasTextId.GotoInitializationCommand);
  end;
end;

/// <summary>Tooltip: Name und, falls belegt, die Taste aus dem mit der Befehlsliste gelesenen Nachschlagen (nie je
/// Knopf und Takt alle Belegungen auswerten: das läuft über die ganze ActionList der IDE).</summary>
function KeyHint(const AId, ACaption: string): string;
var
  mKey: string;
begin
  Result := ACaption;
  mKey := '';
  if (State <> nil) and Assigned(State.FShortCuts) then
  begin
    mKey := State.FShortCuts(AId);
  end;
  if mKey <> '' then
  begin
    Result := Result + ' (' + mKey + ')';
  end;
end;

/// <summary>Zustand aus den Hooks: Befundpunkt an „Probleme“, gesperrtes Zurück bzw. Vor.</summary>
procedure MarkHooks(var AButton: TAtlasToolbarButton; const AFileName: string);
var
  mHooks: TAtlasToolbarHooks;
  mFindings: Integer;
begin
  mHooks := TAtlasIdeEditorToolbar.FHooks;
  case TAtlasIdeEditorToolbar.FPlan.HookOf(AButton.Id) of
    TAtlasToolbarHook.Findings:
      if Assigned(mHooks.FindingsOf) and (AFileName <> '') then
      begin
        mFindings := mHooks.FindingsOf(AFileName);
        AButton.Dot := mFindings > 0;
        if mFindings > 0 then
        begin
          AButton.Hint := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarFindings), [AButton.Hint, mFindings]);
        end;
      end;
    TAtlasToolbarHook.Back:
      if Assigned(mHooks.CanGoBack) then
      begin
        AButton.Enabled := mHooks.CanGoBack();
      end;
    TAtlasToolbarHook.Forward:
      if Assigned(mHooks.CanGoForward) then
      begin
        AButton.Enabled := mHooks.CanGoForward();
      end;
  end;
end;

/// <summary>Befehl eines Klicks: die Palette selbst oder ein Palettenbefehl.</summary>
procedure RunToolbarCommand(const AId: string);
begin
  if SameText(AId, TAtlasToolbarItems.cCommandPalette) then
  begin
    if Assigned(TAtlasIdeEditorToolbar.FHooks.ShowPalette) then
    begin
      TAtlasIdeEditorToolbar.FHooks.ShowPalette();
    end;
  end
  else if Assigned(TAtlasIdeEditorToolbar.FHooks.Execute) then
  begin
    TAtlasIdeEditorToolbar.FHooks.Execute(AId);
  end;
end;

{ TToolbarState }

constructor TToolbarState.Create;
begin
  inherited Create;
  FHost := TAtlasEditorBarHost.Create('Editorleiste', TAtlasFeature.EditorToolbar,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end,
    procedure(ABar: TControl; AEditorParent: TWinControl)
    begin
      Place(TAtlasEditorToolbar(ABar), AEditorParent);
    end);
  // Nur im Code-Editor; im Formular-Designer steht die Designer-Leiste (#1442).
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  FPoints := TAtlasIdeEditorToolbar.FPoints;
  FLineCounts := TDictionary<string, Integer>.Create;
  FLastLine := -1;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  Reset;
end;

destructor TToolbarState.Destroy;
begin
  FTimer.Free;
  FHost.Free;
  FLineCounts.Free;
  FPoints := nil;
  inherited Destroy;
end;

procedure TToolbarState.Tick(Sender: TObject);
var
  mOn: Boolean;
begin
  mOn := ToolbarOn;
  // Sicherung ausgelöst: Leisten weg, bis die Funktion wieder eingeschaltet ist.
  if not FHost.Guard then
  begin
    Exit;
  end;
  // Ohne Leiste und ohne Rücksprungpunkte gibt es nichts zu tun; kein Editor aktiv oder die IDE im Hintergrund:
  // Nur jeder SlowTicks-te Takt räumt auf.
  case TAtlasIdeEditorToolbar.FPlan.Tick(mOn, FPoints.Count,
    Application.Active and (TAtlasEditorBuffer.ActiveView <> nil), FIdle) of
    TAtlasToolbarTick.Clear:
      begin
        if FHost.Count > 0 then
        begin
          FHost.Clear;
        end;
        Exit;
      end;
    TAtlasToolbarTick.Wait:
      Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.EditorToolbar,
    procedure
    begin
      Step(mOn);
    end);
end;

class function TToolbarState.ToolbarOn: Boolean;
begin
  Result := TAtlasEditorToolbarSettings.Current.EditorToolbar;
end;

class function TToolbarState.CrumbsOf(AHost: TWinControl): TAtlasBreadcrumbBar;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AHost.ControlCount - 1 do
  begin
    if AHost.Controls[mIndex] is TAtlasBreadcrumbBar then
    begin
      Exit(TAtlasBreadcrumbBar(AHost.Controls[mIndex]));
    end;
  end;
  Result := nil;
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable. Einordnen und Wächter: Host.</summary>
function TToolbarState.CreateBar: TAtlasEditorToolbar;
var
  mBar: TAtlasEditorToolbar;
  mHost: TAtlasEditorBarHost;
begin
  mBar := TAtlasEditorToolbar.Create(nil);
  mHost := FHost;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasEditorSettings.Current.BreadcrumbsIdeColors));
  mBar.Labels := TAtlasEditorToolbarSettings.Current.EditorToolbarLabels;
  mBar.MoreHint := TAtlasStrings.Text(TAtlasTextId.EditorToolbarMore);
  mBar.GearHint := TAtlasStrings.Text(TAtlasTextId.EditorToolbarCustomizeCommand);
  mBar.CustomizeCaption := TAtlasStrings.Text(TAtlasTextId.EditorToolbarCustomizeCommand);
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  mBar.OnCommand :=
    procedure(const AId: string)
    var
      Id: string;
    begin
      Id := AId;
      // Im Protokoll: Der Klick kam an (Handtest zu „Klick ohne Wirkung“).
      TAtlasGuard.Log('Editorleiste: Klick auf ' + Id);
      // Nach dem Klick: Die IDE holt den Fokus in den Editor; Popups und Dialoge erst danach.
      Later(
        procedure
        begin
          RunToolbarCommand(Id);
        end);
    end;
  mBar.OnReturn :=
    procedure
    begin
      TAtlasGuard.Log('Editorleiste: Klick auf Rücksprung');
      Later(
        procedure
        begin
          TAtlasIdeEditorToolbar.ReturnFromSection;
        end);
    end;
  mBar.OnCustomize :=
    procedure
    begin
      TAtlasGuard.Log('Editorleiste: Klick auf Leiste anpassen');
      Later(
        procedure
        begin
          TAtlasIdeEditorToolbar.Customize;
        end);
    end;
  Result := mBar;
end;

/// <summary>Leiste an ihre Stelle: rechts in der Brotkrumenzeile oder oben, unter bzw. über den Brotkrumen. Die
/// Brotkrumenleiste kann später kommen oder gehen; jeder Takt prüft die Reihenfolge.</summary>
procedure TToolbarState.Place(ABar: TAtlasEditorToolbar; AHost: TWinControl);
var
  mCrumbs: TAtlasBreadcrumbBar;
  mPlacement: TAtlasToolbarPlacement;
  mWidth_, mTop: Integer;
begin
  mCrumbs := CrumbsOf(AHost);
  mPlacement := TAtlasIdeEditorToolbar.FPlan.PlacementOf(TAtlasEditorToolbarSettings.Current.EditorToolbarPosition,
    mCrumbs <> nil);
  if mPlacement = TAtlasToolbarPlacement.InBreadcrumbs then
  begin
    if ABar.Parent <> mCrumbs then
    begin
      ABar.Parent := nil;
      ABar.InlineMode := True;
      ABar.Align := alRight;
      ABar.Parent := mCrumbs;
    end;
    // So breit wie nötig, höchstens die halbe Zeile; der Rest geht ins ».
    mWidth_ := TAtlasIdeEditorToolbar.FPlan.InlineWidth(ABar.PreferredWidth,
      MulDiv(TAtlasToolbarLimits.cInlineMinWidth, mCrumbs.CurrentPPI,
      TAtlasToolbarLimits.cDesignPpi), mCrumbs.ClientWidth);
    if ABar.Width <> mWidth_ then
    begin
      ABar.Width := mWidth_;
    end;
    Exit;
  end;
  if ABar.Parent <> AHost then
  begin
    ABar.Parent := nil;
    ABar.InlineMode := False;
    ABar.Align := alNone;
    ABar.Top := 0;
    if (mCrumbs <> nil) and (mPlacement <> TAtlasToolbarPlacement.Above) then
    begin
      ABar.Top := mCrumbs.Top + mCrumbs.Height;
    end;
    ABar.Align := alTop;
    ABar.Parent := AHost;
  end;
  if mCrumbs = nil then
  begin
    Exit;
  end;
  // alTop ordnet nach Top: kleiner steht weiter oben.
  if TAtlasIdeEditorToolbar.FPlan.ReorderTop(mPlacement, ABar.Top, mCrumbs.Top, mCrumbs.Height, mTop) then
  begin
    ABar.Top := mTop;
  end;
end;

/// <summary>Rücksprungpunkte mit eingefügten bzw. gelöschten Zeilen verschieben (wie der Navigationsverlauf) und
/// erledigen, wenn der Caret auf die Zeile zurückkommt.</summary>
procedure TToolbarState.Track(const AView: IOTAEditView; const AFileName: string; ALine: Integer);
var
  mKey: string;
  mCount, mKnown, mAnchor: Integer;
begin
  if FPoints.Count = 0 then
  begin
    FLineCounts.Clear;
    Exit;
  end;
  mKey := TPathKeys.KeyOf(AFileName);
  mCount := AView.Buffer.GetLinesInBuffer;
  if FLineCounts.TryGetValue(mKey, mKnown) and (mKnown <> mCount) then
  begin
    // Eingefügt bzw. gelöscht wurde an der Cursorstelle vor oder nach der Änderung.
    mAnchor := TAtlasIdeEditorToolbar.FPlan.ShiftAnchor(ALine, TPathKeys.Same(FLastFile, AFileName), FLastLine);
    FPoints.LinesChanged(AFileName, mAnchor, mCount - mKnown);
  end;
  FLineCounts.AddOrSetValue(mKey, mCount);
  FPoints.Caret(AFileName, ALine);
  FLastFile := AFileName;
  FLastLine := ALine;
end;

procedure TToolbarState.UpdateBar(ABar: TAtlasEditorToolbar; const AFileName: string;
  ALine, ACharacter: Integer);
var
  mPoint: TAtlasReturnPoint;
  mHint: string;
begin
  ABar.Labels := TAtlasEditorToolbarSettings.Current.EditorToolbarLabels;
  ABar.SetButtons(ButtonsFor(AFileName, ALine, ACharacter));
  if TAtlasEditorToolbarSettings.Current.EditorToolbarReturnButton and FPoints.Find(AFileName, mPoint) then
  begin
    if mPoint.Context <> '' then
    begin
      mHint := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarReturnLineIn), [mPoint.Line + 1, mPoint.Context]);
    end
    else
    begin
      mHint := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarReturnLine), [mPoint.Line + 1]);
    end;
    ABar.SetReturn(True, IntToStr(mPoint.Line + 1), mHint);
  end
  else
  begin
    ABar.SetReturn(False, '', '');
  end;
end;

function TToolbarState.ButtonsFor(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasToolbarButton>;
var
  mItems: TArray<string>;
  mId, mCaption: string;
  mButton: TAtlasToolbarButton;
  mTarget: TAtlasSectionTarget;
  mSection: TAtlasCodeSection;
  mPinned, mIndex: Integer;
begin
  Result := nil;
  mItems := TAtlasToolbarItems.Parse(TAtlasEditorToolbarSettings.Current.EditorToolbarItems);
  mPinned := TAtlasToolbarItems.PinnedCount(mItems);
  mSection := FSections.SectionAt(ALine, ACharacter);
  for mIndex := 0 to High(mItems) do
  begin
    mId := mItems[mIndex];
    if TAtlasToolbarItems.IsSeparator(mId) then
    begin
      Result := Result + [TAtlasToolbarButton.Separator];
    end
    else if CaptionOf(mId, mCaption) then
    begin
      mButton := TAtlasToolbarButton.Create(mId, mCaption, KeyHint(mId, mCaption), TAtlasToolbarIcons.IconOf(mId));
      mButton.Pinned := mIndex < mPinned;
      if TAtlasIdeEditorToolbar.FPlan.SectionTargetOf(mId, mTarget) then
      begin
        MarkSection(mButton, mTarget, ALine, ACharacter, mSection);
      end
      else
      begin
        MarkHooks(mButton, AFileName);
      end;
      Result := Result + [mButton];
    end;
  end;
end;

/// <summary>Text der Schaltfläche; False, wenn der Befehl fehlt.</summary>
function TToolbarState.CaptionOf(const AId: string; out ACaption: string): Boolean;
var
  mCommand: TAtlasCommand;
begin
  Result := True;
  // Die Palette selbst ist kein Palettenbefehl; abgeschaltete Funktionen fehlen in der Palette und in der Leiste.
  if SameText(AId, TAtlasToolbarItems.cCommandPalette) then
  begin
    ACaption := TAtlasStrings.Text(TAtlasTextId.CommandPaletteCommand);
  end
  else if CommandOf(AId, mCommand) then
  begin
    ACaption := TAtlasIdeEditorToolbar.FPlan.PlainCaption(mCommand.Caption);
  end
  else
  begin
    ACaption := '';
    Result := False;
  end;
end;

/// <summary>Abschnittsbefehl: gesperrt ohne Ziel (mit Grund im Tooltip), hervorgehoben im eigenen Abschnitt.</summary>
procedure TToolbarState.MarkSection(var AButton: TAtlasToolbarButton; ATarget: TAtlasSectionTarget;
  ALine, ACharacter: Integer; ASection: TAtlasCodeSection);
const
  cParts: array[Boolean] of string = ('interface', 'implementation');
var
  mMark: TAtlasSectionMark;
  mToImplementation: Boolean;
begin
  AButton.Enabled := (FSectionsFile <> '') and FSections.Target(ATarget, ALine, ACharacter, mMark);
  AButton.Pressed := AButton.Enabled and TAtlasIdeEditorToolbar.FPlan.SectionPressed(ATarget, ASection);
  if AButton.Enabled then
  begin
    // In einer uses-Klausel nennt der Tooltip das Ziel des Wechsels (#1760).
    if (ATarget = TAtlasSectionTarget.UsesClause) and FSections.UsesToggle(ALine, ACharacter, mToImplementation) then
    begin
      AButton.Hint := KeyHint(AButton.Id, Format(TAtlasStrings.Text(TAtlasTextId.GotoUsesToward),
        [cParts[mToImplementation]]));
    end;
    Exit;
  end;
  if TAtlasIdeEditorToolbar.FPlan.SectionHint(ATarget) = TAtlasToolbarSectionHint.NoParts then
  begin
    AButton.Hint := TAtlasStrings.Text(TAtlasTextId.EditorToolbarNoParts);
  end
  else
  begin
    AButton.Hint := Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarNoSection), [AButton.Caption]);
  end;
end;

/// <summary>Ein Takt unter dem Wächter: Leisten zeigen bzw. entfernen, Rücksprungpunkte nachführen, Leiste
/// füllen.</summary>
procedure TToolbarState.Step(AOn: Boolean);
var
  mView: IOTAEditView;
  mFileName: string;
  mLine, mCharacter: Integer;
  mBar: TAtlasEditorToolbar;
begin
  SlowRefresh;
  // Ensure gibt auch die von der IDE gesperrten Leisten frei, sobald ein Editor aktiv ist.
  if AOn then
  begin
    FHost.Ensure;
  end
  else if FHost.Count > 0 then
  begin
    FHost.Clear;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or not TAtlasIdeFindMethod.CaretOf(mView, mLine, mCharacter) then
  begin
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  Track(mView, mFileName, mLine);
  mBar := nil;
  if AOn then
  begin
    mBar := TAtlasEditorToolbar(FHost.ActiveBar);
  end;
  if mBar = nil then
  begin
    Exit;
  end;
  SectionsOf(mView, mFileName);
  if mFileName = '' then
  begin
    mFileName := mView.Buffer.FileName;
  end;
  UpdateBar(mBar, mFileName, mLine, mCharacter);
end;

/// <summary>Befehlsliste und offene Dateien nur alle SlowTicks Takte neu lesen.</summary>
procedure TToolbarState.SlowRefresh;
begin
  Inc(FSlow);
  if FSlow < cSlowTicks then
  begin
    Exit;
  end;
  FSlow := 0;
  ReadCommands;
  ForgetClosedFiles;
end;

function TToolbarState.CommandOf(const AId: string; out ACommand: TAtlasCommand): Boolean;
var
  mCommand: TAtlasCommand;
begin
  for mCommand in FCommands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      ACommand := mCommand;
      Exit(True);
    end;
  end;
  ACommand := Default(TAtlasCommand);
  Result := False;
end;

procedure TToolbarState.ForgetClosedFiles;
var
  mServices: IOTAModuleServices;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  if (FPoints.Count = 0) or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mFiles := nil;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mFiles := mFiles + [mServices.Modules[mIndex].FileName];
  end;
  FPoints.KeepOnly(mFiles);
end;

/// <summary>Befehlsliste und Tasten neu lesen: nach geänderten Einstellungen und im langsamen Takt.</summary>
procedure TToolbarState.ReadCommands;
begin
  FCommands := nil;
  if Assigned(TAtlasIdeEditorToolbar.FHooks.Commands) then
  begin
    FCommands := TAtlasIdeEditorToolbar.FHooks.Commands();
  end;
  FShortCuts := nil;
  if Assigned(TAtlasIdeEditorToolbar.FHooks.ShortCuts) then
  begin
    FShortCuts := TAtlasIdeEditorToolbar.FHooks.ShortCuts();
  end;
end;

/// <summary>Erst nach dem Klick ausführen (siehe CreateBar); nur, wenn der Zustand dann noch lebt.</summary>
procedure TToolbarState.Later(const AAction: TProc);
var
  mOwner: TToolbarState;
  mAction: TProc;
begin
  mOwner := Self;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.EditorToolbar,
    procedure
    begin
      if TAtlasIdeEditorToolbar.FState <> mOwner then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.EditorToolbar, mAction);
    end);
end;

procedure TToolbarState.Reset;
begin
  FSlow := 0;
  FSectionsFile := '';
  // Die Position stellt Place beim nächsten Takt um, die Knöpfe UpdateBar; hier nur, was alle Leisten betrifft.
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasEditorToolbar(ABar).Labels := TAtlasEditorToolbarSettings.Current.EditorToolbarLabels;
    end);
  ApplyTheme;
  ReadCommands;
end;

procedure TToolbarState.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasEditorToolbar(ABar).SetColors(TAtlasIdeStyle.BarColors(TAtlasEditorSettings.Current.BreadcrumbsIdeColors));
    end);
end;

function TToolbarState.SectionsOf(const AView: IOTAEditView; out AFileName: string): TAtlasUnitSections;
var
  mSnapshot: TAtlasEditorSnapshot;
begin
  mSnapshot := TAtlasEditorSnapshots.Get(AView);
  AFileName := mSnapshot.FileName;
  if (mSnapshot.Version <> FSectionsVersion) or not TPathKeys.Same(mSnapshot.FileName, FSectionsFile) then
  begin
    FSections := TAtlasSectionScanner.Scan(mSnapshot.Text);
    FSectionsVersion := mSnapshot.Version;
    FSectionsFile := mSnapshot.FileName;
  end;
  Result := FSections;
end;

{ TAtlasIdeEditorToolbar }

class procedure TAtlasIdeEditorToolbar.Say(const AText: string);
begin
  if Assigned(FHooks.Message) then
  begin
    FHooks.Message(AText);
  end;
end;

class procedure TAtlasIdeEditorToolbar.Install(const AHooks: TAtlasToolbarHooks; const APlan: IAtlasToolbarPlan;
  const APoints: IAtlasReturnPoints);
begin
  FreeAndNil(FState);
  FHooks := AHooks;
  FPlan := APlan;
  FPoints := APoints;
  // Immer: Die Abschnittsbefehle samt Rücksprung arbeiten auch ohne Leiste.
  FState := TToolbarState.Create;
end;

class procedure TAtlasIdeEditorToolbar.Uninstall;
begin
  FreeAndNil(FState);
  FHooks := Default(TAtlasToolbarHooks);
  FPlan := nil;
  FPoints := nil;
end;

class procedure TAtlasIdeEditorToolbar.ApplySettings;
begin
  TAtlasEditorBarState.ResetOf(FState);
end;

class procedure TAtlasIdeEditorToolbar.ThemeChanged;
begin
  TAtlasEditorBarState.ThemeOf(FState);
end;

class function TAtlasIdeEditorToolbar.Enabled: Boolean;
begin
  Result := TAtlasEditorToolbarSettings.Current.EditorToolbar;
end;

class procedure TAtlasIdeEditorToolbar.GoToSection(ATarget: TAtlasSectionTarget);
var
  mView: IOTAEditView;
  mFileName: string;
  mSections: TAtlasUnitSections;
  mMark: TAtlasSectionMark;
  mLine, mCharacter: Integer;
  mContext: string;
  mOutline: TAtlasOutlineSnapshot;
begin
  if FState = nil then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or not TAtlasIdeFindMethod.CaretOf(mView, mLine, mCharacter) then
  begin
    Exit;
  end;
  mSections := State.SectionsOf(mView, mFileName);
  if mFileName = '' then
  begin
    mFileName := mView.Buffer.FileName;
  end;
  if not mSections.Target(ATarget, mLine, mCharacter, mMark) then
  begin
    Say(Format(TAtlasStrings.Text(TAtlasTextId.EditorToolbarNoSection), [SectionCaption(ATarget)]));
    Exit;
  end;
  // Methode der Ausgangszeile für den Tooltip „Zurück zu Zeile 214 · TfrmKunde.btnSpeichernClick“.
  mContext := '';
  mOutline := TAtlasIdeOutlineCache.Refresh(mView);
  if (mOutline.Status = TAtlasOutlineStatus.Ready) and TPathKeys.Same(mOutline.FileName, mFileName) then
  begin
    mContext := FPoints.ContextAt(mOutline.Nodes, mLine);
  end;
  TAtlasGuard.Log(Format('Editorleiste: Abschnittssprung %d', [Ord(ATarget)]));
  TAtlasIdeNavigation.GoToLocation(mFileName, mMark.Line, mMark.Character);
  // Ziel ins obere Drittel: Darunter steht, was zum Abschnitt gehört.
  mView := TAtlasEditorBuffer.ActiveView;
  if mView <> nil then
  begin
    mView.SetTopLeft(TAtlasIdeEditorToolbar.FPlan.TopRow(mMark.Line, mView.ViewSize.cy), mView.LeftColumn);
    mView.Paint;
  end;
  State.Points.Jumped(mFileName, mLine, mMark.Line, mContext);
end;

class procedure TAtlasIdeEditorToolbar.GotoInterface;
begin
  GoToSection(TAtlasSectionTarget.InterfacePart);
end;

class procedure TAtlasIdeEditorToolbar.GotoImplementation;
begin
  GoToSection(TAtlasSectionTarget.ImplementationPart);
end;

class procedure TAtlasIdeEditorToolbar.GotoUses;
begin
  GoToSection(TAtlasSectionTarget.UsesClause);
end;

class procedure TAtlasIdeEditorToolbar.GotoInitialization;
begin
  GoToSection(TAtlasSectionTarget.Initialization_);
end;

class procedure TAtlasIdeEditorToolbar.ReturnFromSection;
var
  mView: IOTAEditView;
  mFileName, mText: string;
  mPoint: TAtlasReturnPoint;
  mCharacter: Integer;
begin
  if FState = nil then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  if not State.Points.Find(mFileName, mPoint) then
  begin
    Say(TAtlasStrings.Text(TAtlasTextId.EditorToolbarNoReturn));
    Exit;
  end;
  // Auf das erste Zeichen der Zeile; die Spalte merkt sich der Sprung nicht.
  mText := TAtlasEditorBuffer.LineText(mView, mPoint.Line + 1);
  mCharacter := TAtlasIdeEditorToolbar.FPlan.ReturnColumn(mText);
  TAtlasIdeNavigation.GoToLocation(mFileName, mPoint.Line, mCharacter);
  State.Points.Caret(mFileName, mPoint.Line);
end;

class procedure TAtlasIdeEditorToolbar.FindMethod;
begin
  TAtlasIdeFindMethod.Show(
    procedure(AText: string)
    begin
      Say(AText);
    end);
end;

class procedure TAtlasIdeEditorToolbar.Customize;
var
  mConfig: TAtlasToolbarConfig;
  mNext: TAtlasEditorToolbarValues;
begin
  mNext := TAtlasEditorToolbarSettings.Stored;
  mConfig.Items := TAtlasToolbarItems.Parse(mNext.EditorToolbarItems);
  mConfig.Labels := mNext.EditorToolbarLabels;
  mConfig.Position := mNext.EditorToolbarPosition;
  if not TAtlasToolbarCustomizeDialog.Execute(CommandInfos, mConfig) then
  begin
    Exit;
  end;
  mNext.EditorToolbarItems := TAtlasToolbarItems.Format(mConfig.Items);
  mNext.EditorToolbarLabels := mConfig.Labels;
  mNext.EditorToolbarPosition := mConfig.Position;
  TAtlasEditorToolbarSettings.Update(mNext);
end;

class function TAtlasIdeEditorToolbar.CommandInfos: TArray<TAtlasToolbarCommandInfo>;
var
  mCommand: TAtlasCommand;
begin
  Result := nil;
  if Assigned(FHooks.Commands) then
  begin
    for mCommand in FHooks.Commands() do
    begin
      Result := Result + [TAtlasToolbarCommandInfo.Create(mCommand.Id,
        TAtlasIdeEditorToolbar.FPlan.PlainCaption(mCommand.Caption))];
    end;
  end;
  Result := Result + [TAtlasToolbarCommandInfo.Create(TAtlasToolbarItems.cCommandPalette,
    TAtlasStrings.Text(TAtlasTextId.CommandPaletteCommand))];
end;

end.
