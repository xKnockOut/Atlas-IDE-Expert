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
///   OnUnitRelations, das die Zusammensetzung setzt.
/// - ShowRanking (Befehl „Teuerste Units bei interface-Änderungen“, #554)
///   zeigt das Fenster auf „Zentrale Units“, sortiert nach „gesamt abhängig“
///   (RecompileCount des Uses-Graphen).
/// - architecture.enabled aus schließt das Fenster.
/// - ShowRoute (#1117) zeigt das Fenster mit einem Weg aus „Weg zwischen
///   Symbolen“ auf der Karte; fehlen die Daten noch, wird erst gerechnet und
///   der Weg danach markiert.
/// Den Server erreicht der Dienst über AServices.Run (Install), damit er die
/// Zusammensetzung des Plugins nicht kennen muss. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Analysis.Architecture.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Analysis.Architecture.Contract;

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
  end;

  TAtlasIdeArchitecture = class
  private class var
    FState: TObject;
  public class var
    /// <summary>Strg+Doppelklick auf eine Unit (#593); setzt die Zusammensetzung des Plugins.</summary>
    OnUnitRelations: TProc<string>;
  public
    /// <summary>Richtet den Dienst mit den Diensten AServices ein (ein früherer Stand wird freigegeben).</summary>
    class procedure Install(const AServices: TAtlasArchitectureServices); static;
    /// <summary>Gibt Zustand und Fenster frei und löst den Rückruf OnUnitRelations.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen; nichts, solange architecture.enabled aus ist.</summary>
    class procedure ShowWindow; static;
    /// <summary>Fenster auf „Zentrale Units“ nach „gesamt abhängig“ absteigend (#554).</summary>
    class procedure ShowRanking; static;
    /// <summary>Fenster zeigen und die Units AUnits (Reihenfolge des Wegs) als Weg markieren (#1117); False,
    /// solange architecture.enabled aus ist.</summary>
    class function ShowRoute(const AUnits: TArray<string>): Boolean; static;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf Fenster und Karte an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Analysis.Architecture.Hosting.ModelView,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Analysis.Architecture.Hosting.Texts,
  Atlas.IDE.Analysis.Architecture.Hosting.Frame,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Analysis.Architecture.Hosting.Window,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>Große Projektgruppen brauchen beim ersten Mal einige Sekunden (Index, Fundstellen).</summary>
  cTimeoutMs = 120000;

type
  TArchitectureState = class
  private
    FRun: TAtlasArchitectureRun;
    FServices: TAtlasArchitectureServices;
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
    procedure Wire(AFrame: TAtlasArchitectureFrame);
    /// <summary>Knöpfe Aktualisieren, Speichern und Vergleichen.</summary>
    procedure WireCommands(AFrame: TAtlasArchitectureFrame);
    /// <summary>Umfang, Bibliotheks-Units, Feinheit und „Teilsysteme neu benennen“.</summary>
    procedure WireOptions(AFrame: TAtlasArchitectureFrame);
    /// <summary>Antwort auf die Anfrage ARequest im Hauptthread zeigen.</summary>
    procedure ShowAnswer(ARequest: Integer; AParsed, AEnabled: Boolean; const AModel: TAtlasArchitectureModel);
    function AnswerHandler(ARequest: Integer): TProc<string>;
    procedure ChangeScope(const AScope: string);
    procedure ChangeLibrary(AValue: Boolean);
    procedure ChangeResolution(AValue: Double);
    /// <summary>architecture.grouping aus settings.json lesen; True, wenn sich die Feinheit geändert hat.</summary>
    function ReadGrouping: Boolean;
    function Options: TAtlasArchitectureOptions;
    procedure CompareWith(const AFileName: string);
    procedure ClearComparison;
    procedure RenameSubsystems;
  public
    constructor Create(const AServices: TAtlasArchitectureServices);
    destructor Destroy; override;
    procedure Refresh;
    /// <summary>Rechnen, wenn das Fenster noch nichts zeigt und keine Anfrage läuft.</summary>
    procedure EnsureData;
    procedure Save(const AFileName: string);
    procedure ApplySettings;
    /// <summary>Weg auf der Karte markieren, sobald Daten da sind.</summary>
    procedure ShowRoute(const AUnits: TArray<string>);
    /// <summary>Wartenden Weg markieren; nichts ohne Weg oder Daten.</summary>
    procedure ApplyRoute;
  end;

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.ArchitectureEnabled and not TAtlasGuard.Disabled(TAtlasFeature.Architecture);
end;

{ TArchitectureState }

