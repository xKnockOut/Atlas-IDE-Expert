/// <summary>Hilfe bei internen Compilerfehlern in der IDE: setzt die Dienste aus Server, Aktionen, Gedächtnis und
/// Einstellung zusammen.</summary>
/// <remarks>
/// Hilfe bei internen Compilerfehlern (#566) in der IDE: setzt die Dienste des Dialogs
/// (Atlas.IDE.Build.InternalErrors.Hosting.Service) mit allem zusammen, was nur die IDE kann:
/// - abhängige Units über den Serverbefehl atlas.unitRelations (alle Ebenen, im Hintergrund, gebunden an den Scope des
///   Moduls),
/// - .dcu-Dateien, Löschen, Neubau, Neustart der IDE und Ordner für den Fehlerbericht (Shell.InternalActions),
/// - das Gedächtnis der Schritte je Projekt in %LOCALAPPDATA%\Atlas\internal-fixes.txt, die Einstellung
///   build.internalErrorHelp und die Meldungsansicht.
/// Dazu meldet der Teil den Hörer auf beendete Compilerläufe über den Scope des Moduls an; mit dem Teil wird er wieder
/// gelöst (Regel 4). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.InternalErrors;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellInternalErrors = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet den Hörer und die Serverantworten an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen und die Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Hilfe bei internem Compilerfehler …“.</summary>
    class procedure Show; static;
    /// <summary>Zeigt der Befehl etwas, weil es in dieser Sitzung einen internen Compilerfehler gab?</summary>
    class function HasError: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Problems.IdeErrors,
  Atlas.IDE.Build.InternalErrors.Contract,
  Atlas.IDE.Build.InternalErrors.Hosting.Service,
  Atlas.IDE.Build.InternalErrors.Providers.Dependents,
  Atlas.IDE.Build.Shell.InternalActions,
  Atlas.IDE.Build.Shell.Settings;

const
  /// <summary>Name der Funktion im Protokoll.</summary>
  cProtocolName = 'Hilfe bei internen Compilerfehlern'; // german-ok Protokoll
  cUnitRelations = 'atlas.unitRelations';
  cTimeoutMs = 20000;

var
  GScope: IAtlasModuleScope;
  GRegistration: IAtlasRegistration;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Namen der Units, die AUnitFile verwenden, vom Server (alle Ebenen); False ohne laufenden Server.</summary>
function AskDependents(const AUnitFile: string; const ADone: TAtlasInternalDependentsDone): Boolean;
var
  mReader: IAtlasInternalDependentsReader;
begin
  mReader := TAtlasInternalDependentsReader.Create;
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Build, cUnitRelations,
      mReader.Arguments(TLspSession.PathToUri(AUnitFile)), cTimeoutMs,
      procedure(AReply: string)
      var
        mNames: TArray<string>;
        mKnown: Boolean;
      begin
        mKnown := mReader.Read(AReply, mNames);
        ADone(mKnown, mNames);
      end);
end;

function LoadMemory: string;
begin
  if not TAtlasDataFile.TryRead(TAtlasBuildShellInternalActions.MemoryFile, Result) then
  begin
    Result := '';
  end;
end;

procedure SaveMemory(AText: string);
begin
  try
    TAtlasDataFile.Write(TAtlasBuildShellInternalActions.MemoryFile, AText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
  end;
end;

{ TAtlasBuildShellInternalErrors }

class procedure TAtlasBuildShellInternalErrors.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasInternalErrorServices;
  mSink: TAtlasCompileFinishedSink;
  mTarget: TAtlasCompileFinishedSink;
  mListener: IAtlasCompileFinishedListener;
begin
  GScope := AScope;
  mServices := Default(TAtlasInternalErrorServices);
  mServices.Dependents := AskDependents;
  mServices.ListDcus := TAtlasBuildShellInternalActions.ListDcus;
  mServices.DeleteFile := TAtlasBuildShellInternalActions.RemoveFile;
  mServices.Rebuild := TAtlasBuildShellInternalActions.Rebuild;
  mServices.Restart := TAtlasBuildShellInternalActions.Restart;
  mServices.MakeReport := TAtlasBuildShellInternalActions.MakeReport;
  mServices.CompilerVersion :=
    function: string
    begin
      Result := 'Delphi ' + TAtlasIdeErrorSource.IdeVersion;
    end;
  mServices.Enabled :=
    function: Boolean
    begin
      Result := TAtlasBuildShellSettings.Current.BuildInternalErrorHelp;
    end;
  mServices.LoadMemory := LoadMemory;
  mServices.SaveMemory := SaveMemory;
  mServices.Message := HostMessage;
  TAtlasIdeInternalErrors.Install(mServices);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mTarget := TAtlasIdeInternalErrors.Evaluate;
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.Build, mTarget);
  mListener := TAtlasCompileFinishedForwarder.Create(mSink);
  GRegistration := AScope.Provide(IAtlasCompileFinishedListener, mListener);
end;

class procedure TAtlasBuildShellInternalErrors.Stop;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  TAtlasIdeInternalErrors.Uninstall;
  GScope := nil;
end;

class function TAtlasBuildShellInternalErrors.Started: Boolean;
begin
  Result := TAtlasIdeInternalErrors.Installed;
end;

class procedure TAtlasBuildShellInternalErrors.Show;
begin
  TAtlasIdeInternalErrors.Execute;
end;

class function TAtlasBuildShellInternalErrors.HasError: Boolean;
begin
  Result := TAtlasIdeInternalErrors.HasError;
end;

end.
