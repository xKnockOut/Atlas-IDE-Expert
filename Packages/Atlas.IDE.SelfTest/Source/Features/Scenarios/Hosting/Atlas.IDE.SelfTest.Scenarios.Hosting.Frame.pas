/// <summary>Inhalt des Fensters „Atlas-Selbsttest“ aus Leisten, Baumfläche und unteren Teilen.</summary>
/// <remarks>
/// Inhalt des Fensters „Atlas-Selbsttest“ (#3638), reine VCL, aufgebaut wie das Fenster Atlas-Tests aus Teilen, die dem
/// Frame gehören:
/// - oben die Leisten (TAtlasSelfTestBar): Meldungszeile, Befehlszeile und Filterzeile, die bei schmalem Fenster
///   umbrechen,
/// - in der Mitte der Baum Bereich → Szenario (TAtlasSelfTestTreePane) mit einem Punkt je Zeile und der Zeit rechts,
/// - unten die Einzelheiten zum gewählten Szenario samt Teiler, die Statuszeile und die Tastenzeile
///   (TAtlasSelfTestBottom).
/// Größen: Der Baum nimmt den freien Platz. Die Einzelheiten behalten die gezogene Höhe, geben bei kleinem Fenster aber
/// nach, bis der Baum seine Mindesthöhe hat (TAtlasSelfTestLayout); darunter rollt das Fenster. Die Sitzung
/// (Atlas.IDE.SelfTest.Scenarios.Hosting.Session) setzt Szenarien, Ergebnisse, Status und die
/// Ereignisse (SetHandlers). Die DFM ist leer; aufgebaut wird im Code, gefüllt erst mit Fenster (CreateWnd).</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Bar,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Bottom,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Measure,
  Atlas.IDE.SelfTest.Scenarios.Hosting.TreePane,
  Atlas.IDE.SelfTest.Scenarios.Hosting.View,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.Vcl.Forms.FillFrame;

type
  TAtlasSelfTestFrame = class(TAtlasFillFrame, IAtlasSelfTestView)
  private
    FMeasure: TAtlasSelfTestMeasure;
    FBar: TAtlasSelfTestBar;
    FTreePane: TAtlasSelfTestTreePane;
    FBottom: TAtlasSelfTestBottom;
    FBars: TAtlasBarCustomizer;
    FHandlers: TAtlasSelfTestHandlers;
    FScenarios: TArray<TAtlasScenario>;
    FResults: TArray<TAtlasScenarioResult>;
    FSetCaptions: TArray<string>;
    FSetIndex: Integer;
    FRunning: Boolean;
    FOnGone: TProc;
    /// <summary>Zeilen des Baums aus Szenarien, Ergebnissen und Filtern neu bilden.</summary>
    procedure RebuildModel;
    /// <summary>Knöpfe nach Szenarien, Ergebnissen, Auswahl und Lauf freigeben oder sperren.</summary>
    procedure UpdateButtons;
    /// <summary>Einzelheiten zum fokussierten Szenario zeigen (ohne Szenario ein Hinweis).</summary>
    procedure ShowDetails;
    /// <summary>Höhen der unteren Teile zur Höhe der Baumfläche rechnen (erst, wenn die Teile gebaut sind).</summary>
    procedure FitBottom;
    /// <summary>Filter geändert: Zeilen neu bilden und den Baum füllen.</summary>
    procedure FilterChanged;
    /// <summary>Auswahl im Baum geändert: Einzelheiten und Knöpfe nachziehen.</summary>
    procedure SelectionChanged;
    /// <summary>Zur Stelle des Szenarios AScenario springen (Handler OnOpenLocation).</summary>
    procedure OpenLocation(AScenario: Integer);
    /// <summary>Taste im Baum: Ausgewählte oder fehlgeschlagene ausführen (wenn der Knopf frei ist) oder die
    /// Szenariodatei öffnen.</summary>
    procedure TreeCommand(ACommand: TAtlasSelfTestTreeCommand);
  protected
    procedure FillControls; override;
    procedure Resize; override;
    procedure ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
    /// <inheritdoc/>
    procedure SetSets(const ACaptions: TArray<string>; AIndex: Integer);
    /// <inheritdoc/>
    procedure SetScenarios(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>);
    /// <inheritdoc/>
    procedure SetStatus(const AStatus: string);
    /// <inheritdoc/>
    procedure SetMessage(const AText: string);
    /// <inheritdoc/>
    procedure SetRunning(ABusy: Boolean);
    /// <inheritdoc/>
    function SelectedScenarios: TArray<Integer>;
    /// <inheritdoc/>
    function FocusedScenario: Integer;
    /// <summary>Punktbilder und Meldungsfarbe nach einem Themenwechsel neu setzen.</summary>
    procedure ThemeChanged;
    /// <summary>Ein- und Ausblenden der Teile der Leisten (Menü der Leisten und des Baums).</summary>
    property Bars: TAtlasBarCustomizer read FBars;
    /// <summary>Die oberen Leisten mit ihren Knöpfen und Filtern.</summary>
    property Bar: TAtlasSelfTestBar read FBar;
    /// <summary>Der Frame wird zerstört (die IDE schließt das Fenster); die Sitzung löst ihn dann.</summary>
    property OnGone: TProc read FOnGone write FOnGone;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Hosting.BarSetup,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Details,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree,
  Atlas.Plugin.Calls.Optional;

