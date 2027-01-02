/// <summary>Befehl atlas.server.ruleExample für „Regel daraus …“ im IDE-Plugin (#2609): was an einer Stelle im Code für
/// eine Regel taugt (Symbol oder uses-Eintrag) samt Namen.</summary>
/// <remarks>
/// Befehl atlas.server.ruleExample für „Regel daraus …“ im IDE-Plugin (#2609): Was an einer Stelle im Code taugt für
/// eine Regel?
/// Argumente: [{"file": Pfad oder URI, "line": ab 0, "character": ab 0}]
/// Antwort: {"kind": "none" | "symbol" | "uses", "name": voll qualifizierter Name bzw. Name der Unit, "written": Name
///   wie im Code, "symbolKind": "routine" | "type" | "constant" | "field" | "property" | "enumValue" | "",
///   "firstArgument": "nil", "5" ... ('' ohne), "overloads": Zahl der Deklarationen gleichen Namens in der Datei der
///   Deklaration, "unit": Unit der Deklaration}
///   symbol: ein Eintrag für forbidden-symbol (symbols); uses: die Stelle steht in der uses-Klausel, der Vorschlag ist
///   eine Schicht für forbidden-uses; none: kein Symbol an der Stelle, unbekannte Datei oder nicht auflösbar.
/// Die Auflösung liefern die Prüfregeln über ILspRuleExample (der Host verbindet sie): Der Name ist so geschrieben,
/// wie forbidden-symbol ihn vergleicht.</remarks>
unit Lsp.Adapters.RuleExample;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspRuleExample = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.ruleExample';
  private
    FExample: ILspRuleExample;
  public
    /// <summary>AExample liefert den Vorschlag (nil = nicht verfügbar).</summary>
    constructor Create(const AExample: ILspRuleExample);
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.ruleExample; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRuleExampleText = (Arguments, NotAvailable);

const
  cTexts: array[TRuleExampleText] of TAtlasText = (
    (De: 'Argumente: [{"file": "...", "line": 0, "character": 0}]';
     En: 'Arguments: [{"file": "...", "line": 0, "character": 0}]'),
    (De: 'Vorschlag einer Regel nicht verfügbar'; En: 'Rule suggestion not available'));

{$SCOPEDENUMS OFF}

{ TLspRuleExample }

constructor TLspRuleExample.Create(const AExample: ILspRuleExample);
begin
  inherited Create;
  FExample := AExample;
end;

procedure TLspRuleExample.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cCommand, Execute);
end;

function TLspRuleExample.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mArguments: TJSONObject;
  mFile: string;
  mSuggestion: TLspRuleExampleSuggestion;
  mAnswer: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRuleExampleText.Arguments].Text);
  end;
  mArguments := TJSONObject(AArguments.Items[0]);
  mFile := TDocumentUris.PathOrSelf(TJsonRead.TrimmedText(mArguments, 'file'));
  if (mFile = '') or (TJsonRead.IntOr(mArguments, 'line', -1) < 0) or
    (TJsonRead.IntOr(mArguments, 'character', -1) < 0) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRuleExampleText.Arguments].Text);
  end;
  if FExample = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInternalError, cTexts[TRuleExampleText.NotAvailable].Text);
  end;
  FExample.Suggest(mFile, TJsonRead.IntOr(mArguments, 'line', 0), TJsonRead.IntOr(mArguments, 'character', 0),
    mSuggestion);
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('kind', mSuggestion.Kind);
  mAnswer.AddPair('name', mSuggestion.Name);
  mAnswer.AddPair('written', mSuggestion.Written);
  mAnswer.AddPair('symbolKind', mSuggestion.SymbolKind);
  mAnswer.AddPair('firstArgument', mSuggestion.FirstArgument);
  mAnswer.AddPair('overloads', TJSONNumber.Create(mSuggestion.Overloads));
  mAnswer.AddPair('unit', mSuggestion.DeclaringUnit);
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.RuleExample', cTexts);

end.
