/// <summary>Assistenten-Kopplung: RAD Studio als verbundene IDE für Kommandozeilen-Assistenten über einen
/// WebSocket-Server.</summary>
/// <remarks>
/// Assistenten-Kopplung (#2377, assistants.link): RAD Studio als verbundene IDE für Kommandozeilen-Assistenten. Die IDE
/// erreicht die Kopplung nur über TAtlasLinkHost (Editor, Vergleichsfenster, Menü) und TAtlasAccessServices (Meldungen,
/// Statusfeld, Änderungen anwenden); die Shell gibt beides beim Erzeugen mit und treibt Tick. Beim Start öffnet die
/// Kopplung den WebSocket-Server (Atlas.IDE.Assistants.Access.Internals.LinkServer) mit Zufallsport und Token je
/// IDE-Sitzung und kündigt ihn mit einer Lock-Datei im Konfigurationsordner des Clients an; Destroy löscht sie wieder.
/// Der Takt der Shell (Tick, alle cTickMs) holt die Ereignisse des Servers ab: Je Verbindung beantwortet eine
/// TAtlasLinkSession die Nachrichten, die IDE erreicht sie über einen eigenen Adapter je Verbindung. Daneben: - Auswahl
/// im Editor alle cSelectionMs lesen; ruht sie, geht selection_changed an alle Verbindungen
///   (assistants.link.shareSelection).
/// - Vorschläge aus openDiff als Vergleichsfenster (IAtlasLinkDiffWindow). Annehmen wendet die Änderung
///   als einen Rückgängig-Schritt an und speichert; erst dann geht die Antwort an den Assistenten. Hat sich die Datei
///   seit dem Zeigen geändert, zeigt das Fenster den neuen Stand und wartet erneut. Trennt eine Verbindung, werden
///   ihre Vorschläge abgelehnt und die Fenster geschlossen.
/// - Feld „Assistent verbunden“ im Statusfeld; Klick öffnet ein Menü mit „Trennen“.
/// - Mention: Datei und Zeilen der Auswahl als at_mentioned an alle Verbindungen (Befehl „Auswahl an den
///   Assistenten“).
/// Nach Destroy erreicht nichts mehr das Modul: Server ist fort, Gegenstellen und Adapter abgehängt,
/// Fenster freigegeben (Modulregel 3 in docs/Architektur.md). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Access.Link;

interface

uses
  System.Types,
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Assistants.Access.Activity,
  Atlas.IDE.Assistants.Access.Services,
  Atlas.IDE.Assistants.Access.Contract.Link,
  Atlas.IDE.Assistants.Access.Internals.LinkProtocol,
  Atlas.IDE.Assistants.Access.LinkState,
  Atlas.IDE.Assistants.Access.Internals.LinkServer;

