/// <summary>Erkennt, ob der Hauptthread gerade die Nachricht eines Zeitgebers verarbeitet.</summary>
/// <remarks>
/// Erreicht nach dem Abmelden noch etwas ein Modul, nennt der Selbsttest den Weg (#3926). Einen Zeitgeber ruft die VCL
/// auf demselben Weg wie jedes Ereignis; den Unterschied zeigt nur die Nachricht davor. Solange ein Lauf Module
/// abmeldet, sieht diese Unit darum jede Nachricht der Schleife der IDE und merkt sich, ob es WM_TIMER war. Schickt ein
/// Zeitgeber selbst Nachrichten, zählen deren Empfänger mit als Zeitgeber. Kein Windows-Haken, nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.SelfTest.Adapters.TimerWatch;

interface

uses
  Winapi.Windows,
  Vcl.AppEvnts;

type
  /// <summary>Schaltet das Erkennen ein und aus.</summary>
  IAtlasTimerWatch = interface
    ['{820888B7-183D-4B3C-8B01-19908D10F1F5}']
    /// <summary>AOn: ab jetzt beantwortet TAtlasLateCalls.InTimer die Frage; sonst nicht mehr.</summary>
    procedure Switch(AOn: Boolean);
  end;

  /// <summary>Hört auf die Nachrichten der Anwendung.</summary>
  TAtlasTimerWatch = class(TInterfacedObject, IAtlasTimerWatch)
  private
    FEvents: TApplicationEvents;
    /// <summary>Merkt, ob die Nachricht AMessage von einem Zeitgeber kommt; verarbeitet sie nie selbst.</summary>
    procedure MessageArrived(var AMessage: TMsg; var AHandled: Boolean);
  public
    /// <summary>Hört auf, falls es noch läuft.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Switch(AOn: Boolean);
  end;

implementation

uses
  Winapi.Messages,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.LateCalls;

var
  /// <summary>War die letzte Nachricht der Schleife WM_TIMER? Nur im Hauptthread.</summary>
  GInTimer: Boolean;

/// <summary>Antwort für TAtlasLateCalls.InTimer.</summary>
function InTimer: Boolean;
begin
  Result := GInTimer;
end;

{ TAtlasTimerWatch }

destructor TAtlasTimerWatch.Destroy;
begin
  Switch(False);
  inherited Destroy;
end;

procedure TAtlasTimerWatch.MessageArrived(var AMessage: TMsg; var AHandled: Boolean);
begin
  GInTimer := AMessage.message = WM_TIMER;
end;

procedure TAtlasTimerWatch.Switch(AOn: Boolean);
begin
  if AOn and (FEvents = nil) then
  begin
    GInTimer := False;
    FEvents := TApplicationEvents.Create(nil);
    FEvents.OnMessage := MessageArrived;
    TAtlasLateCalls.InTimer := InTimer;
  end
  else if not AOn and (FEvents <> nil) then
  begin
    TAtlasLateCalls.InTimer := nil;
    FreeAndNil(FEvents);
  end;
end;

end.
