/// <summary>Probe, Abbruch und geschätzte Dauer für Werkzeuge, die mehrere Stände bauen und testen.</summary>
/// <remarks>
/// Hosted-Feature Mcp: Was find_breaking_commit und find_breaking_change (#3932) je Aufruf brauchen, um Stände zu
/// bauen und zu testen: das
/// Testprojekt, die Probe (Mcp.Internals.TestStates) über Kommandozeile oder laufende IDE, der Abbruchwunsch des Aufrufs
/// (notifications/cancelled oder geschlossene Eingabe: Der Client ist fort) und die Dauer eines Baus als Schätzung.
///
/// Bau über die IDE: Das Projekt der Arbeitskopie ist dort nicht offen. Die IDE öffnet es je Stand nur für den Bau
/// (temporary) nach mcp.openProjects; gefragt wird höchstens einmal je Suche. Baut die IDE gerade für den Benutzer,
/// wartet die Suche bis zu zehn Minuten, sobald sie schon einen Stand gebaut hat; beim ersten Stand meldet das
/// Werkzeug den Grund gleich.
/// </remarks>
unit Mcp.Internals.Tools.TestStates;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Mcp.Contract.TestStates,
  Mcp.Internals.IdeBuilds,
  Mcp.Internals.Tools.Context;

type
  /// <summary>Was ein Werkzeugaufruf für seine Stände bekommt.</summary>
  TMcpTestStateCall = record
    /// <summary>Baut und testet einen Stand; nil bei dryRun.</summary>
    Probe: TMcpTestStateProbe;
    /// <summary>Hat der Client den Aufruf abgebrochen?</summary>
    Cancelled: TFunc<Boolean>;
    /// <summary>Meldet dem Client den Beginn eines Baus (notifications/progress); nil, wenn er nicht danach fragt.
    /// </summary>
    Progress: TProc<Integer, Integer>;
    /// <summary>Dauer eines Baus nach dem letzten Bau desselben Projekts in der IDE; 0 = unbekannt.</summary>
    StepSeconds: Integer;
  end;

  /// <summary>Stellt TMcpTestStateCall aus Kontext und Argumenten zusammen.</summary>
  TMcpTestStateCalls = class
  public
    /// <summary>Testnamen aus dem Argument AName: Liste oder einzelne Zeichenkette; EMcpToolError ohne.</summary>
    class function TestsOf(const AArguments: TJSONObject; const AName: string): TArray<string>; static;
    /// <summary>Zahl aus dem Argument AName, ohne Angabe ADefault; EMcpToolError außerhalb von 1 bis AMax.</summary>
    class function CountOf(const AArguments: TJSONObject; const AName: string; ADefault, AMax: Integer): Integer;
      static;
    /// <summary>Aufruf für das Testprojekt AProject ('' = das einzige unter dem Arbeitsordner). ADryRun: ohne Probe;
    /// ein fehlendes Testprojekt ist dann kein Fehler. Sonst EMcpToolError ohne passendes Projekt.</summary>
    class function Make(const AContext: TMcpToolContext; const AProject: string; ADryRun: Boolean):
      TMcpTestStateCall; static;
    /// <summary>Sekunden des Baus ABuild, aufgerundet; 0, wenn er nicht zu AProject gehört, nur prüfte oder
    /// scheiterte.</summary>
    class function StepSecondsOf(const ABuild: TIdeBuild; const AProject: string): Integer; static;
    /// <summary>Fragt AAsk höchstens einmal und gibt danach dieselbe Antwort.</summary>
    class function AskOnce(const AAsk: TMcpMayOpenFunc): TMcpMayOpenFunc; static;
    /// <summary>Ruft ABuild, solange die IDE beschäftigt ist (EMcpIdeBusy), höchstens APatienceMs lang; nach einem
    /// Abbruch ein Ergebnis ohne Erfolg.</summary>
    class function BuildPatiently(const ABuild: TFunc<TIdeBuild>; const ACancelled: TFunc<Boolean>;
      APatienceMs: Int64): TIdeBuild; static;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.StrUtils,
  System.Diagnostics,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Localization.Texts,
  Mcp.Internals.BuildTools,
  Mcp.Internals.Progress,
  Mcp.Contract.Errors,
  Mcp.Internals.TestRuns,
  Mcp.Internals.TestStates,
  Mcp.Internals.TestTools,
  Mcp.Internals.IdeConnection,
  Mcp.Internals.Tools.Question;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Unit.</summary>
  TMcpTestStateText = (CountRange);
{$SCOPEDENUMS OFF}