{$R *.dfm}

{ TAtlasSelfTestFrame }

constructor TAtlasSelfTestFrame.Create(AOwner: TComponent);
var
  mParts: TAtlasSelfTestBarParts;
begin
  inherited Create(AOwner);
  FSetIndex := -1;
  FMeasure := TAtlasSelfTestMeasure.Create(Self);
  // Darunter rollt das Fenster (der Gastgeber der IDE rollt, wenn der Inhalt nicht mehr hineinpasst).
  Constraints.MinWidth := FMeasure.Scaled(TAtlasSelfTestLayout.cMinWidth);
  Constraints.MinHeight := FMeasure.Scaled(TAtlasSelfTestLayout.cMinHeight);
  // Reihenfolge der Teile ist die Ausrichtung und die Tab-Reihenfolge: oben, Mitte, unten.
  FBar := TAtlasSelfTestBar.Create(Self, FMeasure);
  FBar.OnFilter := FilterChanged;
  FTreePane := TAtlasSelfTestTreePane.Create(Self, FMeasure);
  FTreePane.OnSelect := SelectionChanged;
  FTreePane.OnOpenLocation := OpenLocation;
  FTreePane.OnCommand := TreeCommand;
  FBottom := TAtlasSelfTestBottom.Create(Self, FMeasure);
  FBottom.OnMoved := FitBottom;
  mParts := FBar.Parts;
  mParts.SearchBar.ListTarget := FTreePane.Tree;
  FBars := TAtlasSelfTestBarSetup.Apply(Self, mParts, FBottom, FTreePane.Tree);
end;

destructor TAtlasSelfTestFrame.Destroy;
begin
  if Assigned(FOnGone) then
  begin
    FOnGone();
  end;
  FOnGone := nil;
  inherited Destroy;
end;

procedure TAtlasSelfTestFrame.RebuildModel;
begin
  FTreePane.SetModel(FScenarios, FResults, FBar.OnlyFailed, FBar.SearchText);
end;

procedure TAtlasSelfTestFrame.UpdateButtons;
begin
  FBar.Apply(TAtlasSelfTestTree.Buttons(Length(FScenarios), FResults, Length(FTreePane.SelectedScenarios),
    FRunning));
end;

procedure TAtlasSelfTestFrame.ShowDetails;
var
  mIndex: Integer;
  mResult: TAtlasScenarioResult;
begin
  mIndex := FTreePane.FocusedScenario;
  if (mIndex < 0) or (mIndex > High(FScenarios)) then
  begin
    FBottom.ShowLines(TArray<string>.Create(
      TAtlasSelfTestHostingTexts.Text(TAtlasSelfTestHostingTextId.DetailNone)));
    Exit;
  end;
  mResult := Default(TAtlasScenarioResult);
  if mIndex <= High(FResults) then
  begin
    mResult := FResults[mIndex];
  end;
  FBottom.ShowLines(TAtlasSelfTestDetails.Lines(FScenarios[mIndex], mResult));