type
  /// <summary>Offene Vorschläge aus openDiff mit ihren Vergleichsfenstern.</summary>
  TAtlasIdeLinkProposals = class
  private
    FActivity: TAtlasAssistantsActivity;
    FClients: TFunc<string>;
    FHost: TAtlasLinkHost;
    FServices: TAtlasAccessServices;
    FUndoName: string;
    FDiffs: TAtlasLinkDiffs;
    FViews: TDictionary<Integer, IAtlasLinkDiffWindow>;
    FRetired: TList<IAtlasLinkDiffWindow>;
    /// <summary>Entscheidung im Vergleichsfenster AId: ablehnen oder übernehmen; ohne offenen Vorschlag das Fenster
    /// schließen.</summary>
    procedure ViewDecided(AId: Integer; ADecision: TAtlasLinkDecision);
    /// <summary>Vorschlag ADiff in den Editor übernehmen; hat sich die Datei seit dem Zeigen geändert, AChanged = True
    /// und neuen Stand zeigen. Ergebnis ist die Meldung für den Benutzer.</summary>
    function Apply(const ADiff: TAtlasLinkDiff; out AChanged: Boolean): string;
    /// <summary>Vorschlag AId ablehnen: Fenster schließen und die Ablehnung melden.</summary>
    procedure Reject(AId: Integer);
    /// <summary>Vergleichsfenster des Vorschlags AId schließen; freigegeben wird es im nächsten Takt.</summary>
    procedure Retire(AId: Integer);
    /// <summary>Vorschläge AIds schließen und als abgelehnt beantworten; Ergebnis ist die Anzahl beantworteter
    /// Vorschläge.</summary>
    function Close(const AIds: TArray<Integer>): Integer;
  public
    /// <summary>AActivity: Anzeige „KI-Assistent aktiv“; AClients: Namen der verbundenen Assistenten; AHost:
    /// Editor und Vergleichsfenster; AServices: Meldungen und Anwenden.</summary>
    constructor Create(AActivity: TAtlasAssistantsActivity; const AClients: TFunc<string>; const AHost: TAtlasLinkHost;
      const AServices: TAtlasAccessServices);
    /// <summary>Lehnt offene Vorschläge ab (die Antwort geht hinaus, solange die Gegenstelle besteht) und gibt die
    /// Fenster frei.</summary>
    destructor Destroy; override;
    /// <summary>Vorschlag der Verbindung AOwner zeigen; ADone nach der Entscheidung.</summary>
    procedure Show(AOwner: Integer; const ARequest: TAtlasLinkDiffRequest; const ADone: TAtlasLinkDiffDone);
    /// <summary>Vorschläge mit dem Namen ATabName schließen (abgelehnt); Ergebnis ihre Zahl.</summary>
    function CloseNamed(const ATabName: string): Integer;
    /// <summary>Vorschläge der Verbindung AOwner schließen (abgelehnt); Ergebnis ihre Zahl.</summary>
    function CloseOf(AOwner: Integer): Integer;
    /// <summary>Fenster freigeben, die in ihrem eigenen Ereignis entschieden haben (im nächsten Takt).</summary>
    procedure Collect;
  end;

  TAtlasIdeLink = class
  public const
    cFieldId = 'atlas.assistants.link';
    /// <summary>Takt für die Ereignisse des Servers.</summary>
    cTickMs = 50;
    /// <summary>So oft wird die Auswahl gelesen.</summary>
    cSelectionMs = 250;
    /// <summary>So oft werden die Arbeitsordner in der Lock-Datei nachgeführt.</summary>
    cFoldersMs = 2000;
  private type
    /// <summary>Ausgang einer Verbindung; nach Detach tut Send nichts.</summary>
    TPeer = class(TInterfacedObject, IAtlasLinkPeer)
    private
      FServer: TAtlasLinkServer;
      FConnection: Integer;
    public
      /// <summary>Gegenstelle für die Verbindung AConnection des Servers AServer.</summary>
      constructor Create(AServer: TAtlasLinkServer; AConnection: Integer);
      /// <inheritdoc/>
      procedure Send(const AJson: string);
      /// <summary>Vom Server lösen; danach geht Send ins Leere.</summary>
      procedure Detach;
    end;

    /// <summary>Die IDE für eine Verbindung; nach Detach liefert sie nichts und tut nichts.</summary>
    TIde = class(TInterfacedObject, IAtlasLinkIde)
    private
      FOwner: TAtlasIdeLink;
      FConnection: Integer;
    public
      /// <summary>Sicht der IDE für die Verbindung AConnection der Kopplung AOwner.</summary>
      constructor Create(AOwner: TAtlasIdeLink; AConnection: Integer);
      /// <summary>Von der Kopplung lösen; danach liefern die Abfragen leere Werte.</summary>
      procedure Detach;
      /// <inheritdoc/>
      function WorkspaceFolders: TArray<string>;
      /// <inheritdoc/>
      function OpenTabs: TArray<TAtlasLinkTab>;
      /// <inheritdoc/>
      function CurrentSelection: TAtlasLinkSelection;
      /// <inheritdoc/>
      function LatestSelection: TAtlasLinkSelection;
      /// <inheritdoc/>
      function OpenFile(const ARequest: TAtlasLinkOpenRequest): TAtlasLinkOpenResult;
      /// <inheritdoc/>
      function Document(const AFileName: string): TAtlasLinkDocument;
      /// <inheritdoc/>
      function SaveDocument(const AFileName: string): Boolean;
      /// <inheritdoc/>
      function Diagnostics(const AFileName: string): TArray<TAtlasLinkDiagnostic>;
      /// <inheritdoc/>
      procedure OpenDiff(const ARequest: TAtlasLinkDiffRequest; const ADone: TAtlasLinkDiffDone);
      /// <inheritdoc/>
      function CloseTab(const ATabName: string): Boolean;
      /// <inheritdoc/>
      function CloseAllDiffs: Integer;
      /// <inheritdoc/>
      function Paused: Boolean;
    end;

    /// <summary>Eine Verbindung mit Gegenstelle, IDE-Adapter und Sitzung.</summary>
    TConnection = class
    private
      FId: Integer;
      FPeer: TPeer;
      FPeerRef: IAtlasLinkPeer;
      FIde: TIde;
      FIdeRef: IAtlasLinkIde;
      FSession: TAtlasLinkSession;
    public
      /// <summary>Verbindung AId mit Gegenstelle, Sicht der IDE und Sitzung des Protokolls.</summary>
      constructor Create(AOwner: TAtlasIdeLink; AServer: TAtlasLinkServer; AId: Integer);
      destructor Destroy; override;
      /// <summary>Nummer der Verbindung beim Server.</summary>
      property Id: Integer read FId;
      /// <summary>Gegenstelle zum Senden an den Client.</summary>
      property Peer: IAtlasLinkPeer read FPeerRef;
      /// <summary>Sitzung des Protokolls dieser Verbindung.</summary>
      property Session: TAtlasLinkSession read FSession;
    end;
  private
    FActivity: TAtlasAssistantsActivity;
    FServices: TAtlasAccessServices;
    FHost: TAtlasLinkHost;
    FServer: TAtlasLinkServer;
    FLockFile: string;
    FToken: string;
    FFolders: string;
    FConnections: TObjectList<TConnection>;
    FSelections: TAtlasLinkSelections;
    FSelectionKey: string;
    FSelectionText: string;
    FProposals: TAtlasIdeLinkProposals;
    FLastSelectionMs: UInt64;
    FLastFoldersMs: UInt64;
    FShown: string;
    FShareSelection: Boolean;
    FDiffPreview: Boolean;
    /// <summary>Ereignisse des Servers abholen und verteilen: Verbindung geöffnet, Nachricht empfangen, Verbindung
    /// getrennt.</summary>
    procedure TakeEvents;
    /// <summary>Neue Verbindung AConnection anlegen; sie erfährt danach die aktuelle Auswahl.</summary>
    procedure Opened(AConnection: Integer);
    /// <summary>Nachricht AText der Verbindung AConnection an ihre Sitzung geben; nach der Anmeldung Statusfeld und
    /// Lock-Datei nachführen.</summary>
    procedure Received(AConnection: Integer; const AText: string);
    /// <summary>Verbindung AConnection entfernen und ihre offenen Vorschläge verwerfen.</summary>
    procedure Disconnected(AConnection: Integer);
    /// <summary>Verbindung mit der Nummer AConnection; nil, wenn es sie nicht gibt.</summary>
    function FindConnection(AConnection: Integer): TConnection;
    /// <summary>Nachricht AJson an alle angemeldeten Verbindungen senden.</summary>
    procedure Broadcast(const AJson: string);
    /// <summary>Auswahl im Editor nachführen und, mit shareSelection und nach der Ruhezeit, als selection_changed
    /// melden.</summary>
    procedure FollowSelection(ANowMs: UInt64);
    /// <summary>Lock-Datei mit den Arbeitsordnern schreiben, wenn diese sich geändert haben oder AForce gilt.</summary>
    procedure WriteLock(AForce: Boolean);
    /// <summary>Statusfeld der Kopplung mit den Namen der verbundenen Clients nachführen.</summary>
    procedure RefreshStatus;
    /// <summary>Klick auf das Statusfeld: Menü mit „Trennen“ zeigen.</summary>
    procedure StatusClicked(APoint: TPoint);
    /// <summary>Namen der angemeldeten Clients ohne Doppelte als ein Text.</summary>
    function ClientNames: string;
    /// <summary>Datei öffnen und nach ARequest den Text auswählen; leeres Ergebnis, wenn die Datei fehlt oder sich
    /// nicht zeigen lässt.</summary>
    function OpenFile(const ARequest: TAtlasLinkOpenRequest): TAtlasLinkOpenResult;
  public
    /// <summary>AActivity gehört der Composition und lebt länger als die Kopplung (Pause, Anzeige „KI-Assistent
    /// aktiv“); AServices: Dienste der IDE; AHost: Editor, Vergleichsfenster und Menü.</summary>
    constructor Create(AActivity: TAtlasAssistantsActivity; const AServices: TAtlasAccessServices;
      const AHost: TAtlasLinkHost);
    destructor Destroy; override;
    /// <summary>Takt der Shell alle cTickMs.</summary>
    procedure Tick;
    /// <summary>Zeilen der Auswahl bzw. der Schreibmarke (0-basiert) für at_mentioned.</summary>
    class function MentionOf(const ASelection: TAtlasLinkSelection; out ALineStart, ALineEnd: Integer): Boolean;
      static;
    /// <summary>Einstellungen assistants.link.* übernehmen (gilt sofort bzw. ab dem nächsten tools/list).</summary>
    procedure ApplySettings;
    /// <summary>Datei und Zeilen der Auswahl an alle Verbindungen (at_mentioned).</summary>
    procedure Mention;
    /// <summary>Mindestens ein Assistent ist verbunden.</summary>
    function IsConnected: Boolean;
    /// <summary>Alle Verbindungen trennen.</summary>
    procedure DisconnectAll;
    /// <summary>Befehl der Kopplung, Fehler gemeldet statt in die IDE geworfen.</summary>
    class function Guarded(const ARun: TProc): TProc; static;
  end;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Assistants.Access.Internals.EditPlan,
  Atlas.IDE.Assistants.Access.Internals.LinkLock,
  Atlas.Text.Product.Version,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Assistants.Access.Internals.Settings,
  Atlas.IDE.Assistants.Access.Texts;

