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
  Vcl.ExtCtrls,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Analysis.UnitRelations.Contract,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Frame,
  Atlas.IDE.Analysis.UnitRelations.Hosting.InterfaceCost,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Texts,
  Atlas.IDE.Analysis.UnitRelations.Hosting.Window;

type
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

  /// <summary>Fenster „Unit-Beziehungen“ und Kostenfeld: Takt, Anfragen und gezeigter Stand.</summary>
  TAtlasUnitRelationsView = class
  private
    FServices: TAtlasUnitRelationsServices;
    /// <summary>Andockfenster; lebt so lange wie dieses Objekt.</summary>
    FWindow: TAtlasIdeUnitRelationsWindow;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    FTimer: TTimer;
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
    FCost: TAtlasInterfaceCostField;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Quelltext-Editor und ohne sichtbares Fenster ruht der Takt.
    /// </summary>
    FOpenHandle: Integer;
    /// <summary>Takt: sichtbares Fenster und Kostenfeld nachführen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Verbindet einen neuen Frame mit diesem Objekt.</summary>
    procedure Wire(AFrame: TAtlasUnitRelationsFrame);
    /// <summary>Pascal-Datei im Editor; '' ohne.</summary>
    function EditorFile: string;
    /// <summary>Zu zeigende Datei: die gewählte, sonst die im Editor.</summary>
    function Target: string;
    /// <summary>Antwort AJson im Frame zeigen; nichts, wenn sie schon dort steht.</summary>
    procedure ShowJson(AFrame: TAtlasUnitRelationsFrame; const AJson: string);
    /// <summary>Meldung AId statt des Baums zeigen.</summary>
    procedure ShowInfo(AFrame: TAtlasUnitRelationsFrame; AId: TAtlasUnitRelationsTextId);
    /// <summary>Beziehungen von FFileName beim Server erfragen.</summary>
    procedure Request;
    /// <summary>Empfänger der Antwort auf die Anfrage ANumber.</summary>
    function AnswerHandler(ANumber: Integer; const AFileName: string; AAllLevels: Boolean): TProc<TJSONValue>;
    /// <summary>Antwort zu AFileName merken und zeigen.</summary>
    procedure TakeAnswer(const AFileName: string; AAllLevels: Boolean; AAnswer: TJSONValue);
    /// <summary>Tiefe im Fenster geändert: gemerkten Stand zeigen und nachfragen.</summary>
    procedure ChangeDepth(AAllLevels: Boolean);
    /// <summary>Änderung eines uses-Eintrags beim Server anfordern.</summary>
    procedure Change(const ACommand, AArgumentsJson: string);
    /// <summary>Antwort auf Change: Bearbeitung anwenden oder Ablehnung zeigen.</summary>
    procedure Changed(AAnswer: TJSONValue);
    /// <summary>AFileName öffnen; ab ALine 0 auch dorthin springen.</summary>
    class procedure Open(const AFileName: string; ALine, ACharacter: Integer); static;
  public
    /// <summary>Meldet das Fenster bei der IDE an und startet den Takt.</summary>
    constructor Create(const AServices: TAtlasUnitRelationsServices);
    /// <summary>Gibt das Fenster frei und nimmt das Feld der Statusleiste weg; laufende Antworten fallen weg.
    /// </summary>
    destructor Destroy; override;
    /// <summary>Gezeigten Stand vergessen: Update zeigt die Datei neu.</summary>
    procedure Reset;
    /// <summary>Fenster auf die Datei im Editor bzw. die gewählte bringen, bei Bedarf nachfragen.</summary>
    procedure Update;
    /// <summary>AFileName zeigen, bis der Editor eine andere Datei zeigt; '' folgt wieder dem Editor.</summary>
    procedure Pin(const AFileName: string);
    /// <summary>Wohin die Kosten einer interface-Änderung gehen; nil = nirgends.</summary>
    procedure SetCostHandler(const AShow: TAtlasInterfaceCostShow);
    /// <summary>Feld der Statusleiste wegnehmen und neu ermitteln (Einstellungen, Aus).</summary>
    procedure HideCost;
    /// <summary>Takt wieder anwerfen (Editor auf, Fenster gezeigt, Einstellungen); der nächste Takt entscheidet.
    /// </summary>
    procedure Wake;
    /// <summary>Gemerkte Antworten je Datei und Tiefe.</summary>
    property Cache: IAtlasUnitRelationsCache read FCache;
    /// <summary>Gilt, solange dieses Objekt lebt.</summary>
    property Alive: IAtlasRequestAlive read FAlive;
    /// <summary>Andockfenster.</summary>
    property Window: TAtlasIdeUnitRelationsWindow read FWindow;
  end;

  /// <summary>Dienst zum Fenster „Unit-Beziehungen“; gehört der Shell.</summary>
  TAtlasIdeUnitRelations = class
  private
    FServices: TAtlasUnitRelationsServices;
    FView: TAtlasUnitRelationsView;
    /// <summary>Einträge im Ergebnisfenster zeigen; nichts ohne diesen Dienst.</summary>
    procedure ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
    /// <summary>Verwender als Einträge des Ergebnisfensters: Fundstelle des uses-Eintrags, sonst Anfang der Unit.
    /// </summary>
    function DependentEntries(const AUsedBy: TAtlasUnitRelationList): TArray<TAtlasResultEntry>;
    /// <summary>Antwort für ShowDependents; gilt nur, solange das Fenster lebt (Regel 3).</summary>
    function DependentsHandler(const AFileName: string): TProc<TJSONValue>;
  public
    /// <summary>Meldet das Fenster bei der IDE an und startet den Takt.</summary>
    constructor Create(const AServices: TAtlasUnitRelationsServices);
    /// <summary>Gibt Fenster und Takt frei; laufende Antworten fallen weg.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen; nichts, solange architecture.enabled aus ist.</summary>
    procedure ShowWindow;
    /// <summary>Fenster für AFileName zeigen, bis der Editor eine andere Datei zeigt (#1118, Strg+Doppelklick).
    /// </summary>
    procedure ShowFor(const AFileName: string);
    /// <summary>Fenster für die Unit im Editor zeigen (#554, „Abhängigkeiten dieser Unit“).</summary>
    procedure ShowCurrent;
    /// <summary>Zahl der Units, die AFileName direkt verwenden, aus der letzten Antwort des Servers (#1817,
    /// „Abhängige Units (n)“ in der Projektverwaltung); False, solange keine vorliegt.</summary>
    function CachedDependents(const AFileName: string; out ACount: Integer): Boolean;
    /// <summary>Units, die AFileName direkt verwenden, im Ergebnisfenster (#1817); fragt den Server im Hintergrund.
    /// </summary>
    procedure ShowDependents(const AFileName: string);
    /// <summary>Wohin die Kosten einer interface-Änderung gehen (#554); nil = nirgends.</summary>
    procedure SetCostHandler(const AShow: TAtlasInterfaceCostShow);
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf Fenster und Baum an.</summary>
    procedure ThemeChanged;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Diagnostics.Deadline;

