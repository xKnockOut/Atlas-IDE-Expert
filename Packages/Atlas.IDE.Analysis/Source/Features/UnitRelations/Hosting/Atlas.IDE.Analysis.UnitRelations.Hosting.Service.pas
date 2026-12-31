/// <summary>Fenster „Unit-Beziehungen“ in der IDE: folgt der aktiven Datei, fragt den Server und ändert
/// uses-Einträge.</summary>
/// <remarks>
/// Fenster „Unit-Beziehungen“ (#593) in der IDE:
/// - ShowWindow zeigt das Fenster (Ansicht › Atlas › Unit-Beziehungen,
///   Befehlspalette Atlas.UnitRelations). Solange es sichtbar ist, folgt ein
///   Zeitgeber der aktiven Quelltextdatei wie die Gliederung (#537).
/// - Beim Dateiwechsel zeigt das Fenster sofort den gemerkten Stand
///   (IAtlasUnitRelationsCache, je Datei und Tiefe) und fragt den Server im
///   Hintergrund mit atlas.unitRelations; danach fragt es alle cRefreshMs nach
///   (Index und Text ändern sich beim Tippen) und baut den Baum nur neu, wenn
///   sich die Antwort geändert hat. Ältere Antworten fallen weg.
/// - ShowFor (Strg+Doppelklick in der Architekturkarte, #1118) zeigt eine
///   bestimmte Unit, bis der Editor eine andere Datei zeigt.
/// - „In implementation/interface verschieben“ und „Eintrag entfernen“ gehen
///   an atlas.server.moveUses bzw. atlas.server.removeUses; das WorkspaceEdit
///   des Servers übernimmt IAtlasCodeEdits von Base (ein Rückgängig-Schritt).
/// - Doppelklick öffnet die Unit, Strg+Doppelklick springt zum uses-Eintrag.
/// - ShowDependents (#1817, „Abhängige Units“ in der Projektverwaltung) zeigt
///   die Verwender einer Unit im Ergebnisfenster; CachedDependents liefert ihre
///   Zahl aus dem gemerkten Stand, ohne den Server zu fragen.
/// - ShowCurrent (Befehl „Abhängigkeiten dieser Unit“, #554, und Klick auf das
///   Feld in der Statusleiste) zeigt die Unit im Editor, auch wenn vorher eine
///   aus der Architekturkarte gewählt war.
/// - Kosten einer interface-Änderung (#554, build.showInterfaceCost): Steht
///   die Einfügemarke im interface-Teil einer .pas-Unit, zeigt die
///   Statusleiste über SetCostHandler „interface-Änderung: N Units werden neu
///   kompiliert“, der Hinweis nennt die ersten Units. Der Wert kommt im
///   Hintergrund von atlas.interfaceCost, beim Dateiwechsel sofort und dann
///   alle cCostRefreshMs, solange die Marke im interface steht (so folgen
///   geänderte uses); die Abschnitte liest TAtlasSectionScanner aus dem
///   Editortext, nur wenn er sich geändert hat. Im implementation-Teil, bei
///   0 Units und außerhalb von Units kein Feld. Baut der Server den
///   Uses-Graphen des Projekts noch auf (#3075), steht „wird berechnet …“ (ein
///   bekannter Wert derselben Datei bleibt stehen), und nach cCostPendingMs
///   kommt die nächste Frage.
/// - Abschaltbar mit architecture.enabled (derselbe Uses-Graph); aus schließt
///   das Fenster und nimmt das Feld weg.
/// Den Server erreicht der Dienst über TAtlasUnitRelationsServices.Run. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Hosting.Service;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Throttle,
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
  /// <summary>Einträge mit Titel ATitle im Ergebnisfenster.</summary>
  TAtlasUnitRelationsShowEntries = reference to procedure(const ATitle: string;
    const AEntries: TArray<TAtlasResultEntry>);

  /// <summary>Dienste, die die Shell füllt (#3093).</summary>
  TAtlasUnitRelationsServices = record
    Run: TAtlasUnitRelationsRun;
    /// <summary>Argumente, Antworten und Entscheidungen.</summary>
    Rules: IAtlasUnitRelationsRules;
    /// <summary>Änderungen des Servers übernehmen (ein Rückgängig-Schritt).</summary>
    CodeEdits: IAtlasCodeEdits;
    ShowEntries: TAtlasUnitRelationsShowEntries;
    /// <summary>Takt von Fenster und Statusfeld (#4009).</summary>
    Throttle: IAtlasThrottle;
  end;

  TAtlasIdeUnitRelations = class
  private class var
    FState: TObject;
    FServices: TAtlasUnitRelationsServices;
  public
    /// <summary>Richtet den Dienst mit den Diensten AServices ein (ein früherer Stand wird freigegeben).</summary>
    class procedure Install(const AServices: TAtlasUnitRelationsServices); static;
    /// <summary>Gibt Zustand und Fenster frei und löst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen; nichts, solange architecture.enabled aus ist.</summary>
    class procedure ShowWindow; static;
    /// <summary>Fenster für AFileName zeigen, bis der Editor eine andere Datei zeigt (#1118, Strg+Doppelklick).
    /// </summary>
    class procedure ShowFor(const AFileName: string); static;
    /// <summary>Fenster für die Unit im Editor zeigen (#554, „Abhängigkeiten dieser Unit“).</summary>
    class procedure ShowCurrent; static;
    /// <summary>Zahl der Units, die AFileName direkt verwenden, aus der letzten Antwort des Servers (#1817,
    /// „Abhängige Units (n)“ in der Projektverwaltung); False, solange keine vorliegt.</summary>
    class function CachedDependents(const AFileName: string; out ACount: Integer): Boolean; static;
    /// <summary>Units, die AFileName direkt verwenden, im Ergebnisfenster (#1817); fragt den Server im Hintergrund.
    /// </summary>
    class procedure ShowDependents(const AFileName: string); static;
    /// <summary>Wohin die Kosten einer interface-Änderung gehen (#554); nil = nirgends.</summary>
    class procedure SetCostHandler(const AShow: TAtlasInterfaceCostShow); static;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf Fenster und Baum an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Editor.Sections,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Settings,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Frame,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Window,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.ToolsApi.Editor.CodeView;

