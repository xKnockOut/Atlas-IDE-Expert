/// <summary>Fenster „Atlas-Architektur“ in der IDE: zeigen, beim Server rechnen lassen und Einstellungen
/// übernehmen.</summary>
/// <remarks>
/// Fenster „Atlas-Architektur“ (#1118) in der IDE:
/// - ShowWindow zeigt das Fenster (Ansicht › Atlas › Architektur,
///   Befehlspalette Atlas.Architecture) und rechnet beim ersten Öffnen.
/// - Refresh fragt den Server mit atlas.architecture für das aktive Projekt
///   (Umfang und Bibliotheks-Units aus den Einstellungen) im Hintergrund; die
///   Antwort liest IAtlasArchitectureProtocol, gezeigt wird im Hauptthread.
///   Eine ältere Antwort, die nach einer neueren Anfrage kommt,
///   fällt weg.
/// - Umfang und „Bibliotheks-Units“ im Fenster schreiben architecture.scope
///   bzw. architecture.includeLibraryUnits (settings.json, wie der Server) und
///   rechnen neu.
/// - Regler „Feinheit“ (#1366): Wert und Sichtbarkeit aus architecture.grouping
///   in settings.json (IAtlasArchitectureGrouping); Loslassen schreibt
///   den Wert dorthin und rechnet neu (Anfrage mit "resolution", die alte
///   Karte bleibt bis zur Antwort stehen). Berichte nehmen denselben Wert mit.
/// - „Bericht speichern …“ geht an atlas.architecture.saveReport; der Server
///   schreibt HTML oder Markdown nach der Endung, „Stand speichern …“ (#1121)
///   ebenso den Stand als .json.
/// - Vergleich (#1121): Ohne Wahl vergleicht der Server mit
///   architecture.baseline; „Vergleichen mit …“ setzt den Stand für diese
///   Sitzung ("compareWith"), „Vergleich aufheben“ schaltet ihn ab ("compare":
///   false). Beides gilt auch für gespeicherte Berichte.
/// - „Teilsysteme neu benennen“ (#1367, Menü „Teilsysteme ▾“) schickt einmal
///   "renameSubsystems": Der Server rechnet ohne Angleichung an den vorigen
///   Stand.
/// - Doppelklick öffnet die Unit bzw. springt zum uses-Eintrag; Strg+Doppelklick
///   auf eine Unit zeigt sie im Fenster „Unit-Beziehungen“ (#593) über
///   OnUnitRelations der Dienste.
/// - ShowRanking (Befehl „Teuerste Units bei interface-Änderungen“, #554)
///   zeigt das Fenster auf „Zentrale Units“, sortiert nach „gesamt abhängig“
///   (RecompileCount des Uses-Graphen).
/// - architecture.enabled aus schließt das Fenster.
/// - ShowRoute (#1117) zeigt das Fenster mit einem Weg aus „Weg zwischen
///   Symbolen“ auf der Karte; fehlen die Daten noch, wird erst gerechnet und
///   der Weg danach markiert.
/// Den Server erreicht der Dienst über AServices.Run, damit er die
/// Zusammensetzung des Plugins nicht kennen muss. Der Dienst gehört der Shell;
/// sein Destruktor gibt das Fenster frei. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Analysis.Architecture.Contract,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame,
  Atlas.IDE.Analysis.Architecture.Hosting.Window;

