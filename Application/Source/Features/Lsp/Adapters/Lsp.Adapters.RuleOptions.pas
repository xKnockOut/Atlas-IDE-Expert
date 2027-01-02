/// <summary>Befehl atlas.server.ruleOptions (#4320): Optionen einer Prüfregel zu einem Projekt.</summary>
/// <remarks>
/// Befehl atlas.server.ruleOptions (#4320): Der Release-Wächter des Plugins prüft Build-Ereignisse selbst und fragt
/// dafür die Optionen der Prüfregel release-build-events aus atlas.json. Die Einstellungen kennt der Host
/// (TLspRuleOptionsFunc); hier nur Anfrage und Antwort.
/// Argument: [{"project": "&lt;Projektdatei&gt;", "rule": "&lt;Regel-ID&gt;"}]
/// Antwort: {"options": {Optionen wie unter rules in atlas.json}}, leer ohne Optionen, oder {"error": "…"} ohne
/// Projektdatei oder Regel.</remarks>
unit Lsp.Adapters.RuleOptions;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Optionen der Regel ARuleId in den Einstellungen zur Projektdatei AProjectFile als JSON-Objekt-Text; ''
  /// ohne.</summary>
  TLspRuleOptionsFunc = reference to function(const AProjectFile, ARuleId: string): string;

  /// <summary>Befehl atlas.server.ruleOptions: Optionen einer Prüfregel.</summary>
  TLspRuleOptions = class(TInterfacedObject, IServerCommandFeature)
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.ruleOptions';
  private
    /// <summary>Liefert die Optionen; nil = keine.</summary>
    FOptions: TLspRuleOptionsFunc;
  public
    /// <summary>AOptions darf nil sein (dann hat keine Regel Optionen).</summary>
    constructor Create(const AOptions: TLspRuleOptionsFunc);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Der Befehl; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspRuleOptionsText = (NoProjectOrRule);

const
  /// <summary>Texte je Kennung, deutsch und englisch.</summary>
  cTexts: array[TLspRuleOptionsText] of TAtlasText = (
    (De: 'Projektdatei oder Regel fehlt'; En: 'Project file or rule is missing'));

{$SCOPEDENUMS OFF}

{ TLspRuleOptions }

constructor TLspRuleOptions.Create(const AOptions: TLspRuleOptionsFunc);
begin
  inherited Create;
  FOptions := AOptions;
end;

procedure TLspRuleOptions.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspRuleOptions.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest, mAnswer: TJSONObject;
  mProject, mRule, mOptions: string;
begin
  mRequest := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mRequest := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mProject := TJsonRead.Text(mRequest, 'project');
  mRule := TJsonRead.Text(mRequest, 'rule');
  if (mProject = '') or (mRule = '') then
  begin
    mAnswer := TJSONObject.Create;
    Result := mAnswer;
    TJsonBuild.AddText(mAnswer, 'error', cTexts[TLspRuleOptionsText.NoProjectOrRule].Text);
    Exit;
  end;
  mOptions := '';
  if Assigned(FOptions) then
  begin
    mOptions := FOptions(mProject, mRule);
  end;
  // Erst jetzt anlegen: Wirft der Dienst, gibt es noch nichts freizugeben.
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  mAnswer.AddPair('options', TJsonRead.ParseObjectOrEmpty(mOptions));
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.RuleOptions', cTexts);

end.