const
  /// <summary>Art der Datei im Protokoll, wenn sie nicht geschrieben werden konnte.</summary>
  cLockKind = 'Lock-Datei der Assistenten-Kopplung'; // german-ok: Protokoll, wie die anderen Ablagen

/// <summary>Die zufälligen Bytes einer Version-4-GUID: D1, D2 und D4 ohne das Byte der Variante (D3 trägt die
/// Version).</summary>
function RandomPart(const AGuid: TGUID): TBytes;
var
  mOffset: Integer;
begin
  Result := nil;
  SetLength(Result, SizeOf(AGuid.D1) + SizeOf(AGuid.D2) + High(AGuid.D4));
  Move(AGuid.D1, Result[0], SizeOf(AGuid.D1));
  mOffset := SizeOf(AGuid.D1);
  Move(AGuid.D2, Result[mOffset], SizeOf(AGuid.D2));
  Inc(mOffset, SizeOf(AGuid.D2));
  Move(AGuid.D4[1], Result[mOffset], High(AGuid.D4));
end;

/// <summary>Zufallsbytes aus dem Betriebssystem (Version-4-GUIDs, erzeugt über den kryptografischen Zufall von
/// Windows).</summary>
function RandomBytes(ACount: Integer): TBytes;
var
  mAll: TBytes;
