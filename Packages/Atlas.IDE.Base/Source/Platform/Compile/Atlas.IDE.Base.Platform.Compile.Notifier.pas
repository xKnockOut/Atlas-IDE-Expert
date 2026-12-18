/// <summary>Anbindung der Compile-Ereignisse an die Open Tools API.</summary>
/// <remarks>
/// Anbindung der Compile-Ereignisse (#527) an die Open Tools API.
/// - IOTAIDENotifier80: BeforeCompile mit Abbruch und IsCodeInsight,
///   AfterCompile mit Projekt und Erfolg.
/// - IOTACompileNotifier: Art des Laufs (Make, Build, Syntaxprüfung) und
///   Beginn/Ende des Gruppenlaufs.
/// Beide melden dasselbe Projekt; TAtlasCompileEvents zählt es nur einmal.
/// Ein Abbruch erscheint im Meldungsfenster in der Gruppe „Atlas“.
/// Destroy meldet beide Notifier ab, bevor der Dienst freigegeben wird (#493).</remarks>
unit Atlas.IDE.Base.Platform.Compile.Notifier;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Localization.Strings;

type
  TAtlasIdeCompileEvents = class
  private type
    TIdeNotifier = class(TNotifierObject, IOTAIDENotifier, IOTAIDENotifier50, IOTAIDENotifier80)
    private
      FOwner: TAtlasIdeCompileEvents;
    public
      /// <summary>Datei-Ereignis der IDE: nichts zu tun.</summary>
      procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
      /// <summary>Vor dem Compile ohne Angabe zu Code Insight: nichts zu tun, die Überladung mit IsCodeInsight
      /// übernimmt.</summary>
      procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
      /// <summary>Vor dem Compile von Project: meldet ihn; ein Hörer kann ihn mit Begründung abbrechen.</summary>
      procedure BeforeCompile(const Project: IOTAProject; IsCodeInsight: Boolean; var Cancel: Boolean); overload;
      /// <summary>Nach dem Compile ohne Projekt: nichts zu tun.</summary>
      procedure AfterCompile(Succeeded: Boolean); overload;
      /// <summary>Nach dem Compile ohne Projekt: nichts zu tun.</summary>
      procedure AfterCompile(Succeeded: Boolean; IsCodeInsight: Boolean); overload;
      /// <summary>Nach dem Compile von Project: meldet das Ende des Projekts bzw. von Code Insight.</summary>
      procedure AfterCompile(const Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean); overload;
    end;

    TCompileNotifier = class(TInterfacedObject, IOTACompileNotifier)
    private
      FOwner: TAtlasIdeCompileEvents;
    public
      /// <summary>Ein Projekt beginnt: merkt die Art des Laufs und meldet den Start.</summary>
      procedure ProjectCompileStarted(const Project: IOTAProject; Mode: TOTACompileMode);
      /// <summary>Ein Projekt ist fertig; ein Lauf im Hintergrund meldet sein Ende später über AfterCompile.</summary>
      procedure ProjectCompileFinished(const Project: IOTAProject; Result: TOTACompileResult);
      /// <summary>Die Projektgruppe beginnt: merkt die Art des Laufs und meldet den Start.</summary>
      procedure ProjectGroupCompileStarted(Mode: TOTACompileMode);
      /// <summary>Die Projektgruppe ist fertig: meldet das Ergebnis.</summary>
      procedure ProjectGroupCompileFinished(Result: TOTACompileResult);
    end;
  private
    FEvents: TAtlasCompileEvents;
    FIde: TIdeNotifier;
    FIdeRef: IOTAIDENotifier;
    FIdeIndex: Integer;
    FCompile: TCompileNotifier;
    FCompileRef: IOTACompileNotifier;
    FCompileIndex: Integer;
    // Art des laufenden Compiles; BeforeCompile kennt sie nicht selbst.
    FKind: TAtlasCompileKind;
    /// <summary>Angaben zum Projekt AProject für die Ereignisse: Datei, Art, Konfiguration und Plattform.</summary>
    function ProjectInfo(const AProject: IOTAProject): TAtlasCompileProject;
    /// <summary>Meldet den Abbruch eines Compiles mit Grund AReason in der Meldungsansicht.</summary>
    class procedure ShowCancel(const AReason: string); static;
    /// <summary>Art des Laufs zur Betriebsart AMode der IDE.</summary>
    class function KindOf(AMode: TOTACompileMode): TAtlasCompileKind; static;
  public
    /// <summary>Übernimmt AEvents und meldet die Notifier an.</summary>
    constructor Create(AEvents: TAtlasCompileEvents);
    destructor Destroy; override;
    /// <summary>Die Compile-Ereignisse für die Hörer.</summary>
    property Events: TAtlasCompileEvents read FEvents;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