const
  cTimeoutMs = 15000;

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.ArchitectureEnabled and not TAtlasGuard.Disabled(TAtlasFeature.UnitRelations);
end;

{ TAtlasUnitRelationsView }

constructor TAtlasUnitRelationsView.Create(const AServices: TAtlasUnitRelationsServices);
begin
  inherited Create;
  FServices := AServices;
  FAlive := TAtlasRequestAlive.Create;
  FCache := FServices.Rules.NewCache;
  FCost := TAtlasInterfaceCostField.Create(AServices.Run, AServices.Rules);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := FServices.Throttle.TickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  // Ohne Quelltext-Editor und ohne Fenster gibt es nichts zu folgen; der Takt lief sonst auch auf der
  // Willkommensseite. Ein Editorwechsel weckt ihn wieder.
  FOpenHandle := TAtlasIdeOpenWatch.Register(
    procedure
    begin
      Wake;
    end);
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  FWindow := TAtlasIdeUnitRelationsWindow.Create(
    procedure(AFrame: TAtlasUnitRelationsFrame)
    begin
      Wire(AFrame);
    end);
  FWindow.Prepare;
  // Das Fenster gab es schon (Paket neu geladen): neu verdrahten.
  if FWindow.ExistingFrame <> nil then
  begin
    Wire(FWindow.ExistingFrame);
  end;
