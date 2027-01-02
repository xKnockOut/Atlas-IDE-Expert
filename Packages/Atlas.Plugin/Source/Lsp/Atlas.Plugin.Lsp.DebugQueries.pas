/// <summary>Fragen des Debuggers an den Server, Plugin-Seite: Namen und Parameter der Anfragen und Lesen der
/// Antworten.</summary>
/// <remarks>
/// Nur JSON, ohne Sitzung: Wer fragt, schickt Name und Parameter über die Serveranfragen von Base. Base wartet beim
/// Anhalten des Servers auf sie; ein eigener Thread mit der Sitzung liefe danach auf einem freigegebenen Objekt
/// (#4713). Den Text der Datei gleicht der Aufrufer vorher im Hauptthread ab (TLspSession.Sync). Zeilen und
/// Zeichen zählen ab 0. Die Zugriffsketten haben ihre eigene Unit (Atlas.Plugin.Lsp.AccessChains).</remarks>
unit Atlas.Plugin.Lsp.DebugQueries;

interface

uses
  System.JSON;

type
  /// <summary>Anfragen für Werte und Ausdrücke am Halt.</summary>
  TAtlasDebugQueries = class
  public const
    /// <summary>Bezeichner für Werte im Editor (#508).</summary>
    cInlineValues = 'textDocument/inlineValue';
    /// <summary>Tatsachen zu einem nicht lesbaren Wert (#840).</summary>
    cUnavailable = 'atlas/debugUnavailable';
    /// <summary>Vorschläge bzw. Felder zu einem Ausdruck (#538).</summary>
    cExpressionCompletion = 'atlas/expressionCompletion';
    /// <summary>with-Variable vor einem Ausdruck (#3491).</summary>
    cQualifyWith = 'atlas/qualifyWithExpression';
  public
    /// <summary>Parameter von cInlineValues: Zeilen AFromLine bis AToLine, Halt in AStoppedLine. Gehört dem
    /// Aufrufer.</summary>
    class function InlineValuesParams(const AFileName: string; AFromLine, AToLine,
      AStoppedLine: Integer): TJSONObject; static;
    /// <summary>Parameter von cUnavailable: Bezeichner AName am Halt in ALine. Gehört dem Aufrufer.</summary>
    class function UnavailableParams(const AFileName: string; ALine: Integer; const AName: string): TJSONObject; static;
    /// <summary>Parameter von cExpressionCompletion: AExpression im Gültigkeitsbereich von ALine, Schreibmarke
    /// ACharacter im Ausdruck. Gehört dem Aufrufer.</summary>
    class function ExpressionCompletionParams(const AFileName: string; ALine: Integer; const AExpression: string;
      ACharacter: Integer): TJSONObject; static;
    /// <summary>Parameter von cQualifyWith: AExpression, deren erstes Zeichen an ALine, ACharacter steht. Gehört dem
    /// Aufrufer.</summary>
    class function QualifyWithParams(const AFileName: string; ALine, ACharacter: Integer;
      const AExpression: string): TJSONObject; static;
    /// <summary>Ausdruck mit with-Variable aus der Antwort AAnswer; AExpression, wenn der Server nichts ergänzt oder
    /// nicht geantwortet hat (nil).</summary>
    class function QualifiedExpression(const AAnswer: TJSONValue; const AExpression: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Uris;

/// <summary>Stelle im Dokument als JSON.</summary>
function Position(ALine, ACharacter: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('line', TJSONNumber.Create(ALine));
  Result.AddPair('character', TJSONNumber.Create(ACharacter));
end;

/// <summary>Bereich vom Anfang der Zeile AFirst bis zum Anfang der Zeile ALast als JSON.</summary>
function LineRange(AFirst, ALast: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('start', Position(AFirst, 0));
  Result.AddPair('end', Position(ALast, 0));
end;

/// <summary>Neue Parameter mit dem Dokument AFileName.</summary>
function DocumentParams(const AFileName: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('textDocument', TJSONObject.Create(TJSONPair.Create('uri', TTextUris.FromPath(AFileName))));
end;

{ TAtlasDebugQueries }

class function TAtlasDebugQueries.InlineValuesParams(const AFileName: string; AFromLine, AToLine,
  AStoppedLine: Integer): TJSONObject;
var
  mContext: TJSONObject;
begin
  mContext := TJSONObject.Create;
  mContext.AddPair('frameId', TJSONNumber.Create(0));
  mContext.AddPair('stoppedLocation', LineRange(AStoppedLine, AStoppedLine));
  Result := DocumentParams(AFileName);
  Result.AddPair('range', LineRange(AFromLine, AToLine + 1));
  Result.AddPair('context', mContext);
end;

class function TAtlasDebugQueries.UnavailableParams(const AFileName: string; ALine: Integer;
  const AName: string): TJSONObject;
begin
  Result := DocumentParams(AFileName);
  Result.AddPair('position', Position(ALine, 0));
  Result.AddPair('name', AName);
end;

class function TAtlasDebugQueries.ExpressionCompletionParams(const AFileName: string; ALine: Integer;
  const AExpression: string; ACharacter: Integer): TJSONObject;
begin
  Result := DocumentParams(AFileName);
  Result.AddPair('position', Position(ALine, 0));
  Result.AddPair('expression', AExpression);
  Result.AddPair('character', TJSONNumber.Create(ACharacter));
end;

class function TAtlasDebugQueries.QualifyWithParams(const AFileName: string; ALine, ACharacter: Integer;
  const AExpression: string): TJSONObject;
begin
  Result := DocumentParams(AFileName);
  Result.AddPair('position', Position(ALine, ACharacter));
  Result.AddPair('expression', AExpression);
end;

class function TAtlasDebugQueries.QualifiedExpression(const AAnswer: TJSONValue; const AExpression: string): string;
begin
  if not ((AAnswer is TJSONObject) and TJSONObject(AAnswer).TryGetValue<string>('expression', Result) and
    (Trim(Result) <> '')) then
  begin
    Result := AExpression;
  end;
end;

end.