type
  /// <summary>Befehl des Servers im Hintergrund (wie TAtlasCodeInsightManager.RunCommandAsync); ADone bekommt
  /// die Antwort ('' bei Fehler oder Zeitlimit). False = nicht gestartet (kein Server).</summary>
  TAtlasArchitectureRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>architecture.grouping aus settings.json: Feinheit und ob der Regler sichtbar ist (#1366).</summary>
  TAtlasArchitectureGroupingRead = reference to procedure(out AResolution: Double; out AShowSlider: Boolean);

  /// <summary>Dienste, die die Shell füllt (#3093).</summary>
  TAtlasArchitectureServices = record
    Run: TAtlasArchitectureRun;
    /// <summary>Argumente und Antworten der Befehle.</summary>
    Protocol: IAtlasArchitectureProtocol;
    ReadGrouping: TAtlasArchitectureGroupingRead;
    /// <summary>Feinheit nach settings.json schreiben; eine unlesbare Datei bleibt unangetastet.</summary>
    SaveResolution: TProc<Double>;
    /// <summary>Strg+Doppelklick auf eine Unit (#593): zeigt ihre Beziehungen.</summary>
    OnUnitRelations: TProc<string>;
  end;

  /// <summary>Dienst zum Fenster „Atlas-Architektur“; gehört der Shell.</summary>
  TAtlasIdeArchitecture = class
  private
    FServices: TAtlasArchitectureServices;
    /// <summary>Andockfenster; lebt so lange wie dieses Objekt.</summary>
    FWindow: TAtlasIdeArchitectureWindow;
    /// <summary>Gilt, solange dieses Objekt lebt: Nachgereichtes und Antworten prüfen es.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Eine Anfrage läuft (Antwort steht aus).</summary>
    FPending: Boolean;
    /// <summary>Die Einstellungen haben sich geändert, während das Fenster versteckt war: beim Zeigen neu rechnen.
    /// </summary>
    FStale: Boolean;
    /// <summary>Liest Antworten im Hintergrund: Die Karte großer Projektgruppen hielte sonst die IDE an.</summary>
    FJobs: TAtlasBackgroundJobs;
    FScope: string;
    FIncludeLibrary: Boolean;
    /// <summary>Feinheit γ aus architecture.grouping.resolution (#1366).</summary>
    FResolution: Double;
    FShowResolution: Boolean;
    /// <summary>Gewählter Stand ("compareWith"); '' = architecture.baseline bzw. keiner.</summary>
    FCompareWith: string;
    /// <summary>False nach „Vergleich aufheben“.</summary>
    FCompare: Boolean;
    /// <summary>Weg (#1117), der nach der nächsten Antwort markiert wird; nil = keiner.</summary>
    FRoute: TArray<string>;
    /// <summary>Nächste Anfrage ohne Angleichung an den vorigen Stand („Teilsysteme neu benennen“, #1367).
    /// </summary>
    FRename: Boolean;
    /// <summary>Verbindet einen neuen Frame mit diesem Dienst.</summary>
    procedure Wire(AFrame: TAtlasArchitectureFrame);
    /// <summary>Knöpfe Aktualisieren, Speichern und Vergleichen.</summary>
    procedure WireCommands(AFrame: TAtlasArchitectureFrame);
    /// <summary>Umfang, Bibliotheks-Units, Feinheit und „Teilsysteme neu benennen“.</summary>
    procedure WireOptions(AFrame: TAtlasArchitectureFrame);
    /// <summary>Antwort auf die Anfrage ARequest im Hauptthread zeigen.</summary>
    procedure ShowAnswer(ARequest: Integer; AParsed, AEnabled: Boolean; const AModel: TAtlasArchitectureModel);
    /// <summary>Empfänger der Antwort auf die Anfrage ARequest; liest sie im Hintergrund.</summary>
    function AnswerHandler(ARequest: Integer): TProc<string>;
    /// <summary>Umfang im Fenster geändert: speichern und neu rechnen.</summary>
    procedure ChangeScope(const AScope: string);
    /// <summary>„Bibliotheks-Units“ im Fenster geändert: speichern und neu rechnen.</summary>
    procedure ChangeLibrary(AValue: Boolean);
    /// <summary>Feinheit im Fenster geändert: speichern und neu rechnen.</summary>
    procedure ChangeResolution(AValue: Double);
    /// <summary>architecture.grouping aus settings.json lesen; True, wenn sich die Feinheit geändert hat.</summary>
    function ReadGrouping: Boolean;
    /// <summary>Optionen der nächsten Anfrage.</summary>
    function Options: TAtlasArchitectureOptions;
    /// <summary>Mit dem Stand AFileName vergleichen; nichts bei ''.</summary>
    procedure CompareWith(const AFileName: string);
    /// <summary>Vergleich abschalten.</summary>
    procedure ClearComparison;
    /// <summary>Einmal ohne Angleichung an den vorigen Stand rechnen (#1367).</summary>
    procedure RenameSubsystems;
    /// <summary>Für das aktive Projekt neu rechnen lassen.</summary>
    procedure Refresh;
    /// <summary>Rechnen, wenn das Fenster noch nichts zeigt und keine Anfrage läuft.</summary>
    procedure EnsureData;
    /// <summary>Bericht bzw. Stand nach AFileName schreiben lassen.</summary>
    procedure Save(const AFileName: string);
    /// <summary>Wartenden Weg markieren; nichts ohne Weg oder Daten.</summary>
    procedure ApplyRoute;
  public
    /// <summary>Meldet das Fenster bei der IDE an; rechnet erst, wenn es zu sehen ist.</summary>
    constructor Create(const AServices: TAtlasArchitectureServices);
    /// <summary>Gibt das Fenster frei; laufende Antworten fallen weg.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen; nichts, solange architecture.enabled aus ist.</summary>
    procedure ShowWindow;
    /// <summary>Fenster auf „Zentrale Units“ nach „gesamt abhängig“ absteigend (#554).</summary>
    procedure ShowRanking;
    /// <summary>Fenster zeigen und die Units AUnits (Reihenfolge des Wegs) als Weg markieren (#1117); False,
    /// solange architecture.enabled aus ist.</summary>
    function ShowRoute(const AUnits: TArray<string>): Boolean;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf Fenster und Karte an.</summary>
    procedure ThemeChanged;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>Große Projektgruppen brauchen beim ersten Mal einige Sekunden (Index, Fundstellen).</summary>
  cTimeoutMs = 120000;

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.ArchitectureEnabled and not TAtlasGuard.Disabled(TAtlasFeature.Architecture);
end;

{ TAtlasIdeArchitecture }

constructor TAtlasIdeArchitecture.Create(const AServices: TAtlasArchitectureServices);
begin
  inherited Create;
  FServices := AServices;
  FAlive := TAtlasRequestAlive.Create;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Architecture);
  FCompare := True;
  FScope := TAtlasSettings.Current.ArchitectureScope;
  FIncludeLibrary := TAtlasSettings.Current.ArchitectureIncludeLibraryUnits;
  ReadGrouping;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  FWindow := TAtlasIdeArchitectureWindow.Create(
    procedure(AFrame: TAtlasArchitectureFrame)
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

destructor TAtlasIdeArchitecture.Destroy;
var
  mFrame: TAtlasArchitectureFrame;
begin
  // Antworten, die noch unterwegs sind, fallen weg.
  FAlive.Kill;
  Inc(FRequest);
  FreeAndNil(FJobs);
  mFrame := nil;
  if FWindow <> nil then
  begin
    mFrame := FWindow.ExistingFrame;
  end;
  if mFrame <> nil then
  begin
    mFrame.OnRefresh := nil;
    mFrame.OnSave := nil;
    mFrame.OnSaveState := nil;
    mFrame.OnCompare := nil;
    mFrame.OnClearComparison := nil;
    mFrame.OnScopeChanged := nil;
    mFrame.OnLibraryChanged := nil;
    mFrame.OnResolutionChanged := nil;
    mFrame.OnRenameSubsystems := nil;
    mFrame.OnOpenUnit := nil;
    mFrame.OnOpenLocation := nil;
    mFrame.OnUnitRelations := nil;
  end;
  FreeAndNil(FWindow);
  inherited Destroy;
end;

procedure TAtlasIdeArchitecture.Wire(AFrame: TAtlasArchitectureFrame);
var
  mAlive: IAtlasRequestAlive;
begin
  AFrame.ScopeValue := FScope;
  AFrame.IncludeLibrary := FIncludeLibrary;
  AFrame.ResolutionValue := FResolution;
  AFrame.ShowResolution := FShowResolution;
  WireCommands(AFrame);
  WireOptions(AFrame);
  AFrame.OnOpenUnit :=
    procedure(AFileName: string)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, 0, 0);
    end;
  AFrame.OnOpenLocation :=
    procedure(AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine - 1, ACharacter - 1);
    end;
  AFrame.OnUnitRelations :=
    procedure(AFileName: string)
    begin
      if Assigned(FServices.OnUnitRelations) then
      begin
        FServices.OnUnitRelations(AFileName);
      end
      else
      begin
        TAtlasIdeNavigation.GoToLocation(AFileName, 0, 0);
      end;
    end;
  mAlive := FAlive;
  // Vom Desktop wiederhergestellt: rechnen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
  TAtlasMainThread.Queue(TAtlasFeature.Architecture,
    procedure
    begin
      if mAlive.Alive and Active and FWindow.Visible then
      begin
        EnsureData;
      end;
    end);