begin
  mAll := nil;
  while Length(mAll) < ACount do
  begin
    mAll := mAll + RandomPart(TGUID.NewGuid);
  end;
  Result := Copy(mAll, 0, ACount);
end;

function RandomCardinal: Cardinal;
var
  mBytes: TBytes;
begin
  mBytes := RandomBytes(SizeOf(Cardinal));
  Move(mBytes[0], Result, SizeOf(Cardinal));
end;

/// <summary>Version von RAD Studio aus der Compilerversion (36 = 12, 37 = 13).</summary>
function StudioVersion: string;
const
  cCompilerToStudio = 24;
begin
  Result := IntToStr(Trunc(CompilerVersion) - cCompilerToStudio);
end;

/// <summary>Datei, die ein Vorschlag ändert.</summary>
function TargetOf(const ARequest: TAtlasLinkDiffRequest): string;
begin
  Result := ARequest.NewFileName;
  if Result = '' then
  begin
    Result := ARequest.OldFileName;
  end;
end;

/// <summary>„ · Name“, '' ohne Namen.</summary>
function NamePart(const AName: string): string;
begin
  Result := '';
  if AName <> '' then
  begin
    Result := ' · ' + AName;
  end;
end;

{ TAtlasIdeLink.TPeer }

constructor TAtlasIdeLink.TPeer.Create(AServer: TAtlasLinkServer; AConnection: Integer);
begin
  inherited Create;
  FServer := AServer;
  FConnection := AConnection;
end;

procedure TAtlasIdeLink.TPeer.Send(const AJson: string);
begin
  if FServer <> nil then
  begin
    FServer.Send(FConnection, AJson);
  end;
end;

procedure TAtlasIdeLink.TPeer.Detach;
begin
  FServer := nil;
end;

{ TAtlasIdeLink.TIde }

constructor TAtlasIdeLink.TIde.Create(AOwner: TAtlasIdeLink; AConnection: Integer);
begin
  inherited Create;
  FOwner := AOwner;
  FConnection := AConnection;
end;

procedure TAtlasIdeLink.TIde.Detach;
begin
  FOwner := nil;
end;

function TAtlasIdeLink.TIde.WorkspaceFolders: TArray<string>;
begin
  Result := nil;
  if FOwner <> nil then
  begin
    Result := FOwner.FHost.Editor.Folders;
  end;
end;

function TAtlasIdeLink.TIde.OpenTabs: TArray<TAtlasLinkTab>;
begin
  Result := nil;
  if FOwner <> nil then
  begin
    Result := FOwner.FHost.Editor.Tabs;
  end;
end;

function TAtlasIdeLink.TIde.CurrentSelection: TAtlasLinkSelection;
begin
  Result := Default(TAtlasLinkSelection);
  if FOwner <> nil then
  begin
    Result := FOwner.FHost.Editor.Selection(FOwner.FSelectionKey, FOwner.FSelectionText);
  end;
end;

function TAtlasIdeLink.TIde.LatestSelection: TAtlasLinkSelection;
begin
  Result := Default(TAtlasLinkSelection);
  if FOwner <> nil then
  begin
    Result := FOwner.FSelections.Latest;
  end;
end;

function TAtlasIdeLink.TIde.OpenFile(const ARequest: TAtlasLinkOpenRequest): TAtlasLinkOpenResult;
begin
  Result := Default(TAtlasLinkOpenResult);
  if FOwner <> nil then
  begin
    Result := FOwner.OpenFile(ARequest);
  end;
end;

function TAtlasIdeLink.TIde.Document(const AFileName: string): TAtlasLinkDocument;
begin
  Result := Default(TAtlasLinkDocument);
  if FOwner <> nil then
  begin
    Result := FOwner.FHost.Editor.Document(AFileName);
  end;
end;

function TAtlasIdeLink.TIde.SaveDocument(const AFileName: string): Boolean;
begin
  Result := (FOwner <> nil) and FOwner.FHost.Editor.Save(AFileName);
end;

function TAtlasIdeLink.TIde.Diagnostics(const AFileName: string): TArray<TAtlasLinkDiagnostic>;
begin
  Result := nil;
  if FOwner <> nil then
  begin
    Result := FOwner.FHost.Editor.Diagnostics(AFileName);
  end;
end;

procedure TAtlasIdeLink.TIde.OpenDiff(const ARequest: TAtlasLinkDiffRequest; const ADone: TAtlasLinkDiffDone);
begin
  if FOwner = nil then
  begin
    ADone(False, '');
    Exit;
  end;
  FOwner.FProposals.Show(FConnection, ARequest, ADone);
end;

function TAtlasIdeLink.TIde.CloseTab(const ATabName: string): Boolean;
begin
  Result := (FOwner <> nil) and (FOwner.FProposals.CloseNamed(ATabName) > 0);
end;

function TAtlasIdeLink.TIde.CloseAllDiffs: Integer;
begin
  Result := 0;
  if FOwner <> nil then
  begin
    Result := FOwner.FProposals.CloseOf(FConnection);
  end;
