/// <summary>Führt Arbeit der Willkommensseite erst im Leerlauf der IDE aus.</summary>
/// <remarks>
/// Beim Beenden schließt die IDE ihre Projekte und arbeitet dabei eingereihte Nachrichten noch ab, kehrt aber nicht
/// mehr in den Leerlauf ihrer Hauptschleife zurück. Was hier wartet, entfällt dann (#4720): kein Abgleich der
/// Willkommensseite und kein „Atlas-Start“ kurz vor dem Ende. Der Leerlauf eines modalen Dialogs („Änderungen
/// speichern?“) zählt nicht, er gehört noch zum Schließen.</remarks>
unit Atlas.IDE.Welcome.Shell.IdleWork;

interface

uses
  System.SysUtils,
  Vcl.AppEvnts,
  Atlas.IDE.Welcome.Core.IdleQueue;

type
  /// <summary>Wartende Arbeit am Leerlauf der Anwendung; nur im Hauptthread.</summary>
  TAtlasIdeWelcomeIdleWork = class
  private
    FQueue: TAtlasWelcomeIdleQueue;
    FEvents: TApplicationEvents;
    /// <summary>Leerlauf der Anwendung.</summary>
    procedure AppIdle(Sender: TObject; var Done: Boolean);
  public
    /// <summary>Hängt sich an den Leerlauf der Anwendung.</summary>
    constructor Create;
    /// <summary>Verwirft, was noch wartet.</summary>
    destructor Destroy; override;
    /// <summary>AWork im nächsten Leerlauf ausführen; je AName nur der letzte Auftrag.</summary>
    procedure Put(const AName: string; const AWork: TProc);
    /// <summary>Verwirft alle wartenden Aufträge.</summary>
    procedure Clear;
    /// <summary>Wartendes ausführen, außer beim Beenden (ATerminated) und in modalen Dialogen (AModalLevel &gt; 0).
    /// </summary>
    procedure Idle(ATerminated: Boolean; AModalLevel: Integer);
  end;

implementation

uses
  Vcl.Forms;

{ TAtlasIdeWelcomeIdleWork }

constructor TAtlasIdeWelcomeIdleWork.Create;
begin
  inherited Create;
  FQueue := TAtlasWelcomeIdleQueue.Create;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnIdle := AppIdle;
end;

destructor TAtlasIdeWelcomeIdleWork.Destroy;
begin
  FreeAndNil(FEvents);
  FreeAndNil(FQueue);
  inherited;
end;

procedure TAtlasIdeWelcomeIdleWork.AppIdle(Sender: TObject; var Done: Boolean);
begin
  Idle(Application.Terminated, Application.ModalLevel);
end;

procedure TAtlasIdeWelcomeIdleWork.Put(const AName: string; const AWork: TProc);
begin
  FQueue.Put(AName, AWork);
end;

procedure TAtlasIdeWelcomeIdleWork.Clear;
begin
  FQueue.Clear;
end;

procedure TAtlasIdeWelcomeIdleWork.Idle(ATerminated: Boolean; AModalLevel: Integer);
begin
  if not ATerminated and (AModalLevel = 0) then
  begin
    FQueue.Idle;
  end;
end;

end.
