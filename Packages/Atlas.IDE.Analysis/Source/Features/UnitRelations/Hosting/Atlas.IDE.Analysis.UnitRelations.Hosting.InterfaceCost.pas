/// <summary>Kosten einer interface-Änderung im Atlas-Statusfeld: fragt den Server und formt den Text.</summary>
/// <remarks>
/// Kosten einer interface-Änderung (#554, build.showInterfaceCost): Steht die Einfügemarke im interface-Teil einer
/// .pas-Unit, meldet das Objekt „interface-Änderung: N Units werden neu kompiliert“, der Hinweis nennt die ersten
/// Units. Den Takt gibt Atlas.IDE.Analysis.UnitRelations.Hosting.Service vor. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.InterfaceCost;

interface

uses
  System.SysUtils,
  System.JSON,
  ToolsAPI,
  Atlas.Plugin.Editor.Sections,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  /// <summary>Befehl des Servers im Hintergrund (wie TAtlasCodeInsightManager.RunServerCommandAsync); ADone im
  /// Hauptthread mit der Antwort oder nil (Fehler, Zeitlimit), den Wert gibt der Aufrufer danach frei. False =
  /// nicht gestartet (kein Server).</summary>
  TAtlasUnitRelationsRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<TJSONValue>): Boolean;
  /// <summary>Feld der Statusleiste für die Kosten einer interface-Änderung (#554); AText = '' nimmt es weg.
  /// </summary>
  TAtlasInterfaceCostShow = reference to procedure(const AText, AHint: string);
  /// <summary>Kosten einer interface-Änderung (#554) für das Feld der Statusleiste.</summary>
  TAtlasInterfaceCostField = class
  private
    FRun: TAtlasUnitRelationsRun;
    FRules: IAtlasUnitRelationsRules;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    FShow: TAtlasInterfaceCostShow;
    FFile: string;
    FCost: TAtlasInterfaceCost;
    FKnown: Boolean;
    FRequest: Integer;
    FPending: Boolean;
    FAsked: UInt64;
    FInInterface: Boolean;
    FSections: TAtlasUnitSections;
    FSectionsFile: string;
    FSectionsVersion: Cardinal;
    FShownText: string;
    FShownHint: string;
    /// <summary>AText und AHint melden, wenn sie sich geändert haben.</summary>
    procedure SetText(const AText, AHint: string);
    /// <summary>Feld nach dem Stand setzen.</summary>
    procedure Show;
    /// <summary>Kosten für FFile beim Server erfragen.</summary>
    procedure Request;
    /// <summary>Empfänger der Antwort auf die Anfrage ANumber.</summary>
    function AnswerHandler(ANumber: Integer): TProc<TJSONValue>;
    /// <summary>Abschnitte und Lage der Einfügemarke in AView lesen; Dateiwechsel setzt den Wert zurück.</summary>
    procedure Locate(const AView: IOTAEditView);
  public
    /// <summary>ARun fragt den Server, ARules baut Anfragen und liest Antworten.</summary>
    constructor Create(const ARun: TAtlasUnitRelationsRun; const ARules: IAtlasUnitRelationsRules);
    /// <summary>Laufende Antworten fallen weg; das Feld nimmt vorher Hide weg.</summary>
    destructor Destroy; override;
    /// <summary>Wohin der Text des Felds geht; nil = nirgends.</summary>
    procedure SetHandler(const AShow: TAtlasInterfaceCostShow);
    /// <summary>Feld der Statusleiste wegnehmen und neu ermitteln (Einstellungen, Aus).</summary>
    procedure Hide;
    /// <summary>Takt: Einfügemarke prüfen, bei Bedarf nachfragen, Feld zeigen.</summary>
    procedure Update;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.CodeView,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Settings,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts;

const
  cTimeoutMs = 15000;

{ TAtlasInterfaceCostField }

constructor TAtlasInterfaceCostField.Create(const ARun: TAtlasUnitRelationsRun;
  const ARules: IAtlasUnitRelationsRules);
begin
  inherited Create;
  FRun := ARun;
  FRules := ARules;
  FAlive := TAtlasRequestAlive.Create;
end;

destructor TAtlasInterfaceCostField.Destroy;
begin
  FAlive.Kill;
  inherited Destroy;
end;

procedure TAtlasInterfaceCostField.SetText(const AText, AHint: string);
begin
  // Nur bei Änderungen: Der Zeitgeber fragt viermal je Sekunde.
  if (AText = FShownText) and (AHint = FShownHint) then
  begin
    Exit;
  end;
  FShownText := AText;
  FShownHint := AHint;
  if Assigned(FShow) then
  begin
    FShow(AText, AHint);
  end;
end;

procedure TAtlasInterfaceCostField.Show;
var
  mText, mUnits: string;
  mMore: Integer;
