unit Atlas.IDE.Tests.Testing.Host;

// Dienste von Base für das Feature Testing (#3093): Meldungsansicht, Warnung, laufende Sitzung, Serverbefehle und
// -anfragen, Compile-Ereignisse, Popup-Fläche und Befehle. Das Feature sieht den IDE-Teil von Base nicht; die Shell
// des Moduls setzt die Dienste beim Anmelden (Use) und nimmt sie beim Abmelden zurück (Default, Modulregel 3). Ohne
// Dienste tut jeder Aufruf nichts bzw. liefert nil, False oder eine leere Fläche.

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Status.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  /// <summary>Befehl im Hintergrund an den laufenden Server; ADone im Hauptthread, solange AScope offen ist.</summary>
  TAtlasTestsServerCommandFunc = reference to function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
    const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;

  /// <summary>Anfrage AMethod im Hintergrund an den laufenden Server, abbrechbar über ACancelled.</summary>
  TAtlasTestsServerRequestFunc = reference to function(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
    const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
    const ADone: TProc<string>): Boolean;

  /// <summary>Übernimmt AEdit als Aktion AAction; APolicy für nicht geöffnete Dateien.</summary>
  TAtlasTestsApplyEditFunc = reference to function(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
    const AAction: string): TAtlasWorkspaceEditResult;
  /// <summary>Vorschau von AEdit; True, wenn der Benutzer übernimmt.</summary>
  TAtlasTestsConfirmEditFunc = reference to function(const ATitle, AHint, AApply: string;
    const AEdit: TLspWorkspaceEdit): Boolean;

  /// <summary>Dienste von Base; die Shell setzt sie.</summary>
  TAtlasTestsHostServices = record
    Message: TProc<string>;
    Warning: TProc<string>;
    ShowMessages: TProc;
    ActiveSession: TFunc<TLspSession>;
    RunServerCommand: TAtlasTestsServerCommandFunc;
    RunRequest: TAtlasTestsServerRequestFunc;
    CompileEvents: TFunc<TAtlasCompileEvents>;
    PopupArea: TFunc<TRect>;
    ExecuteCommand: TProc<string>;
    SetStatusItem: TProc<TAtlasStatusExtra>;
    /// <summary>Ordner der Projekt-Zusammenfassungen von Base.</summary>
    SummaryFolder: TFunc<string>;
    /// <summary>Schlüssel eines Projekts (Dateiname ohne Endung) wie in der Projekt-Zusammenfassung.</summary>
    ProjectKey: TFunc<string, string>;
    /// <summary>Versionsverwaltung des Ordners (Einstellungen von Base); nil ohne.</summary>
    VcsForFolder: TFunc<string, IAtlasVersionControl>;
    ApplyEdit: TAtlasTestsApplyEditFunc;
    ConfirmEdit: TAtlasTestsConfirmEditFunc;
    /// <summary>Text der Datei: Puffer der IDE, sonst Platte.</summary>
    CurrentText: TFunc<string, string>;
    /// <summary>Beiträge laufender Module unter einer Interface-Kennung.</summary>
    Contributions: TFunc<TGUID, TArray<IInterface>>;
    /// <summary>Projekt des Kontextmenüs der Projektverwaltung; '' ohne.</summary>
    SelectedProject: TFunc<string>;
    /// <summary>Gewählte Units im Kontextmenü der Projektverwaltung; nil ohne.</summary>
    SelectedUnits: TFunc<TArray<string>>;
    /// <summary>Dateien aller Projekte der Projektgruppe.</summary>
    GroupFiles: TFunc<TArray<string>>;
    /// <summary>Zeilen einer Datei von der Platte; nil, wenn sie fehlt oder sich nicht lesen lässt.</summary>
    DiskLines: TFunc<string, TArray<string>>;
  end;

  TAtlasTestsHost = class
  private const
    /// <summary>Fehler einer Änderung ohne Dienste (Modul abgemeldet).</summary>
    cNoBase = 'Atlas Base is not available.';
  private class var
    FServices: TAtlasTestsHostServices;
  public
    /// <summary>Dienste setzen (Shell beim Anmelden); Default(TAtlasTestsHostServices) beim Abmelden.</summary>
    class procedure Use(const AServices: TAtlasTestsHostServices); static;
    /// <summary>Zeile in der Meldungsansicht, Gruppe „Atlas“.</summary>
    class procedure Message(const AText: string); static;
    /// <summary>Warnung (Meldungsansicht und Log).</summary>
    class procedure Warning(const AText: string); static;
    /// <summary>Meldungsansicht zeigen.</summary>
    class procedure ShowMessages; static;
    /// <summary>Laufende Sitzung des Servers; nil ohne.</summary>
    class function ActiveSession: TLspSession; static;
    /// <summary>Befehl im Hintergrund an den laufenden Server; False = nicht gestartet.</summary>
    class function RunServerCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean; static;
    /// <summary>Anfrage im Hintergrund an den laufenden Server; False = nicht gestartet.</summary>
    class function RunRequestAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
      const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean; static;
    /// <summary>Compile-Ereignisse von Base; nil ohne.</summary>
    class function CompileEvents: TAtlasCompileEvents; static;
    /// <summary>Fläche für Popups (Bildschirm); leer ohne Dienste.</summary>
    class function PopupArea: TRect; static;
    /// <summary>Befehl AId der Palette ausführen.</summary>
    class procedure ExecuteCommand(const AId: string); static;
    /// <summary>Feld der Statuszeile setzen bzw. mit leerem Text entfernen.</summary>
    class procedure SetStatusItem(const AExtra: TAtlasStatusExtra); static;
    /// <summary>Ordner der Projekt-Zusammenfassungen; '' ohne Dienste.</summary>
    class function SummaryFolder: string; static;
    /// <summary>Schlüssel des Projekts AProject wie in der Projekt-Zusammenfassung; '' ohne Dienste.</summary>
    class function ProjectKey(const AProject: string): string; static;
    /// <summary>Versionsverwaltung des Ordners AFolder; nil ohne Dienste oder Versionsverwaltung.</summary>
    class function VcsForFolder(const AFolder: string): IAtlasVersionControl; static;
    /// <summary>Übernimmt AEdit als Aktion AAction; ohne Dienste mit Fehler.</summary>
    class function ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult; static;
    /// <summary>Vorschau von AEdit mit Titel, Hinweis und Knopf AApply; False ohne Dienste.</summary>
    class function ConfirmEdit(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
      static;
    /// <summary>Text der Datei AFileName (Puffer der IDE, sonst Platte); '' ohne Dienste.</summary>
    class function CurrentText(const AFileName: string): string; static;
    /// <summary>Erster Beitrag eines laufenden Moduls unter AIID als Interface AIID in AItem; False ohne.</summary>
    class function FirstContribution(const AIID: TGUID; out AItem): Boolean; static;
    /// <summary>Projekt des Kontextmenüs der Projektverwaltung; '' ohne.</summary>
    class function SelectedProject: string; static;
    /// <summary>Gewählte Units im Kontextmenü der Projektverwaltung; nil ohne.</summary>
    class function SelectedUnits: TArray<string>; static;
    /// <summary>Dateien aller Projekte der Projektgruppe; nil ohne Dienste.</summary>
    class function GroupFiles: TArray<string>; static;
    /// <summary>Zeilen von AFileName von der Platte; nil ohne Datei oder Dienste.</summary>
    class function DiskLines(const AFileName: string): TArray<string>; static;
  end;

implementation

{ TAtlasTestsHost }

class procedure TAtlasTestsHost.Use(const AServices: TAtlasTestsHostServices);
begin
  FServices := AServices;
end;

class procedure TAtlasTestsHost.Message(const AText: string);
begin
  if Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

class procedure TAtlasTestsHost.Warning(const AText: string);
begin
  if Assigned(FServices.Warning) then
  begin
    FServices.Warning(AText);
  end;
end;

class procedure TAtlasTestsHost.ShowMessages;
begin
  if Assigned(FServices.ShowMessages) then
  begin
    FServices.ShowMessages();
  end;
end;

class function TAtlasTestsHost.ActiveSession: TLspSession;
begin
  Result := nil;
  if Assigned(FServices.ActiveSession) then
  begin
    Result := FServices.ActiveSession();
  end;
end;

class function TAtlasTestsHost.RunServerCommandAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := Assigned(FServices.RunServerCommand) and FServices.RunServerCommand(AScope, AFeature, ACommand,
    AArgumentsJson, ATimeoutMs, ADone);
end;

class function TAtlasTestsHost.RunRequestAsync(const AScope: IAtlasModuleScope; AFeature: TAtlasFeature;
  const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
  const ADone: TProc<string>): Boolean;
begin
  Result := Assigned(FServices.RunRequest) and FServices.RunRequest(AScope, AFeature, AMethod, AParamsJson,
    ATimeoutMs, ACancelled, ADone);
end;

class function TAtlasTestsHost.CompileEvents: TAtlasCompileEvents;
begin
  Result := nil;
  if Assigned(FServices.CompileEvents) then
  begin
    Result := FServices.CompileEvents();
  end;
end;

class function TAtlasTestsHost.PopupArea: TRect;
begin
  Result := Default(TRect);
  if Assigned(FServices.PopupArea) then
  begin
    Result := FServices.PopupArea();
  end;
end;

class procedure TAtlasTestsHost.ExecuteCommand(const AId: string);
begin
  if Assigned(FServices.ExecuteCommand) then
  begin
    FServices.ExecuteCommand(AId);
  end;
end;

class procedure TAtlasTestsHost.SetStatusItem(const AExtra: TAtlasStatusExtra);
begin
  if Assigned(FServices.SetStatusItem) then
  begin
    FServices.SetStatusItem(AExtra);
  end;
end;

class function TAtlasTestsHost.SummaryFolder: string;
begin
  Result := '';
  if Assigned(FServices.SummaryFolder) then
  begin
    Result := FServices.SummaryFolder();
  end;
end;

class function TAtlasTestsHost.ProjectKey(const AProject: string): string;
begin
  Result := '';
  if Assigned(FServices.ProjectKey) then
  begin
    Result := FServices.ProjectKey(AProject);
  end;
end;

class function TAtlasTestsHost.VcsForFolder(const AFolder: string): IAtlasVersionControl;
begin
  Result := nil;
  if Assigned(FServices.VcsForFolder) then
  begin
    Result := FServices.VcsForFolder(AFolder);
  end;
end;

class function TAtlasTestsHost.ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  if Assigned(FServices.ApplyEdit) then
  begin
    Result := FServices.ApplyEdit(AEdit, APolicy, AAction);
    Exit;
  end;
  Result := Default(TAtlasWorkspaceEditResult);
  Result.Error := cNoBase;
end;

class function TAtlasTestsHost.ConfirmEdit(const ATitle, AHint, AApply: string;
  const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := Assigned(FServices.ConfirmEdit) and FServices.ConfirmEdit(ATitle, AHint, AApply, AEdit);
end;

class function TAtlasTestsHost.CurrentText(const AFileName: string): string;
begin
  Result := '';
  if Assigned(FServices.CurrentText) then
  begin
    Result := FServices.CurrentText(AFileName);
  end;
end;

class function TAtlasTestsHost.FirstContribution(const AIID: TGUID; out AItem): Boolean;
var
  mItem: IInterface;
begin
  IInterface(AItem) := nil;
  if Assigned(FServices.Contributions) then
  begin
    for mItem in FServices.Contributions(AIID) do
    begin
      if Supports(mItem, AIID, AItem) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

class function TAtlasTestsHost.SelectedProject: string;
begin
  Result := '';
  if Assigned(FServices.SelectedProject) then
  begin
    Result := FServices.SelectedProject();
  end;
end;

class function TAtlasTestsHost.SelectedUnits: TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.SelectedUnits) then
  begin
    Result := FServices.SelectedUnits();
  end;
end;

class function TAtlasTestsHost.GroupFiles: TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.GroupFiles) then
  begin
    Result := FServices.GroupFiles();
  end;
end;

class function TAtlasTestsHost.DiskLines(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.DiskLines) then
  begin
    Result := FServices.DiskLines(AFileName);
  end;
end;

end.
