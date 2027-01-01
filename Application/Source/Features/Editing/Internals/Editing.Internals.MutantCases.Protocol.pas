/// <summary>Testwerte zu einer überlebenden Mutante (#2406) für das Plugin.</summary>
/// <remarks>
/// Logik in Editing.Internals.MutantCases, Bericht wie bei den Grenzfällen (Editing.Internals.BoundaryCases.Report);
/// den Text (offenes Dokument vor der Platte) liefert die Shell.
///
/// Befehl atlas.server.mutantCases [uri, mutante]; mutante ist ein Objekt mit
///   operator     Kennung des Operators wie im Mutationslauf ("boundary", "equality", …)
///   original     ersetzter Text ("&lt;")
///   replacement  neuer Text ("&lt;=")
///   line         Zeile (0-basiert), in der die Stelle beginnt
///   defines      Symbole der aktiven Zweige wie beim Mutationslauf (atlas.server.mutants); fehlt = Vordefinitionen
/// Antwort: null, wenn der Generator an dieser Zeile keine solche Mutante erzeugt (die Unit hat sich seit dem Lauf
/// geändert) oder die Stelle in keiner Routine mit Rumpf liegt; sonst das JSON der Grenzfälle
///   { uri, routine, resultType, line, truncated, parameters: [..], cases: [{parameter, value, reason, line,
///     testCase, values: [..]}] }
/// mit den Fällen, die die Mutante entlarven (values nennt alle Parameter; atlas.server.boundaryTests schreibt sie
/// als [TestCase]), und dazu
///   mutant  die Stelle vor und nach der Änderung in einer Zeile
///   kind    "values" (Werte bestimmt) oder "scaffold" (kein Wert bestimmbar: neutraler Fall bzw. keiner)
///   hint    Erklärung bei "scaffold", sonst ''</remarks>
unit Editing.Internals.MutantCases.Protocol;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  TMutantCasesProtocol = class
  public const
    cCommand = 'atlas.server.mutantCases';
    cKindValues = 'values';
    cKindScaffold = 'scaffold';
  public
    /// <summary>Befehl mit dem Text des Dokuments AArguments[0].</summary>
    class function Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText;
      const ASourceOf: TPascalSourceFunc): TJSONValue; static;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Editing.Internals.BoundaryCases.Report,
  Editing.Internals.MutantCases;

{$SCOPEDENUMS ON}

type
  TMutantCasesProtocolText = (NeedsUriAndMutant, NotReadable);

const
  cTexts: array[TMutantCasesProtocolText] of TAtlasText = (
    (De: '%s braucht URI und Mutante'; En: '%s needs a URI and a mutant'),
    (De: '%s ist nicht lesbar'; En: '%s cannot be read'));

{$SCOPEDENUMS OFF}

{ TMutantCasesProtocol }

/// <summary>Anfrage aus dem Objekt AObject.</summary>
function QueryOf(AObject: TJSONObject): TMutantQuery;
begin
  Result.OperatorId := TJsonRead.Text(AObject, 'operator');
  Result.Original := TJsonRead.Text(AObject, 'original');
  Result.Replacement := TJsonRead.Text(AObject, 'replacement');
  Result.Line := TJsonRead.IntOr(AObject, 'line', -1);
end;

/// <summary>Bericht der Mutante AQuery im Text AText, gelesen mit AOptions, als JSON; nil ohne passende Mutante.
/// Der Aufrufer übernimmt das Objekt.</summary>
function ReportOf(const AText, AUri: string; const AQuery: TMutantQuery;
  const AOptions: TPreprocessorOptions): TJSONObject;
var
  mTree: TSyntaxTree;
  mProcessed: TPreprocessorResult;
  mFound: TMutantCasesResult;
begin
  Result := nil;
  mTree := TSyntaxTreeCache.ParseActive(AText, AOptions, nil, mProcessed);
  try
    mFound := TMutantCases.Find(mTree, AText, AQuery);
    if mFound.Kind = TMutantCasesKind.NotFound then
    begin
      Exit;
    end;
    Result := TBoundaryCaseReports.ToJson(AUri, mFound.RoutineLine, mFound.Found);
    Result.AddPair('mutant', mFound.Description);
    if mFound.Kind = TMutantCasesKind.Exact then
    begin
      Result.AddPair('kind', TMutantCasesProtocol.cKindValues);
    end
    else
    begin
      Result.AddPair('kind', TMutantCasesProtocol.cKindScaffold);
    end;
    Result.AddPair('hint', mFound.Hint);
  finally
    mTree.Free;
  end;
end;

class function TMutantCasesProtocol.Execute(const AArguments: TJSONArray;
  const AReadText: TDocumentReadText; const ASourceOf: TPascalSourceFunc): TJSONValue;
var
  mUri, mText: string;
  mObject: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 2) or not (AArguments.Items[0] is TJSONString) or
    not (AArguments.Items[1] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TMutantCasesProtocolText.NeedsUriAndMutant].Fmt([cCommand]));
  end;
  mUri := AArguments.Items[0].Value;
  mObject := TJSONObject(AArguments.Items[1]);
  if not AReadText(mUri, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TMutantCasesProtocolText.NotReadable].Fmt([mUri]));
  end;
  Result := ReportOf(mText, mUri, QueryOf(mObject), TPascalPreprocessor.EditorOptions(
    TJsonRead.Strings(mObject, 'defines'), TPascalPreprocessor.SourceFor(ASourceOf,
      TDocumentUris.ToPath(mUri)).Declared));
  if Result = nil then
  begin
    Result := TJSONNull.Create;
  end;
end;

initialization
  TAtlasTextTables.Add('Editing.Internals.MutantCases.Protocol', cTexts);

end.
