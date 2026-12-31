/// <summary>Kompilierreihenfolge der Projektgruppe in der IDE: setzt die Prüfung zusammen, dazu Teilnehmer vor dem
/// Gruppen-Build und Befehl.</summary>
/// <remarks>
/// Kompilierreihenfolge der Projektgruppe (#557) in der IDE: setzt die Prüfung (Atlas.IDE.Build.GroupOrder.Hosting.
/// Service) mit allem zusammen, was nur die IDE kann: die geöffnete .groupproj, den Text der Dateien (geöffnete
/// Dokumente zuerst), das Schreiben der Gruppe, die Meldungsansicht und die Rückfrage. Der Teilnehmer an den
/// Compile-Ereignissen (Atlas.IDE.Build.GroupOrder.Adapters.Participant) prüft vor jedem Gruppen-Build und meldet nur;
/// der Befehl „Projektgruppe prüfen“ prüft ohne Build und bietet die Korrektur an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.GroupOrder;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellGroupOrder = class
  public
    /// <summary>Teilnehmer an den Compile-Ereignissen anmelden.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Teilnehmer abmelden.</summary>
    class procedure Stop; static;
    /// <summary>Ist der Teilnehmer angelegt?</summary>
    class function Started: Boolean; static;
    /// <summary>Der Teil der Feature-Tabelle: mit den Compile-Ereignissen; build.checkGroupOrder entscheidet je
    /// Gruppenlauf, der Befehl geht auch bei ausgeschalteter Prüfung.</summary>
    class function Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart; static;
    /// <summary>Befehl „Projektgruppe prüfen“: prüft ohne Build und bietet Korrekturen an.</summary>
    class procedure Check; static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Build.GroupOrder.Contract,
  Atlas.IDE.Build.GroupOrder.Adapters.Participant,
  Atlas.IDE.Build.GroupOrder.Providers.View,
  Atlas.IDE.Build.GroupOrder.Hosting.Service,
  Atlas.IDE.Build.Shell.Settings;

const
  cCommand = 'atlas.server.groupOrder';
  cTimeoutMs = 20000;

var
  GParticipant: IAtlasCompileParticipant;
  GService: TAtlasGroupOrderService;
  GScope: IAtlasModuleScope;

{ Dienste der IDE }

function WriteText(AFileName, AText: string): Boolean;
begin
  try
    // Atomar über den gemeinsamen Weg des Plugins (#111): nach einem Abbruch keine halbe .groupproj. UTF-8 mit
    // BOM wie bisher über TFile.WriteAllText.
    TAtlasTextFile.Replace(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AText));
    Result := True;
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;

end;

function Ask(AQuestion: string): Boolean;
begin
  Result := MessageDlg(AQuestion, TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) = mrYes;
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

procedure Defer(AAction: TProc);
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      AAction();
    end);
end;

function ServerRun(const AArguments: string; const ADone: TProc<string>): Boolean;
begin
  Result := (GScope <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cCommand,
    AArguments, cTimeoutMs, ADone);
end;

function OutputDirsOn: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildCheckOutputDirs;
end;

function Services: TAtlasGroupOrderServices;
begin
  Result := Default(TAtlasGroupOrderServices);
  Result.Logic := TAtlasGroupOrderReader.Create;
  Result.GroupFile := TAtlasIdeFiles.GroupFile;
  Result.Run := ServerRun;
  Result.OutputDirs := OutputDirsOn;
  Result.WriteText := WriteText;
  Result.Message := HostMessage;
  Result.Confirm := Ask;
  Result.Defer := Defer;
end;

procedure RunCheck(AInteractive: Boolean);
begin
  if GService <> nil then
  begin
    GService.Check(AInteractive);
  end;
end;

/// <summary>Einstellung build.checkGroupOrder.</summary>
function CheckWanted: Boolean;
begin
  Result := TAtlasBuildShellSettings.Current.BuildCheckGroupOrder;
end;

/// <summary>Prüfung vor einem Gruppen-Build: nur Meldungen.</summary>
procedure CheckBeforeBuild;
begin
  RunCheck(False);
end;

{ TAtlasBuildShellGroupOrder }

class procedure TAtlasBuildShellGroupOrder.Start(const AScope: IAtlasModuleScope);
var
  mEvents: TAtlasCompileEvents;
begin
  GScope := AScope;
  GService := TAtlasGroupOrderService.Create(Services);
  mEvents := TAtlasIdeHost.CompileEvents;
  if mEvents <> nil then
  begin
    GParticipant := TAtlasGroupOrderParticipant.Create(CheckWanted, CheckBeforeBuild);
    mEvents.Add(GParticipant);
  end;
end;

class procedure TAtlasBuildShellGroupOrder.Stop;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := TAtlasIdeHost.CompileEvents;
  if (mEvents <> nil) and (GParticipant <> nil) then
  begin
    mEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
  FreeAndNil(GService);
  GScope := nil;
end;

class function TAtlasBuildShellGroupOrder.Part(const AScope: IAtlasModuleScope): IAtlasFeaturePart;
begin
  Result := TAtlasFeaturePart.When('GroupOrder',
    function(ALevel: TAtlasSafeLevel): Boolean
    begin
      Result := (ALevel = TAtlasSafeLevel.Normal) and (TAtlasIdeHost.CompileEvents <> nil);
    end, Started,
    procedure
    begin
      Start(AScope);
    end, Stop);
end;

class function TAtlasBuildShellGroupOrder.Started: Boolean;
begin
  Result := GParticipant <> nil;
end;

class procedure TAtlasBuildShellGroupOrder.Check;
begin
  RunCheck(True);
end;

end.
