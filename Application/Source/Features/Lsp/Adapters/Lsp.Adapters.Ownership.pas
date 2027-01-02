/// <summary>Befehl atlas.server.ownership (#1877): „Wer gibt das frei?“ für jede Erzeugung T.Create(…) einer Unit, für
/// die Marke am Zeilenende im Plugin.</summary>
/// <remarks>
/// Befehl atlas.server.ownership [uri] (#1877): „Wer gibt das frei?“ für jede Erzeugung T.Create(…) der Unit, für
/// die Marke am Zeilenende im Plugin. Die Antwort rechnet der Host über ILspOwnershipReport (Prüfregeln, Anbieter
/// Rules.Providers.OwnershipReport); ohne Anbieter ist sites leer.</remarks>
unit Lsp.Adapters.Ownership;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspOwnership = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.ownership';
  private
    FReport: ILspOwnershipReport;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Answer(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Befehl über AReport.</summary>
    constructor Create(const AReport: ILspOwnershipReport);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>atlas.server.ownership [uri]; EJsonRpcError ohne URI.</summary>
    class function Execute(const AArguments: TJSONArray; const AReport: ILspOwnershipReport): TJSONValue; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspOwnershipText = (NeedsUri);

const
  cTexts: array[TLspOwnershipText] of TAtlasText = (
    (De: '%s braucht die URI der Unit'; En: '%s needs the URI of the unit'));

{$SCOPEDENUMS OFF}

{ TLspOwnership }

constructor TLspOwnership.Create(const AReport: ILspOwnershipReport);
begin
  inherited Create;
  FReport := AReport;
end;

function TLspOwnership.Answer(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Execute(AArguments, FReport);
end;

procedure TLspOwnership.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Answer);
end;

class function TLspOwnership.Execute(const AArguments: TJSONArray; const AReport: ILspOwnershipReport): TJSONValue;
var
  mUri: string;
  mAnswer: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count = 0) or not (AArguments.Items[0] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TLspOwnershipText.NeedsUri].Fmt([TLspOwnership.cCommand]));
  end;
  mUri := AArguments.Items[0].Value;
  if AReport <> nil then
  begin
    Exit(AReport.Report(mUri));
  end;
  mAnswer := TJSONObject.Create;
  mAnswer.AddPair('uri', mUri);
  mAnswer.AddPair('sites', TJSONArray.Create);
  Result := mAnswer;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.Ownership', cTexts);

end.
