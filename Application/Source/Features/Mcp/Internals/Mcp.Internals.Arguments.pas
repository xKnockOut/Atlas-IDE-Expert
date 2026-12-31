/// <summary>Eingabeschema und Argumente der MCP-Werkzeuge.</summary>
/// <remarks>
/// Hilfen der Werkzeug-Units: einfaches Eingabeschema mit Textparametern und Lesen von Textargumenten. Das Protokoll
/// (Mcp.Internals.Server) braucht sie nicht.</remarks>
unit Mcp.Internals.Arguments;

interface

uses
  System.JSON;

type
  /// <summary>Eingabeschema und Argumente der Werkzeuge.</summary>
  TMcpArgs = record
    /// <summary>Schema mit Pflichtparametern vom Typ string, z. B. StringSchema(['name'], ['Symbolname']).</summary>
    class function StringSchema(const ANames, ADescriptions: array of string; ARequired: Integer): string;
      overload; static;
    /// <summary>Wie oben mit ARequired = -1.</summary>
    class function StringSchema(const ANames, ADescriptions: array of string): string; overload; static;
    /// <summary>Pflichtargument als Text; EMcpToolError wenn es fehlt oder leer ist.</summary>
    class function RequiredString(const AArguments: TJSONObject; const AName: string): string; static;
    /// <summary>Optionales Argument als Text; '' wenn es fehlt.</summary>
    class function OptionalString(const AArguments: TJSONObject; const AName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Mcp.Contract.Errors;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMcpArgumentsText = (ParameterMissing);

const
  cTexts: array[TMcpArgumentsText] of TAtlasText = (
    (De: 'Parameter "%s" fehlt'; En: 'Parameter "%s" missing'));

{$SCOPEDENUMS OFF}

{ TMcpArgs }

class function TMcpArgs.StringSchema(const ANames, ADescriptions: array of string; ARequired: Integer): string;
var
  mIndex, mCount: Integer;
  mProperties, mRequired: string;
begin
  // ARequired = -1: alle Parameter sind Pflicht, sonst nur die ersten ARequired.
  mCount := ARequired;
  if mCount < 0 then
  begin
    mCount := Length(ANames);
  end;
  mProperties := '';
  mRequired := '';
  for mIndex := 0 to High(ANames) do
  begin
    if mProperties <> '' then
    begin
      mProperties := mProperties + ',';
    end;
    mProperties := mProperties + TJsonText.Quote(ANames[mIndex]) + ':{"type":"string","description":' +
      TJsonText.Quote(ADescriptions[mIndex]) + '}';
    if mIndex < mCount then
    begin
      if mRequired <> '' then
      begin
        mRequired := mRequired + ',';
      end;
      mRequired := mRequired + TJsonText.Quote(ANames[mIndex]);
    end;
  end;
  Result := '{"type":"object","properties":{' + mProperties + '},"required":[' + mRequired + ']}';
end;

class function TMcpArgs.StringSchema(const ANames, ADescriptions: array of string): string;
begin
  Result := StringSchema(ANames, ADescriptions, -1);
end;

class function TMcpArgs.RequiredString(const AArguments: TJSONObject; const AName: string): string;
begin
  Result := OptionalString(AArguments, AName);
  if Result = '' then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TMcpArgumentsText.ParameterMissing].Text, [AName]);
  end;
end;

class function TMcpArgs.OptionalString(const AArguments: TJSONObject; const AName: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  if AArguments = nil then
  begin
    Exit;
  end;
  mValue := AArguments.GetValue(AName);
  if (mValue <> nil) and not (mValue is TJSONNull) then
  begin
    Result := Trim(mValue.Value);
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Arguments', cTexts);

end.