constructor TArchitectureState.Create(const AServices: TAtlasArchitectureServices);
begin
  inherited Create;
  FServices := AServices;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Architecture);
  FRun := AServices.Run;
  FCompare := True;
  FScope := TAtlasSettings.Current.ArchitectureScope;
  FIncludeLibrary := TAtlasSettings.Current.ArchitectureIncludeLibraryUnits;
  ReadGrouping;
  TAtlasIdeArchitectureWindow.OnFrame :=
    procedure(AFrame: TAtlasArchitectureFrame)
    begin
      Wire(AFrame);
    end;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  TAtlasIdeArchitectureWindow.Prepare;
  // Das Fenster gab es schon (Paket neu geladen): neu verdrahten.
  if TAtlasIdeArchitectureWindow.ExistingFrame <> nil then
  begin
    Wire(TAtlasIdeArchitectureWindow.ExistingFrame);
  end;
end;

destructor TArchitectureState.Destroy;
var
  mFrame: TAtlasArchitectureFrame;
begin
  // Antworten, die noch unterwegs sind, finden FState nicht mehr und fallen weg.
  Inc(FRequest);
  FreeAndNil(FJobs);
  TAtlasIdeArchitectureWindow.OnFrame := nil;
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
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
  inherited Destroy;
end;

procedure TArchitectureState.Wire(AFrame: TAtlasArchitectureFrame);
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
      if Assigned(TAtlasIdeArchitecture.OnUnitRelations) then
      begin
        TAtlasIdeArchitecture.OnUnitRelations(AFileName);
      end
      else
      begin
        TAtlasIdeNavigation.GoToLocation(AFileName, 0, 0);
      end;
    end;
  // Vom Desktop wiederhergestellt: rechnen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
  TAtlasMainThread.Queue(TAtlasFeature.Architecture,
    procedure
    begin
      if (TAtlasIdeArchitecture.FState = Self) and Active and TAtlasIdeArchitectureWindow.Visible then
      begin
        EnsureData;
      end;
    end);
end;

procedure TArchitectureState.WireCommands(AFrame: TAtlasArchitectureFrame);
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

procedure TArchitectureState.WireOptions(AFrame: TAtlasArchitectureFrame);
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

procedure TArchitectureState.ShowAnswer(ARequest: Integer; AParsed, AEnabled: Boolean;
  const AModel: TAtlasArchitectureModel);
var
  mCurrent: TAtlasArchitectureFrame;
begin
  if (TAtlasIdeArchitecture.FState <> Self) or (ARequest <> FRequest) then
  begin
    Exit;
  end;
  FPending := False;
  mCurrent := TAtlasIdeArchitectureWindow.ExistingFrame;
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

function TArchitectureState.AnswerHandler(ARequest: Integer): TProc<string>;
var
  mProtocol: IAtlasArchitectureProtocol;
begin
  // Die Antwort kann nach dem Abmelden kommen: das Protokoll festhalten, nicht Self.
  mProtocol := FServices.Protocol;
  Result :=
    procedure(AAnswer: string)
    var
      mModel: TAtlasArchitectureModel;
      mEnabled, mParsed: Boolean;
    begin
      // Der Host liefert im Hauptthread; nach dem Abmelden gibt es Self nicht mehr.
      if TAtlasIdeArchitecture.FState <> Self then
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
          ShowAnswer(ARequest, mParsed, mEnabled, mModel);
        end);
    end;
end;

procedure TArchitectureState.ChangeScope(const AScope: string);
var
  mNext: TAtlasPluginSettings;
begin
  FScope := AScope;
  mNext := TAtlasSettings.Stored;
  mNext.ArchitectureScope := AScope;
  TAtlasSettings.Update(mNext);
  Refresh;
end;

procedure TArchitectureState.ChangeLibrary(AValue: Boolean);
var
  mNext: TAtlasPluginSettings;
begin
  FIncludeLibrary := AValue;
  mNext := TAtlasSettings.Stored;
  mNext.ArchitectureIncludeLibraryUnits := AValue;
  TAtlasSettings.Update(mNext);
  Refresh;
end;

procedure TArchitectureState.ChangeResolution(AValue: Double);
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

function TArchitectureState.ReadGrouping: Boolean;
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

function TArchitectureState.Options: TAtlasArchitectureOptions;
begin
  Result := TAtlasArchitectureOptions.Create(FScope, FIncludeLibrary);
  Result.CompareWith := FCompareWith;
  Result.Compare := FCompare;
  Result.Resolution := FResolution;
  Result.RenameSubsystems := FRename;
end;

procedure TArchitectureState.CompareWith(const AFileName: string);
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  FCompareWith := AFileName;
  FCompare := True;
  Refresh;
end;

procedure TArchitectureState.ClearComparison;
begin
  FCompareWith := '';
  FCompare := False;
  Refresh;
end;

