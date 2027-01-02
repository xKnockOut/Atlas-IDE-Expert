/// <summary>Befehl atlas.server.coChange (#3921): fehlende Begleitänderungen eines Projekts für die Prüfung vor dem
/// Compile der Build-Pipeline.</summary>
/// <remarks>
/// Befehl atlas.server.coChange (#3921): Die Prüfung vor dem Compile (build.gate) fragt, ob den nicht eingecheckten
/// Änderungen Begleitänderungen nach coChange in atlas.json fehlen. Abgleich und Versionsverwaltung liegen beim Host
/// (TLspCoChangeFunc); hier nur Anfrage und Antwort.
/// Argument: [{"project": "&lt;Projektdatei&gt;", "unsaved": ["&lt;im Editor geänderte, nicht gespeicherte
/// Datei&gt;", …]}]; "unsaved" darf fehlen (#4320).
/// Antwort: {"files": [{"file": "&lt;geänderte Datei&gt;", "diagnostics": [Diagnosen wie textDocument/diagnostic]}]},
/// "rules": true, wenn das Projekt Regeln hat (#4320), ohne Arbeitskopie leer mit dem Grund in "note", oder
/// {"error": "…"} ohne Projektdatei.</remarks>
unit Lsp.Adapters.CoChange;

interface

uses
  System.JSON,
  Atlas.Common.Findings.Output,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Ergebnis des Abgleichs für ein Projekt.</summary>
  TLspCoChangeAnswer = record
    /// <summary>Hat das Projekt Regeln (coChange) und ist co-change-missing an? Sonst wurde nichts verglichen.
    /// </summary>
    HasRules: Boolean;
    /// <summary>Befunde co-change-missing je geänderter Datei.</summary>
    Files: TArray<TCheckedFile>;
    /// <summary>Warum die Versionsverwaltung keine Änderungen nennen kann; '' wenn verglichen.</summary>
    Reason: string;
  end;

  /// <summary>Fehlende Begleitänderungen zur Projektdatei AProjectFile; AUnsaved sind im Editor geänderte, nicht
  /// gespeicherte Dateien.</summary>
  TLspCoChangeFunc = reference to function(const AProjectFile: string;
    const AUnsaved: TArray<string>): TLspCoChangeAnswer;

  /// <summary>Befehl atlas.server.coChange: fehlende Begleitänderungen zu einem Projekt.</summary>
  TLspCoChange = class(TInterfacedObject, IServerCommandFeature)
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.coChange';
  private
    /// <summary>Liefert die Befunde; nil = keine.</summary>
    FCheck: TLspCoChangeFunc;
  public
    /// <summary>ACheck darf nil sein (dann keine Befunde).</summary>
    constructor Create(const ACheck: TLspCoChangeFunc);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Der Befehl; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.DiagnosticItems;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspCoChangeText = (NoProject);

const
  /// <summary>Texte je Kennung, deutsch und englisch.</summary>
  cTexts: array[TLspCoChangeText] of TAtlasText = (
    (De: 'Keine Projektdatei angegeben'; En: 'No project file given'));

{$SCOPEDENUMS OFF}

{ TLspCoChange }

procedure TLspCoChange.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

constructor TLspCoChange.Create(const ACheck: TLspCoChangeFunc);
begin
  inherited Create;
  FCheck := ACheck;
end;

/// <summary>Das erste Argument als Objekt; nil ohne. Es gehört AArguments.</summary>
function RequestOf(const AArguments: TJSONArray): TJSONObject;
begin
  Result := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    Result := TJsonRead.AsObject(AArguments.Items[0]);
  end;
end;

/// <summary>Eine Datei mit ihren Befunden als Diagnosen.</summary>
function FileJson(const AFile: TCheckedFile): TJSONObject;
var
  mItems: TJSONArray;
  mFinding: TRuleFinding;
begin
  mItems := TJSONArray.Create;
  for mFinding in AFile.Findings do
  begin
    mItems.Add(TLspDiagnosticItems.FindingToJson(mFinding, nil));
  end;
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'file', AFile.FullPath);
  Result.AddPair('diagnostics', mItems);
end;

function TLspCoChange.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest, mAnswer: TJSONObject;
  mProject: string;
  mFound: TLspCoChangeAnswer;
  mFile: TCheckedFile;
  mItems: TJSONArray;
begin
  mRequest := RequestOf(AArguments);
  mProject := TJsonRead.Text(mRequest, 'project');
  if mProject = '' then
  begin
    mAnswer := TJSONObject.Create;
    Result := mAnswer;
    TJsonBuild.AddText(mAnswer, 'error', cTexts[TLspCoChangeText.NoProject].Text);
    Exit;
  end;
  mFound := Default(TLspCoChangeAnswer);
  if Assigned(FCheck) then
  begin
    mFound := FCheck(mProject, TJsonRead.Strings(mRequest, 'unsaved'));
  end;
  // Erst jetzt anlegen: Wirft der Abgleich, gibt es noch nichts freizugeben.
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  mItems := TJSONArray.Create;
  for mFile in mFound.Files do
  begin
    mItems.Add(FileJson(mFile));
  end;
  mAnswer.AddPair('files', mItems);
  if mFound.HasRules then
  begin
    TJsonBuild.AddFlag(mAnswer, 'rules', True);
  end;
  TJsonBuild.AddText(mAnswer, 'note', mFound.Reason);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.CoChange', cTexts);

end.
