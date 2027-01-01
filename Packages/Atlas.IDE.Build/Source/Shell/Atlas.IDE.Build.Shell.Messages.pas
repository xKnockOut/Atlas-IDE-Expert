/// <summary>Compilermeldungen gruppieren und vergleichen in der IDE: setzt die Dienste zusammen und meldet den Hörer
/// auf bewertete Builds an.</summary>
/// <remarks>
/// Compilermeldungen gruppieren und vergleichen (#518) in der IDE: setzt die Dienste des Fensters „Compilermeldungen“
/// (Atlas.IDE.Build.Messages.Hosting.Service) mit allem zusammen, was nur die IDE kann: den Sprung zur Stelle der
/// Meldung, die Erklärung der Nummer aus dem Katalog des Servers (#54, über Base), das aktive Projekt und die
/// Meldungsansicht. Dazu meldet der Teil den Hörer auf bewertete Builds über den Scope des Moduls an; mit dem Teil
/// wird er wieder gelöst, und ab dann trägt niemand mehr Builds ein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.Messages;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasBuildShellMessages = class
  public
    /// <summary>Dienste und Hörer anmelden; AScope bindet den Hörer an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Hörer lösen und Dienste zurücknehmen.</summary>
    class procedure Stop; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Started: Boolean; static;
    /// <summary>Befehl „Compilermeldungen gruppieren und vergleichen …“.</summary>
    class procedure Show; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Math,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Problems.Service,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.IDE.Build.Messages.Providers.View,
  Atlas.IDE.Build.Messages.Adapters.Listener,
  Atlas.IDE.Build.Messages.Hosting.Service,
  Atlas.IDE.Build.Shell.DeprecatedUsages,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.Shell.SlowBuild;

var
  GRegistration: IAtlasRegistration;
  /// <summary>Dienst des Fensters; nil, solange der Teil nicht läuft.</summary>
  GService: IAtlasBuildMessagesService;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Zur Stelle der Meldung (1-basiert in der Meldung, 0-basiert für den Editor).</summary>
procedure JumpTo(const AFileName: string; ALine, AColumn: Integer);
begin
  TAtlasIdeNavigation.GoToLocation(AFileName, Max(0, ALine - 1), Max(0, AColumn - 1));
end;

/// <summary>Name und Ursache der Meldungsnummer aus dem Katalog des Servers; '' ohne Katalog (er wird beim ersten
/// Aufruf im Hintergrund geholt) oder ohne Eintrag.</summary>
function ExplainCode(const ACode: string): string;
var
  mExplanation: TAtlasRuleExplanation;
begin
  Result := '';
  if TAtlasRuleExplanation.Find(TAtlasIdeProblems.Catalog, ACode, mExplanation) then
  begin
    Result := mExplanation.Name;
    if mExplanation.Cause <> '' then
    begin
      Result := Result + ': ' + mExplanation.Cause;
    end;
  end;
end;

/// <summary>Text der Datei für den Folgefehler-Vergleich: offener Puffer, sonst Platte; '' ohne.</summary>
function TextOfFile(const AFileName: string): string;
begin
  if not TAtlasIdeFiles.SourceText(AFileName, Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Trägt einen bewerteten Build in den Verlauf ein; nach dem Abmelden ohne Wirkung.</summary>
procedure Remember(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  const AVerdict: TAtlasBuildVerdict);
begin
  if GService <> nil then
  begin
    GService.Remember(AMessages, AProject, AVerdict);
  end;
end;

{ TAtlasBuildShellMessages }

class procedure TAtlasBuildShellMessages.Start(const AScope: IAtlasModuleScope);
var
  mServices: TAtlasBuildMessagesServices;
  mSink: TAtlasBuildMessagesSink;
  mListener: IAtlasBuildVerdictListener;
begin
  mServices := Default(TAtlasBuildMessagesServices);
  mServices.Logic := TAtlasMessagesView.Create;
  mServices.Jump := JumpTo;
  mServices.Explain := ExplainCode;
  mServices.ActiveProject :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  mServices.Message := HostMessage;
  mServices.FileText := TextOfFile;
  mServices.SlowPercent := TAtlasBuildShellSlowBuild.Percent;
  mServices.SlowHint := TAtlasBuildShellSlowBuild.Hint;
  mServices.DimFollowUps :=
    function: Boolean
    begin
      Result := TAtlasBuildShellSettings.Current.BuildDimFollowUpErrors;
    end;
  TAtlasBuildShellSlowBuild.Start;
  GService := TAtlasBuildMessagesService.Create(mServices);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  mSink := Remember;
  mListener := TAtlasBuildMessagesListener.Create(mSink);
  GRegistration := AScope.Provide(IAtlasBuildVerdictListener, mListener);
  // Veraltete Aufrufe (#568) merken sich die Meldungen desselben Builds: gleicher Teil, eigener Hörer.
  TAtlasBuildShellDeprecatedUsages.Start(AScope);
end;

class procedure TAtlasBuildShellMessages.Stop;
begin
  TAtlasBuildShellDeprecatedUsages.Stop;
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  if GService <> nil then
  begin
    GService.Close;
    GService := nil;
  end;
  TAtlasBuildShellSlowBuild.Stop;
end;

class function TAtlasBuildShellMessages.Started: Boolean;
begin
  Result := GService <> nil;
end;

class procedure TAtlasBuildShellMessages.Show;
begin
  if GService <> nil then
  begin
    GService.Execute;
  end;
end;

end.