const
  /// <summary>Texte in beiden Sprachen.</summary>
  cTexts: array[TMcpTestStateText] of TAtlasText = (
    (De: '"%s" muss eine Zahl von %d bis %d sein'; En: '"%s" must be a number from %d to %d'));

  /// <summary>Millisekunden je Sekunde.</summary>
  cMsPerSecond = 1000;
  /// <summary>So lange darf die IDE zwischen zwei Ständen für den Benutzer bauen.</summary>
  cPatienceMs = 10 * 60 * cMsPerSecond;
  /// <summary>Art eines Baus in der IDE, der nur die Syntax prüft.</summary>
  cCheckKind = 'check';

/// <summary>Keine Projektdateien vorab: Der volle Pfad der Arbeitskopie genügt.</summary>
/// <remarks>Liefert die Methodenreferenz fertig: Entstünde sie erst in IdeBuildOf in mOpen, das dessen anonyme Methode
/// einfängt, hielte sich deren Rahmen selbst fest und käme nie frei.</remarks>
function NoCandidates: TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    begin
      Result := nil;
    end;
end;

/// <summary>Baut das Projekt eines Stands in der laufenden IDE.</summary>
function IdeBuildOf(const AContext: TMcpToolContext; const ACancelled: TFunc<Boolean>): TMcpIdeStateBuild;
var
  mIde: TMcpIde;
  mOpen: TMcpIdeOpen;
  mRoot: string;
begin
  mIde := TMcpIde.ForWorkspace(AContext.Adapters.Process, AContext.Workspace);
  mRoot := AContext.Root;
  mOpen := IdeOpenOf(AContext);
  mOpen.Candidates := NoCandidates();
  mOpen.MayOpen := TMcpTestStateCalls.AskOnce(mOpen.MayOpen);
  mOpen.Temporary := True;
  Result :=
    function(const ATarget: TMcpTestTarget; AFull, APatient: Boolean): TIdeBuild
    var
      mTarget: TMcpTestTarget;
      mMode: string;
    begin
      mTarget := ATarget;
      mMode := IfThen(AFull, 'build', 'make');
      Result := TMcpTestStateCalls.BuildPatiently(
        function: TIdeBuild
        begin
          Result := mIde.BuildInIde(mRoot, mTarget.Project, mMode, mTarget.Configuration, mTarget.Platform, mOpen);
        end, ACancelled, IfThen(APatient, cPatienceMs, 0));
    end;
end;

{ TMcpTestStateCalls }

class function TMcpTestStateCalls.TestsOf(const AArguments: TJSONObject; const AName: string): TArray<string>;
var
  mSingle: string;
begin
  Result := TJsonRead.TrimmedStrings(AArguments, AName);
  mSingle := TJsonRead.TrimmedText(AArguments, AName);
  if (Result = nil) and (mSingle <> '') then
  begin
    Result := [mSingle];
  end;
  if Result = nil then
  begin
    raise EMcpToolError.Create(TRequestTexts.Missing([AName]));
  end;
end;

class function TMcpTestStateCalls.CountOf(const AArguments: TJSONObject; const AName: string; ADefault,
  AMax: Integer): Integer;
begin
  Result := TJsonRead.IntOr(AArguments, AName, ADefault);
  if (Result < 1) or (Result > AMax) then
  begin
    raise EMcpToolError.Create(cTexts[TMcpTestStateText.CountRange].Fmt([AName, 1, AMax]));
  end;
end;

class function TMcpTestStateCalls.StepSecondsOf(const ABuild: TIdeBuild; const AProject: string): Integer;
begin
  Result := 0;
  if ABuild.Success and not SameText(ABuild.Kind, cCheckKind) and TPathKeys.Same(ABuild.Project, AProject) then
  begin
    Result := (ABuild.DurationMs + cMsPerSecond - 1) div cMsPerSecond;
  end;
