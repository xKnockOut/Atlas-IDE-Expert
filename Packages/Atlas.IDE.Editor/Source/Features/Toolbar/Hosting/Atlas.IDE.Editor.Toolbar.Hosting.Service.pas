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
///   mit Vorwärts-Verlauf und den Rücksprung-Knopf „↩ 214“. Welche Knöpfe da
///   sind und wie sie stehen, entscheidet IAtlasToolbarButtons.
/// - Abschnittssprünge und Rücksprung: TAtlasIdeSectionJumps, auch ohne Leiste.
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
/// - Das Objekt gehört der Composition des Features; es läuft auch bei ausgeschalteter Leiste, weil die
///   Abschnittssprünge ohne sie arbeiten.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Toolbar.Hosting.Service;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Editor.Toolbar.Contract,
  Atlas.IDE.Editor.Toolbar.Hosting.Bar,
  Atlas.IDE.Editor.Toolbar.Hosting.SectionJumps;

type
  /// <summary>Die Editorleisten aller Editorfenster samt Abschnittssprüngen; beim Freigeben verschwinden die
  /// Leisten.</summary>
  TAtlasIdeEditorToolbar = class(TAtlasEditorBarState)
  private
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    FHooks: TAtlasToolbarHooks;
    FParts: TAtlasToolbarParts;
    /// <summary>Abschnittssprünge und Rücksprung.</summary>
    FJumps: TAtlasIdeSectionJumps;
    /// <summary>Gilt, solange das Objekt lebt; der noch eingereihte Teil eines Klicks prüft es.</summary>
    FAlive: IAtlasRequestAlive;
    FSlow: Integer;
    /// <summary>Takte seit dem letzten Lauf ohne aktiven Editor.</summary>
    FIdle: Integer;
    /// <summary>Takt des Zeitgebers: räumt ausgeschaltete Leisten weg, sonst führt er Step in der Sicherung
    /// aus.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Neue Leiste mit Farben, Texten und Rückrufen; sie gehört dem Aufrufer.</summary>
    function CreateBar: TAtlasEditorToolbar;
    /// <summary>Leiste ABar in das Editorfenster AHost hängen: in die Breadcrumb-Leiste, darüber oder
    /// darunter.</summary>
    procedure Place(ABar: TAtlasEditorToolbar; AHost: TWinControl);
    /// <summary>Knöpfe und Rücksprung von ABar zur Stelle ALine, ACharacter (0-basiert) in AFileName setzen.</summary>
    procedure UpdateBar(ABar: TAtlasEditorToolbar; const AFileName: string;
      ALine, ACharacter: Integer);
    /// <summary>Ein Takt: Leisten anlegen oder mit AOn False entfernen, Rücksprungpunkte nachführen, Leiste vorn
    /// füllen.</summary>
    procedure Step(AOn: Boolean);
    /// <summary>Nur jeden cSlowTicks-ten Takt: Befehle neu lesen und geschlossene Dateien vergessen.</summary>
    procedure SlowRefresh;
    /// <summary>Befehl eines Klicks: die Palette selbst oder ein Palettenbefehl.</summary>
    procedure RunCommand(const AId: string);
    /// <summary>AAction nach dem laufenden Ereignis in der Sicherung ausführen; verfällt, wenn die Leisten bis dahin
    /// frei sind.</summary>
    procedure Later(const AAction: TProc);
    /// <summary>Zeile AText in die Meldungsansicht, wenn der Dienst gesetzt ist.</summary>
    procedure Say(const AText: string);
  public
    /// <summary>AHooks: Dienste des Moduls; AParts: Rechnung, Knöpfe, Abschnitte und Rücksprungpunkte.</summary>
    constructor Create(const AHooks: TAtlasToolbarHooks; const AParts: TAtlasToolbarParts);
    destructor Destroy; override;
    /// <summary>Nach geänderten Einstellungen: Leisten neu anlegen (Position, Belegung), Befehle neu lesen.</summary>
    procedure Reset; override;
    /// <summary>Thema der IDE geändert: Leisten neu einfärben.</summary>
    procedure ApplyTheme; override;
    /// <summary>Zum Abschnitt ATarget der aktiven Datei springen und den Ausgangspunkt merken; ohne Abschnitt eine
    /// Meldung.</summary>
    procedure GoToSection(ATarget: TAtlasSectionTarget);
    /// <summary>Zurück zum Ausgangspunkt des letzten Abschnittssprungs in der aktiven Datei.</summary>
    procedure ReturnFromSection;
    /// <summary>„Methode suchen“ öffnen.</summary>
    procedure FindMethod;
    /// <summary>Dialog „Leiste anpassen“ auf den gespeicherten Einstellungen; bei OK übernehmen.</summary>
    procedure Customize;
    /// <summary>Befehle, die in die Leiste können (IAtlasToolbarButtons.CommandInfos).</summary>
    function CommandInfos: TArray<TAtlasToolbarCommandInfo>;
  end;

implementation

