/// <summary>Befundzahlen der Unit oben im Editor: Leiste zur Datei des obersten Editors.</summary>
/// <remarks>
/// Befundzahlen der Unit oben im Editor (#2571): Die Leiste (TAtlasIdeSummaryBar) zeigt zur Datei des obersten
/// Editors „2 Fehler · 7 Warnungen · 12 Hinweise – 9 automatisch behebbar · 31 in der Baseline“. Was wann erscheint,
/// entscheidet TAtlasUnitSummaryPlan (Atlas.Plugin.Problems.UnitSummary, ohne IDE testbar); hier laufen der Takt
/// (Follow, vom Takt des Controllers gerufen), die geschlossenen Units und die Klicks: Die Zahl einer Art springt zum
/// ersten Befund dieser Art und öffnet das Fenster „Atlas-Prüfung“ mit dem Bereich „Aktuelle Datei“ und dieser Art,
/// „Alle behebbaren beheben“ die Vorschau der Sammelkorrektur dieser Datei, ✕ blendet die Leiste dieser Unit bis zum
/// Ende der Sitzung aus (Release leert das).
/// Beides führen die Aktionen aus, die der Dienst der Probleme setzt (Actions): Der Controller kennt das Fenster und
/// das Modul Prüfregeln nicht. Mit problems.unitSummary aus erscheint nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Platform.Problems.UnitSummary;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.UnitSummary;

type
  /// <summary>Befundzahlen einer Datei; False, solange der Server sie nicht vollständig geprüft hat (oder die
  /// Befunde verborgen sind). Der Controller reicht seinen Ablauf so weiter.</summary>
  TAtlasUnitSummaryProvider = reference to function(const AFileName: string; out AView: TAtlasUnitSummaryView): Boolean;

  /// <summary>Was ein Klick auf die Leiste tut; setzt der Dienst der Probleme.</summary>
  TAtlasUnitSummaryActions = record
    /// <summary>Zum ersten Befund dieser Art springen; Fenster „Atlas-Prüfung“ mit Bereich „Aktuelle Datei“, nur
    /// Befunde dieser Art.</summary>
    ShowKind: TProc<TAtlasFindingKind>;
    /// <summary>Alle sicher behebbaren Befunde der Datei beheben (Vorschau, ein Rückgängig-Schritt).</summary>
    FixUnit: TProc<string>;
    /// <summary>Wird die Sammelkorrektur angeboten (Modul Prüfregeln läuft, fix.bulk an)? nil = nein.</summary>
    CanFix: TFunc<Boolean>;
  end;

  TAtlasIdeUnitSummary = class
  public
    /// <summary>Zeigt bzw. aktualisiert die Leiste zur Datei des obersten Editors; der Takt des Controllers ruft es.
    /// </summary>
    class procedure Follow(const AProvider: TAtlasUnitSummaryProvider); static;
    /// <summary>Zeigt der Editor gerade die Leiste?</summary>
    class function Showing: Boolean; static;
    /// <summary>Leiste abbauen und die geschlossenen Units vergessen (Entladen).</summary>
    class procedure Release; static;
    /// <summary>Aktionen der Klicks; setzt der Dienst der Probleme beim Start, leert sie beim Entladen.</summary>
    class procedure SetActions(const AActions: TAtlasUnitSummaryActions); static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Problems.Plan,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Base.Platform.Problems.SummaryBar,
  Atlas.IDE.Base.Platform.Problems.SummaryBarHost;

var
  GBar: TAtlasIdeSummaryBar;
  GDismissed: TAtlasUnitSummaryDismissed;
  GActions: TAtlasUnitSummaryActions;
  /// <summary>Datei und Stand, die die Leiste gerade zeigt (leer ohne Leiste).</summary>
  GShownFile: string;
  GShownView: TAtlasUnitSummaryView;

procedure PartPressed(APart: TAtlasSummaryPart); forward;

