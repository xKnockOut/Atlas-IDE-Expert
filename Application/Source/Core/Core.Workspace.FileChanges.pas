/// <summary>Verarbeitet geänderte Dateien: Einstellungen lesen, Projekte neu laden, Index nachziehen.</summary>
/// <remarks>
/// Host-Rolle Core: ordnet Dateiänderungen von außen ein. Einstellungsdateien lesen neu, Projektdateien laden ihren
/// Ordner neu, Quelltexte aktualisieren den Index (#500, #264); ungespeicherte Stände kommen nach der Tipp-Pause über
/// ApplyTypedText (#492).</remarks>
unit Core.Workspace.FileChanges;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Logging.Contract,
  Core.Workspace,
  Core.Workspace.Registry;

type
  TCoreFileChangesProc = reference to procedure;
  TCoreFileChangesFileProc = reference to procedure(const AFileName: string);
  TCoreFileChangesFilesProc = reference to procedure(const AFiles: TArray<string>);
  TCoreFileChangesTest = reference to function(const AFileName: string): Boolean;

  /// <summary>Was die Verarbeitung von der Komposition braucht.</summary>
  TCoreFileChangesServices = record
    Logger: ILogger;
    Workspaces: TCoreWorkspaceRegistry;
    /// <summary>Ist es die globale Benutzerdatei der Einstellungen?</summary>
    IsGlobalSettingsFile: TCoreFileChangesTest;
    LoadGlobalSettings: TCoreFileChangesProc;
    /// <summary>Eine atlas.json hat sich geändert.</summary>
    ConfigurationChanged: TCoreFileChangesFileProc;
    /// <summary>Lädt eine Änderung an der Datei ihren Arbeitsbereich neu?</summary>
    IsProjectFile: TCoreFileChangesTest;
    /// <summary>Offene Dateien gebündelt neu prüfen.</summary>
    RefreshLater: TCoreFileChangesProc;
    /// <summary>Gespeichert oder von außen geändert: die Dateien und ihre Nutzer neu prüfen (#1247).</summary>
    Affected: TCoreFileChangesFilesProc;
  end;

  /// <summary>Dateiänderungen für Einstellungen, Arbeitsbereiche und Index.</summary>
  TCoreFileChanges = class
  private
    FServices: TCoreFileChangesServices;
    /// <summary>Ordnet eine Änderung ein: Einstellungen, Projektdatei (AReload) oder Quelltext (ASources).
    /// </summary>
    procedure Classify(const AChange: TFileChange; AReload: TList<TCoreWorkspace>;
      var ASources: TArray<TFileChange>);
    /// <summary>Lädt die Ordner mit geänderter Projektdatei neu.</summary>
    procedure ReloadWorkspaces(AReload: TList<TCoreWorkspace>);
    /// <summary>Geänderte Quelltexte in den Index und in die Projektprüfung.</summary>
    procedure ApplySources(const ASources: TArray<TFileChange>);
  public
    /// <summary>Verarbeitung mit den Diensten AServices.</summary>
    constructor Create(const AServices: TCoreFileChangesServices);
    /// <summary>Übernimmt den ungespeicherten Stand AText in alle Ordner, die die Datei kennen; False, wenn keiner sie
    /// kennt.</summary>
    function ApplyTypedText(const AFileName, AText: string): Boolean;
    /// <summary>Dateiänderungen von außen: Projektdateien laden neu, Quelltexte aktualisieren den Index.</summary>
    procedure Handle(const AChanges: TArray<TFileChange>);
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Files,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.LogMarks;

{ TCoreFileChanges }

