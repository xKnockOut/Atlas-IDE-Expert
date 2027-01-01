/// <summary>Verliehener Prozessläufer: Sein Besitzer nimmt ihn zurück, auch wenn ihn noch jemand hält.</summary>
/// <remarks>
/// Eine Umsetzung von IAtlasVersionControl hält ihren Läufer, solange sie lebt, und andere Module merken sich die
/// Umsetzung (etwa TAtlasVcsWatch). Der Läufer der Versionsverwaltung führt Code ihres Moduls aus; nach dessen Entladen
/// darf ihn niemand mehr aufrufen oder freigeben. Diese Hülle gehört dagegen zu Base und überlebt das Modul.</remarks>
unit Atlas.VersionControl.Repository.LentRunner;

interface

uses
  System.SyncObjs,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Läufer, den sein Besitzer zurücknehmen kann.</summary>
  IAtlasVcsLentRunner = interface(IAtlasVcsRunner)
    ['{B7D41C5E-90A2-4F6D-8C13-2E5A7B09D846}']
    /// <summary>Lässt den eigentlichen Läufer los. Danach startet Run nichts mehr und meldet Cancelled.</summary>
    procedure TakeBack;
  end;

  /// <summary>Reicht jeden Aufruf weiter, bis TakeBack den eigentlichen Läufer loslässt; aus jedem Thread.</summary>
  TAtlasVcsLentRunner = class(TInterfacedObject, IAtlasVcsRunner, IAtlasVcsLentRunner)
  private
    FLock: TCriticalSection;
    FRunner: IAtlasVcsRunner;
  public
    /// <summary>Verleiht ARunner.</summary>
    constructor Create(const ARunner: IAtlasVcsRunner);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
    /// <inheritdoc/>
    procedure TakeBack;
  end;

implementation

uses
  Atlas.Text.Locked;

{ TAtlasVcsLentRunner }

constructor TAtlasVcsLentRunner.Create(const ARunner: IAtlasVcsRunner);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FRunner := ARunner;
end;

destructor TAtlasVcsLentRunner.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TAtlasVcsLentRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mRunner: IAtlasVcsRunner;
begin
  mRunner := TTextLocked.Read<IAtlasVcsRunner>(FLock, FRunner);
  if mRunner = nil then
  begin
    Result := TAtlasVcsRunResult.Make(TAtlasVcsOutcome.Cancelled, 0, nil);
  end
  else
  begin
    Result := mRunner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
  end;
end;

procedure TAtlasVcsLentRunner.TakeBack;
var
  mRunner: IAtlasVcsRunner;
begin
  // mRunner gibt den Läufer erst nach der Sperre frei: Dabei läuft Code seines Besitzers.
  FLock.Enter;
  try
    mRunner := FRunner;
    FRunner := nil;
  finally
    FLock.Leave;
  end;
end;

end.
