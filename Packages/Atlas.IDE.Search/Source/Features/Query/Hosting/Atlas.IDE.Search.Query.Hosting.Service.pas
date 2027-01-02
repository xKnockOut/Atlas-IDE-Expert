/// <summary>Fenster „Atlas-Abfrage“ in der IDE: Katalog, Ausführen, Abbrechen, Symbolnamen und Speichern als
/// Regel.</summary>
/// <remarks>
/// Fenster „Atlas-Abfrage“ (#1351) in der IDE:
/// - ShowWindow zeigt das Fenster (Ansicht › Atlas › Abfrage, Befehlspalette
///   Atlas.Query) und holt den Katalog (atlas/queryCatalog: Mengen, Felder,
///   Prädikate, gespeicherte Abfragen des aktiven Projekts) für die
///   Vervollständigung und die Auswahl.
/// - „Ausführen“ schickt atlas/query für das aktive Projekt im Hintergrund an
///   den laufenden Server (ARequest, abbrechbar). „Abbrechen“ meldet den Abbruch
///   über $/cancelRequest; eine Antwort, die nach einer neueren Anfrage oder nach
///   dem Abbruch kommt, fällt weg. Die Laufzeit des Servers steht in der
///   Statuszeile.
/// - Symbolnamen für die Vervollständigung: hinter inherits, implements, calls
///   und has attribute aus der Symbolsuche des Servers (ASymbols, kurzes
///   Zeitlimit), hinter uses die Units des aktiven Projekts.
/// - Doppelklick springt zur Deklaration.
/// - „Als Regel speichern …“ fragt Name, Beschreibung und Meldung und schreibt
///   den Eintrag nach queries in atlas.json des aktiven Projekts (failIfAny,
///   severity warning; ein Eintrag gleichen Namens wird ersetzt). Der Server
///   liest die Datei neu; danach meldet die Regel query:&lt;name&gt; Befunde.
/// - query.enabled aus (oder die Absturzsicherung „Code-Abfragen“): Enabled =
///   False, das Fenster schließt, Menü und Palette blenden den Befehl aus.
/// Den Server erreicht der Dienst über ARequest (Konstruktor), damit er die
/// Zusammensetzung des Plugins nicht kennen muss. Der Dienst gehört der Shell;
/// nach der Freigabe erreicht keine Antwort mehr das Fenster. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Search.Query.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Search.Query.Contract,
  Atlas.IDE.Search.Query.Hosting.Frame,
  Atlas.IDE.Search.Query.Hosting.Window;

