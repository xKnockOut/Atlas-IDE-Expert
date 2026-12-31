/// <summary>Befehl „Betroffene Tests ausführen“: Der Server nennt die Tests der geänderten Routinen, die dann
/// laufen.</summary>
/// <remarks>
/// Befehl „Betroffene Tests ausführen“ (#1353, Atlas.RunAffectedTests):
/// Der Server (atlas/affectedTests) vergleicht den Arbeitsbereich des aktiven
/// Projekts mit der Basis (Git: Merge-Base mit main, SVN: BASE; nicht
/// eingecheckte Änderungen zählen mit), bestimmt die geänderten Routinen und
/// nennt die DUnitX-Tests, die sie erreichen. Die Meldungsansicht zeigt sie mit
/// Grund; dann laufen genau diese über den Testläufer (#69). Sind alle Tests
/// nötig (Projektdatei geändert, Analyse unvollständig), laufen alle.
/// Die Anfrage geht in einen eigenen Thread; nur die jüngste kommt an.
/// tests.affectedBeforeCommit: Atlas legt für das Repository des Testprojekts
/// den Git-Hook pre-commit an (Atlas.IDE.Tests.Testing.Internals.AffectedHook) bzw. entfernt ihn,
/// wenn die Einstellung aus ist. git läuft dabei im Arbeiter-Thread.
/// Determine (#1775, Tests beim Speichern): betroffene Tests nur gespeicherter
/// Dateien seit dem letzten Commit im selben Arbeiter-Thread ermitteln.
/// Haken statt Imports: Testläufer und Serverpfad kommen über Install.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Affected;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.Plugin.Diagnostics.WorkerSlot;

type
  /// <summary>Testlauf: Datei aus dem Testprojekt und Namen für --run.</summary>
  TAtlasAffectedTestRun = reference to procedure(const AFileName: string; const ATests: TArray<string>);
  /// <summary>Ziel des Testprojekts (für den Hook).</summary>
  TAtlasAffectedTargetProc = reference to procedure(const ATarget: TAtlasTestTarget);
  /// <summary>Löst das Testprojekt auf und ruft AThen im Hauptthread; ohne Testprojekt nie.</summary>
  TAtlasAffectedResolveTarget = reference to procedure(const AThen: TAtlasAffectedTargetProc);
  /// <summary>Ergebnis von Determine im Hauptthread; AError nicht leer = nicht ermittelt.</summary>
  TAtlasAffectedDone = reference to procedure(const AFound: TAtlasAffectedTests; const AError: string);

  /// <summary>Haken der Composition.</summary>
  TAtlasAffectedTestsHooks = record
    RunTests: TAtlasAffectedTestRun;
    RunAll: TProc;
    ResolveTarget: TAtlasAffectedResolveTarget;
    ServerPath: TFunc<string>;
  end;

  TAtlasIdeAffectedTests = class
  private class var
    FWorkers: TAtlasWorkerSlot;
    FRequest: Integer;
    /// <summary>Zählt Uninstall: Antworten von Determine aus einer früheren Installation verfallen.</summary>
    FGeneration: Integer;
    FHooks: TAtlasAffectedTestsHooks;
    /// <summary>Hook-Ordner, für die Atlas schon gemeldet hat (einmal je Sitzung).</summary>
    FReported: TArray<string>;
  private
    /// <summary>Platz für die Hintergrund-Threads der Klasse anlegen.</summary>
    class constructor Create;
    /// <summary>Platz für die Hintergrund-Threads freigeben.</summary>
    class destructor Destroy;
    /// <summary>AWork in einem Hintergrund-Thread starten, den das Entladen des Packages abwartet.</summary>
    class procedure Spawn(const AWork: TProc); static;
    /// <summary>Gefundene Tests AFound bzw. den Fehler AError der Anfrage ARequest melden und ausführen; ältere
    /// Anfragen verfallen.</summary>
    class procedure Show(ARequest: Integer; const AFound: TAtlasAffectedTests; const AError: string); static;
    /// <summary>Git-Hook pre-commit für das Testprojekt von ATarget im Hintergrund einrichten
    /// (tests.affectedBeforeCommit).</summary>
    class procedure InstallHook(const ATarget: TAtlasTestTarget); static;
    /// <summary>Eigenen Git-Hook im Repository von AFolder im Hintergrund entfernen.</summary>
    class procedure RemoveHook(const AFolder: string); static;
    /// <summary>AText für den Hook-Ordner AHooksDir nur einmal je Sitzung melden.</summary>
    class procedure ReportOnce(const AHooksDir, AText: string); static;
  public
    /// <summary>Haken AHooks der Shell übernehmen.</summary>
    class procedure Install(const AHooks: TAtlasAffectedTestsHooks); static;
    /// <summary>Beim Entladen: wartet auf laufende Arbeiter und löst die Haken.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehl sichtbar: tests.affected und tests.run.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Betroffene Tests ermitteln und ausführen.</summary>
    class procedure Run; static;
    /// <summary>Betroffene Tests der Dateien AFiles (nicht leer) seit dem letzten Commit im Hintergrund ermitteln
    /// (#1775); ADone im Hauptthread, nie nach Uninstall. False ohne Server (dann kein ADone).</summary>
    class function Determine(const AFiles: TArray<string>; const ADone: TAtlasAffectedDone): Boolean; static;
    /// <summary>Nach dem Speichern der Optionen: Hook anlegen bzw. entfernen (tests.affectedBeforeCommit).
    /// </summary>
    class procedure ApplySettings; static;
    /// <summary>Zeilen für die Meldungsansicht (Zusammenfassung, je Test Name und Gründe).</summary>
    class function Lines(const AFound: TAtlasAffectedTests): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tests.Testing.Internals.AffectedHook,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.ToolsApi.Files.Service;

