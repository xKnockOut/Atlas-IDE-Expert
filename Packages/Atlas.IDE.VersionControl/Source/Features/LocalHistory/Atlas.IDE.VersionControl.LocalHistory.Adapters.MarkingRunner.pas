/// <summary>Läufer der Versionsverwaltung, der vor ändernden Befehlen eine Marke im lokalen Verlauf setzt.</summary>
/// <remarks>
/// #4005: Hülle um den Prozessläufer. Vor pull, checkout, merge, stash (git) und update, switch, merge (svn) ruft sie
/// zuerst die Marke auf und danach den Befehl, immer und unverändert: Ein Fehler der Marke zählt für den lokalen
/// Verlauf und hält den Befehl nicht auf. Wie lange die Marke dauern darf, entscheidet der Aufzeichner.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Adapters.MarkingRunner;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Setzt die Marke und reicht jeden Aufruf an den eigentlichen Läufer weiter.</summary>
  TAtlasLocalHistoryMarkingRunner = class(TInterfacedObject, IAtlasVcsRunner)
  private
    FRunner: IAtlasVcsRunner;
    FBefore: TProc<string, string>;
  public
    /// <summary>ARunner führt die Befehle aus. ABefore bekommt vor einem ändernden dessen Namen („git pull“) und
    /// Ordner, im Thread des Befehls.</summary>
    constructor Create(const ARunner: IAtlasVcsRunner; const ABefore: TProc<string, string>);
    { IAtlasVcsRunner }
    /// <inheritdoc/>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.VersionControl.LocalHistory.Internals.VcsCommands;

{ TAtlasLocalHistoryMarkingRunner }

constructor TAtlasLocalHistoryMarkingRunner.Create(const ARunner: IAtlasVcsRunner;
  const ABefore: TProc<string, string>);
begin
  inherited Create;
  FRunner := ARunner;
  FBefore := ABefore;
end;

function TAtlasLocalHistoryMarkingRunner.Run(const AExecutable: string; const AArguments: TArray<string>;
  const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
var
  mCommand: string;
begin
  mCommand := TAtlasLocalHistoryVcsCommands.NameOf(AExecutable, AArguments);
  if mCommand <> '' then
  begin
    try
      FBefore(mCommand, AWorkingDir);
    except
      on E: Exception do
        TAtlasGuard.Report(TAtlasFeature.LocalHistory, E);
    end;
  end;
  Result := FRunner.Run(AExecutable, AArguments, AWorkingDir, ATimeoutMs);
end;

end.
