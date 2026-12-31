unit Atlas.Tests.LspFeatureBench;

// Prüfbank für Dienste des Sprachservers über Dokumentspeicher und Index: eine offene Unit mit Interface, Klasse und
// Aufruf, dazu ein Dispatcher für die Anfragen.

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Semantics.References;

type
  TLspFeatureBench = class
  public const
    /// <summary>Pfad der offenen Unit.</summary>
    cFileName = 'C:\P\Haupt.pas';
  private
    FStore: IDocumentStore;
    FIndex: ISymbolIndex;
    FDispatcher: TJsonRpcDispatcher;
    FReadText: TReferenceReadText;
    FFiles: TReferenceFilesProvider;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Antwort auf AMethod mit AParams; der Aufrufer gibt sie frei.</summary>
    function Ask(const AMethod, AParams: string): TJSONObject;
    /// <summary>Parameter textDocument und position in der Datei AFileName, dazu AMore.</summary>
    class function PlaceOf(const AFileName: string; ALine, ACharacter: Integer; const AMore: string = ''): string;
      static;
    /// <summary>Speicher mit der offenen Unit.</summary>
    property Store: IDocumentStore read FStore;
    /// <summary>Index mit der offenen Unit.</summary>
    property Index: ISymbolIndex read FIndex;
    /// <summary>Hier meldet der Dienst seine Anfragen an.</summary>
    property Dispatcher: TJsonRpcDispatcher read FDispatcher;
    /// <summary>Liest nur die offene Unit.</summary>
    property ReadText: TReferenceReadText read FReadText;
    /// <summary>Projektdateien: nur die offene Unit.</summary>
    property Files: TReferenceFilesProvider read FFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor;

const
  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  ILader = interface'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    '  TBasis = class'#10 +
    '  end;'#10 +
    '  TKind = class(TBasis, ILader)'#10 +
    '    procedure Lade;'#10 +
    '  end;'#10 +
    'procedure Start(const ALader: ILader);'#10 +
    'implementation'#10 +
    'procedure TKind.Lade;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Start(const ALader: ILader);'#10 +
    'begin'#10 +
    '  ALader.Lade;'#10 +
    'end;'#10 +
    'end.';

constructor TLspFeatureBench.Create;
begin
  inherited Create;
  FStore := TDocumentStore.Create;
  FStore.Open(TDocumentUris.FromPath(cFileName), 'delphi', 1, cUnitHaupt);
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cFileName, nil));
  FReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnitHaupt;
      Result := SameText(AFileName, cFileName);
    end;
  FFiles :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create(cFileName);
    end;
  FDispatcher := TJsonRpcDispatcher.Create;
end;

destructor TLspFeatureBench.Destroy;
begin
  FDispatcher.Free;
  inherited Destroy;
end;

function TLspFeatureBench.Ask(const AMethod, AParams: string): TJSONObject;
var
  mMessage: TJSONObject;
begin
  mMessage := TJSONObject.ParseJSONValue(Format('{"jsonrpc":"2.0","id":1,"method":"%s","params":%s}',
    [AMethod, AParams])) as TJSONObject;
  try
    Result := FDispatcher.DispatchMessage(mMessage);
  finally
    mMessage.Free;
  end;
end;

class function TLspFeatureBench.PlaceOf(const AFileName: string; ALine, ACharacter: Integer;
  const AMore: string = ''): string;
begin
  Result := Format('{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d}%s}',
    [TDocumentUris.FromPath(AFileName), ALine, ACharacter, AMore]);
end;

end.