const
  cTimeoutMs = 15000;

/// <summary>Logik des Fensters, solange es eingerichtet ist (TAtlasIdeUnitRelations.Install).</summary>
function Rules: IAtlasUnitRelationsRules;
begin
  Result := TAtlasIdeUnitRelations.FServices.Rules;
end;

procedure ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
begin
  if Assigned(TAtlasIdeUnitRelations.FServices.ShowEntries) then
  begin
    TAtlasIdeUnitRelations.FServices.ShowEntries(ATitle, AEntries);
  end;
end;

type
  /// <summary>Kosten einer interface-Änderung (#554) für das Feld der Statusleiste.</summary>
  TInterfaceCostState = class
  private
    FRun: TAtlasUnitRelationsRun;
    /// <summary>Besitzer (TUnitRelationsState); Antworten gelten nur, solange er FState ist.</summary>
    FOwner: TObject;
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
    procedure SetText(const AText, AHint: string);
    procedure Show;
    procedure Request;
    function AnswerHandler(ANumber: Integer): TProc<TJSONValue>;
    /// <summary>Abschnitte und Lage der Einfügemarke in AView lesen; Dateiwechsel setzt den Wert zurück.</summary>
    procedure Locate(const AView: IOTAEditView);
  public
    constructor Create(const ARun: TAtlasUnitRelationsRun; AOwner: TObject);
    /// <summary>Laufende Antworten verwerfen.</summary>
    procedure Cancel;
    procedure SetHandler(const AShow: TAtlasInterfaceCostShow);
    /// <summary>Feld der Statusleiste wegnehmen und neu ermitteln (Einstellungen, Aus).</summary>
    procedure Hide;
    /// <summary>Takt: Einfügemarke prüfen, bei Bedarf nachfragen, Feld zeigen.</summary>
    procedure Update;
  end;

  TUnitRelationsState = class
  private
    FRun: TAtlasUnitRelationsRun;
    FTimer: TTimer;
    /// <summary>Takt des Zeitgebers, nach Hängern länger (#4009).</summary>
    FThrottle: IAtlasThrottle;
    FCache: IAtlasUnitRelationsCache;
    /// <summary>Gezeigte Datei; '' = Meldung.</summary>
    FFileName: string;
    /// <summary>Von ShowFor gewählt, gilt solange der Editor FPinnedEditor zeigt.</summary>
    FPinned: string;
    FPinnedEditor: string;
    FAllLevels: Boolean;
    FRequest: Integer;
    FPending: Boolean;
    FAsked: UInt64;
    FLastJson: string;
    FShownMessage: Boolean;
    /// <summary>Kosten einer interface-Änderung (#554).</summary>
    FCost: TInterfaceCostState;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Quelltext-Editor und ohne sichtbares Fenster ruht der Takt.
    /// </summary>
    FOpenHandle: Integer;
    /// <summary>Takt wieder anwerfen (Editor auf, Fenster gezeigt, Einstellungen); der nächste Takt entscheidet.
    /// </summary>
    procedure Wake;
    procedure Tick(Sender: TObject);
    procedure Wire(AFrame: TAtlasUnitRelationsFrame);
    class function EditorFile: string; static;
    function Target: string;
    procedure ShowJson(AFrame: TAtlasUnitRelationsFrame; const AJson: string);
    procedure ShowInfo(AFrame: TAtlasUnitRelationsFrame; AId: TAtlasUnitRelationsTextId);
    procedure Request;
    function AnswerHandler(ANumber: Integer; const AFileName: string; AAllLevels: Boolean): TProc<TJSONValue>;
    procedure TakeAnswer(const AFileName: string; AAllLevels: Boolean; AAnswer: TJSONValue);
    procedure ChangeDepth(AAllLevels: Boolean);
    procedure Change(const ACommand, AArgumentsJson: string);
    /// <summary>Antwort auf Change: Bearbeitung anwenden oder Ablehnung zeigen.</summary>
    procedure Changed(AAnswer: TJSONValue);
    class procedure Open(const AFileName: string; ALine, ACharacter: Integer); static;
  public
    constructor Create(const ARun: TAtlasUnitRelationsRun; const AThrottle: IAtlasThrottle);
    destructor Destroy; override;
    procedure Reset;
    procedure Update;
    procedure Pin(const AFileName: string);
    procedure Unpin;
    procedure SetCostHandler(const AShow: TAtlasInterfaceCostShow);
    /// <summary>Feld der Statusleiste wegnehmen und neu ermitteln (Einstellungen, Aus).</summary>
    procedure HideCost;
  end;

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.ArchitectureEnabled and not TAtlasGuard.Disabled(TAtlasFeature.UnitRelations);
end;


