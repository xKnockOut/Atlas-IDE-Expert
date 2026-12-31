unit Atlas.Tests.SymbolPathSamples;

// Festes Ergebnis der Pfadsuche (#1117) für die Tests der Ausgabe als JSON (Lsp) und als Text (Mcp).

interface

uses
  Atlas.Common.Architecture.SymbolPath.Search;

type
  TSymbolPathSamples = class
  public
    /// <summary>Knoten einer Unit.</summary>
    class function UnitNode(const AName, AFileName: string): TSymbolPathNode; static;
    /// <summary>Ergebnis mit einem Weg aus zwei Schritten: Methode ruft Interface-Methode, deren Umsetzung im Ziel
    /// liegt.</summary>
    class function Found: TSymbolPathResult; static;
  end;

implementation

class function TSymbolPathSamples.UnitNode(const AName, AFileName: string): TSymbolPathNode;
begin
  Result := Default(TSymbolPathNode);
  Result.IsUnit := True;
  Result.UnitName := AName;
  Result.FileName := AFileName;
end;

function Step(AKind: TSymbolPathEdgeKind; const AFileName: string; ALine: Integer;
  AInferred: Boolean): TSymbolPathStep;
begin
  Result := Default(TSymbolPathStep);
  Result.Kind := AKind;
  Result.Reverse := AInferred;
  Result.Inferred := AInferred;
  Result.FileName := AFileName;
  Result.Position.Line := ALine;
end;

class function TSymbolPathSamples.Found: TSymbolPathResult;
var
  mRoute: TSymbolPathRoute;
begin
  Result := Default(TSymbolPathResult);
  Result.Status := TSymbolPathStatus.Found;
  Result.From := 'uForm';
  Result.To_ := 'uRepo';
  mRoute := Default(TSymbolPathRoute);
  mRoute.Nodes := [UnitNode('uForm', 'C:\P\uForm.pas'), UnitNode('uDienst', 'C:\P\uDienst.pas'),
    UnitNode('uRepo', 'D:\Lib\uRepo.pas')];
  mRoute.Steps := [Step(TSymbolPathEdgeKind.Calls, 'C:\P\uForm.pas', 12, False),
    Step(TSymbolPathEdgeKind.Implements, 'D:\Lib\uRepo.pas', 6, True)];
  Result.Routes := [mRoute];
  Result.RouteCount := 1;
  Result.Visited := 7;
  Result.Target := UnitNode('uRepo', 'D:\Lib\uRepo.pas');
end;

end.
