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
///   (Atlas.IDE.Build.VersionInfo.Providers.View) reicht die Shell als TAtlasVersionInfoServices herein und nimmt sie
///   beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.VersionInfo.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.VersionInfo.Contract;

type
  /// <summary>„Versionsinfo (Atlas) …“ als Befehl und nach dem Build.</summary>
  IAtlasVersionInfoService = interface(IAtlasDialogCommand)
    ['{3E9A7C15-D048-4B62-A1F3-86C20D5B97E4}']
    /// <summary>Ein Build von AProject mit AConfig und APlatform ist fertig; die Buildnummer erhöhen, wenn die
    /// Einstellung es verlangt.</summary>
    procedure ProjectBuilt(const AProject, AConfig, APlatform: string; ASucceeded: Boolean);
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasVersionInfoService = class(TAtlasDialogFlow, IAtlasVersionInfoService)
  private
    FServices: TAtlasVersionInfoServices;
    /// <summary>Projekte (kleingeschrieben), bei denen der Hinweis „die IDE zählt selbst“ schon kam.</summary>
    FNoticed: TArray<string>;
    /// <summary>Wurde der Hinweis für AProject schon gezeigt? Merkt das Projekt beim ersten Aufruf.</summary>
    function WasNoticed(const AProject: string): Boolean;
    /// <summary>Erhöht die Buildnummer von AProject nach AWrites; zählt die IDE selbst, folgt nur einmal ein
    /// Hinweis.</summary>
    procedure Increment(const AProject: string; const AWrites: TAtlasVersionIncrement);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasVersionInfoServices);
    /// <summary>Den Dialog für die aktive Projektdatei zeigen.</summary>
    procedure Execute;
    /// <inheritdoc/>
    procedure ProjectBuilt(const AProject, AConfig, APlatform: string; ASucceeded: Boolean);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.VersionInfo.Hosting.Dialog,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts;

{ TAtlasVersionInfoService }

constructor TAtlasVersionInfoService.Create(const AServices: TAtlasVersionInfoServices);
begin
  inherited Create;
  FServices := AServices;
  // Ohne Meldungsansicht (Tests) bleibt die Meldung still.
  if not Assigned(FServices.Message) then
  begin
    FServices.Message :=
      procedure(AText: string)
      begin
      end;
  end;
end;

procedure TAtlasVersionInfoService.Forget;
begin
  FServices := Default(TAtlasVersionInfoServices);
end;

function TAtlasVersionInfoService.WasNoticed(const AProject: string): Boolean;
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

procedure TAtlasVersionInfoService.Execute;
var
  mKeep: IInterface;
  mProject: string;
  mSnapshot: TAtlasVersionSnapshot;
  mDialog: TAtlasVersionInfoDialog;
begin
  if not Ready then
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
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  Busy := True;
  mDialog := TAtlasVersionInfoDialog.CreateDialog(nil, ExtractFileName(mProject), mSnapshot, FServices.Logic);
  try
    mDialog.OnWrite :=
      function(const AWrites: TArray<TAtlasVersionWrite>): Boolean
      begin
        Result := Assigned(FServices.Write) and FServices.Write(mProject, AWrites);
      end;
    mDialog.ShowModal;
  finally
    mDialog.Free;
    Busy := False;
  end;
end;

procedure TAtlasVersionInfoService.Increment(const AProject: string; const AWrites: TAtlasVersionIncrement);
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

procedure TAtlasVersionInfoService.ProjectBuilt(const AProject, AConfig, APlatform: string; ASucceeded: Boolean);
var
  mMode: TAtlasVersionAutoMode;
  mSnapshot: TAtlasVersionSnapshot;
begin
  if (AProject = '') or not Assigned(FServices.AutoMode) or not Assigned(FServices.Snapshot) or
    (FServices.Logic = nil) then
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
