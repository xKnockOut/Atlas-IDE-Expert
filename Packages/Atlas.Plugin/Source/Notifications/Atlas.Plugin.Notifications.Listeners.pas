/// <summary>Beobachter einer Liste mit Änderungsmeldung, ohne VCL: anmelden, abmelden und außerhalb der Sperre
/// benachrichtigen.</summary>
/// <remarks>
/// Beobachter einer Liste mit Änderungsmeldung (Benachrichtigungszentrale #601,
/// Statusfeld #591, Bereiche der Willkommensseite #753), ohne VCL: Anmelden gibt
/// einen Griff zurück, mit dem der Beobachter sich wieder abmeldet. Changed
/// erhöht die Version (Zähler aller Änderungen) und ruft die Beobachter außerhalb
/// der Sperre, damit sie die meldende Liste lesen dürfen; ein Fehler im
/// Beobachter darf die meldende Funktion nicht stören. Threadsicher.
/// - TAtlasNotificationListeners: Beobachter ohne Angabe (TProc).
/// - TAtlasListeners&lt;T&gt;: Beobachter erhalten mit jeder Meldung einen Wert, etwa
///   die Kennung des geänderten Eintrags (TProc&lt;T&gt;).
/// - RemoveOwned meldet alle Beobachter ab, deren Code einem Modul gehört, das
///   gerade entladen wird (TAtlasOwnedCode); sonst riefe die nächste Meldung
///   Code, der nicht mehr im Speicher liegt.
/// Gesperrt wird mit Acquire/Release statt mit den inline-Fassungen Enter/Leave: Generische Rümpfe werden in den
/// Units der Module ausgeprägt, die System.SyncObjs nicht einbinden (H2443).
/// </remarks>
unit Atlas.Plugin.Notifications.Listeners;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections;

type
  /// <summary>Gehört die Methodenreferenz bzw. das Interface an AReference (der Zeiger auf die Schnittstelle) dem
  /// Modul, das gerade abgemeldet wird? Die Komposition entscheidet über das Modul des Codes; Tests über die
  /// Instanz. Ein Typ für alle Listen, die Rückrufe von Modulen halten: TFunc der RTL, damit Aufrufer ihn ohne
  /// diese Unit bilden können (Delphi 12 hält gleich gebaute Methodenreferenztypen auseinander).</summary>
  TAtlasOwnedCode = TFunc<Pointer, Boolean>;

  /// <summary>Anmelden, Abmelden und Version der Beobachter; die Ableitungen rufen sie.</summary>
  TAtlasListenerList<TListener> = class
  private
    FLock: TCriticalSection;
    FListeners: TDictionary<Integer, TListener>;
    FNextHandle: Integer;
    FVersion: Integer;
  protected
    /// <summary>Version erhöhen und die zur Zeit angemeldeten Beobachter liefern (unter der Sperre).</summary>
    function Changing: TArray<TListener>;
  public
    /// <summary>Leere Liste ohne Beobachter, Version 0.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>AListener anmelden; Ergebnis ist der Griff für Remove.</summary>
    function Add(const AListener: TListener): Integer;
    /// <summary>Beobachter mit dem Griff AHandle abmelden; unbekannte Griffe werden übergangen.</summary>
    procedure Remove(AHandle: Integer);
    /// <summary>Alle Beobachter abmelden, deren Code AOwned gehört; Ergebnis: ihre Zahl. Freigegeben werden sie
    /// außerhalb der Sperre.</summary>
    function RemoveOwned(const AOwned: TAtlasOwnedCode): Integer;
    /// <summary>Zahl der Änderungen bisher (steigt mit jeder Meldung).</summary>
    function Version: Integer;
  end;

  TAtlasNotificationListeners = class(TAtlasListenerList<TProc>)
  public
    /// <summary>Version erhöhen und alle Beobachter rufen.</summary>
    procedure Changed;
  end;

  TAtlasListeners<T> = class(TAtlasListenerList<TProc<T>>)
  public
    /// <summary>Version erhöhen und alle Beobachter mit AValue rufen.</summary>
    procedure Changed(const AValue: T);
  end;

implementation


uses
  Atlas.Text.Reporting;

{ TAtlasListenerList<TListener> }

constructor TAtlasListenerList<TListener>.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FListeners := TDictionary<Integer, TListener>.Create;
end;

destructor TAtlasListenerList<TListener>.Destroy;
begin
  FListeners.Free;
  FLock.Free;
  inherited Destroy;
end;

function TAtlasListenerList<TListener>.Add(const AListener: TListener): Integer;
begin
  FLock.Acquire;
  try
    Inc(FNextHandle);
    Result := FNextHandle;
    FListeners.Add(Result, AListener);
  finally
    FLock.Release;
  end;
end;

procedure TAtlasListenerList<TListener>.Remove(AHandle: Integer);
begin
  FLock.Acquire;
  try
    FListeners.Remove(AHandle);
  finally
    FLock.Release;
  end;
end;

function TAtlasListenerList<TListener>.RemoveOwned(const AOwned: TAtlasOwnedCode): Integer;
var
  mPair: TPair<Integer, TListener>;
  mHandles: TArray<Integer>;
  mDropped: TArray<TListener>;
  mIndex: Integer;
begin
  mHandles := nil;
  mDropped := nil;
  FLock.Acquire;
  try
    for mPair in FListeners do
    begin
      if AOwned(PPointer(@mPair.Value)^) then
      begin
        mHandles := mHandles + [mPair.Key];
      end;
    end;
    SetLength(mDropped, Length(mHandles));
    for mIndex := 0 to High(mHandles) do
    begin
      mDropped[mIndex] := FListeners[mHandles[mIndex]];
      FListeners.Remove(mHandles[mIndex]);
    end;
  finally
    FLock.Release;
  end;
  // mDropped wird erst beim Verlassen frei, außerhalb der Sperre.
  Result := Length(mDropped);
end;

function TAtlasListenerList<TListener>.Changing: TArray<TListener>;
begin
  FLock.Acquire;
  try
    Inc(FVersion);
    Result := FListeners.Values.ToArray;
  finally
    FLock.Release;
  end;
end;

function TAtlasListenerList<TListener>.Version: Integer;
begin
  // Nur lesen: Changing erhöht den Zähler unter der Sperre.
  Result := TInterlocked.Add(FVersion, 0);
end;

{ TAtlasNotificationListeners }

procedure TAtlasNotificationListeners.Changed;
var
  mListener: TProc;
begin
  // Außerhalb der Sperre: Beobachter dürfen die meldende Liste lesen.
  for mListener in Changing do
    try
      mListener();
    except
      // Ein Fehler im Beobachter darf die meldende Funktion nicht stören.
      on E: Exception do
      begin
        TReporting.Failed('Beobachter', E); // german-ok Protokoll
      end;
    end;
end;

{ TAtlasListeners<T> }

procedure TAtlasListeners<T>.Changed(const AValue: T);
var
  mListener: TProc<T>;
begin
  // Außerhalb der Sperre: Beobachter dürfen die meldende Liste lesen.
  for mListener in Changing do
    try
      mListener(AValue);
    except
      // Ein Fehler im Beobachter darf die meldende Funktion nicht stören.
      on E: Exception do
      begin
        TReporting.Failed('Beobachter', E); // german-ok Protokoll
      end;
    end;
end;

end.