{ TAtlasIdeAffectedTests }

class constructor TAtlasIdeAffectedTests.Create;
begin
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

class destructor TAtlasIdeAffectedTests.Destroy;
begin
  FreeAndNil(FWorkers);
end;

class procedure TAtlasIdeAffectedTests.Spawn(const AWork: TProc);
begin
  FWorkers.Start(TThread.CreateAnonymousThread(AWork));
end;

class procedure TAtlasIdeAffectedTests.Show(ARequest: Integer; const AFound: TAtlasAffectedTests;
  const AError: string);
var
  mLine: string;
begin
  // Eine neuere Anfrage läuft schon oder das Package wird entladen.
  if ARequest <> FRequest then
  begin
    Exit;
  end;
  if AError <> '' then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsAffectedFailed, [AError]));
    Exit;
  end;
  for mLine in Lines(AFound) do
  begin
    TAtlasTestsHost.Warning(mLine);
  end;
  if AFound.All then
  begin
    if Assigned(FHooks.RunAll) then
    begin
      FHooks.RunAll();
    end;
  end
  else if (Length(AFound.Tests) > 0) and Assigned(FHooks.RunTests) then
  begin
    // Der Server meldet nur Tests aus Testprogrammen: Eine Datei genügt, um das Testprojekt zu finden.
    FHooks.RunTests(AFound.Tests[0].FileName, AFound.Run);
  end;
end;

class procedure TAtlasIdeAffectedTests.RemoveHook(const AFolder: string);
begin
  Spawn(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mBranching: IAtlasVcsBranching;
      mHooks, mGitDir: string;
    begin
      mVcs := TAtlasTestsHost.VcsForFolder(AFolder);
      if Supports(mVcs, IAtlasVcsBranching, mBranching) and
        (mBranching.HookFolders(mHooks, mGitDir) = TAtlasVcsOutcome.Ok) and
        (TAtlasAffectedHook.State(mHooks) = TAtlasAffectedHookState.Own) then
      begin
        TAtlasAffectedHook.Uninstall(mHooks, mGitDir);
      end;
    end);