procedure TArchitectureState.RenameSubsystems;
begin
  FRename := True;
  Refresh;
end;

procedure TArchitectureState.Refresh;
var
  mFrame: TAtlasArchitectureFrame;
  mUri, mArguments: string;
  mRequest: Integer;
begin
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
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
  if not FRun(cAtlasArchitectureCommand, mArguments, cTimeoutMs, AnswerHandler(mRequest)) then
  begin
    FPending := False;
    // Nichts gerechnet: beim nächsten Zeigen noch einmal versuchen.
    FStale := True;
    mFrame.SetMessage(TAtlasArchitectureStrings.Text(TAtlasArchitectureTextId.ArchitectureNoServer), True);
  end;
end;

procedure TArchitectureState.EnsureData;
var
  mFrame: TAtlasArchitectureFrame;
begin
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
  if (mFrame <> nil) and (FStale or (not mFrame.HasModel and not FPending)) then
  begin
    Refresh;
  end;
end;

procedure TArchitectureState.Save(const AFileName: string);
var
  mFrame: TAtlasArchitectureFrame;
  mUri: string;
  mProtocol: IAtlasArchitectureProtocol;
begin
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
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
  if not FRun(cAtlasArchitectureSaveCommand, mProtocol.SaveArguments(mUri, AFileName, Options),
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
          if TAtlasIdeArchitecture.FState <> Self then
          begin
            Exit;
          end;
          Current := TAtlasIdeArchitectureWindow.ExistingFrame;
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

procedure TArchitectureState.ApplySettings;
var
  mFrame: TAtlasArchitectureFrame;
  mChanged: Boolean;
begin
  mChanged := (FScope <> TAtlasSettings.Current.ArchitectureScope) or
    (FIncludeLibrary <> TAtlasSettings.Current.ArchitectureIncludeLibraryUnits);
  // Feinheit und Regler (#1366) stehen in settings.json (Dialog der globalen Einstellungen).
  mChanged := ReadGrouping or mChanged;
  FScope := TAtlasSettings.Current.ArchitectureScope;
  FIncludeLibrary := TAtlasSettings.Current.ArchitectureIncludeLibraryUnits;
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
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
  if FStale and TAtlasIdeArchitectureWindow.Visible then
  begin
    Refresh;
  end;
end;

procedure TArchitectureState.ShowRoute(const AUnits: TArray<string>);
begin
  FRoute := AUnits;
  ApplyRoute;
end;

procedure TArchitectureState.ApplyRoute;
var
  mFrame: TAtlasArchitectureFrame;
  mUnits, mEdges: TArray<Integer>;
begin
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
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

{ TAtlasIdeArchitecture }

class procedure TAtlasIdeArchitecture.Install(const AServices: TAtlasArchitectureServices);
begin
  FreeAndNil(FState);
  FState := TArchitectureState.Create(AServices);
end;

class procedure TAtlasIdeArchitecture.Uninstall;
begin
  OnUnitRelations := nil;
  FreeAndNil(FState);
  TAtlasIdeArchitectureWindow.Release;
end;

class procedure TAtlasIdeArchitecture.ShowWindow;
var
  mFrame: TAtlasArchitectureFrame;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeArchitectureWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  // Beim ersten Öffnen rechnen; danach nur auf „Neu berechnen“ (die Karte bleibt stehen, während man springt).
  TArchitectureState(FState).EnsureData;
  if mFrame.Parts.Filter.CanFocus then
  begin
    mFrame.Parts.Filter.SetFocus;
  end;
end;

class procedure TAtlasIdeArchitecture.ShowRanking;
var
  mFrame: TAtlasArchitectureFrame;
begin
  ShowWindow;
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
  if (FState <> nil) and Active and (mFrame <> nil) then
  begin
    mFrame.ShowCostRanking;
  end;
end;

class function TAtlasIdeArchitecture.ShowRoute(const AUnits: TArray<string>): Boolean;
begin
  Result := (FState <> nil) and Active;
  if not Result then
  begin
    Exit;
  end;
  ShowWindow;
  TArchitectureState(FState).ShowRoute(AUnits);
end;

class procedure TAtlasIdeArchitecture.ApplySettings;
begin
  if FState = nil then
  begin
    Exit;
  end;
  if not Active then
  begin
    TAtlasIdeArchitectureWindow.Hide;
    Exit;
  end;
  TArchitectureState(FState).ApplySettings;
end;

class procedure TAtlasIdeArchitecture.ThemeChanged;
var
  mFrame: TAtlasArchitectureFrame;
begin
  TAtlasIdeArchitectureWindow.ApplyTheme;
  mFrame := TAtlasIdeArchitectureWindow.ExistingFrame;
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