end;

function TAtlasIdeLink.TIde.Paused: Boolean;
begin
  Result := (FOwner = nil) or FOwner.FActivity.Paused;
end;

{ TAtlasIdeLink.TConnection }

constructor TAtlasIdeLink.TConnection.Create(AOwner: TAtlasIdeLink; AServer: TAtlasLinkServer; AId: Integer);
begin
  inherited Create;
  FId := AId;
  FPeer := TPeer.Create(AServer, AId);
  FPeerRef := FPeer;
  FIde := TIde.Create(AOwner, AId);
  FIdeRef := FIde;
  FSession := TAtlasLinkSession.Create(FIdeRef, FPeerRef, TAtlasVersion.cVersion);
end;

destructor TAtlasIdeLink.TConnection.Destroy;
begin
  // Antworten auf offene Vorschläge und späte Aufrufe der Sitzung gehen danach ins Leere.
  if FPeer <> nil then
  begin
    FPeer.Detach;
  end;
  if FIde <> nil then
  begin
    FIde.Detach;
  end;
  FSession.Free;
  FPeerRef := nil;
  FIdeRef := nil;
  inherited Destroy;
end;

{ TAtlasIdeLink }

constructor TAtlasIdeLink.Create(AActivity: TAtlasAssistantsActivity; const AServices: TAtlasAccessServices;
  const AHost: TAtlasLinkHost);
begin
  inherited Create;
  FActivity := AActivity;
  FServices := AServices;
  FHost := AHost;
  FConnections := TObjectList<TConnection>.Create(True);
  FSelections := TAtlasLinkSelections.Create;
  FProposals := TAtlasIdeLinkProposals.Create(FActivity,
    function: string
    begin
      Result := ClientNames;
    end, FHost, FServices);
  ApplySettings;
  FToken := TAtlasLinkLock.TokenOf(RandomBytes(TAtlasLinkLock.cTokenBytes));
  FServer := TAtlasLinkServer.Create(FToken, TAtlasLinkLock.cTokenHeader);
  if not FServer.Open(RandomCardinal) then
  begin
    if Assigned(FServices.Warning) then
    begin
      FServices.Warning(TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.LinkNoPort));
    end;
    FreeAndNil(FServer);
  end
  else
  begin
    FLockFile := TAtlasLinkLock.FileName(TAtlasLinkLock.Folder(GetEnvironmentVariable('USERPROFILE'),
      GetEnvironmentVariable(TAtlasLinkLock.cConfigVariable)), FServer.Port);
    WriteLock(True);
  end;
end;

destructor TAtlasIdeLink.Destroy;
begin
  // Erst die Vorschläge: Ihre Fenster sollen nach dem Abbau nichts mehr auslösen; die Ablehnung geht noch hinaus,
  // solange der Server steht.
  FreeAndNil(FProposals);
  // Sitzungen vor dem Server: Ihre Gegenstellen werden dabei abgehängt.
  if FConnections <> nil then
  begin
    FConnections.Clear;
  end;
  FreeAndNil(FServer);
  if FLockFile <> '' then
  begin
    TAtlasDataFile.RemoveQuietly(FLockFile);
  end;
  FServices.ClearStatus(cFieldId);
  FHost := Default(TAtlasLinkHost);
  FServices := Default(TAtlasAccessServices);
  FSelections.Free;
  FConnections.Free;
  inherited Destroy;
end;

procedure TAtlasIdeLink.ApplySettings;
var
  mConnection: TConnection;
begin
  FShareSelection := TAtlasAssistantsAccessSettings.Current.AssistantsLinkShareSelection;
  FDiffPreview := TAtlasAssistantsAccessSettings.Current.AssistantsLinkDiffPreview;
  for mConnection in FConnections do
  begin
    mConnection.Session.OffersDiffs := FDiffPreview;
  end;
  FShown := #0;
  RefreshStatus;
end;

procedure TAtlasIdeLink.WriteLock(AForce: Boolean);
var
  mFolders: TArray<string>;
  mJoined: string;
begin
  if FLockFile = '' then
  begin
    Exit;
  end;
  mFolders := FHost.Editor.Folders;
  mJoined := string.Join(#10, mFolders);
  if not AForce and (mJoined = FFolders) then
  begin
    Exit;
  end;
  FFolders := mJoined;
  try
    TAtlasDataFile.Write(FLockFile, TAtlasLinkLock.Content(GetCurrentProcessId, mFolders,
      TAtlasLinkLock.IdeName(StudioVersion), FToken));
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cLockKind, E);
      if AForce then
      begin
        if Assigned(FServices.Warning) then
        begin
          FServices.Warning(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkLockFailed, [E.Message]));
        end;
      end;
    end;
  end;
end;

procedure TAtlasIdeLink.Tick;
var
  mNow: UInt64;
begin
  // Ohne Server (kein Port) ruht die Kopplung.
  if FServer = nil then
  begin
    Exit;
  end;
  try
    // Fenster, die in ihrem eigenen Ereignis entschieden haben, erst jetzt freigeben.
    FProposals.Collect;
    TakeEvents;
    mNow := GetTickCount64;
    if (FConnections.Count > 0) and (mNow - FLastSelectionMs >= cSelectionMs) then
    begin
      FLastSelectionMs := mNow;
      FollowSelection(mNow);
    end;
    if mNow - FLastFoldersMs >= cFoldersMs then
    begin
      FLastFoldersMs := mNow;
      WriteLock(False);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Server, E);
  end;
