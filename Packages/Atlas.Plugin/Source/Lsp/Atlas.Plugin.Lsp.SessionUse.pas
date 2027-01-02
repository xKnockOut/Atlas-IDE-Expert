/// <summary>Nutzung der Serversitzung im Hintergrund: hält sie fest, solange eine Anfrage sie braucht.</summary>
/// <remarks>
/// Eine Anfrage in einem eigenen Thread hält die Sitzung als rohen Zeiger. Gibt Base sie beim Anhalten des Servers
/// frei, griffe der Thread auf ein freigegebenes Objekt zu (#4718). Wer die Sitzung im Hintergrund verwendet, holt
/// deshalb im Hauptthread TLspSession.Use und klammert jeden Zugriff mit Enter und Leave oder übergibt seine Arbeit
/// über Guarded.
/// - Die Freigabe der Sitzung (TLspSharedSession) sperrt neue Nutzer und wartet auf die laufenden (Close). Base
///   schließt vorher die Verbindung, laufende Anfragen kehren deshalb sofort zurück.
/// - Wer erst danach anläuft (wartender Auftrag, später Thread), bekommt ELspClientError wie bei beendeter
///   Verbindung.
/// Das Objekt überlebt die Sitzung über das Interface. Zwischen Enter und Leave nie auf den Hauptthread warten: Er
/// steht womöglich in Close.</remarks>
unit Atlas.Plugin.Lsp.SessionUse;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Lsp.Session.Json;

type
  /// <summary>Laufende Nutzer einer Sitzung im Hintergrund; aus jedem Thread.</summary>
  ILspSessionUse = interface
    ['{7B0B0D0E-5D0B-4C0C-9A3E-4718B1C2D3E4}']
    /// <summary>Ab hier bleibt die Sitzung bestehen, bis Leave kommt; ELspClientError, wenn sie schon endet (dann kein
    /// Leave).</summary>
    procedure Enter;
    /// <summary>Gegenstück zu Enter; danach die Sitzung nicht mehr anfassen.</summary>
    procedure Leave;
    /// <summary>AWork zwischen Enter und Leave. Gezählt wird erst beim Aufruf: Die Arbeit darf warten oder ganz
    /// entfallen.</summary>
    function Guarded(const AWork: TProc): TProc;
    /// <summary>Nimmt keine Nutzer mehr an und wartet auf die laufenden. Nur die Sitzung ruft das.</summary>
    procedure Close;
  end;

  /// <inheritdoc cref="ILspSessionUse"/>
  TLspSessionUse = class(TInterfacedObject, ILspSessionUse)
  private
    FLock: TCriticalSection;
    /// <summary>Gesetzt genau dann, wenn FCount 0 ist.</summary>
    FUnused: TEvent;
    FCount: Integer;
    FClosed: Boolean;
  public
    /// <summary>Offen und ohne Nutzer.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc cref="ILspSessionUse.Enter"/>
    procedure Enter;
    /// <inheritdoc cref="ILspSessionUse.Leave"/>
    procedure Leave;
    /// <inheritdoc cref="ILspSessionUse.Guarded"/>
    function Guarded(const AWork: TProc): TProc;
    /// <inheritdoc cref="ILspSessionUse.Close"/>
    procedure Close;
  end;

  /// <summary>Sitzung, die auf ihre Nutzer im Hintergrund wartet, bevor sie etwas freigibt. Vorfahr von
  /// TLspSessionBase.</summary>
  TLspSharedSession = class(TLspSessionJson)
  private
    FUse: ILspSessionUse;
  public
    /// <summary>Ohne Nutzer.</summary>
    constructor Create;
    /// <summary>Wartet auf die Nutzer (Use), noch vor den Destruktoren der Ableitungen; vorher die Verbindung
    /// schließen.</summary>
    procedure BeforeDestruction; override;
    /// <summary>Schutz für die Nutzung der Sitzung in einem anderen Thread: im Hauptthread holen, vor dem Start des
    /// Threads.</summary>
    property Use: ILspSessionUse read FUse;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Client;

{ TLspSessionUse }

constructor TLspSessionUse.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FUnused := TEvent.Create(nil, True, True, '');
end;

destructor TLspSessionUse.Destroy;
begin
  FUnused.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TLspSessionUse.Enter;
begin
  FLock.Enter;
  try
    if FClosed then
    begin
      raise TLspClient.ClosedError;
    end;
    Inc(FCount);
    FUnused.ResetEvent;
  finally
    FLock.Leave;
  end;
end;

procedure TLspSessionUse.Leave;
begin
  FLock.Enter;
  try
    Dec(FCount);
    if FCount = 0 then
    begin
      FUnused.SetEvent;
    end;
  finally
    FLock.Leave;
  end;
end;

function TLspSessionUse.Guarded(const AWork: TProc): TProc;
var
  mUse: ILspSessionUse;
begin
  // Der Verweis hält dieses Objekt, auch wenn die Sitzung schon frei ist.
  mUse := Self;
  Result :=
    procedure
    begin
      mUse.Enter;
      try
        AWork();
      finally
        mUse.Leave;
      end;
    end;
end;

procedure TLspSessionUse.Close;
begin
  FLock.Enter;
  try
    FClosed := True;
  finally
    FLock.Leave;
  end;
  FUnused.WaitFor(INFINITE);
end;

{ TLspSharedSession }

constructor TLspSharedSession.Create;
begin
  inherited Create;
  FUse := TLspSessionUse.Create;
end;

procedure TLspSharedSession.BeforeDestruction;
begin
  // Delphi ruft das auch, wenn ein Konstruktor scheitert.
  if FUse <> nil then
  begin
    FUse.Close;
  end;
  inherited BeforeDestruction;
end;

end.
