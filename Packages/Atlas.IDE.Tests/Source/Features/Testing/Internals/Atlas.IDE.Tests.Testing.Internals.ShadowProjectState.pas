/// <summary>Was das Schattenprojekt vom Mutationslauf braucht, und die Fabrik, über die der Lauf es bekommt.</summary>
/// <remarks>
/// Was das Schattenprojekt des Mutationslaufs (#1460) vom Lauf braucht
/// (TAtlasIdeMutationShadowSetup), und die Fabrik, über die der Lauf
/// (Atlas.IDE.Tests.Testing.Internals.MutationRun) es bekommt. Das Schattenprojekt selbst steht in
/// Atlas.IDE.Tests.Testing.Internals.ShadowProject; die Komposition des Moduls
/// gibt die Fabrik an den Lauf. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ShadowProjectState;

interface

uses
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Contract,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  /// <summary>Baut ATarget.Project vollständig mit Konfiguration und Plattform aus ATarget; False mit Grund, wenn
  /// nicht gebaut wird, sonst kommt ADone nach dem Build.</summary>
  TAtlasMutationBuildFunc = reference to function(const ATarget: TAtlasTestTarget;
    const ADone: TAtlasTestsBuildDone; out AReason: string): Boolean;

  /// <summary>Lebt, solange der Lauf lebt; Cancelled liest auch der Thread der Test-EXE.</summary>
  TAtlasMutationAlive = class(TInterfacedObject)
  private
    FAlive: Boolean;
    FCancelled: Boolean;
  public
    /// <summary>Lebt der Lauf noch?</summary>
    property Alive: Boolean read FAlive write FAlive;
    /// <summary>Wurde der Lauf abgebrochen?</summary>
    property Cancelled: Boolean read FCancelled write FCancelled;
  end;

  /// <summary>Was das Schattenprojekt vom Lauf braucht.</summary>
  TAtlasIdeMutationShadowSetup = record
    /// <summary>Testprojekt des Benutzers und sein Ziel.</summary>
    Original: string;
    Target: TAtlasTestTarget;
    /// <summary>Die mutierte Unit.</summary>
    UnitFile: string;
    Build: TAtlasMutationBuildFunc;
    NewRunner: TAtlasTestsRunnerFactory;
    /// <summary>Gehört dem Lauf und lebt länger.</summary>
    Threads: TAtlasWorkerSlot;
    Alive: TAtlasMutationAlive;
  end;

  /// <summary>Schattenprojekt für den Lauf mit ASetup.</summary>
  TAtlasIdeMutationShadowFactory = reference to function(const ASetup: TAtlasIdeMutationShadowSetup):
    IAtlasMutationShadowProject;

implementation

end.