end;

procedure TAtlasIdeLink.TakeEvents;
var
  mEvent: TAtlasLinkServerEvent;
begin
  if FServer = nil then
  begin
    Exit;
  end;
  for mEvent in FServer.TakeEvents do
  begin
    case mEvent.Kind of
      TAtlasLinkServerEventKind.Connected:
        Opened(mEvent.Connection);
      TAtlasLinkServerEventKind.Message:
        Received(mEvent.Connection, mEvent.Text);
      TAtlasLinkServerEventKind.Disconnected:
        Disconnected(mEvent.Connection);
    end;
  end;
end;

function TAtlasIdeLink.FindConnection(AConnection: Integer): TConnection;
var
  mConnection: TConnection;
begin
  for mConnection in FConnections do
  begin
    if mConnection.Id = AConnection then
    begin
      Result := mConnection;
      Exit;
    end;
  end;
  Result := nil;
end;

procedure TAtlasIdeLink.Opened(AConnection: Integer);
var
  mConnection: TConnection;
begin
  mConnection := TConnection.Create(Self, FServer, AConnection);
  mConnection.Session.OffersDiffs := FDiffPreview;
  FConnections.Add(mConnection);
  // Die neue Verbindung soll die jetzige Auswahl erfahren, auch wenn sie sich nicht ändert.
  FSelections.Forget;
  RefreshStatus;
end;

procedure TAtlasIdeLink.Received(AConnection: Integer; const AText: string);
var
  mConnection: TConnection;
  mWasInitialized: Boolean;
begin
  mConnection := FindConnection(AConnection);
  if mConnection = nil then
  begin
    Exit;
  end;
  mWasInitialized := mConnection.Session.Initialized;
  mConnection.Session.Handle(AText);
  if not mWasInitialized and mConnection.Session.Initialized then
  begin
    FServices.Say(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkConnected,
      [NamePart(mConnection.Session.ClientName)]));
    FSelections.Forget;
    RefreshStatus;
  end;
end;

procedure TAtlasIdeLink.Disconnected(AConnection: Integer);
var
  mConnection: TConnection;
  mName: string;
  mWasInitialized: Boolean;
begin
  mConnection := FindConnection(AConnection);
  if mConnection = nil then
  begin
    Exit;
  end;
  mName := mConnection.Session.ClientName;
  mWasInitialized := mConnection.Session.Initialized;
  // Vorschläge dieser Verbindung verwerfen; die Antwort geht ins Leere.
  FProposals.CloseOf(AConnection);
  FConnections.Remove(mConnection);
  if mWasInitialized then
  begin
    FServices.Say(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkDisconnected, [NamePart(mName)]));
  end;
  RefreshStatus;
end;

function TAtlasIdeLink.IsConnected: Boolean;
var
  mConnection: TConnection;
begin
  for mConnection in FConnections do
  begin
    if mConnection.Session.Initialized then
    begin
      Result := True;
      Exit;
    end;
  end;
  Result := False;
end;

procedure TAtlasIdeLink.Broadcast(const AJson: string);
var
  mConnection: TConnection;
begin
  for mConnection in FConnections do
  begin
    if mConnection.Session.Initialized then
    begin
      mConnection.Peer.Send(AJson);
    end;
  end;
end;

procedure TAtlasIdeLink.FollowSelection(ANowMs: UInt64);
var
  mSelection: TAtlasLinkSelection;
begin
  mSelection := FHost.Editor.Selection(FSelectionKey, FSelectionText);
  // Die letzte Auswahl führt die Kopplung immer nach (getLatestSelection); gemeldet wird nur mit shareSelection.
  if FSelections.Due(mSelection, ANowMs) and FShareSelection then
  begin
    Broadcast(TAtlasLinkMessages.SelectionChanged(mSelection));
  end;
end;

class function TAtlasIdeLink.Guarded(const ARun: TProc): TProc;
begin
  Result := TAtlasGuard.Wrap(TAtlasFeature.Server, ARun);
end;

class function TAtlasIdeLink.MentionOf(const ASelection: TAtlasLinkSelection; out ALineStart,
  ALineEnd: Integer): Boolean;
begin
  ALineStart := ASelection.Start.Line;
  ALineEnd := ASelection.Stop.Line;
  // Endet die Auswahl am Anfang einer Zeile, gehört diese Zeile nicht dazu.
  if (ALineEnd > ALineStart) and (ASelection.Stop.Character = 0) then
  begin
    Dec(ALineEnd);
  end;
  Result := ASelection.Known;
end;

procedure TAtlasIdeLink.Mention;
var
  mKey: string;
  mText: string;
  mSelection: TAtlasLinkSelection;
  mLineStart: Integer;
  mLineEnd: Integer;