end;

class procedure TAtlasIdeAffectedTests.ReportOnce(const AHooksDir, AText: string);
var
  mDir: string;
begin
  for mDir in FReported do
  begin
    if TPathKeys.Same(mDir, AHooksDir) then
    begin
      Exit;
    end;
  end;
  FReported := FReported + [AHooksDir];
  TAtlasTestsHost.Warning(AText);
end;

class procedure TAtlasIdeAffectedTests.Install(const AHooks: TAtlasAffectedTestsHooks);
begin
  FHooks := AHooks;
end;

class procedure TAtlasIdeAffectedTests.Uninstall;
begin
  // Spätere Antworten verwerfen; beim Entladen bricht TAtlasShutdown die Anfragen ab, dann auf alle warten.
  Inc(FRequest);
  Inc(FGeneration);
  FWorkers.Release(TAtlasShutdown.Signalled);
  FHooks := Default(TAtlasAffectedTestsHooks);
  FReported := nil;
end;

class function TAtlasIdeAffectedTests.Enabled: Boolean;
begin
  Result := TAtlasTestingSettings.Current.TestsAffected and TAtlasSettings.Current.TestRun;
end;

class procedure TAtlasIdeAffectedTests.Run;
var
  mQuery: IAtlasTestsAffectedQuery;
  mRequest: Integer;
  mFileName: string;
begin
  if not Enabled then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsAffectedOff));
    Exit;
  end;
  mQuery := TAtlasTestsHost.AffectedTests;
  if mQuery = nil then
  begin
    TAtlasTestsHost.Warning(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  mFileName := TAtlasIdeFiles.ActiveProjectFile;
  if mFileName = '' then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsAffectedNoProject));
    Exit;
  end;
  // git bzw. svn vergleichen die gespeicherten Dateien; der Server liest sie für die Zuordnung ebenfalls von der
  // Platte. Ungespeicherte Änderungen zählen erst nach dem Speichern.
  Inc(FRequest);
  mRequest := FRequest;
  TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsAffectedRunning));
  Spawn(
    procedure
    var
      mFound: TAtlasAffectedTests;
      mError: string;
    begin
      mFound := Default(TAtlasAffectedTests);
      mError := '';
      try
        mFound := mQuery.OfWorkspace(mFileName);
      except
        on E: Exception do
          mError := E.Message;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Build,
        procedure
        begin
          Show(mRequest, mFound, mError);
        end);
    end);
  ApplySettings;
end;

class function TAtlasIdeAffectedTests.Determine(const AFiles: TArray<string>;
  const ADone: TAtlasAffectedDone): Boolean;
var
  mQuery: IAtlasTestsAffectedQuery;
  mGeneration: Integer;
  mFiles: TArray<string>;
  mDone: TAtlasAffectedDone;
begin
  mQuery := TAtlasTestsHost.AffectedTests;
  Result := (mQuery <> nil) and (Length(AFiles) > 0);
  if not Result then
  begin
    Exit;
  end;
  mGeneration := FGeneration;
  mFiles := AFiles;
  mDone := ADone;
  Spawn(
    procedure
    var
      mFound: TAtlasAffectedTests;
      mError: string;
    begin
      mFound := Default(TAtlasAffectedTests);
      mError := '';
      try
        mFound := mQuery.OfFiles(mFiles);
      except
        on E: Exception do
          mError := E.Message;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Build,
        procedure
        begin
          if mGeneration = FGeneration then
          begin
            mDone(mFound, mError);
          end;
        end);
    end);
end;