end;

procedure TAtlasIdeArchitecture.WireCommands(AFrame: TAtlasArchitectureFrame);
begin
  AFrame.OnRefresh :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Architecture,
        procedure
        begin
          Refresh;
        end);
    end;
  AFrame.OnSave :=
    procedure(AFileName: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Architecture,
        procedure
        begin
          Save(AFileName);
        end);
    end;
  // Der Server unterscheidet Bericht und Stand an der Endung.
  AFrame.OnSaveState := AFrame.OnSave;
  AFrame.OnCompare :=
    procedure(AFileName: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Architecture,
        procedure
        begin
          CompareWith(AFileName);
        end);
    end;
  AFrame.OnClearComparison :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Architecture,
        procedure
        begin
          ClearComparison;
        end);
    end;
end;

procedure TAtlasIdeArchitecture.WireOptions(AFrame: TAtlasArchitectureFrame);
begin
  AFrame.OnScopeChanged :=
    procedure(AScope: string)
    begin
      ChangeScope(AScope);
    end;
  AFrame.OnLibraryChanged :=
    procedure(AValue: Boolean)
    begin
      ChangeLibrary(AValue);
    end;
  AFrame.OnResolutionChanged :=
    procedure(AValue: Double)
    begin
      TAtlasGuard.Run(TAtlasFeature.Architecture,
        procedure
        begin
          ChangeResolution(AValue);
        end);
    end;
  AFrame.OnRenameSubsystems :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Architecture,
        procedure
        begin
          RenameSubsystems;
        end);
    end;
