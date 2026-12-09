unit Atlas.IDE.Build.Messages.Hosting.Service;

// „Compilermeldungen gruppieren und vergleichen …“ (#518) in der IDE:
// - Remember (über den Hörer auf bewertete Builds): trägt jeden Build des Benutzers mit seinen Meldungen in den
//   Verlauf ein (TAtlasBuildHistory: je Projekt die letzten 20 Builds, die Meldungen der letzten beiden je Ziel). Der
//   Verlauf lebt im Speicher bis zum Abmelden; nach einem Neustart der IDE beginnt er neu.
// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): der modale Dialog
//   (Atlas.IDE.Build.Messages.Hosting.Dialog) mit dem Bericht des Projekts; „Zur Stelle“ schließt ihn und springt.
// - Dienste (Sprung, Erklärung der Nummer, aktives Projekt, Meldungen) reicht die Shell als
//   TAtlasBuildMessagesServices herein und nimmt sie beim Abmelden zurück (Regel 3).
// Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Report,
  Atlas.Plugin.Build.MessageReport,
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
  public
    class procedure Install(const AServices: TAtlasBuildMessagesServices); static;
    class procedure Uninstall; static;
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
  Atlas.IDE.Build.Messages.Hosting.Dialog,
  Atlas.IDE.Build.Messages.Hosting.Texts;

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
begin
  if not FInstalled or (FHistory = nil) or (AProject.FileName = '') then
  begin
    Exit;
  end;
  FHistory.Add(TAtlasBuildRecord.Create(AMessages, AProject, AVerdict.Effective, Now));
end;

class procedure TAtlasIdeBuildMessages.Execute;
var
  mDialog: TAtlasMessagesDialog;
  mProject: string;
  mJump: TAtlasMessageRow;
  mHasJump: Boolean;
begin
  if not FInstalled or FBusy or (FHistory = nil) then
  begin
    Exit;
  end;
  if Length(FHistory.Projects) = 0 then
  begin
    // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
    if Assigned(FServices.Message) then
    begin
      FServices.Message(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.NoBuild));
    end;
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.ActiveProject) then
  begin
    mProject := FServices.ActiveProject();
  end;
  mHasJump := False;
  mJump := Default(TAtlasMessageRow);
  FBusy := True;
  try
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