uses
  Vcl.Forms,
  Winapi.Windows,
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.Plugin.Toolbar.Icons,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Outline.Breadcrumbs,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Toolbar.Hosting.Customizer,
  Atlas.IDE.Editor.Toolbar.Hosting.FindMethod,
  Atlas.IDE.Editor.Toolbar.Hosting.Settings;

const
  cTickMs = 150;
  /// <summary>Befehlsliste und offene Dateien nur alle so viele Takte neu lesen (etwa 2 s).</summary>
  cSlowTicks = TAtlasToolbarLimits.cSlowTicks;

/// <summary>Knopf der Leiste zu AEntry mit dem Symbol des Befehls.</summary>
function ButtonOf(const AEntry: TAtlasToolbarEntry): TAtlasToolbarButton;
begin
  if TAtlasToolbarItems.IsSeparator(AEntry.Id) then
  begin
    Exit(TAtlasToolbarButton.Separator);
  end;
  Result := TAtlasToolbarButton.Create(AEntry.Id, AEntry.Caption, AEntry.Hint, TAtlasToolbarIcons.IconOf(AEntry.Id));
  Result.Enabled := AEntry.Enabled;
  Result.Pressed := AEntry.Pressed;
  Result.Dot := AEntry.Dot;
  Result.Pinned := AEntry.Pinned;
end;

/// <summary>editor.toolbar an?</summary>
function ToolbarOn: Boolean;
begin
  Result := TAtlasEditorToolbarSettings.Current.EditorToolbar;
end;

/// <summary>Brotkrumenleiste im Eltern-Steuerelement AHost des Editors; nil ohne.</summary>
function CrumbsOf(AHost: TWinControl): TAtlasBreadcrumbBar;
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

{ TAtlasIdeEditorToolbar }

constructor TAtlasIdeEditorToolbar.Create(const AHooks: TAtlasToolbarHooks; const AParts: TAtlasToolbarParts);
begin
  inherited Create;
  FHooks := AHooks;
  FParts := AParts;
  FAlive := TAtlasRequestAlive.Create;
  FJumps := TAtlasIdeSectionJumps.Create(AParts, AHooks.Message);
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
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  Reset;
end;

destructor TAtlasIdeEditorToolbar.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  FreeAndNil(FTimer);
  FreeAndNil(FHost);
  FreeAndNil(FJumps);
  inherited Destroy;
end;

procedure TAtlasIdeEditorToolbar.Tick(Sender: TObject);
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
  case FParts.Plan.Tick(mOn, FParts.Points.Count,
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

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable. Einordnen und Wächter: Host.</summary>
function TAtlasIdeEditorToolbar.CreateBar: TAtlasEditorToolbar;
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
          RunCommand(Id);
        end);
    end;
  mBar.OnReturn :=
    procedure
    begin
      TAtlasGuard.Log('Editorleiste: Klick auf Rücksprung');
      Later(
        procedure
        begin
          ReturnFromSection;
        end);
    end;
  mBar.OnCustomize :=
    procedure
    begin
      TAtlasGuard.Log('Editorleiste: Klick auf Leiste anpassen');
      Later(
        procedure
        begin
          Customize;
        end);
    end;
  Result := mBar;
end;

/// <summary>Leiste an ihre Stelle: rechts in der Brotkrumenzeile oder oben, unter bzw. über den Brotkrumen. Die
/// Brotkrumenleiste kann später kommen oder gehen; jeder Takt prüft die Reihenfolge.</summary>
procedure TAtlasIdeEditorToolbar.Place(ABar: TAtlasEditorToolbar; AHost: TWinControl);
var
  mCrumbs: TAtlasBreadcrumbBar;
  mPlacement: TAtlasToolbarPlacement;
  mWidth_, mTop: Integer;