{ TInterfaceCostState }

constructor TInterfaceCostState.Create(const ARun: TAtlasUnitRelationsRun; AOwner: TObject);
begin
  inherited Create;
  FRun := ARun;
  FOwner := AOwner;
end;

procedure TInterfaceCostState.SetText(const AText, AHint: string);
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

procedure TInterfaceCostState.Show;
var
  mText, mUnits: string;
  mMore: Integer;
begin
  if not Rules.CostVisible(TAtlasUnitRelationsSettings.Current.ShowInterfaceCost, FInInterface and FKnown,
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
  mUnits := Rules.CostUnitList(FCost, mMore);
  if mMore > 0 then
  begin
    mUnits := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.InterfaceCostMore, [mUnits, mMore]);
  end;
  SetText(mText, TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.InterfaceCostHint, [FCost.UnitName, mUnits]));
end;

procedure TInterfaceCostState.Request;
begin
  Inc(FRequest);
  FPending := True;
  FAsked := TAtlasTicks.Now;
  if not FRun(cAtlasInterfaceCostCommand, Rules.CostArguments(TLspSession.PathToUri(FFile)),
    cTimeoutMs, AnswerHandler(FRequest)) then
  begin
    // Kein Server: in cCostRefreshMs noch einmal.
    FPending := False;
  end;
