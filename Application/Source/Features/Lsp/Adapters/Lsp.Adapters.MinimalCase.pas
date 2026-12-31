/// <summary>Minimalfall zu einem Befund (atlas.server.minimalCase, #2604): kürzt und neutralisiert die Unit, solange
/// die Regel noch anschlägt, für „Fehlalarm melden …“.</summary>
/// <remarks>
/// Minimalfall zu einem Befund für das IDE-Plugin (#2604), Fenster „Atlas-Prüfung“ und Hover „Fehlalarm melden …“, und
/// zu einer Compilermeldung ohne Befund (#3933), Dialog „Atlas-Regellücken“.
///
/// Befehl atlas.server.minimalCase über workspace/executeCommand:
///   Argumente [{"file": Pfad oder URI, "rule": Regelkennung, "line": Zeile ab 0, "character": Spalte ab 0
///   (optional), "neutralize": true (Vorgabe) ersetzt Namen des Projekts, Zeichenketten und Kommentare}].
///   Antwort {"text": der Fall, "firesStill": die Regel schlägt im Fall an, "reduced": der Fall ist kleiner als die
///   Unit, "applied": [Stufen], "kept": [unterbliebene Stufen] (stubs, reduce, comments, strings, names), "checks":
///   Zahl der Prüfungen, "originalLines", "lines", "findingLine": Zeile des Befunds im Fall, "findingMessage",
///   "routine": Routine des Befunds}. Ein Fall, in dem die Regel nicht mehr anschlägt, ist der unveränderte Text
///   (firesStill false); das Plugin zeigt das und bietet ihn nicht als Minimalfall an.
///   Mit "code": Nummer einer Compilermeldung (E2010) statt "rule" behält der Fall die Routine an "line" und was sie
///   braucht. firesStill sagt dann nur, dass sie noch dasteht; ob der Compiler sie dort meldet, zeigt erst ein Bau.
///   "snippet" (optional): Quellzeile an "line", wie sie bei der Meldung dastand. Steht sie jetzt woanders, gilt die
///   neue Zeile; steht sie nicht mehr oder nur noch an mehreren anderen Stellen da, gibt es keinen Fall.
/// Den Fall baut der Host über ILspMinimalCase (die Prüfregeln, mit dem Text des Editors); nichts verlässt den
/// Rechner, schreiben tut der Befehl nicht. Tests ohne Platte und Server.</remarks>
unit Lsp.Adapters.MinimalCase;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspMinimalCase = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.minimalCase';
  private
    FCase: ILspMinimalCase;
  public
    /// <summary>ACase baut den Fall; nil = der Befehl meldet, dass er nicht verfügbar ist.</summary>
    constructor Create(const ACase: ILspMinimalCase);
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.minimalCase; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMinimalCaseText = (Arguments, Unavailable);

const
  cTexts: array[TMinimalCaseText] of TAtlasText = (
    (De: 'Argumente: [{"file": Pfad, "rule": Regelkennung oder "code": Compilernummer, "line": Zeile ab 0, ' +
     '"neutralize": true}]';
     En: 'Arguments: [{"file": path, "rule": rule id or "code": compiler message number, "line": line from 0, ' +
     '"neutralize": true}]'),
    (De: 'Der Minimalfall ist in diesem Server nicht verfügbar'; En: 'The minimal case is not available here'));

{$SCOPEDENUMS OFF}

{ TLspMinimalCase }

constructor TLspMinimalCase.Create(const ACase: ILspMinimalCase);
begin
  inherited Create;
  FCase := ACase;
end;

procedure TLspMinimalCase.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cCommand, Execute);
end;

/// <summary>Anfrage aus den Argumenten; wirft bei fehlender Datei oder ohne Regel und Compilernummer.</summary>
function RequestOf(const AArguments: TJSONArray): TLspMinimalCaseRequest;
var
  mArguments: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TMinimalCaseText.Arguments].Text);
  end;
  mArguments := TJSONObject(AArguments.Items[0]);
  Result := Default(TLspMinimalCaseRequest);
  Result.FileName := TDocumentUris.PathOrSelf(Trim(mArguments.GetValue<string>('file', '')));
  Result.RuleId := Trim(mArguments.GetValue<string>('rule', ''));
  Result.Code := Trim(mArguments.GetValue<string>('code', ''));
  Result.Snippet := mArguments.GetValue<string>('snippet', '');
  Result.Line := mArguments.GetValue<Integer>('line', 0);
  Result.Character := mArguments.GetValue<Integer>('character', 0);
  Result.Neutralize := mArguments.GetValue<Boolean>('neutralize', True);
  if (Result.FileName = '') or ((Result.RuleId = '') and (Result.Code = '')) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TMinimalCaseText.Arguments].Text);
  end;
end;

/// <summary>Antwort des Befehls als JSON.</summary>
function AnswerJson(const AAnswer: TLspMinimalCaseAnswer): TJSONObject;
var
  mApplied, mKept: TJSONArray;
  mStep: string;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('text', AAnswer.Text);
    Result.AddPair('firesStill', TJSONBool.Create(AAnswer.FiresStill));
    Result.AddPair('reduced', TJSONBool.Create(AAnswer.Reduced));
    mApplied := TJSONArray.Create;
    Result.AddPair('applied', mApplied);
    for mStep in AAnswer.Applied do
    begin
      mApplied.Add(mStep);
    end;
    mKept := TJSONArray.Create;
    Result.AddPair('kept', mKept);
    for mStep in AAnswer.Kept do
    begin
      mKept.Add(mStep);
    end;
    Result.AddPair('checks', TJSONNumber.Create(AAnswer.Checks));
    Result.AddPair('originalLines', TJSONNumber.Create(AAnswer.OriginalLines));
    Result.AddPair('lines', TJSONNumber.Create(AAnswer.Lines));
    Result.AddPair('findingLine', TJSONNumber.Create(AAnswer.FindingLine));
    Result.AddPair('findingMessage', AAnswer.FindingMessage);
    Result.AddPair('routine', AAnswer.Routine);
  except
    Result.Free;
    raise;
  end;
end;

function TLspMinimalCase.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspMinimalCaseRequest;
  mAnswer: TLspMinimalCaseAnswer;
  mError: string;
begin
  mRequest := RequestOf(AArguments);
  if FCase = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TMinimalCaseText.Unavailable].Text);
  end;
  if not FCase.Build(mRequest, mAnswer, mError) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
  Result := AnswerJson(mAnswer);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.MinimalCase', cTexts);

end.