type
  /// <summary>Anfrage AMethod (Parameter als JSON-Objekt) im Hintergrund an den laufenden Server, abbrechbar über
  /// ACancelled (aus dem Hintergrund gefragt); ADone im Hauptthread mit der Antwort als JSON-Text ('' bei Fehler,
  /// Abbruch oder Zeitlimit). False = nicht gestartet (kein Server).</summary>
  TAtlasCodeQueryRequest = reference to function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
    const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;

  /// <summary>Ablauf des Fensters „Atlas-Abfrage“: verdrahtet den Frame, fragt den Server und speichert Regeln.
  /// </summary>
  TAtlasIdeCodeQuery = class
  private
    FRequest: TAtlasCodeQueryRequest;
    FSymbols: TAtlasCodeQuerySymbols;
    FModel: IAtlasQueryModel;
    FProject: TAtlasQueryProjectFile;
    FWindow: TAtlasIdeCodeQueryWindow;
    // Gilt bis zur Freigabe; Eingereihtes prüft sie zuerst.
    FAlive: IAtlasRequestAlive;
    // Laufende Anfrage; jede neue, ein Abbruch und die Freigabe beenden sie. Der Hintergrund fragt nur diese Marke
    // ab, nicht das Objekt, das freigegeben sein kann.
    FRun: IAtlasRequestAlive;
    // Letzte Katalog-Anfrage; ältere Antworten fallen weg.
    FCatalogRun: IAtlasRequestAlive;
    /// <summary>Verbindet die Ereignisse von AFrame mit diesem Ablauf.</summary>
    procedure Wire(AFrame: TAtlasCodeQueryFrame);
    /// <summary>Löst die Ereignisse von AFrame; nichts ohne Frame.</summary>
    class procedure Unwire(AFrame: TAtlasCodeQueryFrame); static;
    /// <summary>Namen für die Vervollständigung hinter APredicate, die mit APrefix beginnen.</summary>
    function Symbols(const APredicate, APrefix: string): TArray<string>;
    /// <summary>Holt Mengen, Felder, Prädikate und gespeicherte Abfragen des aktiven Projekts.</summary>
    procedure LoadCatalog;
    /// <summary>Schickt AQuery für das aktive Projekt an den Server; die Antwort zeigt das Fenster.</summary>
    procedure Run(const AQuery: string);
    /// <summary>Bricht die laufende Anfrage ab und meldet es im Fenster.</summary>
    procedure Cancel;
    /// <summary>Speichert AQuery nach Rückfrage als Regel in der atlas.json des Projekts.</summary>
    procedure SaveRule(const AQuery: string);
  public
    /// <summary>ARequest: Weg zum Server; ASymbols: Namen aus der Symbolsuche (nil = keine); AModel: Logik der
    /// Abfrage; AProject: atlas.json des Projekts.</summary>
    constructor Create(const ARequest: TAtlasCodeQueryRequest; const ASymbols: TAtlasCodeQuerySymbols;
      const AModel: IAtlasQueryModel; const AProject: TAtlasQueryProjectFile);
    /// <summary>Bricht Anfragen ab, löst die Ereignisse und gibt das Fenster frei.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen; nichts, solange query.enabled aus ist.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt geänderte Einstellungen; abgeschaltet bricht es eine Anfrage ab und schließt das
    /// Fenster.</summary>
    procedure ApplySettings;
    /// <summary>Gibt dem Fenster das aktuelle Thema.</summary>
    procedure ThemeChanged;
    /// <summary>query.enabled an und die Sicherung nicht ausgelöst.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Classes,
  System.StrUtils,
  System.JSON,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Search.Query.Hosting.Texts,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>Der Server bricht nach vier Fünfteln von requestTimeoutMs selbst ab; das hier ist nur die Grenze für
  /// eine hängende Verbindung.</summary>
  cTimeoutMs = 120000;
  cCatalogTimeoutMs = 10000;
  /// <summary>So viele Zeilen zeigt das Fenster höchstens; die Statuszeile nennt dann „n von m“.</summary>
  cLimit = 5000;
  cSeverity = 'warning';

/// <summary>Beendet die Anfrage ARun, falls es eine gibt.</summary>
procedure Stop(var ARun: IAtlasRequestAlive);
begin
  if ARun <> nil then
  begin
    ARun.Kill;
  end;
  ARun := nil;
end;

/// <summary>Abbruchfrage für die Anfrage ARun; in eigener Routine, damit der Rahmen nichts anderes festhält.
/// </summary>
function CancelledFor(const ARun: IAtlasRequestAlive): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := not ARun.Alive;
    end;
end;

/// <summary>Units des aktiven Projekts, deren Name mit APrefix beginnt (für „uses“).</summary>
function ProjectUnits(const APrefix: string): TArray<string>;
var
  mModules: IOTAModuleServices;
  mProject: IOTAProject;
  mInfo: IOTAModuleInfo;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mProject := mModules.GetActiveProject;
  if mProject = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mProject.GetModuleCount - 1 do
  begin
    mInfo := mProject.GetModule(mIndex);
    if (mInfo = nil) or not SameText(ExtractFileExt(mInfo.FileName), '.pas') then
    begin
      Continue;
    end;
    mName := ChangeFileExt(ExtractFileName(mInfo.FileName), '');
    if StartsText(APrefix, mName) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

{ TAtlasIdeCodeQuery }

constructor TAtlasIdeCodeQuery.Create(const ARequest: TAtlasCodeQueryRequest; const ASymbols: TAtlasCodeQuerySymbols;
  const AModel: IAtlasQueryModel; const AProject: TAtlasQueryProjectFile);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FRequest := ARequest;
  FSymbols := ASymbols;
  FModel := AModel;
  FProject := AProject;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  FWindow := TAtlasIdeCodeQueryWindow.Create(
    procedure(AFrame: TAtlasCodeQueryFrame)
    begin
      Wire(AFrame);
    end);
end;

destructor TAtlasIdeCodeQuery.Destroy;
begin
  // Laufende Anfragen brechen ab; Antworten, die noch unterwegs sind, fallen weg.
  Stop(FAlive);
  Stop(FRun);
  Stop(FCatalogRun);
  if FWindow <> nil then
  begin
    Unwire(FWindow.QueryFrame);
  end;
  FreeAndNil(FWindow);
  inherited Destroy;
end;

