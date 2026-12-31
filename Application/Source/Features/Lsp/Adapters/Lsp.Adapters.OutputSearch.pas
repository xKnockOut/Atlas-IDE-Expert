/// <summary>Befehl atlas.server.findOutputSource (#2613): führt eingefügte Ausgabe (Logzeile, Meldung) auf die
/// Formatmuster im Quelltext zurück, die sie erzeugt haben.</summary>
/// <remarks>
/// Befehl atlas.server.findOutputSource (#2613): eingefügte Ausgabe (Logzeile, Meldung) aus dem Dialog der
/// Atlas-Suche auf die Muster zurückführen, die sie erzeugt haben können. Sammeln, Merken und Abgleich macht
/// TOutputSourceService (Semantics.OutputSource); der Dienst entsteht erst beim ersten Aufruf, weil er alle
/// Projekt-Units liest.
/// Argument: {"text": "Zeile 1\nZeile 2", "limit": 5}; je nicht leerer Zeile (höchstens cMaxLines) die besten
/// limit Muster.
/// Antwort: {"units", "patterns", "lines": [{"text", "matches": [{"pattern", "file", "line", "character",
/// "values", "partner", "call", "routine", "exact"}]}]} mit absoluten Dateinamen, Zeilen und Zeichen ab 0. Solange
/// der Index des Projekts entsteht, dazu "indexing": true: Units können noch fehlen.
/// Ausgabestellen für das Ereignisprotokoll (#4002): Mit "outputRoutines": ["TLogger.Warn", "Log"] (auch leer)
/// zählen nur Muster, die OutputDebugString oder einer dieser Routinen übergeben werden
/// (TOutputSources.FindSites); "call" ist der Aufruf, "routine" die Routine um die Stelle, "exact" ein gleicher
/// Text ohne Lücke. Gleiche stehen vorn.</remarks>
unit Lsp.Adapters.OutputSearch;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.OutputSource,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Search;

type
  /// <summary>Argument von atlas.server.findOutputSource.</summary>
  TLspOutputRequest = record
    /// <summary>Nicht leere Zeilen, getrimmt, höchstens TLspOutputSearch.cMaxLines.</summary>
    Lines: TArray<string>;
    Limit: Integer;
    /// <summary>outputRoutines war angegeben: nur Ausgabestellen (#4002).</summary>
    Sites: Boolean;
    /// <summary>Eigene Ausgabe-Routinen aus outputRoutines, getrimmt, ohne leere.</summary>
    OutputRoutines: TArray<string>;
    /// <summary>Anfrage aus dem ersten Argument (Objekt mit text, line, limit, outputRoutines); limit fehlt oder
    /// kleiner 1 ergibt cDefaultLimit, höchstens cMaxLimit.</summary>
    class function From(const AArguments: TJSONArray): TLspOutputRequest; static;
  end;

  /// <summary>Befehl atlas.server.findOutputSource.</summary>
  TLspOutputSearch = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.findOutputSource';
    cDefaultLimit = 5;
    cMaxLimit = 50;
    cMaxLines = 50;
  private
    FIndex: ISymbolIndex;
    FReadText: TDocumentReadText;
    /// <summary>Entsteht der Index noch? nil = nie.</summary>
    FIndexing: TLspOutputIndexing;
    FLock: TObject;
    FService: TOutputSourceService;
    /// <summary>Dienst, beim ersten Aufruf angelegt.</summary>
    function Service: TOutputSourceService;
  public
    /// <summary>Befehl über AIndex und AReadText (Dateien lesen); AIndexing sagt, ob der Index noch entsteht (nil =
    /// nie). Der Suchdienst entsteht beim ersten Bedarf unter der eigenen Sperre.</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
      const AIndexing: TLspOutputIndexing);
    destructor Destroy; override;
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Führt den Befehl aus; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort für ALines mit den Treffern AMatches (parallel), höchstens ALimit je Zeile.</summary>
    class function AnswerJson(const ALines: TArray<string>; const AMatches: TArray<TArray<TOutputMatch>>;
      ALimit, AUnits, APatterns: Integer): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Text.Locked;

{ TLspOutputRequest }

class function TLspOutputRequest.From(const AArguments: TJSONArray): TLspOutputRequest;
var
  mObject: TJSONObject;
  mText, mLine: string;