end;

function TInterfaceCostState.AnswerHandler(ANumber: Integer): TProc<TJSONValue>;
var
  mOwner: TObject;
begin
  // Der Besitzer in einer eigenen Variablen: Nach seinem Abbau gibt es dieses Objekt nicht mehr.
  mOwner := FOwner;
  Result :=
    procedure(AAnswer: TJSONValue)
    var
      mCost: TAtlasInterfaceCost;
    begin
      if (TAtlasIdeUnitRelations.FState <> mOwner) or (ANumber <> FRequest) then
      begin
        Exit;
      end;
      FPending := False;
      FAsked := TAtlasTicks.Now;
      if (AAnswer <> nil) and Rules.ParseCost(AAnswer.ToJSON, mCost) then
      begin
        if mCost.Pending then
        begin
          // Graph im Aufbau (#3075): bald wieder fragen; ein bekannter Wert dieser Datei bleibt so lange stehen.
          FAsked := Rules.CostAskedWhilePending(TAtlasTicks.Now);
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

procedure TInterfaceCostState.Locate(const AView: IOTAEditView);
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
  FInInterface := Rules.InInterfacePart(FSections.Kind = TAtlasSourceKind.Unit_,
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

procedure TInterfaceCostState.Cancel;
begin
  Inc(FRequest);
end;

procedure TInterfaceCostState.SetHandler(const AShow: TAtlasInterfaceCostShow);
begin
  Hide;
  FShow := AShow;
end;

procedure TInterfaceCostState.Hide;
begin
  SetText('', '');
  FFile := '';
  FKnown := False;
  FInInterface := False;
end;

procedure TInterfaceCostState.Update;
var
  mView: IOTAEditView;
begin
  mView := nil;
  if Assigned(FShow) and TAtlasUnitRelationsSettings.Current.ShowInterfaceCost then
  begin
    mView := TAtlasEditorBuffer.ActiveView;
  end;
  // Nur Units haben einen interface-Teil.
  if (mView = nil) or (mView.Buffer = nil) or not Rules.HasInterfaceCost(mView.Buffer.FileName) then
  begin
    Hide;
    Exit;
  end;
  Locate(mView);
  // Gefragt wird nur, solange die Marke im interface steht; im implementation-Teil braucht niemand den Wert.
  // Im Designer und auf der Willkommensseite ist der Code nicht zu sehen: keine Anfragen an den Server.
  if Rules.CostDue(FInInterface, FPending, TAtlasTicks.Since(FAsked), TAtlasIdeCodeView.InFront) then
  begin
    Request;
  end;
  Show;
end;

{ TUnitRelationsState }

constructor TUnitRelationsState.Create(const ARun: TAtlasUnitRelationsRun; const AThrottle: IAtlasThrottle);
begin
  inherited Create;
  FThrottle := AThrottle;
  FRun := ARun;
  FCache := Rules.NewCache;
  FCost := TInterfaceCostState.Create(ARun, Self);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := FThrottle.TickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  // Ohne Quelltext-Editor und ohne Fenster gibt es nichts zu folgen; der Takt lief sonst auch auf der
  // Willkommensseite. Ein Editorwechsel weckt ihn wieder.
  FOpenHandle := TAtlasIdeOpenWatch.Register(
    procedure
    begin
      Wake;
    end);
  TAtlasIdeUnitRelationsWindow.OnFrame :=
    procedure(AFrame: TAtlasUnitRelationsFrame)
    begin
      Wire(AFrame);
    end;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  TAtlasIdeUnitRelationsWindow.Prepare;
  // Das Fenster gab es schon (Paket neu geladen): neu verdrahten.
  if TAtlasIdeUnitRelationsWindow.ExistingFrame <> nil then
  begin
    Wire(TAtlasIdeUnitRelationsWindow.ExistingFrame);
  end;
end;

destructor TUnitRelationsState.Destroy;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  // Antworten, die noch unterwegs sind, finden FState nicht mehr und fallen weg.
  Inc(FRequest);
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FCost.Cancel;
  FTimer.Free;
  FCost.Hide;
  TAtlasIdeUnitRelationsWindow.OnFrame := nil;
  mFrame := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnOpen := nil;
    mFrame.OnMove := nil;
    mFrame.OnRemove := nil;
    mFrame.OnDepthChanged := nil;
  end;
  FCache := nil;
  FCost.Free;
  inherited Destroy;
end;

procedure TUnitRelationsState.Wake;
begin
  FTimer.Enabled := True;
end;

procedure TUnitRelationsState.Tick(Sender: TObject);
begin
  FTimer.Interval := FThrottle.TickMs;
  if not Active then
  begin
    FCost.Hide;
  end
  else
  begin
    TAtlasGuard.Run(TAtlasFeature.UnitRelations,
      procedure
      begin
        if TAtlasIdeUnitRelationsWindow.Visible then
        begin
          Update;
        end;
        FCost.Update;
      end);
  end;
  // Dieser Takt hat schon abgeräumt (ohne Editor kein Feld der interface-Kosten); danach Ruhe bis Wake.
  if not TAtlasIdeOpenWatch.EditorOpen and not TAtlasIdeUnitRelationsWindow.Visible then
  begin
    FTimer.Enabled := False;
  end;
end;

procedure TUnitRelationsState.Wire(AFrame: TAtlasUnitRelationsFrame);
begin
  AFrame.AllLevels := FAllLevels;
  AFrame.OnOpen :=
    procedure(const AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.UnitRelations,
        procedure
        begin
          Open(AFileName, ALine, ACharacter);
        end);
    end;
  AFrame.OnMove :=
    procedure(const AUnit: string; AToInterface: Boolean)
    begin
      TAtlasGuard.Run(TAtlasFeature.UnitRelations,
        procedure
        begin
          Change(cAtlasUnitRelationsMoveCommand, Rules.MoveArguments(
            TLspSession.PathToUri(FFileName), AUnit, AToInterface));
        end);
    end;
  AFrame.OnRemove :=
    procedure(const AUnit: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.UnitRelations,
        procedure
        begin
          Change(cAtlasUnitRelationsRemoveCommand, Rules.RemoveArguments(
            TLspSession.PathToUri(FFileName), AUnit));
        end);
    end;
  AFrame.OnDepthChanged :=
    procedure(AAllLevels: Boolean)
    begin
      TAtlasGuard.Run(TAtlasFeature.UnitRelations,
        procedure
        begin
          ChangeDepth(AAllLevels);
        end);
    end;
  Reset;
end;

class function TUnitRelationsState.EditorFile: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and Rules.IsPascalFile(mView.Buffer.FileName) then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

function TUnitRelationsState.Target: string;
var
  mEditor: string;
begin
  mEditor := EditorFile;
  if Rules.PinHolds(FPinned, mEditor, FPinnedEditor) then
  begin
    Exit(FPinned);
  end;
  FPinned := '';
  Result := mEditor;
end;

procedure TUnitRelationsState.ShowJson(AFrame: TAtlasUnitRelationsFrame; const AJson: string);
var
  mRelations: TAtlasUnitRelations;
begin
  if AJson = FLastJson then
  begin
    Exit;
  end;
  if not Rules.Parse(AJson, mRelations) then
  begin
    if not AFrame.HasRelations then
    begin
      ShowInfo(AFrame, TAtlasUnitRelationsTextId.UnitRelationsFailed);
    end;
    Exit;
  end;
  FLastJson := AJson;
  FShownMessage := False;
  // Der Server liest die Datei so, wie der Editor sie meldet; der Name im Fenster bleibt der des Editors.
  if mRelations.FileName = '' then
  begin
    mRelations.FileName := FFileName;
  end;
  AFrame.SetRelations(mRelations);
end;

procedure TUnitRelationsState.ShowInfo(AFrame: TAtlasUnitRelationsFrame; AId: TAtlasUnitRelationsTextId);
begin
  FLastJson := '';
  FShownMessage := True;
  AFrame.SetMessage(TAtlasUnitRelationsStrings.Text(AId));
end;

procedure TUnitRelationsState.Request;
var
  mFrame: TAtlasUnitRelationsFrame;
  mNumber: Integer;
  mFileName: string;
  mAllLevels: Boolean;
begin
  mFrame := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if (mFrame = nil) or (FFileName = '') then
  begin
    Exit;
  end;
  Inc(FRequest);
  mNumber := FRequest;
  mFileName := FFileName;
  mAllLevels := FAllLevels;
  FPending := True;
  FAsked := TAtlasTicks.Now;
  if not FRun(cAtlasUnitRelationsCommand,
    Rules.Arguments(TLspSession.PathToUri(mFileName), mAllLevels), cTimeoutMs,
    AnswerHandler(mNumber, mFileName, mAllLevels)) then
  begin
    FPending := False;
    if not mFrame.HasRelations then
    begin
      ShowInfo(mFrame, TAtlasUnitRelationsTextId.UnitRelationsNoServer);
    end;
  end;
end;

function TUnitRelationsState.AnswerHandler(ANumber: Integer; const AFileName: string;
  AAllLevels: Boolean): TProc<TJSONValue>;
begin
  Result :=
    procedure(AAnswer: TJSONValue)
    begin
      if (TAtlasIdeUnitRelations.FState = Self) and (ANumber = FRequest) then
      begin
        TakeAnswer(AFileName, AAllLevels, AAnswer);
      end;
    end;
end;

procedure TUnitRelationsState.TakeAnswer(const AFileName: string; AAllLevels: Boolean; AAnswer: TJSONValue);
var
  mCurrent: TAtlasUnitRelationsFrame;
  mJson: string;
begin
  FPending := False;
  // Gezählt wird ab der Antwort: Ein langsamer Server bekommt nicht gleich die nächste Anfrage.
  FAsked := TAtlasTicks.Now;
  mCurrent := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if mCurrent = nil then
  begin
    Exit;
  end;
  mJson := '';
  if AAnswer <> nil then
  begin
    mJson := AAnswer.ToJSON;
  end;
  if mJson <> '' then
  begin
    FCache.Put(AFileName, AAllLevels, mJson);
    ShowJson(mCurrent, mJson);
  end
  else if not mCurrent.HasRelations then
  begin
    ShowInfo(mCurrent, TAtlasUnitRelationsTextId.UnitRelationsFailed);
  end;
end;

procedure TUnitRelationsState.ChangeDepth(AAllLevels: Boolean);
var
  mFrame: TAtlasUnitRelationsFrame;
  mJson: string;
begin
  if AAllLevels = FAllLevels then
  begin
    Exit;
  end;
  FAllLevels := AAllLevels;
  mFrame := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if (mFrame = nil) or (FFileName = '') then
  begin
    Exit;
  end;
  FLastJson := '';
  if FCache.TryGet(FFileName, FAllLevels, mJson) then
  begin
    ShowJson(mFrame, mJson);
  end;
  Request;
end;

procedure TUnitRelationsState.Changed(AAnswer: TJSONValue);
var
  mEdit: TLspWorkspaceEdit;
  mOutcome: TAtlasWorkspaceEditResult;
  mCurrent: TAtlasUnitRelationsFrame;
begin
  mCurrent := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  mEdit := TLspWorkspaceEditReader.FromJson(nil);
  if AAnswer is TJSONObject then
  begin
    mEdit := TLspWorkspaceEditReader.FromJson(TJSONObject(AAnswer).GetValue('edit'));
  end;
  if mEdit.IsEmpty then
  begin
    if mCurrent <> nil then
    begin
      mCurrent.Info.Caption := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsEditRefused);
    end;
    Exit;
  end;
  if TAtlasIdeUnitRelations.FServices.CodeEdits = nil then
  begin
    Exit;
  end;
  mOutcome := TAtlasIdeUnitRelations.FServices.CodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsEditAction));
  if (mOutcome.Error <> '') and (mCurrent <> nil) then
  begin
    mCurrent.Info.Caption := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsEditFailed,
      [mOutcome.Error]);
  end;
  // Bald neu fragen: Der Server sieht den geänderten Text mit dem nächsten Abgleich des Puffers.
  FAsked := Rules.AskedAfterChange(TAtlasTicks.Now);
