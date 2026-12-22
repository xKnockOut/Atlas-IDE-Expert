/// <summary>Fragen nach der Zustimmung zu Aufgaben vor dem Build, gesammelt über alle Projekte, und die Neubauten
/// danach.</summary>
/// <remarks>
/// Im Compile-Ereignis steht keine modale Frage: Der Build bricht ab, und das Projekt kommt in diese Reihe. Gefragt
/// wird über TAtlasMainThread nach dem Ereignis, ein Projekt nach dem anderen; meldet die IDE während einer Frage das
/// nächste Projekt einer Gruppe, wartet es hier, statt seine Frage in deren Nachrichtenschleife zu zeigen. Danach
/// baut Atlas die Projekte nacheinander neu, das nächste erst nach dem Ende des vorigen.
/// Nach jeder Antwort wird neu gebaut: Abgelehnt ist die Aufgabe, nicht der Build; der Läufer lässt sie dann aus,
/// meldet sie und fragt nicht noch einmal. Wie die Rückfrage des Neubau-Dienstes (Atlas.IDE.Build.Rebuild.Contract).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Tasks.TrustQueue;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Trust;

type
  /// <summary>Build von AProject neu starten; False mit Grund, sonst kommt ADone (darf nil sein) am Ende des Builds.
  /// </summary>
  TAtlasTasksRebuildFunc = reference to function(const AProject: TAtlasCompileProject; const ADone: TProc;
    out AReason: string): Boolean;
  /// <summary>Zeile in der Meldungsansicht (Gruppe Atlas); AShow holt die Ansicht nach vorn.</summary>
  TAtlasTaskSay = reference to procedure(const AText: string; AShow: Boolean);

  IAtlasTaskTrustQueue = interface
    ['{3D7A5E18-60C2-4B9F-8F14-B2E97D0A6C53}']
    /// <summary>Fragt nach dem laufenden Ereignis nach ATasks von AProject und baut es dann mit ARebuild neu.</summary>
    procedure Add(const AProject: TAtlasCompileProject; const ATasks: TAtlasTaskDefinitions;
      const ARebuild: TAtlasTasksRebuildFunc);
  end;

  /// <summary>Eingereihte Aufrufe halten die Reihe über ihre Schnittstelle; AAlive sagt ihnen, ob es den Läufer (und
  /// mit ihm ATrust und ASay) noch gibt.</summary>
  TAtlasTaskTrustQueue = class(TInterfacedObject, IAtlasTaskTrustQueue)
  private type
    TItem = record
      Project: TAtlasCompileProject;
      Tasks: TAtlasTaskDefinitions;
      Rebuild: TAtlasTasksRebuildFunc;
    end;
  private
    FTrust: TAtlasTaskTrust;
    FSay: TAtlasTaskSay;
    FAlive: TFunc<Boolean>;
    FQuestions: TArray<TItem>;
    FBuilds: TArray<TItem>;
    /// <summary>Die Fragen sind eingereiht oder laufen.</summary>
    FAsking: Boolean;
    FBuilding: Boolean;
    /// <summary>Nimmt den ersten Eintrag aus AItems heraus; AItems darf nicht leer sein.</summary>
    class function TakeFirst(var AItems: TArray<TItem>): TItem; static;
    /// <summary>Fragt für jedes wartende Projekt nach, auch für die, die währenddessen dazukommen, und beginnt dann mit
    /// den Neubauten.</summary>
    procedure AskAll;
    /// <summary>Startet den nächsten Neubau, wenn keiner läuft; einer, der nicht startet, wird gemeldet und
    /// übersprungen.</summary>
    procedure BuildNext;
    /// <summary>BuildNext nach dem laufenden Ereignis; FBuilding bleibt so lange gesetzt.</summary>
    procedure BuildEnded;
    /// <summary>Rückruf für das Ende eines Neubaus; er hält die Reihe über ihre Schnittstelle.</summary>
    function WhenBuilt: TProc;
  public
    /// <summary>Reihe für ATrust (gehört dem Läufer); ASay meldet Neubauten und Fehler, AAlive sagt, ob es den Läufer
    /// noch gibt.</summary>
    constructor Create(ATrust: TAtlasTaskTrust; const ASay: TAtlasTaskSay; const AAlive: TFunc<Boolean>);
    /// <inheritdoc/>
    procedure Add(const AProject: TAtlasCompileProject; const ATasks: TAtlasTaskDefinitions;
      const ARebuild: TAtlasTasksRebuildFunc);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.Tasks.Texts;

