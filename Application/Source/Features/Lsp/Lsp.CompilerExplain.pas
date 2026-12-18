/// <summary>„Erklären an der Stelle“ für das IDE-Plugin (atlas.server.explainCompilerMessage, #2618): erklärt
/// Compilermeldungen mit Ursache und Korrekturvorschlag an ihrer Stelle im Quelltext.</summary>
/// <remarks>
/// „Erklären an der Stelle“ für das IDE-Plugin (#2618): der Befehl atlas.server.explainCompilerMessage über
/// workspace/executeCommand.
///   Argumente [{"messages": [{"code", "message" oder "text", "file", "line", "column"}, …] oder die Felder einer
///   einzelnen Meldung, "language": "de" | "en" (optional, sonst die Sprache des Servers), "delphiVersion": "37.0"
///   (optional, für die DocWiki-Links)}].
///   Antwort wie das MCP-Werkzeug explain_compiler_message mit format json (TCompilerExplainJson): je Meldung die
///   Erklärung des Katalogs, die Fallen (zuerst die mit Merkmal an der Stelle, die des Projekts vor den eingebauten),
///   die Atlas-Regeln, die die Meldung schon beim Tippen bringen, Folgefehler, verschobene Zeile und die sichere
///   Korrektur samt WorkspaceEdit ("fix.edit"), die das Plugin nach der Vorschau anwendet.
/// Dieselbe Funktion (TCompilerExplainer) steht hinter dem MCP-Werkzeug, die Antworten haben dieselben Inhalte.
/// Quelltext,
/// sichere Korrekturen, Regelkatalog und Fallenkatalog des Projekts bringt der Host als Methodenreferenzen mit
/// (Shell.Composition.Refactorings.Explain); Tests ohne Platte und Server.</remarks>
unit Lsp.CompilerExplain;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.TrapCatalog;

type
  /// <summary>Fallenkatalog des Projekts zu einer Datei (compiler.trapCatalog); leer ohne.</summary>
  TLspTrapCatalogFunc = reference to function(const AFileName: string): TProjectTrapCatalog;
  /// <summary>Delphi-Version (BDS) zu einer Datei; '' = unbekannt.</summary>
  TLspDelphiVersionFunc = reference to function(const AFileName: string): string;

  /// <summary>Was der Befehl vom Host braucht; jede Methodenreferenz darf nil sein.</summary>
  TLspCompilerExplainServices = record
    ReadText: TDocumentReadText;
    Fixes: TCompilerExplainFixes;
    Rules: TCompilerExplainRules;
    TrapsFor: TLspTrapCatalogFunc;
    DelphiVersionFor: TLspDelphiVersionFunc;
  end;

  TLspCompilerExplain = class
  public const
    cCommand = 'atlas.server.explainCompilerMessage';
  private
    FServices: TLspCompilerExplainServices;
    /// <summary>Anfrage aus dem Argumentobjekt: Meldungen, Sprache, Delphi-Version und Fallen des Projekts; ANotes
    /// nennt Hinweise des Fallen-Katalogs. Ohne Meldung EJsonRpcError.</summary>
    function RequestOf(const AArguments: TJSONObject; out ANotes: TArray<string>): TCompilerExplainRequest;
  public
    /// <summary>Befehl über die Dienste AServices (Dateien lesen, Index); der Record wird kopiert.</summary>
    constructor Create(const AServices: TLspCompilerExplainServices);
    /// <summary>Befehl atlas.server.explainCompilerMessage; der Aufrufer übernimmt das Ergebnis. EJsonRpcError
    /// (InvalidParams) ohne Meldung.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Sprache aus language ("de", "en") der Argumente; sonst die des Servers.</summary>
    class function LanguageOf(const AArguments: TJSONObject): TTextLanguage; static;
  end;

implementation

uses
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443).
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Compiler.ExplainJson;

type
{$SCOPEDENUMS ON}
  TCompilerExplainText = (NoMessage);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCompilerExplainText] of TAtlasText = (
    (De: 'Argumente: [{"messages": [{"code": "E2003", "file": "...", "line": 12}]}]';
     En: 'Arguments: [{"messages": [{"code": "E2003", "file": "...", "line": 12}]}]'));

/// <summary>Datei der ersten Meldung mit Datei; '' ohne.</summary>
function FirstFile(const AMessages: TArray<TCompilerExplainMessage>): string;
var
  mMessage: TCompilerExplainMessage;
begin
  Result := '';
  for mMessage in AMessages do
  begin
    if mMessage.FileName <> '' then
    begin
      Exit(mMessage.FileName);
    end;
  end;
end;

{ TLspCompilerExplain }

class function TLspCompilerExplain.LanguageOf(const AArguments: TJSONObject): TTextLanguage;
var
  mCode: string;
begin
  Result := TAtlasLocale.Language;
  mCode := LowerCase(Trim(AArguments.GetValue<string>('language', '')));
  if mCode = TAtlasLocale.Code(TTextLanguage.German) then
  begin
    Result := TTextLanguage.German;
  end
  else if mCode = TAtlasLocale.Code(TTextLanguage.English) then
  begin
    Result := TTextLanguage.English;
  end;
end;

constructor TLspCompilerExplain.Create(const AServices: TLspCompilerExplainServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TLspCompilerExplain.RequestOf(const AArguments: TJSONObject; out ANotes: TArray<string>):
  TCompilerExplainRequest;
var
  mMessages: TArray<TCompilerExplainMessage>;
  mFile: string;
  mCatalog: TProjectTrapCatalog;
begin
  mMessages := TCompilerExplainJson.MessagesOf(AArguments);
  if mMessages = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCompilerExplainText.NoMessage].Text);
  end;
  mFile := FirstFile(mMessages);
  Result := TCompilerExplainRequest.Create(mMessages, LanguageOf(AArguments));
  Result.DelphiVersion := AArguments.GetValue<string>('delphiVersion', '');
  if (Result.DelphiVersion = '') and Assigned(FServices.DelphiVersionFor) then
  begin
    Result.DelphiVersion := FServices.DelphiVersionFor(mFile);
  end;
  Result.ReadText := FServices.ReadText;
  Result.Fixes := FServices.Fixes;
  Result.Rules := FServices.Rules;
  ANotes := nil;
  if Assigned(FServices.TrapsFor) then
  begin
    mCatalog := FServices.TrapsFor(mFile);
    Result.ProjectTraps := mCatalog.Traps;
    ANotes := mCatalog.Notes;
  end;
end;

function TLspCompilerExplain.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mNotes: TArray<string>;
  mRequest: TCompilerExplainRequest;
begin
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TCompilerExplainText.NoMessage].Text);
  end;
  mRequest := RequestOf(TJSONObject(AArguments.Items[0]), mNotes);
  Result := TCompilerExplainJson.Answer(TCompilerExplainer.Explain(mRequest), mNotes, True);
end;

initialization
  TAtlasTextTables.Add('Lsp.CompilerExplain', cTexts);

end.
