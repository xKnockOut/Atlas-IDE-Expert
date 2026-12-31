/// <summary>Inhalt des Seitenfensters „Atlas-Architektur“, reine VCL: Leiste, Regler „Feinheit“, Filter und sechs
/// Reiter.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Atlas-Architektur“ (#1118), reine VCL: oben
/// „Neu berechnen“, „Bericht speichern …“, „Stand speichern …“ und
/// „Vergleichen mit …“ (#1121, Datei .json), Umfang (Projektgruppe, Projekt),
/// „Bibliotheks-Units“, der Regler „Feinheit“ (#1366, TAtlasResolutionSlider,
/// daneben „γ = 1,0 · 6 Teilsysteme“; OnResolutionChanged beim Loslassen,
/// ShowResolution blendet ihn aus) und ein Filter nach Unit-Namen; darunter
/// sechs Reiter:
/// - Übersicht: „Einpassen“, „Namen“, „implementation-uses“, „Zyklen
///   markieren“, „Änderungen zum Stand“ (nur mit Vergleich) und „Teilsysteme ▾“
///   (ein- und ausblenden), die Karte (TAtlasArchitectureMap), darunter Angaben
///   zur gewählten Unit bzw. der Weg nach Umschalt+Klick; mit
///   architecture.explainAssignment (#1368) dazu die Zuordnung der gewählten
///   Unit als Tabelle (Steckbrief) und als Hinweis über der Karte,
/// - Zentrale Units: Tabelle, Klick auf eine Spalte sortiert (nochmals:
///   umgekehrt); ShowCostRanking zeigt sie nach „gesamt abhängig“ absteigend,
///   also die Units, deren interface-Änderung am meisten neu übersetzt
///   (#554),
/// - Teilsysteme: Baum mit Zusammenhalt und Units, Ausreißer mit Grund und
///   knapp zugeordnete Units (#1368); das Fragezeichen darüber erklärt, wie
///   die Teilsysteme entstehen,
/// - Zyklen: je Zyklus der Weg und die uses-Einträge mit Fundstelle,
/// - Querverbindungen: seltene Kanten und Kanten gegen die Hauptrichtung,
/// - Vergleich (#1121): gegen welchen Stand, „Vergleich aufheben“ und je
///   Abschnitt (neue Zyklen, Querverbindungen, Kanten zwischen Teilsystemen,
///   Wechsel, Wachstum, Units) die Einträge; ohne Vergleich ein Hinweis, bei
///   unlesbarem Stand die Meldung.
/// Unten die Statuszeile (Zahlen, Index-Stand, Rechendauer und Ausschlüsse,
/// „Teilsysteme an Stand vom … angeglichen“ (#1367) bzw. ein Hinweis). Das Menü
/// „Teilsysteme ▾“ bietet mit OnRenameSubsystems „Teilsysteme neu benennen“.
/// Doppelklick oder Enter öffnet die Unit (OnOpenUnit) bzw. springt zum
/// uses-Eintrag (OnOpenLocation, Zeile und Spalte ab 1); Strg+Doppelklick auf
/// eine Unit zeigt sie im Fenster „Unit-Beziehungen“ (OnUnitRelations, #593).
/// Der Filter wirkt auf
/// Karte und alle Listen. Die IDE-Schicht bettet den Frame in ein andockbares
/// Fenster ein, fragt den Server und ruft SetModel bzw. SetMessage. Die DFM
/// ist leer, weil TCustomFrame.Create für abgeleitete Frames eine Ressource
/// verlangt; aufgebaut wird im Code. Listen, Bäume und die Auswahl des Umfangs
/// brauchen ein Fenster: gefüllt wird erst mit Fenster (CreateWnd).
/// Die Steuerelemente stehen in Parts, der Text der Listen kommt über ListText.
/// Aufgebaut wird in Frame.Build, gefüllt in Frame.Fill, die Ereignisse fängt
/// Frame.Events; den gemeinsamen Stand reicht Frame.Data weiter (#3096).</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Hosting.Map,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Data,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Events;