end;

class function TMcpTestStateCalls.AskOnce(const AAsk: TMcpMayOpenFunc): TMcpMayOpenFunc;
var
  mAsk: TMcpMayOpenFunc;
  mAsked, mAllowed: Boolean;
  mReason: string;
begin
  mAsk := AAsk;
  mAsked := False;
  mAllowed := False;
  mReason := '';
  Result :=
    function(const AProjectFile: string; out AReason: string): Boolean
    begin
      if not mAsked then
      begin
        mAllowed := mAsk(AProjectFile, mReason);
        mAsked := True;
      end;
      AReason := mReason;
      Result := mAllowed;
    end;
end;

/// <summary>Pause vor der nächsten Frage an eine beschäftigte IDE (sie antwortet sofort, #3932); endet bei einem
/// Abbruch früher.</summary>
procedure PauseBeforeRetry(const ACancelled: TFunc<Boolean>);
const
  /// <summary>Pause zwischen zwei Fragen.</summary>
  cRetryMs = 1000;
  /// <summary>So oft wird dabei nach dem Abbruch gesehen.</summary>
  cSliceMs = 50;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  while (mWatch.ElapsedMilliseconds < cRetryMs) and not ACancelled() do
  begin
    TThread.Sleep(cSliceMs);
  end;
end;

class function TMcpTestStateCalls.BuildPatiently(const ABuild: TFunc<TIdeBuild>; const ACancelled: TFunc<Boolean>;
  APatienceMs: Int64): TIdeBuild;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Result := Default(TIdeBuild);
  while not ACancelled() do
  begin
    try
      Exit(ABuild());
    except
      on EMcpIdeBusy do
      begin
        if mWatch.ElapsedMilliseconds >= APatienceMs then
        begin
          raise;
        end;
        PauseBeforeRetry(ACancelled);
      end;
    end;
  end;
end;

/// <summary>Testprojekt zu AProject unter der Wurzel; mit AOptional '' statt EMcpToolError, wenn keins
/// passt.</summary>
function ProjectOf(const AContext: TMcpToolContext; const AProject: string; AOptional: Boolean): string;
begin
  try
    Result := TMcpTestRuns.ProjectOf(AContext.Guard, AContext.Root, AProject, AContext.Encodings);
  except
    on EMcpToolError do
    begin
      if not AOptional then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
end;

class function TMcpTestStateCalls.Make(const AContext: TMcpToolContext; const AProject: string; ADryRun: Boolean):
  TMcpTestStateCall;
var
  mOptions: TMcpTestStateOptions;
  mServices: TMcpTestStateServices;
  mBuild: TIdeBuild;
begin
  Result := Default(TMcpTestStateCall);
  Result.Cancelled := CancelledOfRequest();
  mOptions := Default(TMcpTestStateOptions);
  mOptions.Project := ProjectOf(AContext, AProject, ADryRun);
  if (mOptions.Project <> '') and TMcpBuildTools.LastBuild(AContext.Root, mBuild) then
  begin
    Result.StepSeconds := StepSecondsOf(mBuild, mOptions.Project);
  end;
  if ADryRun then
  begin
    Exit;
  end;
  Result.Progress := TMcpProgress.Reporter(AContext.Server.Outgoing);
  mOptions.TimeoutMs := Int64(TMcpTestTools.cDefaultTimeoutSeconds) * cMsPerSecond;
  mOptions.Cancelled := Result.Cancelled;
  mServices.Encodings := AContext.Encodings;
  mServices.NewProcess := AContext.Adapters.NewProcess;
  mServices.CommandLine := AContext.Adapters.CommandLineBuilds;
  mServices.IdeBuild := IdeBuildOf(AContext, Result.Cancelled);
  mServices.Ticks :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
  mServices.Wait :=
    procedure(AMs: Cardinal)
    begin
      TThread.Sleep(AMs);
    end;
  Result.Probe := TMcpTestStates.Probe(mOptions, mServices);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.TestStates', cTexts);

end.