class procedure TAtlasIdeCodeQuery.Unwire(AFrame: TAtlasCodeQueryFrame);
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  AFrame.Events.OnRun := nil;
  AFrame.Events.OnCancel := nil;
  AFrame.Events.OnSaveRule := nil;
  AFrame.Events.OnCopied := nil;
  AFrame.Events.OnOpenLocation := nil;
  AFrame.Events.OnSymbols := nil;
  AFrame.Events.Model := nil;
end;

procedure TAtlasIdeCodeQuery.Wire(AFrame: TAtlasCodeQueryFrame);
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  AFrame.Events.Model := FModel;
  AFrame.Events.OnRun :=
    procedure(AQuery: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Query,
        procedure
        begin
          Run(AQuery);
        end);
    end;
  AFrame.Events.OnCancel :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Query,
        procedure
        begin
          Cancel;
        end);
    end;
  AFrame.Events.OnSaveRule :=
    procedure(AQuery: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Query,
        procedure
        begin
          SaveRule(AQuery);
        end);
    end;
  AFrame.Events.OnOpenLocation :=
    procedure(AFileName: string; ALine, ACharacter: Integer)
    begin
      TAtlasIdeNavigation.GoToLocation(AFileName, ALine - 1, ACharacter - 1);
    end;
  AFrame.Events.OnSymbols :=
    function(const APredicate, APrefix: string): TArray<string>
    begin
      Result := Symbols(APredicate, APrefix);
    end;
  // Vom Desktop wiederhergestellt: Katalog holen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
  TAtlasMainThread.Queue(TAtlasFeature.Query,
    procedure
    begin
      if mAlive.Alive and Enabled and TAtlasFrameDock.IsShown(FWindow) then
      begin
        LoadCatalog;
      end;
    end);
end;

function TAtlasIdeCodeQuery.Symbols(const APredicate, APrefix: string): TArray<string>;
begin
  Result := nil;
  if APredicate = 'uses' then
  begin
    Result := ProjectUnits(APrefix);
  end
  else if Assigned(FSymbols) then
  begin
    Result := FSymbols(APredicate, APrefix);
  end;
end;

procedure TAtlasIdeCodeQuery.LoadCatalog;
var
  mUri: string;
  mRun: IAtlasRequestAlive;
begin
  if not TAtlasIdeFiles.ActiveProjectUri(mUri) then
  begin
    mUri := '';
  end;
  Stop(FCatalogRun);
  mRun := TAtlasRequestAlive.Create;
  FCatalogRun := mRun;
  FRequest(cAtlasQueryCatalogMethod, FModel.CatalogParams(mUri), cCatalogTimeoutMs, nil,
    procedure(AAnswer: string)
    var
      mCatalog: TAtlasQueryCatalog;
      mFrame: TAtlasCodeQueryFrame;
    begin
      if not mRun.Alive then
      begin
        Exit;
      end;
      mFrame := FWindow.QueryFrame;
      if (mFrame <> nil) and FModel.ParseCatalog(AAnswer, mCatalog) and mCatalog.Enabled then
      begin
        mFrame.SetCatalog(mCatalog);
      end;
    end);
end;

procedure TAtlasIdeCodeQuery.Run(const AQuery: string);
var
  mFrame: TAtlasCodeQueryFrame;
  mUri: string;
  mRun: IAtlasRequestAlive;
begin
  mFrame := FWindow.QueryFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if not TAtlasIdeFiles.ActiveProjectUri(mUri) then
  begin
    mFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryNoProject), True);
    Exit;
  end;
  Stop(FRun);
  mRun := TAtlasRequestAlive.Create;
  FRun := mRun;
  mFrame.SetRunning(True);
  if not FRequest(cAtlasQueryMethod, FModel.QueryParams(mUri, AQuery, cLimit), cTimeoutMs,
    CancelledFor(mRun),
    procedure(AAnswer: string)
    var
      mAnswer: TAtlasQueryAnswer;
      mCurrent: TAtlasCodeQueryFrame;
    begin
      if not mRun.Alive then
      begin
        Exit;
      end;
      mCurrent := FWindow.QueryFrame;
      if mCurrent = nil then
      begin
        Exit;
      end;
      if not FModel.ParseAnswer(AAnswer, mAnswer) then
      begin
        mCurrent.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryFailed), True);
      end
      else if not mAnswer.Enabled then
      begin
        mCurrent.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryDisabled), False);
      end
      else
      begin
        mCurrent.SetAnswer(mAnswer);
      end;
    end) then
  begin
    mFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryNoServer), True);
  end;