end;

destructor TAtlasUnitRelationsView.Destroy;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  // Antworten, die noch unterwegs sind, fallen weg.
  FAlive.Kill;
  Inc(FRequest);
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FTimer.Free;
  if FCost <> nil then
  begin
    FCost.Hide;
  end;
  mFrame := nil;
  if FWindow <> nil then
  begin
    mFrame := FWindow.ExistingFrame;
  end;
  if mFrame <> nil then
  begin
    mFrame.OnOpen := nil;
    mFrame.OnMove := nil;
    mFrame.OnRemove := nil;
    mFrame.OnDepthChanged := nil;
  end;
  FreeAndNil(FWindow);
  FCache := nil;
  FCost.Free;
  inherited Destroy;
end;

procedure TAtlasUnitRelationsView.Wake;
begin
  FTimer.Enabled := True;
end;

procedure TAtlasUnitRelationsView.Tick(Sender: TObject);
begin
  FTimer.Interval := FServices.Throttle.TickMs;
  if not Active then
  begin
    FCost.Hide;
  end
  else
  begin
    TAtlasGuard.Run(TAtlasFeature.UnitRelations,
      procedure
      begin
        if FWindow.Visible then
        begin
          Update;
        end;
        FCost.Update;
      end);
  end;
  // Dieser Takt hat schon abgeräumt (ohne Editor kein Feld der interface-Kosten); danach Ruhe bis Wake.
  if not TAtlasIdeOpenWatch.EditorOpen and not FWindow.Visible then
  begin
    FTimer.Enabled := False;
  end;
end;

procedure TAtlasUnitRelationsView.Wire(AFrame: TAtlasUnitRelationsFrame);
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
          Change(cAtlasUnitRelationsMoveCommand, FServices.Rules.MoveArguments(
            TLspSession.PathToUri(FFileName), AUnit, AToInterface));
        end);
    end;
  AFrame.OnRemove :=
    procedure(const AUnit: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.UnitRelations,
        procedure
        begin
          Change(cAtlasUnitRelationsRemoveCommand, FServices.Rules.RemoveArguments(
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

function TAtlasUnitRelationsView.EditorFile: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and FServices.Rules.IsPascalFile(mView.Buffer.FileName) then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

function TAtlasUnitRelationsView.Target: string;
var
  mEditor: string;
begin
  mEditor := EditorFile;
  if FServices.Rules.PinHolds(FPinned, mEditor, FPinnedEditor) then
  begin
    Exit(FPinned);
  end;
  FPinned := '';
  Result := mEditor;
end;

procedure TAtlasUnitRelationsView.ShowJson(AFrame: TAtlasUnitRelationsFrame; const AJson: string);
var
  mRelations: TAtlasUnitRelations;
begin
  if AJson = FLastJson then
  begin
    Exit;
  end;
  if not FServices.Rules.Parse(AJson, mRelations) then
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

procedure TAtlasUnitRelationsView.ShowInfo(AFrame: TAtlasUnitRelationsFrame; AId: TAtlasUnitRelationsTextId);
begin
  FLastJson := '';
  FShownMessage := True;
  AFrame.SetMessage(TAtlasUnitRelationsStrings.Text(AId));
end;

procedure TAtlasUnitRelationsView.Request;
var
  mFrame: TAtlasUnitRelationsFrame;
  mNumber: Integer;
  mFileName: string;
  mAllLevels: Boolean;
begin
  mFrame := FWindow.ExistingFrame;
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
  if not FServices.Run(cAtlasUnitRelationsCommand,
    FServices.Rules.Arguments(TLspSession.PathToUri(mFileName), mAllLevels), cTimeoutMs,
    AnswerHandler(mNumber, mFileName, mAllLevels)) then
  begin
    FPending := False;
    if not mFrame.HasRelations then
    begin
      ShowInfo(mFrame, TAtlasUnitRelationsTextId.UnitRelationsNoServer);
    end;
  end;
end;

function TAtlasUnitRelationsView.AnswerHandler(ANumber: Integer; const AFileName: string;
  AAllLevels: Boolean): TProc<TJSONValue>;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result :=
    procedure(AAnswer: TJSONValue)
    begin
      if mAlive.Alive and (ANumber = FRequest) then
      begin
        TakeAnswer(AFileName, AAllLevels, AAnswer);
      end;
    end;
end;

procedure TAtlasUnitRelationsView.TakeAnswer(const AFileName: string; AAllLevels: Boolean; AAnswer: TJSONValue);
var
  mCurrent: TAtlasUnitRelationsFrame;
  mJson: string;
begin
  FPending := False;
  // Gezählt wird ab der Antwort: Ein langsamer Server bekommt nicht gleich die nächste Anfrage.
  FAsked := TAtlasTicks.Now;
  mCurrent := FWindow.ExistingFrame;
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

procedure TAtlasUnitRelationsView.ChangeDepth(AAllLevels: Boolean);
var
  mFrame: TAtlasUnitRelationsFrame;
  mJson: string;
begin
  if AAllLevels = FAllLevels then
  begin
    Exit;
  end;
  FAllLevels := AAllLevels;
  mFrame := FWindow.ExistingFrame;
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

procedure TAtlasUnitRelationsView.Changed(AAnswer: TJSONValue);
var
  mEdit: TLspWorkspaceEdit;
  mOutcome: TAtlasWorkspaceEditResult;
  mCurrent: TAtlasUnitRelationsFrame;
begin
  mCurrent := FWindow.ExistingFrame;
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
  if FServices.CodeEdits = nil then
  begin
    Exit;
  end;
  mOutcome := FServices.CodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsEditAction));
  if (mOutcome.Error <> '') and (mCurrent <> nil) then
  begin
    mCurrent.Info.Caption := TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.UnitRelationsEditFailed,
      [mOutcome.Error]);
  end;
  // Bald neu fragen: Der Server sieht den geänderten Text mit dem nächsten Abgleich des Puffers.
  FAsked := FServices.Rules.AskedAfterChange(TAtlasTicks.Now);
