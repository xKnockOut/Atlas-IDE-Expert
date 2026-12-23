/// <summary>Führt einen Befehl des Servers zu Ende, der als Auftrag mit Fortschritt läuft (#2587, #2589).</summary>
/// <remarks>
/// Dauert ein solcher Befehl länger, antwortet der Server vor seinem Zeitlimit mit dem Stand und einer Kennung:
///   {"pending": true, "run": Kennung, "stage": Schritt, "done": Zahl, "total": Zahl}
/// Diese Unit meldet den Stand und fragt mit {"run": Kennung} sofort weiter; gewartet wird im Server, ein Zeitgeber ist
/// nicht nötig. Will der Aufrufer nicht mehr, bricht {"run": Kennung, "cancel": true} den Auftrag ab. Geht das Modul,
/// kommt keine Antwort mehr, und der Server gibt den Auftrag nach einiger Zeit selbst auf. Ohne Open Tools API; nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.ServerJob;

interface

uses
  System.SysUtils;

type
  /// <summary>Schickt AArguments an den Server; ADone bekommt die Antwort, '' ohne. False: kein Server, dann kommt
  /// ADone nicht.</summary>
  TAtlasVcsServerSend = reference to function(const AArguments: string; const ADone: TProc<string>): Boolean;

  /// <summary>Befehle, die als Auftrag laufen.</summary>
  TAtlasVcsServerJob = class
  public
    /// <summary>Beginnt den Befehl mit AArguments über ASend. AProgress hört Schritt, fertige und alle Dateien; mit
    /// False bricht er den Auftrag ab. ADone bekommt einmal die Antwort, '' ohne und nach dem Abbruch. False,
    /// wenn der Server nicht läuft; dann kommt nichts davon.</summary>
    class function Run(const ASend: TAtlasVcsServerSend; const AArguments: string;
      const AProgress: TFunc<string, Integer, Integer, Boolean>; const ADone: TProc<string>): Boolean; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json;

const
  /// <summary>Länger ist kein Stand; so wird eine große Antwort nicht zweimal gelesen.</summary>
  cMaxPendingLength = 1000;

type
  /// <summary>Ein laufender Befehl; die Rückrufe der Anfragen halten ihn.</summary>
  IServerJob = interface
    ['{B1C7E1B2-0E0B-4B1E-8D55-6A7C3C0D9F21}']
    /// <summary>Schickt AArguments; False ohne Server.</summary>
    function Ask(const AArguments: string): Boolean;
  end;

  /// <summary>Umsetzung von IServerJob.</summary>
  TServerJob = class(TInterfacedObject, IServerJob)
  private
    FSend: TAtlasVcsServerSend;
    FProgress: TFunc<string, Integer, Integer, Boolean>;
    FDone: TProc<string>;
    { IServerJob }
    /// <inheritdoc/>
    function Ask(const AArguments: string): Boolean;
    /// <summary>Reicht die Antwort AAnswer weiter oder fragt nach.</summary>
    procedure Answered(const AAnswer: string);
    /// <summary>Meldet den Stand APending und fragt weiter bzw. bricht ab.</summary>
    procedure GoOn(APending: TJSONObject);
    /// <summary>Bricht den Auftrag ARun ab.</summary>
    procedure Cancel(const ARun: string);
  public
    /// <summary>Befehl über ASend mit den Rückrufen AProgress und ADone.</summary>
    constructor Create(const ASend: TAtlasVcsServerSend; const AProgress: TFunc<string, Integer, Integer, Boolean>;
      const ADone: TProc<string>);
  end;

/// <summary>Argumente zum Auftrag ARun; ACancel bricht ihn ab.</summary>
function RunArguments(const ARun: string; ACancel: Boolean): string;
var
  mArgument: TJSONObject;
begin
  mArgument := TJSONObject.Create;
  try
    mArgument.AddPair('run', ARun);
    TJsonBuild.AddFlag(mArgument, 'cancel', ACancel);
    Result := '[' + mArgument.ToJSON([]) + ']';
  finally
    mArgument.Free;
  end;
end;

{ TServerJob }

constructor TServerJob.Create(const ASend: TAtlasVcsServerSend;
  const AProgress: TFunc<string, Integer, Integer, Boolean>; const ADone: TProc<string>);
begin
  inherited Create;
  FSend := ASend;
  FProgress := AProgress;
  FDone := ADone;
end;

function TServerJob.Ask(const AArguments: string): Boolean;
var
  mKeep: IServerJob;
begin
  mKeep := Self;
  Result := FSend(AArguments,
    procedure(AAnswer: string)
    begin
      if mKeep <> nil then
      begin
        Answered(AAnswer);
      end;
    end);
end;

procedure TServerJob.Answered(const AAnswer: string);
var
  mPending: TJSONObject;
begin
  mPending := nil;
  if Length(AAnswer) <= cMaxPendingLength then
  begin
    mPending := TJsonRead.ParseObject(AAnswer);
  end;
  try
    if TJsonRead.Flag(mPending, 'pending') then
    begin
      GoOn(mPending);
    end
    else
    begin
      FDone(AAnswer);
    end;
  finally
    mPending.Free;
  end;
end;

procedure TServerJob.GoOn(APending: TJSONObject);
var
  mRun: string;
begin
  mRun := TJsonRead.Text(APending, 'run');
  if not FProgress(TJsonRead.Text(APending, 'stage'), TJsonRead.Int(APending, 'done'),
    TJsonRead.Int(APending, 'total')) then
  begin
    Cancel(mRun);
    FDone('');
  end
  else if not Ask(RunArguments(mRun, False)) then
  begin
    FDone('');
  end;
end;

procedure TServerJob.Cancel(const ARun: string);
begin
  FSend(RunArguments(ARun, True),
    procedure(AAnswer: string)
    begin
      // Ob er noch lief, ist gleich.
    end);
end;

{ TAtlasVcsServerJob }

class function TAtlasVcsServerJob.Run(const ASend: TAtlasVcsServerSend; const AArguments: string;
  const AProgress: TFunc<string, Integer, Integer, Boolean>; const ADone: TProc<string>): Boolean;
var
  mJob: IServerJob;
begin
  mJob := TServerJob.Create(ASend, AProgress, ADone);
  Result := mJob.Ask(AArguments);
end;

end.