end;

procedure TAtlasIdeArchitecture.ShowAnswer(ARequest: Integer; AParsed, AEnabled: Boolean;
  const AModel: TAtlasArchitectureModel);
var
  mCurrent: TAtlasArchitectureFrame;
begin
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  FPending := False;
  mCurrent := FWindow.ExistingFrame;
  if mCurrent = nil then
  begin
    Exit;
  end;
  if not AParsed then
  begin
    mCurrent.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureFailed), False);
  end
  else if not AEnabled then
  begin
    mCurrent.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureDisabled), False);
  end
  else
  begin
    mCurrent.SetModel(AModel);
    ApplyRoute;
  end;
end;

function TAtlasIdeArchitecture.AnswerHandler(ARequest: Integer): TProc<string>;
var
  mProtocol: IAtlasArchitectureProtocol;
  mAlive: IAtlasRequestAlive;
begin
  // Die Antwort kann nach dem Abmelden kommen: Protokoll und Lebenszeichen festhalten.
  mAlive := FAlive;
  mProtocol := FServices.Protocol;
  Result :=
    procedure(AAnswer: string)
    var
      mModel: TAtlasArchitectureModel;
      mEnabled, mParsed: Boolean;
    begin
      // Der Host liefert im Hauptthread; nach dem Abmelden gibt es Self nicht mehr.
      if not mAlive.Alive then
      begin
        Exit;
      end;
      mParsed := False;
      mEnabled := False;
      FJobs.RunAndDeliver(
        procedure
        begin
          mParsed := mProtocol.Parse(AAnswer, mModel, mEnabled);
        end,
        procedure
        begin
          if mAlive.Alive then
          begin
            ShowAnswer(ARequest, mParsed, mEnabled, mModel);
          end;
        end);
    end;
end;

procedure TAtlasIdeArchitecture.ChangeScope(const AScope: string);
var
  mNext: TAtlasPluginSettings;
begin
  FScope := AScope;
  mNext := TAtlasSettings.Stored;
  mNext.ArchitectureScope := AScope;
  TAtlasSettings.Update(mNext);
  Refresh;