begin
  mKey := '';
  mText := '';
  mSelection := Default(TAtlasLinkSelection);
  if IsConnected then
  begin
    mSelection := FHost.Editor.Selection(mKey, mText);
  end;
  if not IsConnected or not MentionOf(mSelection, mLineStart, mLineEnd) then
  begin
    FServices.Say(TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.LinkMentionNone));
    Exit;
  end;
  Broadcast(TAtlasLinkMessages.AtMentioned(mSelection.FileName, mLineStart, mLineEnd));
  FServices.Say(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkMentionSent,
    [ExtractFileName(mSelection.FileName), mLineStart + 1, mLineEnd + 1]));
end;

function TAtlasIdeLink.OpenFile(const ARequest: TAtlasLinkOpenRequest): TAtlasLinkOpenResult;
var
  mText: string;
begin
  Result := Default(TAtlasLinkOpenResult);
  if not FHost.Editor.Document(ARequest.FileName).Open and not FileExists(ARequest.FileName) then
  begin
    Exit;
  end;
  if not FHost.Editor.ShowFile(ARequest.FileName) then
  begin
    Exit;
  end;
  Result.Opened := True;
  mText := FHost.Editor.CurrentText(ARequest.FileName);
  Result.LineCount := TAtlasLinkText.LineCount(mText);
  FHost.Editor.SelectRange(ARequest.FileName, mText, TAtlasLinkText.FindRange(mText, ARequest.StartText,
    ARequest.EndText, ARequest.SelectToEndOfLine));
end;

function TAtlasIdeLink.ClientNames: string;
var
  mConnection: TConnection;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mConnection in FConnections do
  begin
    if mConnection.Session.Initialized and (mConnection.Session.ClientName <> '') and
      (IndexText(mConnection.Session.ClientName, mNames) < 0) then
    begin
      mNames := mNames + [mConnection.Session.ClientName];
    end;
  end;
  Result := string.Join(', ', mNames);
end;

procedure TAtlasIdeLink.RefreshStatus;
var
  mExtra: TAtlasStatusExtra;
begin
  mExtra := Default(TAtlasStatusExtra);
  mExtra.Id := cFieldId;
  if IsConnected then
  begin
    mExtra.Text := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkStatus, [NamePart(ClientNames)]);
    if FShareSelection then
    begin
      mExtra.Text := mExtra.Text + TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.LinkStatusSharing);
    end;
  end;
  if mExtra.Text = FShown then
  begin
    Exit;
  end;
  FShown := mExtra.Text;
  if mExtra.Text <> '' then
  begin
    mExtra.Hint := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.LinkStatusHint);
    mExtra.State := TAtlasStatusState.Green;
    mExtra.OnClick := StatusClicked;
  end;
  if Assigned(FServices.StatusItem) then
  begin
    FServices.StatusItem(mExtra);
  end;
end;

procedure TAtlasIdeLink.StatusClicked(APoint: TPoint);
begin
  if FHost.Menu <> nil then
  begin
    FHost.Menu.Popup(APoint,
      procedure
      begin
        DisconnectAll;
      end);
  end;
end;

procedure TAtlasIdeLink.DisconnectAll;
var
  mConnection: TConnection;
begin
  if FServer = nil then
  begin
    Exit;
  end;
  // Der Server meldet danach Disconnected; erst dann werden Sitzung und Vorschläge abgebaut.
  for mConnection in FConnections do
  begin
    FServer.Drop(mConnection.Id);
  end;
end;

{ TAtlasIdeLinkProposals }

constructor TAtlasIdeLinkProposals.Create(AActivity: TAtlasAssistantsActivity; const AClients: TFunc<string>;
  const AHost: TAtlasLinkHost; const AServices: TAtlasAccessServices);
begin
  inherited Create;
  FActivity := AActivity;
  FClients := AClients;
  FHost := AHost;
  FServices := AServices;
  FUndoName := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.UndoActionLink);
  FDiffs := TAtlasLinkDiffs.Create;
  FViews := TDictionary<Integer, IAtlasLinkDiffWindow>.Create;
  FRetired := TList<IAtlasLinkDiffWindow>.Create;
end;

destructor TAtlasIdeLinkProposals.Destroy;
var
  mView: IAtlasLinkDiffWindow;
begin
  if FViews <> nil then
  begin
    for mView in FViews.Values do
    begin
      mView.Dismiss;
    end;
    FViews.Clear;
  end;
  if FDiffs <> nil then
  begin
    FDiffs.RejectAll;
  end;
  FRetired.Free;
  FViews.Free;
  FDiffs.Free;
  FHost := Default(TAtlasLinkHost);
  FServices := Default(TAtlasAccessServices);
  inherited Destroy;
end;

procedure TAtlasIdeLinkProposals.Collect;
begin
  FRetired.Clear;
end;

function TAtlasIdeLinkProposals.CloseNamed(const ATabName: string): Integer;
begin
  Result := Close(FDiffs.IdsNamed(ATabName));
end;

function TAtlasIdeLinkProposals.CloseOf(AOwner: Integer): Integer;
begin
  Result := Close(FDiffs.IdsOf(AOwner));
end;

procedure TAtlasIdeLinkProposals.Show(AOwner: Integer; const ARequest: TAtlasLinkDiffRequest;
  const ADone: TAtlasLinkDiffDone);
