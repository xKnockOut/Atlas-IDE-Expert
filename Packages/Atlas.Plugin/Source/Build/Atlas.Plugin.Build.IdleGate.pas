/// <summary>Ruhe nach dem Übersetzen: Schranke für alles, was nicht in einen laufenden Build fallen darf.</summary>
/// <remarks>
/// Ruhe nach dem Übersetzen, ohne Open Tools API: Schranke für alles, was nicht
/// in einen laufenden Build fallen darf (Dockfenster von sich aus anlegen,
/// Prüfung nach dem Speichern, Erfassen im Designer).
/// Baut die IDE eine Gruppe, in der das Plugin-Projekt selbst steht, entlädt
/// sie das Plugin und lädt es danach neu, mitten im Gruppen-Build. Legt das
/// Plugin dann gleich ein Dockfenster an (Diagnosemodus), stürzt die IDE beim
/// nächsten Projekt in coreide ab (Zugriffsverletzung, Lesen von 0). Darum
/// gilt: Erst wenn kein Projekt und keine Gruppe übersetzt wird und seit dem
/// letzten Compile-Ereignis cQuietMs vergangen sind, ist Ruhe. Die Wartezeit
/// gilt auch ab dem Anlegen: Nach einem Neuladen mitten im Build kennt das
/// Plugin den laufenden Gruppen-Build nicht, das nächste Projekt meldet sich
/// aber innerhalb von cQuietMs.
/// </remarks>
unit Atlas.Plugin.Build.IdleGate;

interface

type
  TAtlasBuildIdleGate = class
  public const
    cQuietMs = 3000;
  private
    FProjects: Integer;
    FGroup: Boolean;
    FLastEvent: UInt64;
    /// <summary>Zeitpunkt des letzten Ereignisses auf ANow setzen.</summary>
    procedure Touch(ANow: UInt64);
  public
    /// <summary>ANow: Zeit in ms (GetTickCount64); ab dann zählt die Ruhezeit.</summary>
    constructor Create(ANow: UInt64);
    /// <summary>Beginn eines Projekts.</summary>
    procedure ProjectStarted(ANow: UInt64);
    /// <summary>Ende eines Projekts.</summary>
    procedure ProjectFinished(ANow: UInt64);
    /// <summary>Beginn eines Gruppenlaufs.</summary>
    procedure GroupStarted(ANow: UInt64);
    /// <summary>Ende der Gruppe; ein fehlendes ProjectFinished zählt damit als erledigt.</summary>
    procedure GroupFinished(ANow: UInt64);
    /// <summary>Kein Compile aktiv und seit dem letzten Ereignis mindestens cQuietMs vergangen.</summary>
    function Idle(ANow: UInt64): Boolean;
  end;

implementation

{ TAtlasBuildIdleGate }

constructor TAtlasBuildIdleGate.Create(ANow: UInt64);
begin
  inherited Create;
  FLastEvent := ANow;
end;

procedure TAtlasBuildIdleGate.Touch(ANow: UInt64);
begin
  if ANow > FLastEvent then
  begin
    FLastEvent := ANow;
  end;
end;

procedure TAtlasBuildIdleGate.ProjectStarted(ANow: UInt64);
begin
  Inc(FProjects);
  Touch(ANow);
end;

procedure TAtlasBuildIdleGate.ProjectFinished(ANow: UInt64);
begin
  // Nach dem Neuladen mitten im Build kann ein Ende ohne Anfang kommen.
  if FProjects > 0 then
  begin
    Dec(FProjects);
  end;
  Touch(ANow);
end;

procedure TAtlasBuildIdleGate.GroupStarted(ANow: UInt64);
begin
  FGroup := True;
  Touch(ANow);
end;

procedure TAtlasBuildIdleGate.GroupFinished(ANow: UInt64);
begin
  FGroup := False;
  FProjects := 0;
  Touch(ANow);
end;

function TAtlasBuildIdleGate.Idle(ANow: UInt64): Boolean;
begin
  Result := not FGroup and (FProjects = 0) and (ANow >= FLastEvent + cQuietMs);
end;

end.