end;

procedure TAtlasSelfTestFrame.FitBottom;
begin
  // Resize kommt schon beim Laden der DFM, vor den Teilen.
  if (FTreePane <> nil) and (FBottom <> nil) then
  begin
    FBottom.Fit(FTreePane.Area.Height);
  end;
end;

procedure TAtlasSelfTestFrame.FilterChanged;
begin
  RebuildModel;
  Refill;
end;

procedure TAtlasSelfTestFrame.SelectionChanged;
begin
  ShowDetails;
  UpdateButtons;
end;

procedure TAtlasSelfTestFrame.OpenLocation(AScenario: Integer);
begin
  if Assigned(FHandlers.OnOpenLocation) then
  begin
    FHandlers.OnOpenLocation(AScenario);
  end;
end;

procedure TAtlasSelfTestFrame.TreeCommand(ACommand: TAtlasSelfTestTreeCommand);
var
  mIndex: Integer;
begin
  if (ACommand = TAtlasSelfTestTreeCommand.RunSelected) and FBar.Parts.RunSelected.Enabled then
  begin
    TAtlasCalls.Call(FHandlers.OnRunSelected);
  end
  else if (ACommand = TAtlasSelfTestTreeCommand.RunFailed) and FBar.Parts.RunFailed.Enabled then
  begin
    TAtlasCalls.Call(FHandlers.OnRunFailed);
  end
  else if ACommand = TAtlasSelfTestTreeCommand.OpenFile then
  begin
    mIndex := FTreePane.FocusedScenario;
    if (mIndex >= 0) and Assigned(FHandlers.OnOpenFile) then
    begin
      FHandlers.OnOpenFile(mIndex);
    end;
  end;
end;

procedure TAtlasSelfTestFrame.FillControls;
begin
  FBar.FillSets(FSetCaptions, FSetIndex);
  FTreePane.Fill;
  ShowDetails;
  UpdateButtons;
end;

procedure TAtlasSelfTestFrame.Resize;
begin
  inherited Resize;
  FitBottom;
end;

procedure TAtlasSelfTestFrame.ChangeScale(AM, AD: Integer; AIsDpiChange: Boolean);
begin
  inherited ChangeScale(AM, AD, AIsDpiChange);
  // Läuft auch beim Laden der DFM, bevor die Teile bestehen.
  if FBottom <> nil then
  begin
    FBottom.ScaleChanged(AM, AD);
  end;
  if AIsDpiChange and (FTreePane <> nil) then
  begin
    FTreePane.ScaleChanged(AM, AD);
  end;
end;

procedure TAtlasSelfTestFrame.SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
begin
  FHandlers := AHandlers;
  FBar.SetHandlers(AHandlers);
end;

procedure TAtlasSelfTestFrame.SetSets(const ACaptions: TArray<string>; AIndex: Integer);
begin
  FSetCaptions := ACaptions;
  FSetIndex := AIndex;
  Refill;
end;

procedure TAtlasSelfTestFrame.SetScenarios(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>);
begin
  FScenarios := AScenarios;
  FResults := AResults;
  RebuildModel;
  Refill;
end;

procedure TAtlasSelfTestFrame.SetStatus(const AStatus: string);
begin
  FBottom.SetStatus(AStatus);
end;

procedure TAtlasSelfTestFrame.SetMessage(const AText: string);
begin
  FBar.SetMessage(AText);
end;

procedure TAtlasSelfTestFrame.SetRunning(ABusy: Boolean);
begin
  FRunning := ABusy;
  UpdateButtons;
end;

function TAtlasSelfTestFrame.SelectedScenarios: TArray<Integer>;
begin
  Result := FTreePane.SelectedScenarios;
end;

function TAtlasSelfTestFrame.FocusedScenario: Integer;
begin
  Result := FTreePane.FocusedScenario;
end;

procedure TAtlasSelfTestFrame.ThemeChanged;
begin
  FTreePane.ThemeChanged;
  FBar.ThemeChanged;
end;

end.