begin
  if not FRules.CostVisible(TAtlasUnitRelationsSettings.Current.ShowInterfaceCost, FInInterface and FKnown,
    FCost) then
  begin
    SetText('', '');
    Exit;
  end;
  if FCost.Pending then
  begin
    SetText(TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.InterfaceCostPending),
      TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.InterfaceCostPendingHint));
    Exit;
  end;
  if FCost.RecompileCount = 1 then
  begin
    mText := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.InterfaceCostStatusOne);
  end
  else
  begin
    mText := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.InterfaceCostStatus, [FCost.RecompileCount]);
  end;
  mUnits := FRules.CostUnitList(FCost, mMore);
  if mMore > 0 then
  begin
    mUnits := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.InterfaceCostMore, [mUnits, mMore]);
  end;
  SetText(mText, TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.InterfaceCostHint, [FCost.UnitName, mUnits]));
end;

procedure TAtlasInterfaceCostField.Request;
begin
  Inc(FRequest);
  FPending := True;
  FAsked := TAtlasTicks.Now;
  if not FRun(cAtlasInterfaceCostCommand, FRules.CostArguments(TLspSession.PathToUri(FFile)),
    cTimeoutMs, AnswerHandler(FRequest)) then
  begin
    // Kein Server: in cCostRefreshMs noch einmal.
    FPending := False;
  end;
end;

function TAtlasInterfaceCostField.AnswerHandler(ANumber: Integer): TProc<TJSONValue>;
var
  mAlive: IAtlasRequestAlive;
begin
  // In einer eigenen Variablen: Nach dem Abbau gibt es dieses Objekt nicht mehr.
  mAlive := FAlive;
  Result :=
    procedure(AAnswer: TJSONValue)
    var
      mCost: TAtlasInterfaceCost;
    begin
      if not mAlive.Alive or (ANumber <> FRequest) then
      begin
        Exit;
      end;
      FPending := False;
      FAsked := TAtlasTicks.Now;
      if (AAnswer <> nil) and FRules.ParseCost(AAnswer.ToJSON, mCost) then
      begin
        if mCost.Pending then
        begin
          // Graph im Aufbau (#3075): bald wieder fragen; ein bekannter Wert dieser Datei bleibt so lange stehen.
          FAsked := FRules.CostAskedWhilePending(TAtlasTicks.Now);
        end;
        if not (mCost.Pending and FKnown) then
        begin
          FCost := mCost;
        end;
        FKnown := True;
      end;
      Show;
    end;
end;

procedure TAtlasInterfaceCostField.Locate(const AView: IOTAEditView);
var
  mSnapshot: TAtlasEditorSnapshot;
  mCursor: TOTAEditPos;
  mFileName: string;
begin
  mFileName := AView.Buffer.FileName;
  mSnapshot := TAtlasEditorSnapshots.Get(AView);
  if (mSnapshot.Version <> FSectionsVersion) or not TPathKeys.Same(mFileName, FSectionsFile) then
  begin
    FSections := TAtlasSectionScanner.Scan(mSnapshot.Text);
    FSectionsVersion := mSnapshot.Version;
    FSectionsFile := mFileName;
  end;
  mCursor := AView.CursorPos;
  FInInterface := FRules.InInterfacePart(FSections.Kind = TAtlasSourceKind.Unit_,
    FSections.InterfacePart.Before(mCursor.Line - 1, mCursor.Col - 1),
    FSections.ImplementationPart.Before(mCursor.Line - 1, mCursor.Col - 1));
  if not TPathKeys.Same(mFileName, FFile) then
  begin
    // Dateiwechsel: alter Wert gilt nicht mehr, laufende Antworten fallen weg.
    Inc(FRequest);
    FFile := mFileName;
    FCost := Default(TAtlasInterfaceCost);
    FKnown := False;
    FPending := False;
    FAsked := TAtlasTicks.Now - cAtlasInterfaceCostRefreshMs;
  end;
end;

procedure TAtlasInterfaceCostField.SetHandler(const AShow: TAtlasInterfaceCostShow);
begin
  Hide;
  FShow := AShow;
end;

procedure TAtlasInterfaceCostField.Hide;
begin
  SetText('', '');
  FFile := '';
  FKnown := False;
  FInInterface := False;
end;

procedure TAtlasInterfaceCostField.Update;
var
  mView: IOTAEditView;
begin
  mView := nil;
  if Assigned(FShow) and TAtlasUnitRelationsSettings.Current.ShowInterfaceCost then
  begin
    mView := TAtlasEditorBuffer.ActiveView;
  end;
  // Nur Units haben einen interface-Teil.
  if (mView = nil) or (mView.Buffer = nil) or not FRules.HasInterfaceCost(mView.Buffer.FileName) then
  begin
    Hide;
    Exit;
  end;
  Locate(mView);
  // Gefragt wird nur, solange die Marke im interface steht; im implementation-Teil braucht niemand den Wert.
  // Im Designer und auf der Willkommensseite ist der Code nicht zu sehen: keine Anfragen an den Server.
  if FRules.CostDue(FInInterface, FPending, TAtlasTicks.Since(FAsked), TAtlasIdeCodeView.InFront) then
  begin
    Request;
  end;
  Show;
end;

end.