constructor TCoreFileChanges.Create(const AServices: TCoreFileChangesServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TCoreFileChanges.ApplyTypedText(const AFileName, AText: string): Boolean;
var
  mFileName, mText: string;
  mUpdated: Boolean;
begin
  // const-Parameter lassen sich nicht einfangen.
  mFileName := AFileName;
  mText := AText;
  mUpdated := False;
  // Eigener Thread: Die Nachrichtenschleife gibt einen entfernten Arbeitsbereich erst danach frei (#4514).
  FServices.Workspaces.VisitHeld(
    procedure(const AWorkspaces: TArray<TCoreWorkspace>)
    var
      mWorkspace: TCoreWorkspace;
    begin
      for mWorkspace in AWorkspaces do
      begin
        if mWorkspace.ApplyText(mFileName, mText) then
        begin
          mUpdated := True;
        end;
      end;
    end);
  if mUpdated then
  begin
    FServices.Logger.Debug(Format('Index nach Tipp-Pause aktualisiert: %s',
      [TLogMarks.Path(ExtractFileName(AFileName))]));
  end;
  Result := mUpdated;
end;

procedure TCoreFileChanges.Classify(const AChange: TFileChange; AReload: TList<TCoreWorkspace>;
  var ASources: TArray<TFileChange>);
var
  mWorkspace: TCoreWorkspace;
begin
  if FServices.IsGlobalSettingsFile(AChange.FileName) then
  begin
    FServices.LoadGlobalSettings();
  end
  else if IsConfigurationFileName(ExtractFileName(AChange.FileName)) then
  begin
    FServices.ConfigurationChanged(AChange.FileName);
  end
  else if FServices.IsProjectFile(AChange.FileName) then
  begin
    System.TMonitor.Enter(FServices.Workspaces.Lock);
    try
      mWorkspace := FServices.Workspaces.WorkspaceOf(AChange.FileName);
    finally
      System.TMonitor.Exit(FServices.Workspaces.Lock);
    end;
    // Nur der Thread der Nachrichtenschleife entfernt Ordner; mWorkspace bleibt gültig.
    if (mWorkspace <> nil) and not AReload.Contains(mWorkspace) then
    begin
      AReload.Add(mWorkspace);
    end;
  end
  // .inc (#264): der Index liest die einbindenden Units neu ein.
  else if MatchText(ExtractFileExt(AChange.FileName), ['.pas', '.dpr', '.inc']) then
  begin
    ASources := ASources + [AChange];
    // Editor-Bäume mit $I neu lesen (#860): Die Symbole der .inc wählen ihre Zweige.
    if SameText(ExtractFileExt(AChange.FileName), '.inc') then
    begin
      TSyntaxTreeCache.IncludesChanged;
      FServices.RefreshLater();
    end;
  end;
end;

procedure TCoreFileChanges.ReloadWorkspaces(AReload: TList<TCoreWorkspace>);
var
  mWorkspace: TCoreWorkspace;
begin
  // Neu aufbauen: Suchpfade, Defines oder Units können sich geändert haben.
  for mWorkspace in AReload do
  begin
    FServices.Logger.Info(Format('Projektdatei in %s geändert, Symbolindex wird neu aufgebaut',
      [TLogMarks.Path(mWorkspace.Root)]));
    mWorkspace.Reload;
  end;
end;

procedure TCoreFileChanges.ApplySources(const ASources: TArray<TFileChange>);
var
  mWorkspace: TCoreWorkspace;
  mChange: TFileChange;
  mUpdated: Integer;
  mNames: TArray<string>;
begin
  // Alle Ordner: Jeder liest nur die Units seines Projekts neu, mit dessen Defines (TIndexBuilder.ApplyChanges).
  mUpdated := 0;
  for mWorkspace in FServices.Workspaces.Items.ToArray do
  begin
    Inc(mUpdated, mWorkspace.ApplyChanges(ASources));
  end;
  FServices.Logger.Debug(Format('%d Dateiänderungen von außen, %d Units im Index aktualisiert',
    [Length(ASources), mUpdated]));
  mNames := nil;
  for mChange in ASources do
  begin
    mNames := mNames + [mChange.FileName];
  end;
  FServices.Affected(mNames);
end;

procedure TCoreFileChanges.Handle(const AChanges: TArray<TFileChange>);
var
  mChange: TFileChange;
  mSources: TArray<TFileChange>;
  mReload: TList<TCoreWorkspace>;
begin
  mSources := nil;
  mReload := TList<TCoreWorkspace>.Create;
  try
    for mChange in AChanges do
    begin
      Classify(mChange, mReload, mSources);
    end;
    ReloadWorkspaces(mReload);
  finally
    mReload.Free;
  end;
  if Length(mSources) > 0 then
  begin
    ApplySources(mSources);
  end;
end;

end.