begin
  Result := Default(TLspOutputRequest);
  Result.Limit := TLspOutputSearch.cDefaultLimit;
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONObject) then
  begin
    Exit;
  end;
  mObject := TJSONObject(AArguments.Items[0]);
  if not mObject.TryGetValue<Integer>('limit', Result.Limit) or (Result.Limit < 1) then
  begin
    Result.Limit := TLspOutputSearch.cDefaultLimit;
  end;
  if Result.Limit > TLspOutputSearch.cMaxLimit then
  begin
    Result.Limit := TLspOutputSearch.cMaxLimit;
  end;
  Result.Sites := mObject.FindValue('outputRoutines') <> nil;
  Result.OutputRoutines := TJsonRead.TrimmedStrings(mObject, 'outputRoutines');
  if not mObject.TryGetValue<string>('text', mText) then
  begin
    Exit;
  end;
  for mLine in mText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]) do
  begin
    if (mLine.Trim <> '') and (Length(Result.Lines) < TLspOutputSearch.cMaxLines) then
    begin
      Result.Lines := Result.Lines + [mLine.Trim];
    end;
  end;
end;

{ TLspOutputSearch }

constructor TLspOutputSearch.Create(const AIndex: ISymbolIndex; const AReadText: TDocumentReadText;
  const AIndexing: TLspOutputIndexing);
begin
  inherited Create;
  FIndex := AIndex;
  FReadText := AReadText;
  FIndexing := AIndexing;
  FLock := TAtlasSharedLock.New;
end;

destructor TLspOutputSearch.Destroy;
begin
  FreeAndNil(FService);
  FreeAndNil(FLock);
  inherited;
end;

procedure TLspOutputSearch.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspOutputSearch.Service: TOutputSourceService;
begin
  System.TMonitor.Enter(FLock);
  try
    if FService = nil then
    begin
      FService := TOutputSourceService.Create(FIndex, FReadText);
    end;
    Result := FService;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TLspOutputSearch.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspOutputRequest;
  mMatches: TArray<TArray<TOutputMatch>>;
  mUnits, mPatterns: Integer;
  mIndexing: Boolean;
  mAnswer: TJSONObject;
begin
  mRequest := TLspOutputRequest.From(AArguments);
  // Vor der Suche gefragt: Wird der Index währenddessen fertig, fehlen ihr trotzdem Units.
  mIndexing := Assigned(FIndexing) and FIndexing();
  mUnits := 0;
  mPatterns := 0;
  mMatches := nil;
  if (Length(mRequest.Lines) > 0) and mRequest.Sites then
  begin
    mMatches := Service.FindSites(mRequest.Lines, mRequest.OutputRoutines, '', mUnits, mPatterns);
  end
  else if Length(mRequest.Lines) > 0 then
  begin
    mMatches := Service.Find(mRequest.Lines, '', mUnits, mPatterns);
  end;
  mAnswer := AnswerJson(mRequest.Lines, mMatches, mRequest.Limit, mUnits, mPatterns);
  if mIndexing then
  begin
    mAnswer.AddPair('indexing', TJSONBool.Create(True));
  end;
  Result := mAnswer;
end;

class function TLspOutputSearch.AnswerJson(const ALines: TArray<string>;
  const AMatches: TArray<TArray<TOutputMatch>>; ALimit, AUnits, APatterns: Integer): TJSONObject;
var
  mLines, mItems: TJSONArray;
  mLine, mItem: TJSONObject;
  mIndex, mMatch: Integer;
  mFound: TOutputMatch;
begin
  Result := TJSONObject.Create;
  Result.AddPair('units', TJSONNumber.Create(AUnits));
  Result.AddPair('patterns', TJSONNumber.Create(APatterns));
  mLines := TJSONArray.Create;
  Result.AddPair('lines', mLines);
  for mIndex := 0 to High(ALines) do
  begin
    mLine := TJSONObject.Create;
    mLines.AddElement(mLine);
    mLine.AddPair('text', ALines[mIndex]);
    mItems := TJSONArray.Create;
    mLine.AddPair('matches', mItems);
    if mIndex > High(AMatches) then
    begin
      Continue;
    end;
    for mMatch := 0 to High(AMatches[mIndex]) do
    begin
      if mMatch >= ALimit then
      begin
        Break;
      end;
      mFound := AMatches[mIndex][mMatch];
      mItem := TJSONObject.Create;
      mItems.AddElement(mItem);
      mItem.AddPair('pattern', mFound.Pattern.Text);
      mItem.AddPair('file', mFound.Pattern.FileName);
      mItem.AddPair('line', TJSONNumber.Create(mFound.Pattern.Position.Line));
      mItem.AddPair('character', TJSONNumber.Create(mFound.Pattern.Position.Character));
      mItem.AddPair('values', mFound.ValuesText);
      mItem.AddPair('partner', mFound.Pattern.Partner);
      mItem.AddPair('call', mFound.Pattern.Call);
      mItem.AddPair('routine', mFound.Pattern.Routine);
      mItem.AddPair('exact', TJSONBool.Create(mFound.Exact));
    end;
  end;
end;

end.