begin
  mCrumbs := CrumbsOf(AHost);
  mPlacement := FParts.Plan.PlacementOf(TAtlasEditorToolbarSettings.Current.EditorToolbarPosition,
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
    mWidth_ := FParts.Plan.InlineWidth(ABar.PreferredWidth,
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
  if FParts.Plan.ReorderTop(mPlacement, ABar.Top, mCrumbs.Top, mCrumbs.Height, mTop) then
  begin
    ABar.Top := mTop;
  end;
end;

procedure TAtlasIdeEditorToolbar.UpdateBar(ABar: TAtlasEditorToolbar; const AFileName: string;
  ALine, ACharacter: Integer);
var
  mEntry: TAtlasToolbarEntry;
  mButtons: TArray<TAtlasToolbarButton>;
  mPoint: TAtlasReturnPoint;
begin
  ABar.Labels := TAtlasEditorToolbarSettings.Current.EditorToolbarLabels;
  mButtons := nil;
  for mEntry in FParts.Buttons.Entries(TAtlasEditorToolbarSettings.Current.EditorToolbarItems, AFileName, ALine,
    ACharacter) do
  begin
    mButtons := mButtons + [ButtonOf(mEntry)];
  end;
  ABar.SetButtons(mButtons);
  if TAtlasEditorToolbarSettings.Current.EditorToolbarReturnButton and FParts.Points.Find(AFileName, mPoint) then
  begin
    ABar.SetReturn(True, IntToStr(mPoint.Line + 1), FParts.Buttons.ReturnHint(mPoint));
  end
  else
  begin
    ABar.SetReturn(False, '', '');
  end;
end;

/// <summary>Ein Takt unter dem Wächter: Leisten zeigen bzw. entfernen, Rücksprungpunkte nachführen, Leiste
/// füllen.</summary>
procedure TAtlasIdeEditorToolbar.Step(AOn: Boolean);
var
  mView: IOTAEditView;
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
  FJumps.Track(mView, mView.Buffer.FileName, mLine);
  mBar := nil;
  if AOn then
  begin
    mBar := TAtlasEditorToolbar(FHost.ActiveBar);
  end;
  if mBar = nil then
  begin
    Exit;
  end;
  UpdateBar(mBar, FJumps.ReadSections(mView), mLine, mCharacter);
end;

/// <summary>Befehlsliste und offene Dateien nur alle SlowTicks Takte neu lesen.</summary>
procedure TAtlasIdeEditorToolbar.SlowRefresh;
begin
  Inc(FSlow);
  if FSlow < cSlowTicks then
  begin
    Exit;
  end;
  FSlow := 0;
  FParts.Buttons.ReadCommands;
  FJumps.ForgetClosedFiles;
end;

procedure TAtlasIdeEditorToolbar.Say(const AText: string);
begin
  if Assigned(FHooks.Message) then
  begin
    FHooks.Message(AText);
  end;
end;

procedure TAtlasIdeEditorToolbar.RunCommand(const AId: string);
begin
  if SameText(AId, TAtlasToolbarItems.cCommandPalette) then
  begin
    if Assigned(FHooks.ShowPalette) then
    begin
      FHooks.ShowPalette();
    end;
  end
  else if Assigned(FHooks.Execute) then
  begin
    FHooks.Execute(AId);
  end;
end;

/// <summary>Erst nach dem Klick ausführen (siehe CreateBar); nur, wenn die Leiste dann noch lebt.</summary>
procedure TAtlasIdeEditorToolbar.Later(const AAction: TProc);
var
  mAlive: IAtlasRequestAlive;
  mAction: TProc;
begin
  mAlive := FAlive;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.EditorToolbar,
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      TAtlasGuard.Run(TAtlasFeature.EditorToolbar, mAction);
    end);
end;

procedure TAtlasIdeEditorToolbar.Reset;
begin
  FSlow := 0;
  FParts.Sections.Forget;
  // Die Position stellt Place beim nächsten Takt um, die Knöpfe UpdateBar; hier nur, was alle Leisten betrifft.
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasEditorToolbar(ABar).Labels := TAtlasEditorToolbarSettings.Current.EditorToolbarLabels;
    end);
  ApplyTheme;
  FParts.Buttons.ReadCommands;
end;

procedure TAtlasIdeEditorToolbar.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasEditorToolbar(ABar).SetColors(TAtlasIdeStyle.BarColors(TAtlasEditorSettings.Current.BreadcrumbsIdeColors));
    end);
end;

procedure TAtlasIdeEditorToolbar.GoToSection(ATarget: TAtlasSectionTarget);
begin
  FJumps.GoToSection(ATarget);
end;

procedure TAtlasIdeEditorToolbar.ReturnFromSection;
begin
  FJumps.ReturnFromSection;
end;

procedure TAtlasIdeEditorToolbar.FindMethod;
begin
  // Show meldet nur während des Aufrufs; das Fenster selbst hält die Leiste nicht.
  TAtlasIdeFindMethod.Show(
    procedure(AText: string)
    begin
      Say(AText);
    end);
end;

procedure TAtlasIdeEditorToolbar.Customize;
var
  mLayout: TAtlasToolbarArrangement;
  mNext: TAtlasEditorToolbarValues;
begin
  mNext := TAtlasEditorToolbarSettings.Stored;
  mLayout.Items := mNext.EditorToolbarItems;
  mLayout.Labels := mNext.EditorToolbarLabels;
  mLayout.Position := mNext.EditorToolbarPosition;
  // Nach dem Dialog kein Zugriff auf das Objekt: Das Modul kann sich währenddessen abmelden.
  if not TAtlasToolbarCustomizer.Customize(CommandInfos, mLayout) then
  begin
    Exit;
  end;
  mNext.EditorToolbarItems := mLayout.Items;
  mNext.EditorToolbarLabels := mLayout.Labels;
  mNext.EditorToolbarPosition := mLayout.Position;
  TAtlasEditorToolbarSettings.Update(mNext);
end;

function TAtlasIdeEditorToolbar.CommandInfos: TArray<TAtlasToolbarCommandInfo>;
begin
  Result := FParts.Buttons.CommandInfos;
end;

end.
