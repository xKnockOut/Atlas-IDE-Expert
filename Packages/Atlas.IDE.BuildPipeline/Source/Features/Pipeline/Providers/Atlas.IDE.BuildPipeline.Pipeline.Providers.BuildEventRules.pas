/// <summary>Abfrage der Optionen der Prüfregel release-build-events beim Server für den Release-Wächter.</summary>
/// <remarks>
/// Abfrage der Optionen ignore, cases und configurations der Prüfregel release-build-events (#4320) beim Server, damit
/// der Release-Wächter und der Abschnitt „Build-Ereignisse“ dieselben Ausnahmen kennen; ausgewertet werden sie in
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents.
/// - Serverbefehl atlas.server.ruleOptions über die laufende Sitzung. Argument: [{"project": Projektdatei, "rule":
///   Regel-ID}]. Antwort: {"options": {…}} oder {"error": …}.
/// - Gefragt wird nur, wenn ein Build-Ereignis einen Befehl hat. Ohne Sitzung (Atlas startet den Server dafür nicht,
///   #874), bei Zeitlimit und mit einem Server ohne den Befehl gilt die Vorgabe der Regel: lieber ein Befund zu viel
///   als ein übergangener.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventRules;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Optionen der Prüfregel release-build-events aus der laufenden Sitzung.</summary>
  TAtlasBuildEventRules = class(TInterfacedObject, IAtlasBuildEventRules)
  public const
    /// <summary>Name des Serverbefehls.</summary>
    cCommand = 'atlas.server.ruleOptions';
    /// <summary>Höchstens so lange wartet der Build auf die Optionen, in ms; sie stehen im Speicher des Servers.
    /// </summary>
    cTimeoutMs = 3000;
  private
    /// <summary>Liefert die laufende Sitzung oder nil.</summary>
    FSession: TFunc<TLspSession>;
    /// <summary>Optionen aus der Antwort AJson; die Vorgabe ohne Antwort (nil) und für Werte falschen Typs.</summary>
    class function ReadRule(const AJson: TJSONValue): TAtlasBuildEventRule; static;
  public
    /// <summary>ASession liefert die laufende Sitzung oder nil; gefragt wird sie bei jeder Abfrage neu.</summary>
    constructor Create(const ASession: TFunc<TLspSession>);
    /// <inheritdoc/>
    function RuleOf(const AProjectFile: string;
      const AEvents: TArray<TAtlasReleaseBuildEvent>): TAtlasBuildEventRule;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents;

/// <summary>Hat ein Ereignis aus AEvents in einer der beiden Konfigurationen einen Befehl?</summary>
function HasCommand(const AEvents: TArray<TAtlasReleaseBuildEvent>): Boolean;
var
  mEvent: TAtlasReleaseBuildEvent;
begin
  Result := False;
  for mEvent in AEvents do
  begin
    Result := Result or (Trim(mEvent.Command) <> '') or (Trim(mEvent.OtherCommand) <> '');
  end;
end;

{ TAtlasBuildEventRules }

constructor TAtlasBuildEventRules.Create(const ASession: TFunc<TLspSession>);
begin
  inherited Create;
  FSession := ASession;
end;

class function TAtlasBuildEventRules.ReadRule(const AJson: TJSONValue): TAtlasBuildEventRule;
var
  mOptions: TJSONObject;
begin
  Result := Default(TAtlasBuildEventRule);
  mOptions := TJsonRead.Obj(TJsonRead.AsObject(AJson), 'options');
  Result.Ignore := TJsonRead.Strings(mOptions, 'ignore');
  Result.HasCases := TJsonRead.Items(mOptions, 'cases') <> nil;
  Result.Cases := TJsonRead.Strings(mOptions, 'cases');
  Result.HasConfigurations := TJsonRead.Items(mOptions, 'configurations') <> nil;
  Result.Configurations := TJsonRead.Strings(mOptions, 'configurations');
end;

function TAtlasBuildEventRules.RuleOf(const AProjectFile: string;
  const AEvents: TArray<TAtlasReleaseBuildEvent>): TAtlasBuildEventRule;
var
  mSession: TLspSession;
  mRequest: TJSONObject;
  mArguments: TJSONArray;
  mJson: TJSONValue;
begin
  Result := Default(TAtlasBuildEventRule);
  if not HasCommand(AEvents) then
  begin
    Exit;
  end;
  mSession := FSession();
  if mSession = nil then
  begin
    Exit;
  end;
  mRequest := TJSONObject.Create;
  TJsonBuild.AddText(mRequest, 'project', AProjectFile);
  TJsonBuild.AddText(mRequest, 'rule', cReleaseBuildEventsRule);
  mArguments := TJSONArray.Create;
  mArguments.Add(mRequest);
  // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
  mJson := mSession.ExecuteCommand(cCommand, mArguments, cTimeoutMs);
  try
    Result := ReadRule(mJson);
  finally
    mJson.Free;
  end;
end;

end.