const
  cMessageGroup = 'Atlas';

{ TAtlasIdeCompileEvents.TIdeNotifier }

procedure TAtlasIdeCompileEvents.TIdeNotifier.FileNotification(NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean);
begin
end;

procedure TAtlasIdeCompileEvents.TIdeNotifier.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TAtlasIdeCompileEvents.TIdeNotifier.BeforeCompile(const Project: IOTAProject; IsCodeInsight: Boolean;
  var Cancel: Boolean);
var
  mInfo: TAtlasCompileProject;
  mReason: string;
begin
  if (FOwner = nil) or (Project = nil) then
  begin
    Exit;
  end;
  try
    mInfo := FOwner.ProjectInfo(Project);
    if FOwner.FEvents.BeforeCompile(mInfo, IsCodeInsight, mReason) then
    begin
      Cancel := True;
      FOwner.ShowCancel(mReason);
    end
    else if not IsCodeInsight then
    begin
      FOwner.FEvents.ProjectStarted(mInfo);
    end;
  except
    // Keine Exception an die IDE (#493); der Compile läuft weiter.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

procedure TAtlasIdeCompileEvents.TIdeNotifier.AfterCompile(Succeeded: Boolean);
begin
end;

procedure TAtlasIdeCompileEvents.TIdeNotifier.AfterCompile(Succeeded, IsCodeInsight: Boolean);
begin
end;

procedure TAtlasIdeCompileEvents.TIdeNotifier.AfterCompile(const Project: IOTAProject; Succeeded,
  IsCodeInsight: Boolean);
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  try
    if IsCodeInsight then
    begin
      FOwner.FEvents.CodeInsightFinished;
    end
    else if Project <> nil then
    begin
      FOwner.FEvents.ProjectFinished(Project.FileName, Succeeded);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

{ TAtlasIdeCompileEvents.TCompileNotifier }

procedure TAtlasIdeCompileEvents.TCompileNotifier.ProjectCompileStarted(const Project: IOTAProject;
  Mode: TOTACompileMode);
var
  mInfo: TAtlasCompileProject;
begin
  if (FOwner = nil) or (Project = nil) then
  begin
    Exit;
  end;
  try
    FOwner.FKind := TAtlasIdeCompileEvents.KindOf(Mode);
    mInfo := FOwner.ProjectInfo(Project);
    FOwner.FEvents.ProjectStarted(mInfo);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

procedure TAtlasIdeCompileEvents.TCompileNotifier.ProjectCompileFinished(const Project: IOTAProject;
  Result: TOTACompileResult);
begin
  // crOTABackground: läuft im Hintergrund weiter; das Ende meldet AfterCompile.
  if (FOwner = nil) or (Project = nil) or (Result = crOTABackground) then
  begin
    Exit;
  end;
  try
    FOwner.FEvents.ProjectFinished(Project.FileName, Result = crOTASucceeded);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

procedure TAtlasIdeCompileEvents.TCompileNotifier.ProjectGroupCompileStarted(Mode: TOTACompileMode);
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  try
    FOwner.FKind := TAtlasIdeCompileEvents.KindOf(Mode);
    FOwner.FEvents.GroupStarted(FOwner.FKind);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

