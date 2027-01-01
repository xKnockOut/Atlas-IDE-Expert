/// <summary>Dienste, mit denen das Hosting des Debuggers arbeitet: Base und die Logik der Bereiche.</summary>
/// <remarks>
/// Ersetzt die früheren globalen Plätze je Bereich: Die Shell legt ein Objekt beim Anmelden des Moduls an und gibt es
/// beim Abmelden nach allen Teilen frei. Wer Dienste braucht, bekommt es im Konstruktor. Die Grundlage der
/// Debug-Sitzung (Atlas.IDE.Debugger.Debug.Hosting.Session und die Units, auf denen
/// Atlas.IDE.Debugger.Debug.Hosting.Context aufbaut) nimmt TAtlasDebugServices, Ansichten ohne
/// Zugriff auf die IDE nehmen TAtlasDebugLogic, alles andere TAtlasDebugContext.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Services;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  /// <summary>Logik aller Bereiche und Dienste von Base; unveränderlich nach dem Anlegen.</summary>
  TAtlasDebugServices = class(TAtlasDebugLogic)
  private
    FHost: TAtlasDebugHost;
    FMark: IAtlasDebugLifeMark;
  public
    /// <summary>Übernimmt die Dienste von Base (AHost) und die Logik der Bereiche (ALogic).</summary>
    constructor Create(const AHost: TAtlasDebugHost; const ALogic: TAtlasDebugLogicSet);
    destructor Destroy; override;
    /// <summary>Was noch eingereiht ist, tut danach nichts mehr. Die Shell ruft es beim Abmelden, bevor sie den ersten
    /// Teil freigibt: Wer dabei auf einen Thread wartet, arbeitet die Warteschlange ab.</summary>
    procedure Finish;
    /// <summary>AAction nach dem laufenden Ereignis im Hauptthread; nichts nach Finish.</summary>
    procedure Later(const AAction: TProc);
    /// <summary>AAction aus einem anderen Thread in den Hauptthread; nichts nach Finish.</summary>
    procedure Queue(const AAction: TProc);
    /// <summary>Gilt bis Finish; für Arbeit, die nicht über Later und Queue zurückkommt.</summary>
    property Mark: IAtlasDebugLifeMark read FMark;
    /// <summary>Dienste von Base.</summary>
    property Host: TAtlasDebugHost read FHost;
  end;

implementation

{ TAtlasDebugServices }

constructor TAtlasDebugServices.Create(const AHost: TAtlasDebugHost; const ALogic: TAtlasDebugLogicSet);
begin
  inherited Create(ALogic);
  FHost := AHost;
  FMark := TAtlasDebugLifeMark.Create;
end;

destructor TAtlasDebugServices.Destroy;
begin
  Finish;
  inherited Destroy;
end;

procedure TAtlasDebugServices.Finish;
begin
  if FMark <> nil then
  begin
    FMark.Finish;
  end;
end;

procedure TAtlasDebugServices.Later(const AAction: TProc);
begin
  TAtlasDebugLifeMark.Later(FMark, AAction);
end;

procedure TAtlasDebugServices.Queue(const AAction: TProc);
begin
  TAtlasDebugLifeMark.Queue(FMark, AAction);
end;

end.