type
  /// <summary>Listen und Bäume des Frames, deren Text TAtlasArchitectureFrame.ListText liefert.</summary>
  TAtlasArchFrameList = (Central, Subsystems, Cycles, CrossLinks, Comparison);

  TAtlasArchitectureFrame = class(TFrame)
  public type
    /// <summary>Steuerelemente des Frames (für die IDE-Schicht, Tests und Bildschirmleser).</summary>
    TParts = TAtlasArchParts;
  private
    FParts: TAtlasArchParts;
    FHandlers: TAtlasArchHandlers;
    FState: TAtlasArchState;
    FData: TAtlasArchFrameData;
    FEvents: TAtlasArchFrameEvents;
    /// <summary>Setzt den Umfang (Projektgruppe oder Projekt) und zeigt ihn in der Auswahl.</summary>
    procedure SetScopeValue(const AValue: string);
    /// <summary>Setzt „Bibliotheks-Units“ ohne Ereignis OnLibraryChanged.</summary>
    procedure SetIncludeLibrary(AValue: Boolean);
    /// <summary>Feinheit (γ) des Reglers.</summary>
    function GetResolutionValue: Double;
    /// <summary>Setzt die Feinheit des Reglers und die Angabe daneben.</summary>
    procedure SetResolutionValue(AValue: Double);
    /// <summary>Blendet Regler „Feinheit“ samt Beschriftung und Angabe ein bzw. aus und ordnet die Leiste
    /// neu.</summary>
    procedure SetShowResolution(AValue: Boolean);
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Neue Daten zeigen; Filter, Sortierung, Reiter und Auswahl bleiben.</summary>
    procedure SetModel(const AModel: TAtlasArchitectureModel);
    /// <summary>Statt der Daten ein Hinweis in der Statuszeile (kein Projekt, kein Server, Rechnen läuft);
    /// AKeep: bisherige Daten stehen lassen (z. B. während neu gerechnet wird).</summary>
    procedure SetMessage(const AText: string; AKeep: Boolean);
    /// <summary>Reiter „Zentrale Units“ nach „gesamt abhängig“ absteigend (#554, teuerste Units).</summary>
    procedure ShowCostRanking;
    /// <summary>Unit öffnen (OnOpenUnit mit absolutem Pfad).</summary>
    procedure OpenUnit(AUnit: Integer);
    /// <summary>uses-Eintrag öffnen (OnOpenLocation), ohne Fundstelle die Unit, in der er steht.</summary>
    procedure OpenLink(const ALink: TAtlasArchLink);
    /// <summary>Menü „Teilsysteme ▾“ neu aufbauen: je Teilsystem ein Haken, dazu „Alle einblenden“ und mit
    /// OnRenameSubsystems „Teilsysteme neu benennen“ (#1367).</summary>
    procedure FillSubsystemsMenu;
    /// <summary>Zeile für Zeile der Text einer Liste bzw. eines Baums (für Tests und Bildschirmleser).</summary>
    function ListText(AList: TAtlasArchFrameList): TArray<string>;
    /// <summary>Gezeigte Daten der letzten Antwort.</summary>
    property Model: TAtlasArchitectureModel read FState.Model;
    /// <summary>True, sobald Daten gezeigt werden.</summary>
    property HasModel: Boolean read FState.HasModel;
    /// <summary>Karte im Reiter „Übersicht“.</summary>
    property Map: TAtlasArchitectureMap read FParts.Map;
    /// <summary>Steuerelemente des Frames (für Tests und die IDE-Schicht).</summary>
    property Parts: TParts read FParts;
    /// <summary>Umfang: Projektgruppe oder Projekt.</summary>
    property ScopeValue: string read FState.ScopeValue write SetScopeValue;
    /// <summary>Bibliotheks-Units mitzählen; Setzen löst kein OnLibraryChanged aus.</summary>
    property IncludeLibrary: Boolean read FState.IncludeLibrary write SetIncludeLibrary;
    /// <summary>Feinheit γ des Reglers (#1366); Setzen meldet nichts.</summary>
    property ResolutionValue: Double read GetResolutionValue write SetResolutionValue;
    /// <summary>Regler „Feinheit“ zeigen (architecture.grouping.showResolutionSlider).</summary>
    property ShowResolution: Boolean read FState.ShowResolution write SetShowResolution;
    /// <summary>Sortierung der Tabelle „Zentrale Units“.</summary>
    property Sort: TAtlasArchSort read FState.Sort;
    /// <summary>„Neu berechnen“ gedrückt.</summary>
    property OnRefresh: TProc read FHandlers.OnRefresh write FHandlers.OnRefresh;
    /// <summary>Gewählte Zieldatei (.html oder .md).</summary>
    property OnSave: TProc<string> read FHandlers.OnSave write FHandlers.OnSave;
    /// <summary>Gewählte Zieldatei für den Stand (.json, #1121).</summary>
    property OnSaveState: TProc<string> read FHandlers.OnSaveState write FHandlers.OnSaveState;
    /// <summary>Gewählter gespeicherter Stand (.json), mit dem verglichen werden soll.</summary>
    property OnCompare: TProc<string> read FHandlers.OnCompare write FHandlers.OnCompare;
    /// <summary>Vergleich aufheben (auch den mit architecture.baseline).</summary>
    property OnClearComparison: TProc read FHandlers.OnClearComparison write FHandlers.OnClearComparison;
    /// <summary>Umfang im Fenster gewechselt; Argument ist der neue Wert.</summary>
    property OnScopeChanged: TProc<string> read FHandlers.OnScopeChanged write FHandlers.OnScopeChanged;
    /// <summary>„Bibliotheks-Units“ im Fenster umgeschaltet.</summary>
    property OnLibraryChanged: TProc<Boolean> read FHandlers.OnLibraryChanged write FHandlers.OnLibraryChanged;
    /// <summary>Regler losgelassen, Doppelklick oder Taste: neue Feinheit (#1366).</summary>
    property OnResolutionChanged: TProc<Double> read FHandlers.OnResolutionChanged
      write FHandlers.OnResolutionChanged;
    /// <summary>„Teilsysteme neu benennen“ im Menü „Teilsysteme ▾“ (#1367): einmal ohne Angleichung rechnen.
    /// </summary>
    property OnRenameSubsystems: TProc read FHandlers.OnRenameSubsystems write FHandlers.OnRenameSubsystems;
    /// <summary>Unit öffnen; Argument ist der vollständige Pfad.</summary>
    property OnOpenUnit: TProc<string> read FHandlers.OnOpenUnit write FHandlers.OnOpenUnit;
    /// <summary>Absoluter Pfad, Zeile und Spalte ab 1.</summary>
    property OnOpenLocation: TProc<string, Integer, Integer> read FHandlers.OnOpenLocation
      write FHandlers.OnOpenLocation;
    /// <summary>Strg+Doppelklick bzw. Strg+Enter auf eine Unit: Fenster „Unit-Beziehungen“ (#593), absoluter Pfad.
    /// </summary>
    property OnUnitRelations: TProc<string> read FHandlers.OnUnitRelations write FHandlers.OnUnitRelations;
  end;

