/// <summary>Signal „keine Arbeit an der Sitzung“: zählt laufende Hintergrundarbeiten und lässt auf ihr Ende
/// warten.</summary>
/// <remarks>
/// Zähler und Ereignis ändern sich nur zusammen unter einer Sperre. Sonst könnte ein endender Thread „frei“ melden,
/// nachdem im Hauptthread schon die nächste Arbeit begonnen hat, und StopSession gäbe die Sitzung unter ihr frei
/// (#4560).
/// Threads halten das Signal über das Interface: Wer wartet, darf seinen Besitzer sofort freigeben, auch wenn EndWork
/// noch zurückkehrt.</remarks>
unit Atlas.IDE.Base.Core.Session.WorkSignal;

interface

uses
  System.SyncObjs;

type
  /// <summary>Laufende Hintergrundarbeiten einer Art; aus jedem Thread.</summary>
  IAtlasWorkSignal = interface
    ['{5C0E3C0B-6A0F-4B7E-9C6D-2E4560A1D7F3}']
    /// <summary>Eine Arbeit mehr; vor dem Start ihres Threads rufen.</summary>
    procedure BeginWork;
    /// <summary>Wie BeginWork, aber nur, wenn keine läuft; False = nichts gezählt.</summary>
    function TryBeginWork: Boolean;
    /// <summary>Eine Arbeit ist fertig; danach fasst ihr Thread die Sitzung nicht mehr an.</summary>
    procedure EndWork;
    /// <summary>Wartet höchstens ATimeoutMs, bis keine Arbeit läuft; False = es läuft noch eine.</summary>
    function WaitIdle(ATimeoutMs: Cardinal): Boolean;
  end;

  /// <inheritdoc cref="IAtlasWorkSignal"/>
  TAtlasWorkSignal = class(TInterfacedObject, IAtlasWorkSignal)
  private
    FLock: TCriticalSection;
    /// <summary>Gesetzt genau dann, wenn FCount 0 ist.</summary>
    FIdle: TEvent;
    FCount: Integer;
    /// <summary>Zählt eine Arbeit; nur unter FLock.</summary>
    procedure Count;
  public
    /// <summary>Ohne laufende Arbeit.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc cref="IAtlasWorkSignal.BeginWork"/>
    procedure BeginWork;
    /// <inheritdoc cref="IAtlasWorkSignal.TryBeginWork"/>
    function TryBeginWork: Boolean;
    /// <inheritdoc cref="IAtlasWorkSignal.EndWork"/>
    procedure EndWork;
    /// <inheritdoc cref="IAtlasWorkSignal.WaitIdle"/>
    function WaitIdle(ATimeoutMs: Cardinal): Boolean;
  end;

implementation

{ TAtlasWorkSignal }

constructor TAtlasWorkSignal.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FIdle := TEvent.Create(nil, True, True, '');
end;

destructor TAtlasWorkSignal.Destroy;
begin
  FIdle.Free;
  FLock.Free;
  inherited;
end;

procedure TAtlasWorkSignal.Count;
begin
  Inc(FCount);
  FIdle.ResetEvent;
end;

procedure TAtlasWorkSignal.BeginWork;
begin
  FLock.Enter;
  try
    Count;
  finally
    FLock.Leave;
  end;
end;

function TAtlasWorkSignal.TryBeginWork: Boolean;
begin
  FLock.Enter;
  try
    Result := FCount = 0;
    if Result then
    begin
      Count;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasWorkSignal.EndWork;
begin
  FLock.Enter;
  try
    Dec(FCount);
    if FCount = 0 then
    begin
      FIdle.SetEvent;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasWorkSignal.WaitIdle(ATimeoutMs: Cardinal): Boolean;
begin
  Result := FIdle.WaitFor(ATimeoutMs) = wrSignaled;
end;

end.