procedure TAtlasIdeCompileEvents.TCompileNotifier.ProjectGroupCompileFinished(Result: TOTACompileResult);
begin
  if FOwner = nil then
  begin
    Exit;
  end;
  try
    FOwner.FEvents.GroupFinished(Result <> crOTAFailed);
    FOwner.FKind := TAtlasCompileKind.Make;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

{ TAtlasIdeCompileEvents }

constructor TAtlasIdeCompileEvents.Create(AEvents: TAtlasCompileEvents);
var
  mServices: IOTAServices;
  mCompileServices: IOTACompileServices;
begin
  inherited Create;
  FEvents := AEvents;
  FKind := TAtlasCompileKind.Make;
  FIdeIndex := -1;
  FCompileIndex := -1;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FIde := TIdeNotifier.Create;
    FIde.FOwner := Self;
    FIdeRef := FIde;
    FIdeIndex := mServices.AddNotifier(FIdeRef);
  end;
  if Supports(BorlandIDEServices, IOTACompileServices, mCompileServices) then
  begin
    FCompile := TCompileNotifier.Create;
    FCompile.FOwner := Self;
    FCompileRef := FCompile;
    FCompileIndex := mCompileServices.AddNotifier(FCompileRef);
  end;
end;

destructor TAtlasIdeCompileEvents.Destroy;
var
  mServices: IOTAServices;
  mCompileServices: IOTACompileServices;
begin
  // Erst abmelden, dann freigeben (#493); die IDE hält die Notifier evtl. noch.
  if FIde <> nil then
  begin
    FIde.FOwner := nil;
  end;
  if FCompile <> nil then
  begin
    FCompile.FOwner := nil;
  end;
  if (FIdeIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FIdeIndex);
  end;
  if (FCompileIndex >= 0) and Supports(BorlandIDEServices, IOTACompileServices, mCompileServices) then
  begin
    mCompileServices.RemoveNotifier(FCompileIndex);
  end;
  FIdeRef := nil;
  FCompileRef := nil;
  FEvents.Free;
  inherited;
end;

function TAtlasIdeCompileEvents.ProjectInfo(const AProject: IOTAProject): TAtlasCompileProject;
var
  mOptions: IOTAProjectOptions;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := AProject.FileName;
  Result.Kind := FKind;
  Result.Configuration := AProject.CurrentConfiguration;
  Result.Platform := AProject.CurrentPlatform;
  mOptions := AProject.ProjectOptions;
  if mOptions <> nil then
  begin
    Result.OutputFile := mOptions.TargetName;
  end;
end;

class procedure TAtlasIdeCompileEvents.ShowCancel(const AReason: string);
var
  mMessages: IOTAMessageServices;
  mGroup: IOTAMessageGroup;
begin
  if not Supports(BorlandIDEServices, IOTAMessageServices, mMessages) then
  begin
    Exit;
  end;
  // Gruppe nicht dauerhaft halten (Hinweis in ToolsAPI); bei Bedarf neu anlegen.
  mGroup := mMessages.GetGroup(cMessageGroup);
  if mGroup = nil then
  begin
    mGroup := mMessages.AddMessageGroup(cMessageGroup);
  end;
  mMessages.AddTitleMessage(TAtlasStrings.Fmt(TAtlasTextId.CompileCancelled, [AReason]), mGroup);
  mMessages.ShowMessageView(mGroup);
end;

class function TAtlasIdeCompileEvents.KindOf(AMode: TOTACompileMode): TAtlasCompileKind;
begin
  case AMode of
    cmOTABuild: Result := TAtlasCompileKind.Build;
    cmOTACheck: Result := TAtlasCompileKind.Check;
    cmOTAMakeUnit: Result := TAtlasCompileKind.MakeUnit;
    cmOTAClean: Result := TAtlasCompileKind.Clean;
    cmOTALink: Result := TAtlasCompileKind.Link;
  else
    Result := TAtlasCompileKind.Make;
  end;
end;

end.