end;

procedure TUnitRelationsState.Change(const ACommand, AArgumentsJson: string);
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  mFrame := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if (mFrame = nil) or (FFileName = '') then
  begin
    Exit;
  end;
  if not FRun(ACommand, AArgumentsJson, cTimeoutMs,
    procedure(AAnswer: TJSONValue)
    begin
      if TAtlasIdeUnitRelations.FState = Self then
      begin
        Changed(AAnswer);
      end;
    end) then
  begin
    mFrame.Info.Caption := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsNoServer);
  end;
end;

class procedure TUnitRelationsState.Open(const AFileName: string; ALine, ACharacter: Integer);
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  if ALine >= 0 then
  begin
    TAtlasIdeNavigation.GoToLocation(AFileName, ALine, ACharacter);
  end
  else
  begin
    // Nur die Unit: Ist sie schon offen, bleibt der Cursor, wo er war.
    TAtlasIdeNavigation.OpenInIde(AFileName);
  end;
end;

procedure TUnitRelationsState.Reset;
begin
  FFileName := '';
  FLastJson := '';
  FShownMessage := False;
end;

procedure TUnitRelationsState.Update;
var
  mFrame: TAtlasUnitRelationsFrame;
  mFileName, mJson: string;
begin
  mFrame := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFileName := Target;
  case Rules.Step(mFileName, FFileName, FShownMessage, FPending, TAtlasTicks.Since(FAsked)) of
    TAtlasUnitRelationsStep.NoFile:
      begin
        FFileName := '';
        ShowInfo(mFrame, TAtlasUnitRelationsTextId.UnitRelationsNoFile);
      end;
    TAtlasUnitRelationsStep.NewFile:
      begin
        // Dateiwechsel: gemerkter Stand sofort, die Antwort des Servers folgt.
        FFileName := mFileName;
        FLastJson := '';
        if FCache.TryGet(mFileName, FAllLevels, mJson) then
        begin
          ShowJson(mFrame, mJson);
        end
        else
        begin
          ShowInfo(mFrame, TAtlasUnitRelationsTextId.UnitRelationsLoading);
        end;
        Request;
      end;
    TAtlasUnitRelationsStep.Refresh:
      Request;
  end;
