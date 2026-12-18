/// <summary>Befundzahlen einer Datei vom Server auf der Seite des Plugins: Argumente und Antwort von
/// atlas.server.unitSummary.</summary>
/// <remarks>
/// Befundzahlen einer Datei vom Server (#2571) auf der Seite des Plugins, ohne VCL und Open Tools API: Argumente und
/// Antwort von atlas.server.unitSummary als Werttyp. Fehler, Warnungen und Hinweise zählt das Plugin selbst aus der
/// Diagnose; der Server liefert die zwei Zahlen, die es nicht kennt: wie viele Befunde die Code-Aktion source.fixAll
/// sicher behebt und wie viele Treffer die Baseline für die Datei abzieht.
/// </remarks>
unit Atlas.Plugin.Lsp.UnitSummary;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract.UnitSummary;

type
  TAtlasUnitFacts = Atlas.Plugin.Lsp.Contract.UnitSummary.TAtlasUnitFacts;

  TAtlasUnitFactsJson = class
  public const
    cCommand = 'atlas.server.unitSummary';
  public
    /// <summary>Argumente des Befehls: ein Array mit der URI der Datei; der Aufrufer übergibt es weiter.</summary>
    class function Arguments(const AUri: string): TJSONArray; static;
    /// <summary>Antwort des Servers; nil, ein Fehler und "ready": false ergeben Known = False.</summary>
    class function Parse(const AValue: TJSONValue): TAtlasUnitFacts; static;
  end;

implementation

uses
  System.Generics.Collections; // Inline-Funktionen von TJSONArray (H2443)

{ TAtlasUnitFactsJson }

class function TAtlasUnitFactsJson.Arguments(const AUri: string): TJSONArray;
begin
  Result := TJSONArray.Create;
  Result.Add(AUri);
end;

class function TAtlasUnitFactsJson.Parse(const AValue: TJSONValue): TAtlasUnitFacts;
var
  mAnswer: TJSONObject;
begin
  Result := Default(TAtlasUnitFacts);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mAnswer := TJSONObject(AValue);
  if not mAnswer.GetValue<Boolean>('ready', False) then
  begin
    Exit;
  end;
  Result := TAtlasUnitFacts.Create(mAnswer.GetValue<Integer>('fixable', 0), mAnswer.GetValue<Integer>('baselined', 0));
end;

end.
