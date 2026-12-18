/// <summary>Anbindung der Warte-Schranke für Builds an die IDE: eigener Compile-Notifier und Zeitgeber.</summary>
/// <remarks>
/// Anbindung von TAtlasBuildIdleGate an die IDE: ein eigener
/// IOTACompileNotifier (unabhängig vom Feature „Compile“, das abgeschaltet sein
/// kann) und ein Zeitgeber, der wartende Aufträge ausführt, sobald Ruhe ist.
/// Run reiht einen Auftrag ein, etwa das automatische Öffnen eines
/// Dockfensters oder das Erfassen von Rückgängig im Designer; Idle sagt, ob
/// gerade Ruhe ist. Destroy meldet den Notifier ab und verwirft offene
/// Aufträge.
/// Ruhe heißt auch: Kein Fortschrittsdialog des Compilers und kein modaler
/// Dialog ist offen (TAtlasIdeCompilerProgress.Busy). Beim Gruppenbau
/// („Alle erzeugen“) zeigt die IDE den Fortschrittsdialog je Projekt modal,
/// bevor sie das Projekt meldet. Der Zeitgeber liefe dann in dessen
/// Nachrichtenschleife, nach der Ruhezeit also mitten im Build (das Erfassen
/// im Designer schrieb so ein Formular, dessen Packages die IDE gerade neu
/// lädt: Zugriffsverletzung in TWriter).</remarks>
unit Atlas.IDE.Base.Platform.Compile.IdleGate;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.IdleGate;

type
  TAtlasIdeBuildIdleGate = class
  private type
    TNotifier = class(TInterfacedObject, IOTACompileNotifier)
    private
      FOwner: TAtlasIdeBuildIdleGate;
    public
      /// <summary>Ein Projekt beginnt zu compilieren: meldet es der Schranke.</summary>
      procedure ProjectCompileStarted(const Project: IOTAProject; Mode: TOTACompileMode);
      /// <summary>Ein Projekt ist fertig compiliert: meldet es der Schranke.</summary>
      procedure ProjectCompileFinished(const Project: IOTAProject; Result: TOTACompileResult);
      /// <summary>Die Projektgruppe beginnt zu compilieren: meldet es der Schranke.</summary>
      procedure ProjectGroupCompileStarted(Mode: TOTACompileMode);
      /// <summary>Die Projektgruppe ist fertig compiliert: meldet es der Schranke.</summary>
      procedure ProjectGroupCompileFinished(Result: TOTACompileResult);
    end;
  public const
    cTickMs = 250;
  private
    FGate: TAtlasBuildIdleGate;
    FNotifier: TNotifier;
    FNotifierRef: IOTACompileNotifier;
    FNotifierIndex: Integer;
    FTimer: TTimer;
    FFeature: TAtlasFeature;
    FPending: TList<TProc>;
    /// <summary>Takt des Zeitgebers: führt wartende Aufträge aus, sobald Ruhe ist.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Millisekunden seit Systemstart.</summary>
    class function Now: UInt64; static;
  public
    /// <summary>AFeature: unter diesem Feature laufen die Aufträge (Fehler meldet TAtlasGuard).</summary>
    constructor Create(AFeature: TAtlasFeature);
    destructor Destroy; override;
    /// <summary>AProc ausführen, sobald kein Compile läuft und Ruhe ist (im Hauptthread).</summary>
    procedure Run(const AProc: TProc);
    /// <summary>Jetzt Ruhe: kein Compile aktiv, die Ruhezeit seit dem letzten Compile-Ereignis vorbei und weder
    /// Fortschrittsdialog des Compilers noch ein modaler Dialog offen.</summary>
    function Idle: Boolean;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Base.Platform.Compile.Progress;

{ TAtlasIdeBuildIdleGate.TNotifier }

procedure TAtlasIdeBuildIdleGate.TNotifier.ProjectCompileStarted(const Project: IOTAProject; Mode: TOTACompileMode);
begin
  if FOwner <> nil then
  begin
    FOwner.FGate.ProjectStarted(TAtlasIdeBuildIdleGate.Now);
  end;
end;

procedure TAtlasIdeBuildIdleGate.TNotifier.ProjectCompileFinished(const Project: IOTAProject;
  Result: TOTACompileResult);
begin
  if FOwner <> nil then
  begin
    FOwner.FGate.ProjectFinished(TAtlasIdeBuildIdleGate.Now);
  end;
end;

procedure TAtlasIdeBuildIdleGate.TNotifier.ProjectGroupCompileStarted(Mode: TOTACompileMode);
begin
  if FOwner <> nil then
  begin
    FOwner.FGate.GroupStarted(TAtlasIdeBuildIdleGate.Now);
  end;
end;

procedure TAtlasIdeBuildIdleGate.TNotifier.ProjectGroupCompileFinished(Result: TOTACompileResult);
begin
  if FOwner <> nil then
  begin
    FOwner.FGate.GroupFinished(TAtlasIdeBuildIdleGate.Now);
  end;
end;

{ TAtlasIdeBuildIdleGate }

constructor TAtlasIdeBuildIdleGate.Create(AFeature: TAtlasFeature);
var
  mServices: IOTACompileServices;
begin
  inherited Create;
  FFeature := AFeature;
  FGate := TAtlasBuildIdleGate.Create(Now);
  FPending := TList<TProc>.Create;
  FNotifierIndex := -1;
  if Supports(BorlandIDEServices, IOTACompileServices, mServices) then
  begin
    FNotifier := TNotifier.Create;
    FNotifier.FOwner := Self;
    FNotifierRef := FNotifier;
    FNotifierIndex := mServices.AddNotifier(FNotifierRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasIdeBuildIdleGate.Destroy;
var
  mServices: IOTACompileServices;
begin
  // Erst abmelden, dann freigeben (#493); die IDE hält den Notifier evtl. noch.
  FreeAndNil(FTimer);
  if FNotifier <> nil then
  begin
    FNotifier.FOwner := nil;
  end;
  if (FNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTACompileServices, mServices) then
  begin
    mServices.RemoveNotifier(FNotifierIndex);
  end;
  FNotifierRef := nil;
  FPending.Free;
  FGate.Free;
  inherited;
end;

procedure TAtlasIdeBuildIdleGate.TimerTick(Sender: TObject);
var
  mProcs: TArray<TProc>;
  mProc: TProc;
begin
  if not Idle then
  begin
    Exit;
  end;
  FTimer.Enabled := False;
  mProcs := FPending.ToArray;
  FPending.Clear;
  for mProc in mProcs do
  begin
    TAtlasGuard.Run(FFeature, mProc);
  end;
end;

class function TAtlasIdeBuildIdleGate.Now: UInt64;
begin
  Result := TThread.GetTickCount64;
end;

procedure TAtlasIdeBuildIdleGate.Run(const AProc: TProc);
begin
  FPending.Add(AProc);
  FTimer.Enabled := True;
end;

function TAtlasIdeBuildIdleGate.Idle: Boolean;
begin
  Result := FGate.Idle(Now) and not TAtlasIdeCompilerProgress.Busy;
end;

end.
