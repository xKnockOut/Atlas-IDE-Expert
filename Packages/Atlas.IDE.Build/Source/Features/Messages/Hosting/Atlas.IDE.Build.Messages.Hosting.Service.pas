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
///   TAtlasBuildMessagesServices herein und gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Messages.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.History,
  Atlas.IDE.Build.Messages.Contract;

type
  /// <summary>„Compilermeldungen gruppieren und vergleichen …“ als Befehl und der Verlauf der Builds.</summary>
  IAtlasBuildMessagesService = interface(IAtlasDialogCommand)
    ['{B9047E3D-C6A1-4F58-92DB-7D1E5A80F346}']
    /// <summary>Einen bewerteten Build in den Verlauf eintragen.</summary>
    procedure Remember(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasBuildMessagesService = class(TAtlasDialogFlow, IAtlasBuildMessagesService)
  private
    FServices: TAtlasBuildMessagesServices;
    FHistory: TAtlasBuildHistory;
    FGrouping: TAtlasMessageGrouping;
    /// <summary>Meldet den Build ABuild als langsam, wenn er gegenüber den vergleichbaren über der eingestellten
    /// Schwelle liegt.</summary>
    procedure NoteSlow(const ABuild: TAtlasBuildRecord);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasBuildMessagesServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Remember(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
    /// <summary>Dialog zeigen; ohne Build seit dem Start der IDE nur eine Meldung.</summary>
    procedure Execute;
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

/// <summary>Meldung „noch kein Build“; ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt sie
/// still.</summary>
procedure SayNoBuild(const AServices: TAtlasBuildMessagesServices);
begin
  if Assigned(AServices.Message) then
  begin
    AServices.Message(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.NoBuild));
  end;
end;

{ TAtlasBuildMessagesService }

constructor TAtlasBuildMessagesService.Create(const AServices: TAtlasBuildMessagesServices);
begin
  inherited Create;
  FServices := AServices;
  FHistory := TAtlasBuildHistory.Create;
end;

procedure TAtlasBuildMessagesService.Forget;
begin
  FServices := Default(TAtlasBuildMessagesServices);
end;

destructor TAtlasBuildMessagesService.Destroy;
begin
  FHistory.Free;
  inherited;
end;

procedure TAtlasBuildMessagesService.Remember(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
var
  mRecord: TAtlasBuildRecord;
begin
  if Closed or (AProject.FileName = '') then
  begin
    Exit;
  end;
  mRecord := TAtlasBuildRecord.Create(AMessages, AProject, AVerdict.Effective, Now);
  NoteSlow(mRecord);
  FHistory.Add(mRecord);
end;

procedure TAtlasBuildMessagesService.NoteSlow(const ABuild: TAtlasBuildRecord);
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

procedure TAtlasBuildMessagesService.Execute;
var
  mKeep: IInterface;
  mDialog: TAtlasMessagesDialog;
  mProject: string;
  mJump: TAtlasMessageRow;
  mHasJump: Boolean;
  mStarts: TAtlasRoutineStarts;
begin
  if not Ready then
  begin
    Exit;
  end;
  if Length(FHistory.Projects) = 0 then
  begin
    SayNoBuild(FServices);
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  mProject := ActiveProjectOf(FServices);
  mHasJump := False;
  mJump := Default(TAtlasMessageRow);
  Busy := True;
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
    FHistory.RoutineStart := nil;
    mStarts.Free;
    Busy := False;
  end;
  // Erst nach dem Schließen: Der Editor soll den Fokus bekommen, nicht der Dialog.
  if mHasJump and Assigned(FServices.Jump) then
  begin
    FServices.Jump(mJump.FileName, mJump.Line, mJump.Column);
  end;
end;

end.