end;

procedure TAtlasUnitRelationsView.Change(const ACommand, AArgumentsJson: string);
var
  mFrame: TAtlasUnitRelationsFrame;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  mFrame := FWindow.ExistingFrame;
  if (mFrame = nil) or (FFileName = '') then
  begin
    Exit;
  end;
  if not FServices.Run(ACommand, AArgumentsJson, cTimeoutMs,
    procedure(AAnswer: TJSONValue)
    begin
      if mAlive.Alive then
      begin
        Changed(AAnswer);
      end;
    end) then
  begin
    mFrame.Info.Caption := TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.UnitRelationsNoServer);
  end;
end;

class procedure TAtlasUnitRelationsView.Open(const AFileName: string; ALine, ACharacter: Integer);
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

procedure TAtlasUnitRelationsView.Reset;
begin
  FFileName := '';
  FLastJson := '';
  FShownMessage := False;
end;

procedure TAtlasUnitRelationsView.Update;
var
  mFrame: TAtlasUnitRelationsFrame;
  mFileName, mJson: string;
begin
  mFrame := FWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFileName := Target;
  case FServices.Rules.Step(mFileName, FFileName, FShownMessage, FPending, TAtlasTicks.Since(FAsked)) of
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

procedure TAtlasUnitRelationsView.Pin(const AFileName: string);
begin
  FPinned := AFileName;
  FPinnedEditor := EditorFile;
end;

procedure TAtlasUnitRelationsView.SetCostHandler(const AShow: TAtlasInterfaceCostShow);
begin
  FCost.SetHandler(AShow);
end;

procedure TAtlasUnitRelationsView.HideCost;
begin
  FCost.Hide;
end;

{ TAtlasIdeUnitRelations }

constructor TAtlasIdeUnitRelations.Create(const AServices: TAtlasUnitRelationsServices);
begin
  inherited Create;
  FServices := AServices;
  FView := TAtlasUnitRelationsView.Create(AServices);
end;

destructor TAtlasIdeUnitRelations.Destroy;
begin
  FreeAndNil(FView);
  inherited Destroy;
end;

procedure TAtlasIdeUnitRelations.ShowEntries(const ATitle: string; const AEntries: TArray<TAtlasResultEntry>);
begin
  if Assigned(FServices.ShowEntries) then
  begin
    FServices.ShowEntries(ATitle, AEntries);
  end;
