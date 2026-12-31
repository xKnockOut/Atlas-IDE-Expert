/// <summary>Beobachter für Bereiche zum aktiven Projekt: meldet, wenn es ein anderes sein kann.</summary>
/// <remarks>
/// Beobachter der IDE für die Karte „&lt;Projekt&gt; für Atlas einrichten“ (#759):
/// meldet, wenn sich das Ziel der Karte ändern kann, also bei einem anderen
/// aktiven Projekt (ofnActiveProjectChanged) und beim Öffnen oder Schließen
/// eines Projekts bzw. einer Projektgruppe (dann ändert sich auch die Liste
/// „Wieder öffnen“). Ersetzt das Vergleichen jede Sekunde: Es lief auch bei
/// geschlossener Willkommensseite und prüfte jedes Mal Dateien im Hauptthread
/// (im Diagnose-Fenster die Willkommensseite alle 1 bis 2 s mit 20 bis 60 ms).
/// Die IDE meldet beim Wechsel mehrere Ereignisse hintereinander (eine Gruppe
/// schließt ihre Projekte einzeln, ofnActiveProjectChanged kommt vor dem
/// Einlesen): OnChanged kommt einmal danach über die Nachrichtenschleife.
/// Jeder Nutzer hat sein eigenes Exemplar: die Karte und die eigenen Kacheln (#3807).</remarks>
unit Atlas.IDE.Welcome.Shell.Setup.ProjectEvents;

interface

uses
  System.SysUtils;

type
  TAtlasIdeSetupProjectEvents = class
  private
    // Beobachter der IDE; außer der IDE hält ihn nur eine eingereihte Meldung.
    FNotifier: TObject;
    FIndex: Integer;
    // Meldung ist eingereiht.
    FQueued: Boolean;
    FOnChanged: TProc;
    /// <summary>Ereignis der IDE: einmal über die Nachrichtenschleife melden.</summary>
    procedure Notified;
    /// <summary>Meldet die Änderung an OnChanged.</summary>
    procedure Deliver;
  public
    /// <summary>AOnChanged: aktives Projekt neu bestimmen (im Hauptthread). Meldet den Beobachter an.</summary>
    constructor Create(const AOnChanged: TProc);
    /// <summary>Meldet den Beobachter ab; eine eingereihte Meldung erreicht danach nichts mehr.</summary>
    destructor Destroy; override;
  end;

implementation

uses
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Welcome.Shell.PageAccess;

type
  /// <summary>Beobachter der IDE; ohne FOwner (nach dem Ende) wirkungslos.</summary>
  TProjectNotifier = class(TNotifierObject, IOTAIDENotifier)
  private
    FOwner: TAtlasIdeSetupProjectEvents;
  public
    procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
    procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
    procedure AfterCompile(Succeeded: Boolean); overload;
  end;

/// <summary>Kann das Ereignis das Ziel der Karte ändern?</summary>
function Concerns(ANotifyCode: TOTAFileNotification; const AFileName: string): Boolean;
begin
  Result := ANotifyCode = ofnActiveProjectChanged;
  if not Result and ((ANotifyCode = ofnFileOpened) or (ANotifyCode = ofnFileClosing)) then
  begin
    Result := TAtlasPageRules.Hits.IsProjectFile(AFileName);
  end;
end;

{ TProjectNotifier }

procedure TProjectNotifier.FileNotification(NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean);
var
  mOwner: TAtlasIdeSetupProjectEvents;
begin
  mOwner := FOwner;
  if mOwner = nil then
  begin
    Exit;
  end;
  // Keine Exception an die IDE (#493), auch nicht aus der Prüfung des Dateinamens.
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if Concerns(NotifyCode, FileName) then
      begin
        mOwner.Notified;
      end;
    end);
end;

procedure TProjectNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TProjectNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

{ TAtlasIdeSetupProjectEvents }

constructor TAtlasIdeSetupProjectEvents.Create(const AOnChanged: TProc);
var
  mServices: IOTAServices;
  mNotifier: TProjectNotifier;
begin
  inherited Create;
  FOnChanged := AOnChanged;
  FIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mNotifier := TProjectNotifier.Create;
    mNotifier.FOwner := Self;
    FNotifier := mNotifier;
    FIndex := mServices.AddNotifier(mNotifier);
  end;
end;

destructor TAtlasIdeSetupProjectEvents.Destroy;
var
  mServices: IOTAServices;
begin
  if FNotifier <> nil then
  begin
    TProjectNotifier(FNotifier).FOwner := nil;
    // RemoveNotifier gibt die Referenz der IDE frei und damit den Beobachter (#493).
    if (FIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
    begin
      mServices.RemoveNotifier(FIndex);
    end;
    FNotifier := nil;
    FIndex := -1;
  end;
  FOnChanged := nil;
  inherited;
end;

procedure TAtlasIdeSetupProjectEvents.Notified;
var
  mDeliver: TThreadProcedure;
  mNotifier: TProjectNotifier;
  mKeep: IInterface;
begin
  if FQueued then
  begin
    Exit;
  end;
  FQueued := True;
  // Lebt der Beobachter noch, wenn die Meldung drankommt? Das weiß sein Gegenüber bei der IDE (FOwner).
  mNotifier := TProjectNotifier(FNotifier);
  mKeep := mNotifier;
  mDeliver :=
    procedure
    begin
      if (mKeep <> nil) and (mNotifier.FOwner <> nil) then
      begin
        mNotifier.FOwner.Deliver;
      end;
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage, mDeliver);
end;

procedure TAtlasIdeSetupProjectEvents.Deliver;
begin
  FQueued := False;
  if Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

end.
