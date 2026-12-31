/// <summary>Meldungen des lokalen Verlaufs: Zuhörer im Hauptthread und Fehler im Protokoll.</summary>
/// <remarks>
/// #4005: Nach jeder Arbeit sieht die Warteschlange über Look nach, ob der Verlauf etwas Neues zeigt: ein anderer Index
/// (neuer Stand, Aufräumen, eine zweite IDE) oder ein anderer Fehler. Dann hören es die Zuhörer im Hauptthread. Jeder
/// Fehlertext steht einmal je Sitzung im Protokoll, höchstens cMaxLogged verschiedene; Speichern, Build und Umbau stört
/// keiner. Auch Ergebnisse einzelner Arbeiten stellt Deliver hier zu, aber nur, solange kein anderer Ordner
/// dazwischenkam (Turn, Renew). Die Arbeiten halten dieses Objekt und nicht den Aufzeichner: So endet nichts mitten in
/// einer Arbeit.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.News;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  /// <summary>Zuhörer und Protokoll eines Aufzeichners. Look und Deliver ruft die Warteschlange (oder ein Test im
  /// Hauptthread), alles andere nur der Hauptthread.</summary>
  IAtlasLocalHistoryNews = interface
    ['{7E0A5B61-9C2D-4F18-A3D7-62B1C8E40F95}']
    /// <summary>Meldet AChanged an; Ergebnis: Kennung für RemoveListener.</summary>
    function AddListener(const AChanged: TProc): Integer;
    /// <summary>Meldet den Zuhörer AListener ab; eine unbekannte Kennung ist erlaubt.</summary>
    procedure RemoveListener(AListener: Integer);
    /// <summary>Ruft alle Zuhörer auf.</summary>
    procedure Tell;
    /// <summary>Meldet, wenn AHistory seit dem letzten Mal einen anderen Index oder Fehler hat.</summary>
    procedure Look(const AHistory: IAtlasLocalHistory);
    /// <summary>Laufende Nummer für Deliver.</summary>
    function Turn: Integer;
    /// <summary>Ein anderer Ordner: Ergebnisse mit einer älteren Nummer verfallen.</summary>
    procedure Renew;
    /// <summary>Ruft ADone im Hauptthread auf, wenn ATurn dann noch die laufende Nummer ist; nil ist erlaubt.</summary>
    procedure Deliver(ATurn: Integer; const ADone: TProc);
    /// <summary>Beendet alle Meldungen und verwirft ausstehende Ergebnisse.</summary>
    procedure Silence;
  end;

  /// <summary>Zuhörer und Protokoll.</summary>
  TAtlasLocalHistoryNews = class(TInterfacedObject, IAtlasLocalHistoryNews)
  public const
    /// <summary>So viele verschiedene Fehler kommen höchstens ins Protokoll.</summary>
    cMaxLogged = 10;
  private type
    /// <summary>Ein Zuhörer mit seiner Kennung.</summary>
    TListener = record
      Id: Integer;
      Changed: TProc;
    end;
    /// <summary>Was ein Verlauf beim letzten Blick zeigte.</summary>
    TSeen = record
      Revision: Int64;
      Error: string;
    end;
  private
    FLog: TProc<string>;
    FListeners: TList<TListener>;
    FNextId: Integer;
    FSilent: Boolean;
    FTurn: Integer;
    /// <summary>Letzter Blick je Ordner; nur in Look.</summary>
    FSeen: TDictionary<string, TSeen>;
    /// <summary>Protokollierte Fehlertexte; nur in Look.</summary>
    FLogged: TList<string>;
    /// <summary>Stelle des Zuhörers AListener; -1 ohne.</summary>
    function IndexOf(AListener: Integer): Integer;
    /// <summary>Schreibt AError beim ersten Mal ins Protokoll.</summary>
    procedure LogOnce(const AError: string);
  public
    /// <summary>ALog schreibt eine Zeile ins Protokoll, aus jedem Thread.</summary>
    constructor Create(const ALog: TProc<string>);
    destructor Destroy; override;
    { IAtlasLocalHistoryNews }
    /// <inheritdoc/>
    function AddListener(const AChanged: TProc): Integer;
    /// <inheritdoc/>
    procedure RemoveListener(AListener: Integer);
    /// <inheritdoc/>
    procedure Tell;
    /// <inheritdoc/>
    procedure Look(const AHistory: IAtlasLocalHistory);
    /// <inheritdoc/>
    function Turn: Integer;
    /// <inheritdoc/>
    procedure Renew;
    /// <inheritdoc/>
    procedure Deliver(ATurn: Integer; const ADone: TProc);
    /// <inheritdoc/>
    procedure Silence;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