end;

procedure TAtlasIdeUnitRelations.ShowWindow;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  if not Active then
  begin
    Exit;
  end;
  mFrame := FView.Window.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  FView.Reset;
  FView.Update;
  FView.Wake;
  if mFrame.Filter.CanFocus then
  begin
    mFrame.Filter.SetFocus;
  end;
end;

procedure TAtlasIdeUnitRelations.ShowFor(const AFileName: string);
begin
  if not Active or (AFileName = '') then
  begin
    Exit;
  end;
  FView.Pin(AFileName);
  ShowWindow;
end;

procedure TAtlasIdeUnitRelations.ShowCurrent;
begin
  if not Active then
  begin
    Exit;
  end;
  FView.Pin('');
  ShowWindow;
end;

function TAtlasIdeUnitRelations.CachedDependents(const AFileName: string; out ACount: Integer): Boolean;
var
  mJson: string;
  mRelations: TAtlasUnitRelations;
begin
  ACount := 0;
  Result := Active and FView.Cache.TryGet(AFileName, False, mJson) and
    FServices.Rules.Parse(mJson, mRelations) and mRelations.Found;
  if Result then
  begin
    ACount := Length(mRelations.UsedBy);
  end;
end;

procedure TAtlasIdeUnitRelations.SetCostHandler(const AShow: TAtlasInterfaceCostShow);
begin
  FView.SetCostHandler(AShow);
end;

function TAtlasIdeUnitRelations.DependentEntries(const AUsedBy: TAtlasUnitRelationList): TArray<TAtlasResultEntry>;
var
  mRelation: TAtlasUnitRelation;
  mEntry: TAtlasResultEntry;
  mFileName: string;
  mLine, mCharacter: Integer;
begin
  Result := nil;
  for mRelation in AUsedBy do
  begin
    if FServices.Rules.DependentTarget(mRelation, mFileName, mLine, mCharacter) then
    begin
      mEntry := TAtlasResultEntry.Create(mFileName, mLine, mCharacter);
      mEntry.Text := mRelation.Name;
      Result := Result + [mEntry];
    end;
  end;
end;

function TAtlasIdeUnitRelations.DependentsHandler(const AFileName: string): TProc<TJSONValue>;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FView.Alive;
  Result :=
    procedure(AAnswer: TJSONValue)
    var
      mJson: string;
      mRelations: TAtlasUnitRelations;
    begin
      if not mAlive.Alive or (AAnswer = nil) then
      begin
        Exit;
      end;
      mJson := AAnswer.ToJSON;
      if not FServices.Rules.Parse(mJson, mRelations) then
      begin
        Exit;
      end;
      FView.Cache.Put(AFileName, False, mJson);
      ShowEntries(TAtlasUnitRelationsStrings.Fmt(TAtlasUnitRelationsTextId.DependentsTitle,
        [ChangeFileExt(ExtractFileName(AFileName), ''), Length(mRelations.UsedBy)]),
        DependentEntries(mRelations.UsedBy));
    end;
end;

procedure TAtlasIdeUnitRelations.ShowDependents(const AFileName: string);
begin
  if not Active or (AFileName = '') then
  begin
    Exit;
  end;
  if not FServices.Run(cAtlasUnitRelationsCommand,
    FServices.Rules.Arguments(TLspSession.PathToUri(AFileName), False), cTimeoutMs,
    DependentsHandler(AFileName)) then
  begin
    ShowEntries(TAtlasUnitRelationsStrings.Text(TAtlasUnitRelationsTextId.DependentsNoServer), nil);
  end;
end;

procedure TAtlasIdeUnitRelations.ApplySettings;
begin
  if not Active then
  begin
    FView.Window.Hide;
  end;
  // build.showInterfaceCost oder Sprache geändert: Feld mit dem nächsten Takt neu.
  FView.HideCost;
  FView.Wake;
end;

procedure TAtlasIdeUnitRelations.ThemeChanged;
var
  mFrame: TAtlasUnitRelationsFrame;
begin
  FView.Window.ApplyTheme;
  mFrame := FView.Window.ExistingFrame;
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