/// <summary>Texte des Hooks in der Sprache der Oberfläche (#1458), im Hauptthread gelesen.</summary>
function HookTexts: TAtlasAffectedHookTexts;
begin
  Result := Default(TAtlasAffectedHookTexts);
  Result.Purpose := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsHookPurpose);
  Result.Removal := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsHookRemoval);
  Result.ExitCodes := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsHookExitCodes);
  Result.NoTerminal := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsHookNoTerminal);
  Result.AskRun := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsHookAskRun);
  Result.AskCommit := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsHookAskCommit);
end;

class procedure TAtlasIdeAffectedTests.InstallHook(const ATarget: TAtlasTestTarget);
var
  mConfig: TAtlasAffectedHookConfig;
  mFolder: string;
begin
  if (ATarget.Project = '') or not Assigned(FHooks.ServerPath) then
  begin
    Exit;
  end;
  mConfig := Default(TAtlasAffectedHookConfig);
  mConfig.ServerPath := FHooks.ServerPath();
  mConfig.Project := ATarget.Project;
  mConfig.Executable := ATarget.Executable;
  mConfig.Texts := HookTexts;
  mFolder := ExtractFilePath(ATarget.Project);
  Spawn(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mBranching: IAtlasVcsBranching;
      mHooks, mGitDir, mText: string;
    begin
      mVcs := TAtlasTestsHost.VcsForFolder(mFolder);
      // SVN hat keine Hooks auf dem Client: Nur Git kennt HookFolders.
      if not Supports(mVcs, IAtlasVcsBranching, mBranching) or
        (mBranching.HookFolders(mHooks, mGitDir) <> TAtlasVcsOutcome.Ok) then
      begin
        Exit;
      end;
      if TAtlasAffectedHook.State(mHooks) = TAtlasAffectedHookState.Foreign then
      begin
        mText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsAffectedHookForeign, [mHooks]);
      end
      else if (TAtlasAffectedHook.State(mHooks) = TAtlasAffectedHookState.Missing) and
        TAtlasAffectedHook.Install(mHooks, mGitDir, mConfig) then
      begin
        mText := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsAffectedHookInstalled, [mHooks]);
      end
      else
      begin
        // Eigener Hook: Skript und Angaben auf den Stand bringen (Testprojekt, Serverpfad).
        TAtlasAffectedHook.Install(mHooks, mGitDir, mConfig);
        mText := '';
      end;
      if mText <> '' then
      begin
        TAtlasMainThread.Queue(TAtlasFeature.Build,
          procedure
          begin
            ReportOnce(mHooks, mText);
          end);
      end;
    end);
end;

class procedure TAtlasIdeAffectedTests.ApplySettings;
var
  mProject: string;
begin
  if TAtlasTestingSettings.Current.TestsAffectedBeforeCommit and Enabled then
  begin
    if Assigned(FHooks.ResolveTarget) then
    begin
      FHooks.ResolveTarget(
        procedure(const ATarget: TAtlasTestTarget)
        begin
          InstallHook(ATarget);
        end);
    end;
    Exit;
  end;
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if mProject <> '' then
  begin
    RemoveHook(ExtractFilePath(mProject));
  end;
end;

class function TAtlasIdeAffectedTests.Lines(const AFound: TAtlasAffectedTests): TArray<string>;
var
  mTest: TAtlasAffectedTest;
begin
  if AFound.All then
  begin
    Exit(TArray<string>.Create(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsAffectedAll, [AFound.AllReason])));
  end;
  if Length(AFound.Tests) = 0 then
  begin
    Exit(TArray<string>.Create(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsAffectedNone, [AFound.Base])));
  end;
  Result := TArray<string>.Create(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsAffectedFound,
    [AFound.Base, AFound.Depth, Length(AFound.Tests)]));
  for mTest in AFound.Tests do
  begin
    if Length(mTest.Reasons) > 0 then
    begin
      Result := Result + ['  ' + mTest.Name + ' – ' + String.Join('; ', mTest.Reasons)];
    end
    else
    begin
      Result := Result + ['  ' + mTest.Name];
    end;
  end;
end;

end.