const
  /// <summary>Anfang jeder Zeile im Protokoll.</summary>
  cLogPrefix = 'Lokaler Verlauf: ';

{ TAtlasLocalHistoryNews }

constructor TAtlasLocalHistoryNews.Create(const ALog: TProc<string>);
begin
  inherited Create;
  FLog := ALog;
  FListeners := TList<TListener>.Create;
  FSeen := TDictionary<string, TSeen>.Create;
  FLogged := TList<string>.Create;
end;

destructor TAtlasLocalHistoryNews.Destroy;
begin
  FLogged.Free;
  FSeen.Free;
  FListeners.Free;
  inherited Destroy;
end;

function TAtlasLocalHistoryNews.AddListener(const AChanged: TProc): Integer;
var
  mListener: TListener;
begin
  Inc(FNextId);
  mListener.Id := FNextId;
  mListener.Changed := AChanged;
  FListeners.Add(mListener);
  Result := mListener.Id;
end;

function TAtlasLocalHistoryNews.IndexOf(AListener: Integer): Integer;
begin
  Result := FListeners.Count - 1;
  while (Result >= 0) and (FListeners[Result].Id <> AListener) do
  begin
    Dec(Result);
  end;
end;

procedure TAtlasLocalHistoryNews.RemoveListener(AListener: Integer);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AListener);
  if mIndex >= 0 then
  begin
    FListeners.Delete(mIndex);
  end;
end;

procedure TAtlasLocalHistoryNews.Tell;
var
  mListener: TListener;
begin
  if FSilent then
  begin
    Exit;
  end;
  // Über eine Kopie: Ein Zuhörer darf sich und andere abmelden.
  for mListener in FListeners.ToArray do
  begin
    if IndexOf(mListener.Id) >= 0 then
    begin
      TAtlasGuard.Run(TAtlasFeature.LocalHistory, mListener.Changed);
    end;
  end;
end;

procedure TAtlasLocalHistoryNews.Look(const AHistory: IAtlasLocalHistory);
var
  mSeen, mNow: TSeen;
  mSelf: IAtlasLocalHistoryNews;
begin
  mNow.Revision := AHistory.Index.Revision;
  mNow.Error := AHistory.LastError;
  if not FSeen.TryGetValue(AHistory.Root, mSeen) then
  begin
    mSeen := Default(TSeen);
  end;
  if (mNow.Revision = mSeen.Revision) and (mNow.Error = mSeen.Error) then
  begin
    Exit;
  end;
  FSeen.AddOrSetValue(AHistory.Root, mNow);
  LogOnce(mNow.Error);
  mSelf := Self;
  TAtlasMainThread.Queue(TAtlasFeature.LocalHistory,
    procedure
    begin
      mSelf.Tell;
    end);
end;

procedure TAtlasLocalHistoryNews.LogOnce(const AError: string);
begin
  if (AError <> '') and (FLogged.Count < cMaxLogged) and not FLogged.Contains(AError) then
  begin
    FLogged.Add(AError);
    FLog(cLogPrefix + TAtlasGuard.SafeMessage(AError));
  end;
end;

function TAtlasLocalHistoryNews.Turn: Integer;
begin
  Result := FTurn;
end;

procedure TAtlasLocalHistoryNews.Renew;
begin
  Inc(FTurn);
end;

procedure TAtlasLocalHistoryNews.Deliver(ATurn: Integer; const ADone: TProc);
var
  mSelf: IAtlasLocalHistoryNews;
  mDone: TProc;
  mTurn: Integer;
begin
  if not Assigned(ADone) then
  begin
    Exit;
  end;
  mSelf := Self;
  mDone := ADone;
  mTurn := ATurn;
  TAtlasMainThread.Queue(TAtlasFeature.LocalHistory,
    procedure
    begin
      if mSelf.Turn = mTurn then
      begin
        mDone();
      end;
    end);
end;

procedure TAtlasLocalHistoryNews.Silence;
begin
  Renew;
  FSilent := True;
  FListeners.Clear;
end;

end.