function Bar: TAtlasIdeSummaryBar;
begin
  if GBar = nil then
  begin
    GBar := TAtlasIdeSummaryBar.Create;
  end;
  Result := GBar;
end;

function Dismissed: TAtlasUnitSummaryDismissed;
begin
  if GDismissed = nil then
  begin
    GDismissed := TAtlasUnitSummaryDismissed.Create;
  end;
  Result := GDismissed;
end;

/// <summary>Leiste entfernen.</summary>
procedure HideBar;
begin
  GShownFile := '';
  GShownView := Default(TAtlasUnitSummaryView);
  if GBar <> nil then
  begin
    GBar.Hide;
  end;
end;

/// <summary>Leiste zeigen; nur wenn sich Datei oder Zahlen ändern, sonst bliebe sie bei jedem Takt in Bewegung.
/// </summary>
procedure ShowBar(const AFileName: string; const AView: TAtlasUnitSummaryView);
begin
  if GBar <> nil then
  begin
    if GBar.Showing and TPathKeys.Same(GShownFile, AFileName) and GShownView.SameAs(AView) then
    begin
      Exit;
    end;
  end;
  GShownFile := AFileName;
  GShownView := AView;
  Bar.Show(AView, PartPressed);
end;

procedure PartPressed(APart: TAtlasSummaryPart);
var
  mFileName: string;
begin
  mFileName := GShownFile;
  case APart of
    TAtlasSummaryPart.Close:
      begin
        Dismissed.Dismiss(mFileName);
        HideBar;
      end;
    TAtlasSummaryPart.FixAll:
      if Assigned(GActions.FixUnit) and (mFileName <> '') then
      begin
        GActions.FixUnit(mFileName);
      end;
  else
    if Assigned(GActions.ShowKind) then
    begin
      GActions.ShowKind(TAtlasSummaryBar.KindOf(APart));
    end;
  end;
end;

{ TAtlasIdeUnitSummary }

class function TAtlasIdeUnitSummary.Showing: Boolean;
begin
  Result := (GBar <> nil) and GBar.Showing;
end;

class procedure TAtlasIdeUnitSummary.Follow(const AProvider: TAtlasUnitSummaryProvider);
var
  mSettings: PAtlasPluginSettings;
  mEnabled, mChecked: Boolean;
  mFileName: string;
  mView: TAtlasUnitSummaryView;
begin
  mSettings := TAtlasSettings.CurrentRef;
  mEnabled := mSettings.ProblemsUnitSummary and TAtlasProblemsPlan.Shown(mSettings^);
  // Ausgeschaltet und ohne Leiste gibt es nichts zu tun, auch keinen Zugriff auf den Editor.
  if not mEnabled and not Showing then
  begin
    Exit;
  end;
  mFileName := '';
  mChecked := False;
  mView := Default(TAtlasUnitSummaryView);
  if mEnabled then
  begin
    mFileName := TAtlasEditorBuffer.TopFileName;
    mChecked := (mFileName <> '') and Assigned(AProvider) and AProvider(mFileName, mView);
    mView.FixOffered := Assigned(GActions.CanFix) and GActions.CanFix();
  end;
  if TAtlasUnitSummaryPlan.Shown(mEnabled, mSettings.ProblemsUnitSummaryMin, mChecked, Dismissed.Contains(mFileName),
    mView) then
  begin
    ShowBar(mFileName, mView);
  end
  else if Showing then
  begin
    HideBar;
  end;
end;

class procedure TAtlasIdeUnitSummary.SetActions(const AActions: TAtlasUnitSummaryActions);
begin
  GActions := AActions;
end;

class procedure TAtlasIdeUnitSummary.Release;
begin
  GActions := Default(TAtlasUnitSummaryActions);
  GShownFile := '';
  GShownView := Default(TAtlasUnitSummaryView);
  FreeAndNil(GBar);
  FreeAndNil(GDismissed);
end;

end.