end;

procedure TUnitRelationsState.Pin(const AFileName: string);
begin
  FPinned := AFileName;
  FPinnedEditor := EditorFile;
end;

procedure TUnitRelationsState.Unpin;
begin
  FPinned := '';
end;

procedure TUnitRelationsState.SetCostHandler(const AShow: TAtlasInterfaceCostShow);
begin
  FCost.SetHandler(AShow);
end;

procedure TUnitRelationsState.HideCost;
begin
  FCost.Hide;
end;

{ TAtlasIdeUnitRelations }

class procedure TAtlasIdeUnitRelations.Install(const AServices: TAtlasUnitRelationsServices);
begin
  FreeAndNil(FState);
  FServices := AServices;
  FState := TUnitRelationsState.Create(AServices.Run, AServices.Throttle);
end;

class procedure TAtlasIdeUnitRelations.Uninstall;
begin
  FreeAndNil(FState);
  TAtlasIdeUnitRelationsWindow.Release;
  FServices := Default(TAtlasUnitRelationsServices);
end;

class procedure TAtlasIdeUnitRelations.ShowWindow;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeUnitRelationsWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  TUnitRelationsState(FState).Reset;
  TUnitRelationsState(FState).Update;
  TUnitRelationsState(FState).Wake;
  if mFrame.Filter.CanFocus then
  begin
    mFrame.Filter.SetFocus;
  end;