var
  mTarget: string;
  mOld: string;
  mId: Integer;
  mView: IAtlasLinkDiffWindow;
  mRequest: TAtlasLinkDiffRequest;
begin
  mTarget := TargetOf(ARequest);
  mOld := FHost.Editor.CurrentText(mTarget);
  mRequest := ARequest;
  mRequest.NewText := TAtlasLinkText.MatchBreaks(mOld, ARequest.NewText);
  mId := FDiffs.Add(AOwner, mRequest, mOld, ADone);
  mView := FHost.NewDiff(mId, mTarget, mOld, mRequest.NewText, ViewDecided);
  FViews.Add(mId, mView);
  mView.Present;
end;

procedure TAtlasIdeLinkProposals.ViewDecided(AId: Integer; ADecision: TAtlasLinkDecision);
var
  mDiff: TAtlasLinkDiff;
  mTarget: string;
  mError: string;
  mChanged: Boolean;
  mView: IAtlasLinkDiffWindow;
begin
  if ADecision = TAtlasLinkDecision.Reject then
  begin
    Reject(AId);
    Exit;
  end;
  if not FDiffs.Find(AId, mDiff) then
  begin
    Retire(AId);
    Exit;
  end;
  mTarget := TargetOf(mDiff.Request);
  mError := Apply(mDiff, mChanged);
  if mError <> '' then
  begin
    if FViews.TryGetValue(AId, mView) then
    begin
      if mChanged and FDiffs.Find(AId, mDiff) then
      begin
        mView.ShowDiff(mDiff.OldText, mDiff.Request.NewText);
      end;
      mView.Reopen;
    end;
    FServices.Say(mError);
    Exit;
  end;
  FActivity.EditApplied(mTarget, FClients(), GetTickCount64);
  Retire(AId);
  FDiffs.Decide(AId, True, FHost.Editor.CurrentText(mTarget));
  if ADecision = TAtlasLinkDecision.Edit then
  begin
    TAtlasIdeNavigation.ShowFile(mTarget);
  end;
  FServices.Say(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkDiffAccepted,
    [ExtractFileName(mTarget)]));
end;

function TAtlasIdeLinkProposals.Apply(const ADiff: TAtlasLinkDiff; out AChanged: Boolean): string;
var
  mTarget: string;
  mCurrent: string;
  mDocument: TAtlasLinkDocument;
begin
  AChanged := False;
  mTarget := TargetOf(ADiff.Request);
  mCurrent := FHost.Editor.CurrentText(mTarget);
  if mCurrent <> ADiff.OldText then
  begin
    // Die Datei hat sich seit dem Zeigen geändert: neuen Stand zeigen und erneut entscheiden lassen.
    AChanged := True;
    FDiffs.Rebase(ADiff.Id, mCurrent);
    Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkDiffChanged, [ExtractFileName(mTarget)]);
    Exit;
  end;
  mDocument := FHost.Editor.Document(mTarget);
  try
    if not mDocument.Open and not FileExists(mTarget) then
    begin
      // Neue Datei: auf die Platte; der Editor kennt sie noch nicht.
      TAtlasDataFile.Write(mTarget, ADiff.Request.NewText);
      Result := '';
      Exit;
    end;
    Result := FServices.ApplyEdit(TAtlasEditInboxPlan.EditOf(mTarget, ADiff.OldText, ADiff.Request.NewText),
      TAtlasUnopenedPolicy.WriteToDisk, FUndoName);
    if (Result = '') and mDocument.Open and not FHost.Editor.Save(mTarget) then
    begin
      Result := TAtlasAssistantsStrings.Text(TAtlasAssistantsTextId.LinkDiffNotSaved);
    end;
  except
    on E: Exception do
      Result := E.Message;
  end;
  if Result <> '' then
  begin
    Result := TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkDiffFailed, [ExtractFileName(mTarget), Result]);
  end;
end;

procedure TAtlasIdeLinkProposals.Reject(AId: Integer);
var
  mDiff: TAtlasLinkDiff;
begin
  Retire(AId);
  if FDiffs.Find(AId, mDiff) and FDiffs.Decide(AId, False, '') then
  begin
    FServices.Say(TAtlasAssistantsStrings.Fmt(TAtlasAssistantsTextId.LinkDiffRejected,
      [ExtractFileName(TargetOf(mDiff.Request))]));
  end;
end;

procedure TAtlasIdeLinkProposals.Retire(AId: Integer);
var
  mView: IAtlasLinkDiffWindow;
begin
  if not FViews.TryGetValue(AId, mView) then
  begin
    Exit;
  end;
  FViews.Remove(AId);
  mView.Dismiss;
  // Freigegeben im nächsten Takt: Das Fenster kann gerade in seinem eigenen Ereignis sein.
  FRetired.Add(mView);
end;

function TAtlasIdeLinkProposals.Close(const AIds: TArray<Integer>): Integer;
var
  mId: Integer;
begin
  Result := 0;
  for mId in AIds do
  begin
    Retire(mId);
    if FDiffs.Decide(mId, False, '') then
    begin
      Inc(Result);
    end;
  end;
end;

end.