end;

procedure TAtlasIdeCodeQuery.Cancel;
var
  mFrame: TAtlasCodeQueryFrame;
begin
  // Die Abbruchfrage im Hintergrund sieht die beendete Marke und meldet $/cancelRequest; die Antwort fällt weg.
  Stop(FRun);
  mFrame := FWindow.QueryFrame;
  if mFrame <> nil then
  begin
    mFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryCancelled), True);
  end;
end;

/// <summary>Fragt Name, Beschreibung und Meldung der neuen Regel ab. False, wenn es kein Projekt gibt, der Benutzer
/// abbricht oder der Name ungültig ist; Hinweise dazu zeigt AFrame.</summary>
function AskRule(AFrame: TAtlasCodeQueryFrame; const AModel: IAtlasQueryModel; const AProject: TAtlasQueryProjectFile;
  const AQuery: string; out ASaved: TAtlasSavedQuery; out AMessage: string): Boolean;
var
  mValues: array[0..2] of string;
begin
  ASaved := Default(TAtlasSavedQuery);
  AMessage := '';
  Result := AProject.SettingsFile() <> '';
  if not Result then
  begin
    AFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleNoProject), True);
    Exit;
  end;
  mValues[0] := '';
  mValues[1] := '';
  mValues[2] := '';
  Result := InputQuery(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleTitle),
    [TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleName),
    TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleDescription),
    TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleMessage)], mValues);
  if not Result then
  begin
    Exit;
  end;
  ASaved.Name := Trim(mValues[0]);
  ASaved.Query := AQuery;
  ASaved.Description := Trim(mValues[1]);
  ASaved.FailIfAny := True;
  AMessage := Trim(mValues[2]);
  Result := AModel.ValidName(ASaved.Name);
  if not Result then
  begin
    AFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleBadName), True);
  end;
end;

procedure TAtlasIdeCodeQuery.SaveRule(const AQuery: string);
var
  mFrame: TAtlasCodeQueryFrame;
  mSaved: TAtlasSavedQuery;
  mMessage: string;
begin
  mFrame := FWindow.QueryFrame;
  if (mFrame = nil) or not AskRule(mFrame, FModel, FProject, AQuery, mSaved, mMessage) then
  begin
    Exit;
  end;
  if not FProject.WriteValue('queries', FModel.WithQuery(FProject.ExistingQueries(), mSaved, cSeverity, mMessage)) then
  begin
    mFrame.SetMessage(TAtlasQueryStrings.Text(TAtlasQueryTextId.QueryRuleNoProject), True);
    Exit;
  end;
  mFrame.SetMessage(TAtlasQueryStrings.Fmt(TAtlasQueryTextId.QueryRuleSaved,
    [ExtractFileName(FProject.SettingsFile()), mSaved.Name]), True);
  // Die neue Abfrage gleich in der Auswahl zeigen (der Server liest atlas.json über seinen Dateibeobachter).
  LoadCatalog;
end;

procedure TAtlasIdeCodeQuery.ShowWindow;
var
  mFrame: TAtlasCodeQueryFrame;
begin
  if not Enabled then
  begin
    Exit;
  end;
  mFrame := FWindow.Open;
  if mFrame = nil then
  begin
    Exit;
  end;
  // Gespeicherte Abfragen können sich geändert haben (atlas.json, anderes Projekt): bei jedem Zeigen neu holen.
  LoadCatalog;
  if mFrame.InputBar.Edit.CanFocus and mFrame.Showing then
  begin
    mFrame.InputBar.Edit.SetFocus;
  end;
end;

procedure TAtlasIdeCodeQuery.ApplySettings;
var
  mFrame: TAtlasCodeQueryFrame;
begin
  if not Enabled then
  begin
    // Laufende Anfrage abbrechen und das Fenster schließen. Das Fenster muss das Ende erfahren, sonst steht es nach
    // dem Einschalten weiter auf „läuft“; ein fertiges Ergebnis bleibt ohne Meldung stehen.
    mFrame := FWindow.QueryFrame;
    if (mFrame <> nil) and mFrame.Running then
    begin
      Cancel;
    end;
    Stop(FRun);
    FWindow.Hide;
  end;
end;

procedure TAtlasIdeCodeQuery.ThemeChanged;
begin
  FWindow.ApplyTheme;
end;

class function TAtlasIdeCodeQuery.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.QueryEnabled and not TAtlasGuard.Disabled(TAtlasFeature.Query);
end;

end.