end;

class procedure TAtlasIdeUnitRelations.ShowFor(const AFileName: string);
begin
  if (FState = nil) or not Active or (AFileName = '') then
  begin
    Exit;
  end;
  TUnitRelationsState(FState).Pin(AFileName);
  ShowWindow;
end;

class procedure TAtlasIdeUnitRelations.ShowCurrent;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  TUnitRelationsState(FState).Unpin;
  ShowWindow;
end;

class function TAtlasIdeUnitRelations.CachedDependents(const AFileName: string; out ACount: Integer): Boolean;
var
  mJson: string;
  mRelations: TAtlasUnitRelations;
begin
  ACount := 0;
  Result := (FState <> nil) and Active and TUnitRelationsState(FState).FCache.TryGet(AFileName, False, mJson) and
    Rules.Parse(mJson, mRelations) and mRelations.Found;
  if Result then
  begin
    ACount := Length(mRelations.UsedBy);
  end;
end;

class procedure TAtlasIdeUnitRelations.SetCostHandler(const AShow: TAtlasInterfaceCostShow);
begin
  if FState <> nil then
  begin
    TUnitRelationsState(FState).SetCostHandler(AShow);
  end;
end;

/// <summary>Verwender als Einträge des Ergebnisfensters: Fundstelle des uses-Eintrags, sonst Anfang der Unit.
/// </summary>
function DependentEntries(const AUsedBy: TAtlasUnitRelationList): TArray<TAtlasResultEntry>;
var
  mRelation: TAtlasUnitRelation;
  mEntry: TAtlasResultEntry;
  mFileName: string;
  mLine, mCharacter: Integer;