{ TAtlasTaskTrustQueue }

constructor TAtlasTaskTrustQueue.Create(ATrust: TAtlasTaskTrust; const ASay: TAtlasTaskSay;
  const AAlive: TFunc<Boolean>);
begin
  inherited Create;
  FTrust := ATrust;
  FSay := ASay;
  FAlive := AAlive;
end;

class function TAtlasTaskTrustQueue.TakeFirst(var AItems: TArray<TItem>): TItem;
begin
  Result := AItems[0];
  AItems := Copy(AItems, 1, MaxInt);
end;

procedure TAtlasTaskTrustQueue.Add(const AProject: TAtlasCompileProject; const ATasks: TAtlasTaskDefinitions;
  const ARebuild: TAtlasTasksRebuildFunc);
var
  mItem: TItem;
  mKeep: IAtlasTaskTrustQueue;
begin
  mItem.Project := AProject;
  mItem.Tasks := ATasks;
  mItem.Rebuild := ARebuild;
  FQuestions := FQuestions + [mItem];
  if FAsking then
  begin
    Exit;
  end;
  FAsking := True;
  mKeep := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tasks,
    procedure
    begin
      if mKeep <> nil then
      begin
        AskAll;
      end;
    end);
end;

procedure TAtlasTaskTrustQueue.AskAll;
var
  mItem: TItem;
  mRefused: TArray<string>;
begin
  try
    // Während einer Frage können weitere Projekte dazukommen.
    while FAlive() and (FQuestions <> nil) do
    begin
      mItem := TakeFirst(FQuestions);
      TAtlasTaskTrust.Filter(FTrust, mItem.Project.FileName, mItem.Tasks, True, mRefused);
      FBuilds := FBuilds + [mItem];
    end;
  finally
    FAsking := False;
  end;
  BuildNext;
end;

procedure TAtlasTaskTrustQueue.BuildNext;
var
  mItem: TItem;
  mReason: string;
begin
  while not FBuilding and (FBuilds <> nil) and FAlive() do
  begin
    mItem := TakeFirst(FBuilds);
    FSay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.TrustRebuild, [ExtractFileName(mItem.Project.FileName)]), False);
    // Vor dem Aufruf: Das Ende kann schon darin kommen.
    FBuilding := True;
    if not mItem.Rebuild(mItem.Project, WhenBuilt(), mReason) then
    begin
      FBuilding := False;
      FSay(TAtlasTasksTexts.Fmt(TAtlasTasksTextId.GateRebuild, [mReason]), True);
    end;
  end;
end;

function TAtlasTaskTrustQueue.WhenBuilt: TProc;
var
  mKeep: IAtlasTaskTrustQueue;
begin
  mKeep := Self;
  Result :=
    procedure
    begin
      if mKeep <> nil then
      begin
        BuildEnded;
      end;
    end;
end;

procedure TAtlasTaskTrustQueue.BuildEnded;
var
  mKeep: IAtlasTaskTrustQueue;
begin
  // Der Läufer der Builds räumt nach dem Rückruf noch auf: den nächsten Build erst danach.
  mKeep := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tasks,
    procedure
    begin
      if mKeep <> nil then
      begin
        FBuilding := False;
        BuildNext;
      end;
    end);
end;

end.