end;

procedure TAtlasIdeArchitecture.ChangeLibrary(AValue: Boolean);
var
  mNext: TAtlasPluginSettings;
begin
  FIncludeLibrary := AValue;
  mNext := TAtlasSettings.Stored;
  mNext.ArchitectureIncludeLibraryUnits := AValue;
  TAtlasSettings.Update(mNext);
  Refresh;
end;

procedure TAtlasIdeArchitecture.ChangeResolution(AValue: Double);
begin
  FResolution := TAtlasArchResolution.Clamp(AValue);
  // Benutzereinstellung wie der Server (settings.json): Bericht, --architecture und get_architecture nehmen
  // denselben Wert. Eine unlesbare Datei bleibt unangetastet; der Wert gilt dann für diese Sitzung.
  if Assigned(FServices.SaveResolution) then
  begin
    FServices.SaveResolution(FResolution);
  end;
  Refresh;
end;

function TAtlasIdeArchitecture.ReadGrouping: Boolean;
var
  mResolution: Double;
begin
  mResolution := 1;
  FShowResolution := True;
  if Assigned(FServices.ReadGrouping) then
  begin
    FServices.ReadGrouping(mResolution, FShowResolution);
  end;
  Result := not TAtlasArchResolution.Same(mResolution, FResolution);
  FResolution := mResolution;
end;

function TAtlasIdeArchitecture.Options: TAtlasArchitectureOptions;
begin
  Result := TAtlasArchitectureOptions.Create(FScope, FIncludeLibrary);
  Result.CompareWith := FCompareWith;
  Result.Compare := FCompare;
  Result.Resolution := FResolution;
  Result.RenameSubsystems := FRename;
end;

procedure TAtlasIdeArchitecture.CompareWith(const AFileName: string);
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  FCompareWith := AFileName;
  FCompare := True;
  Refresh;
end;

procedure TAtlasIdeArchitecture.ClearComparison;
begin
  FCompareWith := '';
  FCompare := False;
  Refresh;
end;

procedure TAtlasIdeArchitecture.RenameSubsystems;
begin
  FRename := True;
  Refresh;
end;

procedure TAtlasIdeArchitecture.Refresh;
var
  mFrame: TAtlasArchitectureFrame;
  mUri, mArguments: string;
  mRequest: Integer;
begin
  mFrame := FWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if not TAtlasIdeFiles.ActiveProjectUri(mUri) then
  begin
    mFrame.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoProject), False);
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  FPending := True;
  mFrame.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureLoading), True);
  mArguments := FServices.Protocol.Arguments(mUri, Options);
  FStale := False;
  // Neu benennen gilt einmal; der Server legt das Ergebnis als vorigen Stand ab (#1367).
  FRename := False;
  if not FServices.Run(cAtlasArchitectureCommand, mArguments, cTimeoutMs, AnswerHandler(mRequest)) then
  begin
    FPending := False;
    // Nichts gerechnet: beim nächsten Zeigen noch einmal versuchen.
    FStale := True;
    mFrame.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoServer), True);
  end;
end;

procedure TAtlasIdeArchitecture.EnsureData;
var
  mFrame: TAtlasArchitectureFrame;
begin
  mFrame := FWindow.ExistingFrame;
  if (mFrame <> nil) and (FStale or (not mFrame.HasModel and not FPending)) then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeArchitecture.Save(const AFileName: string);