begin
  Result := nil;
  for mRelation in AUsedBy do
  begin
    if Rules.DependentTarget(mRelation, mFileName, mLine, mCharacter) then
    begin
      mEntry := TAtlasResultEntry.Create(mFileName, mLine, mCharacter);
      mEntry.Text := mRelation.Name;
      Result := Result + [mEntry];
    end;
  end;
end;

/// <summary>Antwort für ShowDependents; gilt nur, solange AState der Zustand ist (Regel 3).</summary>
function DependentsHandler(AState: TObject; const AFileName: string): TProc<TJSONValue>;
begin
  Result :=
    procedure(AAnswer: TJSONValue)
    var
      mJson: string;
      mRelations: TAtlasUnitRelations;
    begin
      if (TAtlasIdeUnitRelations.FState <> AState) or (AAnswer = nil) then
      begin
        Exit;
      end;
      mJson := AAnswer.ToJSON;
      if not Rules.Parse(mJson, mRelations) then
      begin
        Exit;
      end;
      TUnitRelationsState(AState).FCache.Put(AFileName, False, mJson);
      ShowEntries(TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.DependentsTitle,
        [ChangeFileExt(ExtractFileName(AFileName), ''), Length(mRelations.UsedBy)]),
        DependentEntries(mRelations.UsedBy));
    end;
end;

class procedure TAtlasIdeUnitRelations.ShowDependents(const AFileName: string);
var
  mState: TUnitRelationsState;
begin
  if (FState = nil) or not Active or (AFileName = '') then
  begin
    Exit;
  end;
  mState := TUnitRelationsState(FState);
  if not mState.FRun(cAtlasUnitRelationsCommand,
    Rules.Arguments(TLspSession.PathToUri(AFileName), False), cTimeoutMs,
    DependentsHandler(mState, AFileName)) then
  begin
    ShowEntries(TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.DependentsNoServer), nil);
  end;
end;

class procedure TAtlasIdeUnitRelations.ApplySettings;
begin
  if FState = nil then
  begin
    Exit;
  end;
  if not Active then
  begin
    TAtlasIdeUnitRelationsWindow.Hide;
  end;
  // build.showInterfaceCost oder Sprache geändert: Feld mit dem nächsten Takt neu.
  TUnitRelationsState(FState).HideCost;
  TUnitRelationsState(FState).Wake;
end;

class procedure TAtlasIdeUnitRelations.ThemeChanged;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  TAtlasIdeUnitRelationsWindow.ApplyTheme;
  mFrame := TAtlasIdeUnitRelationsWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Tree.Invalidate;
  end;
end;

class function TAtlasIdeUnitRelations.Enabled: Boolean;
begin
  Result := Active;
end;

end.