implementation

uses
  Vcl.ComCtrls,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Build,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame.Fill,
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  Atlas.Vcl.Controls.ListView;

{$R *.dfm}

{ TAtlasArchitectureFrame }

constructor TAtlasArchitectureFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FState.ScopeValue := cScopeValues[0];
  FState.ShowResolution := True;
  FState.Sort.Column := TAtlasArchColumn.Total;
  FState.Sort.Descending := True;
  FData := TAtlasArchFrameData.Create(Self, @FParts, @FHandlers, @FState);
  FEvents := TAtlasArchFrameEvents.Create(Self, FData);
  FEvents.Bind;
  TAtlasArchFrameBuild.Build(FData);
end;

procedure TAtlasArchitectureFrame.SetScopeValue(const AValue: string);
begin
  FState.ScopeValue := cScopeValues[Ord(AValue = cScopeValues[1])];
  TAtlasArchFrameFill.Scope(FData);
end;

procedure TAtlasArchitectureFrame.SetIncludeLibrary(AValue: Boolean);
begin
  FState.Updating := True;
  try
    FParts.LibraryUnits.Checked := AValue;
    FState.IncludeLibrary := AValue;
  finally
    FState.Updating := False;
  end;
end;

function TAtlasArchitectureFrame.GetResolutionValue: Double;
begin
  Result := FParts.Resolution.Value;
