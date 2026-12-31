/// <summary>Werte für die Code-Vorlagen der IDE über das Protokoll: Befehl atlas.server.templateContext.</summary>
/// <remarks>
/// Werte für die Code-Vorlagen der IDE über das Protokoll (#2656): Befehl atlas.server.templateContext [uri, position]
/// liefert, was die Skript-Engine „atlas“ des Plugins einsetzt:
///   {"unitName": "Kunden", "className": "TKunde", "methodName": "Laden", "testedClass": "",
///    "prefixes": {"local": "m", "field": "F", "parameter": "A", "constant": "c"}, "user": "Marco"}
/// Die Präfixe folgen der Konfiguration der Regel naming-prefix (Option in atlas.json, sonst Projektdatei .atlas,
/// sonst die Vorgabe), auch wenn die Regel nicht läuft; ein leerer Wert heißt „ohne Präfix“. user ist der Name aus
/// git config user.name, sonst der Anmeldename.</remarks>
unit Editing.Internals.TemplateContext.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Editing.Internals.TemplateContext;

type
  TTemplateContextProtocol = class
  public const
    cCommand = 'atlas.server.templateContext';
  public
    /// <summary>Antwort als JSON; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AContext: TTemplateContext; const APrefixes: TPascalNamePrefixes;
      const AUser: string): TJSONObject; static;
  end;

implementation

{ TTemplateContextProtocol }

class function TTemplateContextProtocol.ToJson(const AContext: TTemplateContext;
  const APrefixes: TPascalNamePrefixes; const AUser: string): TJSONObject;
var
  mPrefixes: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('unitName', AContext.UnitName);
  Result.AddPair('className', AContext.ClassName);
  Result.AddPair('methodName', AContext.MethodName);
  Result.AddPair('testedClass', AContext.TestedClass);
  mPrefixes := TJSONObject.Create;
  Result.AddPair('prefixes', mPrefixes);
  mPrefixes.AddPair('local', APrefixes.LocalPrefix);
  mPrefixes.AddPair('field', APrefixes.FieldPrefix);
  mPrefixes.AddPair('parameter', APrefixes.ParameterPrefix);
  mPrefixes.AddPair('constant', APrefixes.ConstantPrefix);
  Result.AddPair('user', AUser);
end;

end.
