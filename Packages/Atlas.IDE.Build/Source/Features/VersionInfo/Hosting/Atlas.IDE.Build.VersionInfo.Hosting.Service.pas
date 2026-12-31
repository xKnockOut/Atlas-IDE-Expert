/// <summary>„Versionsinfo (Atlas) …“ in der IDE: Dialog zeigen und die Buildnummer nach dem Build erhöhen.</summary>
/// <remarks>
/// „Versionsinfo (Atlas) …“ (#790) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Stand der
///   Versionsoptionen aus den Projektoptionen der IDE holen und den modalen Dialog zeigen
///   (Atlas.IDE.Build.VersionInfo.Hosting.Dialog). Der Dialog schreibt über den Dienst Write der Shell zurück.
/// - ProjectBuilt (Compile-Ereignis, von der Shell gerufen): Nach einem gelungenen Build erhöht Atlas die Buildnummer,
///   wenn dialogs.versionInfo.autoIncrement es verlangt; zählt die IDE selbst, bleibt Atlas still und weist einmal je
///   Projekt darauf hin.
/// - Dienste (aktives Projekt, Stand, Schreiben, Einstellung, Meldungen) und die Logik
///   (Atlas.IDE.Build.VersionInfo.View) reicht die Shell als TAtlasVersionInfoServices herein und nimmt sie beim
///   Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.VersionInfo.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.VersionInfo.Contract;

type
  TAtlasIdeVersionInfo = class
  private class var
    FServices: TAtlasVersionInfoServices;
    FInstalled: Boolean;
    /// <summary>Ein Dialog zur Zeit; ein zweiter Aufruf solange tut nichts.</summary>
    FBusy: Boolean;
    /// <summary>Projekte (kleingeschrieben), bei denen der Hinweis „die IDE zählt selbst“ schon kam.</summary>
    FNoticed: TArray<string>;
  private
    /// <summary>Wurde der Hinweis für AProject schon gezeigt? Merkt das Projekt beim ersten Aufruf.</summary>
    class function WasNoticed(const AProject: string): Boolean; static;
    /// <summary>Erhöht die Buildnummer von AProject nach AWrites; zählt die IDE selbst, folgt nur einmal ein
    /// Hinweis.</summary>
    class procedure Increment(const AProject: string; const AWrites: TAtlasVersionIncrement); static;
  public
    /// <summary>Merkt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasVersionInfoServices); static;
    /// <summary>Vergisst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Den Dialog für die aktive Projektdatei zeigen.</summary>
    class procedure Execute; static;
    /// <summary>Ein Build von AProject mit AConfig und APlatform ist fertig; die Buildnummer erhöhen, wenn die
    /// Einstellung es verlangt.</summary>
    class procedure ProjectBuilt(const AProject, AConfig, APlatform: string; ASucceeded: Boolean); static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.VersionInfo.Hosting.Dialog,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts;

{ TAtlasIdeVersionInfo }

class procedure TAtlasIdeVersionInfo.Install(const AServices: TAtlasVersionInfoServices);
begin
  FServices := AServices;
  // Ohne Meldungsansicht (Tests) bleibt die Meldung still.
  if not Assigned(FServices.Message) then
  begin
    FServices.Message :=
      procedure(AText: string)
      begin
      end;
  end;
  FInstalled := True;
  FBusy := False;
  FNoticed := nil;
end;

class procedure TAtlasIdeVersionInfo.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasVersionInfoServices);
  FBusy := False;
  FNoticed := nil;
end;

class function TAtlasIdeVersionInfo.WasNoticed(const AProject: string): Boolean;
var
  mProject, mEntry: string;
begin
  mProject := TPathKeys.KeyOf(AProject);
  Result := False;
  for mEntry in FNoticed do
  begin
    if mEntry = mProject then
    begin
      Exit(True);
    end;
  end;
  FNoticed := FNoticed + [mProject];
end;

class procedure TAtlasIdeVersionInfo.Execute;
var
  mProject: string;
  mSnapshot: TAtlasVersionSnapshot;
  mDialog: TAtlasVersionInfoDialog;
begin
  if not FInstalled or FBusy then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  if mProject = '' then
  begin
    FServices.Message(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.NoProject));
    Exit;
  end;
  mSnapshot := Default(TAtlasVersionSnapshot);
  if not (Assigned(FServices.Snapshot) and FServices.Snapshot(mProject, mSnapshot)) then
  begin
    FServices.Message(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.NoSnapshot));
    Exit;
  end;
  FBusy := True;
  mDialog := TAtlasVersionInfoDialog.CreateDialog(nil, ExtractFileName(mProject), mSnapshot, FServices.Logic);
  try
    mDialog.OnWrite :=
      function(const AWrites: TArray<TAtlasVersionWrite>): Boolean
      begin
        Result := FInstalled and Assigned(FServices.Write) and FServices.Write(mProject, AWrites);
      end;
    mDialog.ShowModal;
  finally
    mDialog.Free;
    FBusy := False;
  end;
end;

class procedure TAtlasIdeVersionInfo.Increment(const AProject: string; const AWrites: TAtlasVersionIncrement);
begin
  if AWrites.IdeCounts then
  begin
    // Die IDE zählt selbst: Atlas erhöht nicht zusätzlich und sagt es einmal je Projekt.
    if not WasNoticed(AProject) then
    begin
      FServices.Message(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.IdeCounts));
    end;
    Exit;
  end;
  if Length(AWrites.Writes) = 0 then
  begin
    Exit;
  end;
  if Assigned(FServices.Write) and FServices.Write(AProject, AWrites.Writes) then
  begin
    FServices.Message(TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Incremented, [ExtractFileName(AProject),
      AWrites.NewBuild]));
  end
  else
  begin
    FServices.Message(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.WriteFailed));
  end;
end;

class procedure TAtlasIdeVersionInfo.ProjectBuilt(const AProject, AConfig, APlatform: string; ASucceeded: Boolean);
var
  mMode: TAtlasVersionAutoMode;
  mSnapshot: TAtlasVersionSnapshot;
begin
  if not FInstalled or (AProject = '') or not Assigned(FServices.AutoMode) or not Assigned(FServices.Snapshot) or
    not Assigned(FServices.Logic.PlanIncrement) then
  begin
    Exit;
  end;
  mMode := FServices.AutoMode();
  if mMode = TAtlasVersionAutoMode.Off then
  begin
    Exit;
  end;
  mSnapshot := Default(TAtlasVersionSnapshot);
  if FServices.Snapshot(AProject, mSnapshot) then
  begin
    Increment(AProject, FServices.Logic.PlanIncrement(mSnapshot, AConfig, APlatform, mMode, ASucceeded));
  end;
end;

end.
