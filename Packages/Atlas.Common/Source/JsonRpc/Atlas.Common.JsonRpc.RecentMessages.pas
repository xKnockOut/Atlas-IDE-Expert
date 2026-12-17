/// <summary>Hält die letzten Nachrichten des Clients gekürzt für Absturzfälle (#1355).</summary>
/// <remarks>
/// Die letzten Nachrichten des Clients für Absturzfälle (#1355). Der Dispatcher
/// trägt jede eingehende Nachricht ein; ein Fall zeigt die letzten ReportCount
/// davon, gekürzt: Zeichenketten über MaxString Zeichen (etwa der ganze Text in
/// didOpen und didChange) werden abgeschnitten; ab MaxMessage Zeichen steht für
/// die übrigen Werte ein Platzhalter „…“, sodass jede Nachricht gültiges JSON
/// bleibt. Zusätzlich bleiben Methode und volle Parameter der letzten
/// Capacity Anfragen (mit id) abrufbar, damit ein Abbruch durch den Watchdog
/// die Parameter seiner Anfrage findet. Kürzen und Eintragen kosten je
/// Nachricht einen Lauf über das JSON ohne Kopie der langen Texte.
/// Threadsicher: Eintragen im Thread der Nachrichtenschleife, Lesen aus
/// Worker-Threads und dem Watchdog.</remarks>
unit Atlas.Common.JsonRpc.RecentMessages;

interface

uses
  System.SysUtils,
  System.JSON;

type
  IJsonRpcRecentMessages = interface
    ['{4B1E6D38-7A92-4C05-B3F1-9E2D8C5A7016}']
    /// <summary>Trägt eine eingehende Nachricht ein; AMessage bleibt beim Aufrufer.</summary>
    procedure Add(const AMessage: TJSONObject);
    /// <summary>Die letzten ACount Nachrichten, gekürzt, älteste zuerst.</summary>
    function Last(ACount: Integer): TArray<string>;
    /// <summary>Methode und volle Parameter (JSON, '' ohne) der Anfrage mit der id AId (JSON-Text der id);
    /// False, wenn sie nicht mehr unter den letzten Anfragen ist.</summary>
    function FindRequest(const AId: string; out AMethod, AParams: string): Boolean;
  end;

  TJsonRpcRecentMessages = class(TInterfacedObject, IJsonRpcRecentMessages)
  public const
    /// <summary>So viele Nachrichten und Anfragen bleiben gespeichert.</summary>
    cCapacity = 64;
    /// <summary>So viele Nachrichten nennt ein Absturzfall.</summary>
    cReportCount = 20;
    /// <summary>Längere Zeichenketten werden gekürzt.</summary>
    cMaxString = 200;
    /// <summary>Ab so vielen Zeichen ersetzt ein Platzhalter die übrigen Werte.</summary>
    cMaxMessage = 2000;
    /// <summary>Volle Parameter einer Anfrage höchstens so lang (sonst gekürzt wie im Bericht).</summary>
    cMaxParams = 65536;
  private type
    TRequest = record
      Id: string;
      Method: string;
      Params: string;
    end;
  private
    FLock: TObject;
    FMessages: array[0..cCapacity - 1] of string;
    FMessageCount: Integer;
    FMessageNext: Integer;
    FRequests: array[0..cCapacity - 1] of TRequest;
    FRequestNext: Integer;
  public
    /// <summary>Leere Ringpuffer für Nachrichten und Anfragen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Add(const AMessage: TJSONObject);
    /// <inheritdoc/>
    function Last(ACount: Integer): TArray<string>;
    /// <inheritdoc/>
    function FindRequest(const AId: string; out AMethod, AParams: string): Boolean;
    /// <summary>AValue als kompaktes JSON, Zeichenketten über AMaxString Zeichen gekürzt
    /// („…“ und die volle Länge); ab AMaxLength Zeichen ersetzt „…“ die übrigen Werte jedes Objekts und
    /// Arrays. Bleibt gültiges JSON.</summary>
    class function Shortened(const AValue: TJSONValue; AMaxString, AMaxLength: Integer): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TRecentMessagesText = (Characters);

const
  cTexts: array[TRecentMessagesText] of TAtlasText = (
    (De: '… (%d Zeichen)'; En: '… (%d characters)'));

{$SCOPEDENUMS OFF}

const
  /// <summary>Platzhalter für die übrigen Werte eines Arrays bzw. Objekts über der Grenze.</summary>
  cRest = '"…"';
  cRestPair = '"…":null';

function ShortenedText(const AText: string; AMaxString: Integer): string;
begin
  if Length(AText) > AMaxString then
  begin
    Result := TJsonText.Quote(Copy(AText, 1, AMaxString) + cTexts[TRecentMessagesText.Characters].Fmt([
      Length(AText)]));
  end
  else
  begin
    Result := TJsonText.Quote(AText);
  end;
end;

procedure WriteShort(const AValue: TJSONValue; AMaxString: Integer; const AOut: TStringBuilder;
  AMaxLength: Integer); forward;

procedure WriteShortObject(AObject: TJSONObject; AMaxString: Integer; const AOut: TStringBuilder;
  AMaxLength: Integer);
var
  mIndex: Integer;
begin
  AOut.Append('{');
  for mIndex := 0 to AObject.Count - 1 do
  begin
    if mIndex > 0 then
    begin
      AOut.Append(',');
    end;
    // Über der Grenze: ein Platzhalter für den Rest, damit das Ergebnis gültiges JSON bleibt.
    if AOut.Length > AMaxLength then
    begin
      AOut.Append(cRestPair);
      Break;
    end;
    AOut.Append(ShortenedText(AObject.Pairs[mIndex].JsonString.Value, AMaxString));
    AOut.Append(':');
    WriteShort(AObject.Pairs[mIndex].JsonValue, AMaxString, AOut, AMaxLength);
  end;
  AOut.Append('}');