var
  mFrame: TAtlasArchitectureFrame;
  mUri: string;
  mProtocol: IAtlasArchitectureProtocol;
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  mFrame := FWindow.ExistingFrame;
  if (mFrame = nil) or (AFileName = '') then
  begin
    Exit;
  end;
  if not TAtlasIdeFiles.ActiveProjectUri(mUri) then
  begin
    mFrame.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoProject), True);
    Exit;
  end;
  mProtocol := FServices.Protocol;
  if not FServices.Run(cAtlasArchitectureSaveCommand, mProtocol.SaveArguments(mUri, AFileName, Options),
    cTimeoutMs,
    procedure(AAnswer: string)
    var
      Saved: string;
    begin
      Saved := mProtocol.SavedFile(AAnswer);
      TAtlasMainThread.Queue(TAtlasFeature.Architecture,
        procedure
        var
          Current: TAtlasArchitectureFrame;
        begin
          if not mAlive.Alive then
          begin
            Exit;
          end;
          Current := FWindow.ExistingFrame;
          if Current = nil then
          begin
            Exit;
          end;
          if Saved <> '' then
          begin
            Current.SetMessage(TAtlasArchitectureStrings.Fmt(TAtlasArchitectureTextId.ArchitectureSaved, [Saved]),
              True);
          end
          else
          begin
            Current.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureFailed), True);
          end;
        end);
    end) then
  begin
    mFrame.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoServer), True);
  end;
end;

procedure TAtlasIdeArchitecture.ApplyRoute;
var
  mFrame: TAtlasArchitectureFrame;
  mUnits, mEdges: TArray<Integer>;
begin
  mFrame := FWindow.ExistingFrame;
  if (Length(FRoute) = 0) or (mFrame = nil) or not mFrame.HasModel then
  begin
    Exit;
  end;
  if mFrame.Model.RouteOf(FRoute, mUnits, mEdges) then
  begin
    mFrame.Map.State.ShowRoute(mUnits, mEdges);
  end
  else
  begin
    mFrame.Map.State.ClearPath;
  end;
  FRoute := nil;
  // Die Karte zeigen, nicht eine Tabelle.
  mFrame.Parts.Pages.ActivePageIndex := 0;
end;

procedure TAtlasIdeArchitecture.ShowWindow;
var
  mFrame: TAtlasArchitectureFrame;
begin
  if not Active then
  begin
    Exit;
  end;
  mFrame := FWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  // Beim ersten Öffnen rechnen; danach nur auf „Neu berechnen“ (die Karte bleibt stehen, während man springt).
  EnsureData;
  if mFrame.Parts.Filter.CanFocus then
  begin
    mFrame.Parts.Filter.SetFocus;
  end;
end;

procedure TAtlasIdeArchitecture.ShowRanking;
var
  mFrame: TAtlasArchitectureFrame;
begin
  ShowWindow;
  mFrame := FWindow.ExistingFrame;
  if Active and (mFrame <> nil) then
  begin
    mFrame.ShowCostRanking;
  end;
end;

function TAtlasIdeArchitecture.ShowRoute(const AUnits: TArray<string>): Boolean;
begin
  Result := Active;
  if not Result then
  begin
    Exit;
  end;
  ShowWindow;
  FRoute := AUnits;
  ApplyRoute;
end;

procedure TAtlasIdeArchitecture.ApplySettings;
var
  mFrame: TAtlasArchitectureFrame;
  mChanged: Boolean;
begin
  if not Active then
  begin
    FWindow.Hide;
    Exit;
  end;
  mChanged := (FScope <> TAtlasSettings.Current.ArchitectureScope) or
    (FIncludeLibrary <> TAtlasSettings.Current.ArchitectureIncludeLibraryUnits);
  // Feinheit und Regler (#1366) stehen in settings.json (Dialog der globalen Einstellungen).
  mChanged := ReadGrouping or mChanged;
  FScope := TAtlasSettings.Current.ArchitectureScope;
  FIncludeLibrary := TAtlasSettings.Current.ArchitectureIncludeLibraryUnits;
  mFrame := FWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFrame.ScopeValue := FScope;
  mFrame.IncludeLibrary := FIncludeLibrary;
  mFrame.ResolutionValue := FResolution;
  mFrame.ShowResolution := FShowResolution;
  // Umfang oder Bibliotheks-Units auf der Optionsseite geändert: neu rechnen, solange das Fenster offen ist.
  FStale := FStale or mChanged;
  if FStale and FWindow.Visible then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeArchitecture.ThemeChanged;
var
  mFrame: TAtlasArchitectureFrame;
begin
  FWindow.ApplyTheme;
  mFrame := FWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Map.Invalidate;
  end;
end;

class function TAtlasIdeArchitecture.Enabled: Boolean;
begin
  Result := Active;
end;

end.