end;

procedure TAtlasArchitectureFrame.SetResolutionValue(AValue: Double);
begin
  FParts.Resolution.Value := AValue;
  TAtlasArchFrameFill.ResolutionInfo(FData, FParts.Resolution.Value);
end;

procedure TAtlasArchitectureFrame.SetShowResolution(AValue: Boolean);
begin
  FState.ShowResolution := AValue;
  FParts.ResolutionCaption.Visible := AValue;
  FParts.Resolution.Visible := AValue;
  FParts.ResolutionInfo.Visible := AValue;
  if Assigned(FState.Bars) then
  begin
    FState.Bars.Apply;
  end;
end;

procedure TAtlasArchitectureFrame.CreateWnd;
var
  mSheet: TTabSheet;
begin
  inherited CreateWnd;
  for mSheet in FParts.Sheets do
  begin
    mSheet.TabVisible := True;
  end;
  if (FParts.Pages.ActivePage = nil) and (Length(FParts.Sheets) > 0) then
  begin
    FParts.Pages.ActivePage := FParts.Sheets[0];
  end;
  // Combo, Listen und Bäume halten ihre Einträge im Fenster: erst jetzt füllen.
  TAtlasArchFrameFill.Scope(FData);
  TAtlasArchFrameFill.All(FData);
end;

procedure TAtlasArchitectureFrame.SetModel(const AModel: TAtlasArchitectureModel);
begin
  FState.Model := AModel;
  FState.HasModel := True;
  FState.MessageText := '';
  FParts.Map.SetModel(FState.Model);
  FParts.Map.State.Filter := FParts.Filter.Text;
  TAtlasArchFrameFill.All(FData);
  TAtlasArchFrameFill.ResolutionInfo(FData, FParts.Resolution.Value);
end;

procedure TAtlasArchitectureFrame.SetMessage(const AText: string; AKeep: Boolean);
begin
  FState.MessageText := AText;
  if not AKeep then
  begin
    FState.Model := Default(TAtlasArchitectureModel);
    FState.HasModel := False;
    FParts.Map.SetModel(FState.Model);
    TAtlasArchFrameFill.All(FData);
    TAtlasArchFrameFill.ResolutionInfo(FData, FParts.Resolution.Value);
  end;
  TAtlasArchFrameFill.Status(FData);
end;

procedure TAtlasArchitectureFrame.ShowCostRanking;
begin
  FState.Sort.Column := TAtlasArchColumn.Total;
  FState.Sort.Descending := True;
  FParts.Pages.ActivePage := FParts.Central.Parent as TTabSheet;
  TAtlasArchFrameFill.Central(FData);
end;

procedure TAtlasArchitectureFrame.OpenUnit(AUnit: Integer);
begin
  FEvents.OpenUnit(AUnit);
end;

procedure TAtlasArchitectureFrame.OpenLink(const ALink: TAtlasArchLink);
begin
  FEvents.OpenLink(ALink);
end;

procedure TAtlasArchitectureFrame.FillSubsystemsMenu;
begin
  FEvents.FillSubsystemsMenu;
end;

function TAtlasArchitectureFrame.ListText(AList: TAtlasArchFrameList): TArray<string>;
begin
  case AList of
    TAtlasArchFrameList.Central:
      Result := TAtlasListView.RowsText(FParts.Central);
    TAtlasArchFrameList.Subsystems:
      Result := TAtlasArchFrameFill.TreeText(FParts.Subsystems);
    TAtlasArchFrameList.Cycles:
      Result := TAtlasArchFrameFill.TreeText(FParts.Cycles);
    TAtlasArchFrameList.CrossLinks:
      Result := TAtlasListView.RowsText(FParts.CrossLinks);
  else
    Result := TAtlasArchFrameFill.TreeText(FParts.Comparison);
  end;
end;

end.