end;

procedure WriteShortArray(AArray: TJSONArray; AMaxString: Integer; const AOut: TStringBuilder;
  AMaxLength: Integer);
var
  mIndex: Integer;
begin
  AOut.Append('[');
  for mIndex := 0 to AArray.Count - 1 do
  begin
    if mIndex > 0 then
    begin
      AOut.Append(',');
    end;
    if AOut.Length > AMaxLength then
    begin
      AOut.Append(cRest);
      Break;
    end;
    WriteShort(AArray.Items[mIndex], AMaxString, AOut, AMaxLength);
  end;
  AOut.Append(']');
end;

procedure WriteShort(const AValue: TJSONValue; AMaxString: Integer; const AOut: TStringBuilder;
  AMaxLength: Integer);
begin
  if AValue = nil then
  begin
    AOut.Append('null');
  end
  // TJSONNumber erbt von TJSONString: Zahlen zuerst, sonst würden sie zu Zeichenketten.
  else if AValue is TJSONNumber then
  begin
    AOut.Append(AValue.ToJSON);
  end
  else if AValue is TJSONString then
  begin
    AOut.Append(ShortenedText(TJSONString(AValue).Value, AMaxString));
  end
  else if AValue is TJSONObject then
  begin
    WriteShortObject(TJSONObject(AValue), AMaxString, AOut, AMaxLength);
  end
  else if AValue is TJSONArray then
  begin
    WriteShortArray(TJSONArray(AValue), AMaxString, AOut, AMaxLength);
  end
  else
  begin
    AOut.Append(AValue.ToJSON);
  end;
end;

{ TJsonRpcRecentMessages }

constructor TJsonRpcRecentMessages.Create;
begin
  inherited Create;
  FLock := TObject.Create;
end;

destructor TJsonRpcRecentMessages.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TJsonRpcRecentMessages.Add(const AMessage: TJSONObject);
var
  mText, mId, mMethod, mParams: string;
  mIdValue, mMethodValue, mParamsValue: TJSONValue;
  mIsRequest: Boolean;
begin
  if AMessage = nil then
  begin
    Exit;
  end;
  mText := Shortened(AMessage, cMaxString, cMaxMessage);
  mIdValue := AMessage.GetValue('id');
  mMethodValue := AMessage.GetValue('method');
  mIsRequest := (mIdValue <> nil) and (mMethodValue is TJSONString);
  mId := '';
  mMethod := '';
  mParams := '';
  if mIsRequest then
  begin
    mId := mIdValue.ToJSON;
    mMethod := mMethodValue.Value;
    mParamsValue := AMessage.GetValue('params');
    if mParamsValue <> nil then
    begin
      mParams := mParamsValue.ToJSON;
      if Length(mParams) > cMaxParams then
      begin
        mParams := Shortened(mParamsValue, cMaxString, cMaxParams);
      end;
    end;
  end;
  System.TMonitor.Enter(FLock);
  try
    FMessages[FMessageNext] := mText;
    FMessageNext := (FMessageNext + 1) mod cCapacity;
    if FMessageCount < cCapacity then
    begin
      Inc(FMessageCount);
    end;
    if mIsRequest then
    begin
      FRequests[FRequestNext].Id := mId;
      FRequests[FRequestNext].Method := mMethod;
      FRequests[FRequestNext].Params := mParams;
      FRequestNext := (FRequestNext + 1) mod cCapacity;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TJsonRpcRecentMessages.Last(ACount: Integer): TArray<string>;
var
  mCount, mIndex, mStart: Integer;
begin
  Result := nil;
  System.TMonitor.Enter(FLock);
  try
    mCount := ACount;
    if mCount > FMessageCount then
    begin
      mCount := FMessageCount;
    end;
    if mCount <= 0 then
    begin
      Exit;
    end;
    SetLength(Result, mCount);
    mStart := (FMessageNext - mCount + cCapacity) mod cCapacity;
    for mIndex := 0 to mCount - 1 do
    begin
      Result[mIndex] := FMessages[(mStart + mIndex) mod cCapacity];
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TJsonRpcRecentMessages.FindRequest(const AId: string; out AMethod, AParams: string): Boolean;
var
  mStep, mIndex: Integer;
begin
  AMethod := '';
  AParams := '';
  Result := False;
  if AId = '' then
  begin
    Exit;
  end;
  System.TMonitor.Enter(FLock);
  try
    // Die jüngste Anfrage mit dieser id zuerst: Clients vergeben ids nach einem Neustart neu.
    for mStep := 1 to cCapacity do
    begin
      mIndex := (FRequestNext - mStep + cCapacity) mod cCapacity;
      if FRequests[mIndex].Id = AId then
      begin
        AMethod := FRequests[mIndex].Method;
        AParams := FRequests[mIndex].Params;
        Exit(True);
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

class function TJsonRpcRecentMessages.Shortened(const AValue: TJSONValue; AMaxString, AMaxLength: Integer): string;
var
  mOut: TStringBuilder;
begin
  mOut := TStringBuilder.Create;
  try
    WriteShort(AValue, AMaxString, mOut, AMaxLength);
    Result := mOut.ToString;
  finally
    mOut.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.JsonRpc.RecentMessages', cTexts);

end.
