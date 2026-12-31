/// <summary>„Compilermeldungen gruppieren und vergleichen …“ in der IDE: Verlauf der Builds und modaler Dialog mit dem
/// Bericht des Projekts.</summary>
/// <remarks>
/// „Compilermeldungen gruppieren und vergleichen …“ (#518) in der IDE:
/// - Remember (über den Hörer auf bewertete Builds): trägt jeden Build des Benutzers mit seinen Meldungen in den
///   Verlauf ein (TAtlasBuildHistory: je Projekt die letzten 20 Builds, die Meldungen der letzten beiden je Ziel). Der
///   Verlauf lebt im Speicher bis zum Abmelden; nach einem Neustart der IDE beginnt er neu.
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): der modale Dialog
///   (Atlas.IDE.Build.Messages.Hosting.Dialog) mit dem Bericht des Projekts; „Zur Stelle“ schließt ihn und springt.
/// - Dienste (Sprung, Erklärung der Nummer, aktives Projekt, Meldungen) reicht die Shell als
///   TAtlasBuildMessagesServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Messages.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.History,
  Atlas.IDE.Build.Messages.Contract;

type
  TAtlasIdeBuildMessages = class
  private class var
    FServices: TAtlasBuildMessagesServices;
    FInstalled: Boolean;
    FHistory: TAtlasBuildHistory;
    FGrouping: TAtlasMessageGrouping;
    /// <summary>Der Dialog ist offen; ein zweiter Aufruf solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Abgemeldet, solange der Dialog offen war: Der Verlauf fällt nach dem Schließen weg.</summary>
    FDropAfterClose: Boolean;
    /// <summary>Meldet den Build ABuild als langsam, wenn er gegenüber den vergleichbaren über der eingestellten
    /// Schwelle liegt.</summary>
    class procedure NoteSlow(const ABuild: TAtlasBuildRecord); static;
  public
    /// <summary>Übernimmt die Dienste AServices und legt den Verlauf an, wenn es keinen gibt.</summary>
    class procedure Install(const AServices: TAtlasBuildMessagesServices); static;
    /// <summary>Vergisst die Dienste und gibt den Verlauf frei; ist der Dialog offen, erst nach dem
    /// Schließen.</summary>
    class procedure Uninstall; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Installed: Boolean; static;
    /// <summary>Verlauf; nil ohne Dienst.</summary>
    class function History: TAtlasBuildHistory; static;
    /// <summary>Einen bewerteten Build in den Verlauf eintragen.</summary>
    class procedure Remember(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict); static;
    /// <summary>Dialog zeigen; ohne Build seit dem Start der IDE nur eine Meldung.</summary>
    class procedure Execute; static;
  end;

implementation

uses
  Atlas.IDE.Build.Messages.Hosting.RoutineStarts,
  Atlas.IDE.Build.Framework.BuildReport.Assessment,
  Atlas.IDE.Build.Messages.Hosting.Dialog,
  Atlas.IDE.Build.Messages.Hosting.Texts;

/// <summary>Datei des aktiven Projekts der IDE; '' ohne.</summary>
function ActiveProjectOf(const AServices: TAtlasBuildMessagesServices): string;
begin
  Result := '';
  if Assigned(AServices.ActiveProject) then
  begin
    Result := AServices.ActiveProject();
  end;
end;

/// <summary>Meldung „noch kein Build“; ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt sie
/// still.</summary>
procedure SayNoBuild(const AServices: TAtlasBuildMessagesServices);
begin
  if Assigned(AServices.Message) then
  begin
    AServices.Message(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.NoBuild));
  end;
end;

{ TAtlasIdeBuildMessages }

class procedure TAtlasIdeBuildMessages.Install(const AServices: TAtlasBuildMessagesServices);
begin
  FServices := AServices;
  FInstalled := True;
  FDropAfterClose := False;
  if FHistory = nil then
  begin
    FHistory := TAtlasBuildHistory.Create;
  end;
end;

class procedure TAtlasIdeBuildMessages.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasBuildMessagesServices);
  if FBusy then
  begin
    FDropAfterClose := True;
    Exit;
  end;
  FreeAndNil(FHistory);
end;

class function TAtlasIdeBuildMessages.Installed: Boolean;
begin
  Result := FInstalled;
end;

class function TAtlasIdeBuildMessages.History: TAtlasBuildHistory;
begin
  Result := FHistory;
end;

class procedure TAtlasIdeBuildMessages.Remember(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
var
  mRecord: TAtlasBuildRecord;
begin
  if not FInstalled or (FHistory = nil) or (AProject.FileName = '') then
  begin
    Exit;
  end;
  mRecord := TAtlasBuildRecord.Create(AMessages, AProject, AVerdict.Effective, Now);
  NoteSlow(mRecord);
  FHistory.Add(mRecord);
end;

class procedure TAtlasIdeBuildMessages.NoteSlow(const ABuild: TAtlasBuildRecord);
var
  mVerdict: TAtlasSlowBuildVerdict;
begin
  if not Assigned(FServices.SlowPercent) or not Assigned(FServices.SlowHint) then
  begin
    Exit;
  end;
  // Gegen den Verlauf vor diesem Build (#570).
  mVerdict := TAtlasSlowBuild.Assess(FHistory.Builds(ABuild.Project), ABuild, FServices.SlowPercent());
  if mVerdict.Slow then
  begin
    FServices.SlowHint(ABuild, mVerdict);
  end;
end;

class procedure TAtlasIdeBuildMessages.Execute;
var
  mDialog: TAtlasMessagesDialog;
  mProject: string;
  mJump: TAtlasMessageRow;
  mHasJump: Boolean;
  mStarts: TAtlasRoutineStarts;
begin
  if not FInstalled or FBusy or (FHistory = nil) then
  begin
    Exit;
  end;
  if Length(FHistory.Projects) = 0 then
  begin
    SayNoBuild(FServices);
    Exit;
  end;
  mProject := ActiveProjectOf(FServices);
  mHasJump := False;
  mJump := Default(TAtlasMessageRow);
  FBusy := True;
  // Wo eine Routine beginnt, liest der Bericht aus den Dateien der Meldungen (Folgefehler, #560), solange der Dialog
  // offen ist.
  mStarts := nil;
  try
    mStarts := TAtlasRoutineStarts.Create(FServices.FileText);
    FHistory.RoutineStart := mStarts.StartOf;
    mDialog := TAtlasMessagesDialog.CreateDialog(nil, FHistory, FServices, mProject, FGrouping);
    try
      mDialog.ShowModal;
      FGrouping := mDialog.Grouping;
      if mDialog.JumpRow >= 0 then
      begin
        mJump := mDialog.Rows[mDialog.JumpRow];
        mHasJump := True;
      end;
    finally
      mDialog.Free;
    end;
  finally
    if FHistory <> nil then
    begin
      FHistory.RoutineStart := nil;
    end;
    mStarts.Free;
    FBusy := False;
    if FDropAfterClose then
    begin
      FreeAndNil(FHistory);
    end;
  end;
  // Erst nach dem Schließen: Der Editor soll den Fokus bekommen, nicht der Dialog.
  if mHasJump and FInstalled and Assigned(FServices.Jump) then
  begin
    FServices.Jump(mJump.FileName, mJump.Line, mJump.Column);
  end;
end;

end.
