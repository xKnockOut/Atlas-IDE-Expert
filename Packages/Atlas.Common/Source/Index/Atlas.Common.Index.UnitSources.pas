/// <summary>Suchpfad-Doktor (#2624): verbindet die Units aus dem Index mit ihren Fundorten für atlas.server.unitSources
/// und get_unit_sources.</summary>
/// <remarks>
/// Suchpfad-Doktor (#2624) für ein Projekt: Welche Units das Projekt verwendet, steht im Symbolindex, wo sie liegen,
/// weiß die Unit-Suche (TUnitLookup). Diese Unit verbindet beides für den Serverbefehl atlas.server.unitSources und das
/// MCP-Werkzeug get_unit_sources.</remarks>
unit Atlas.Common.Index.UnitSources;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.Contract.UnitSources;

type
  TIndexUnitSources = class
  public
    /// <summary>Die Units, die Projekt-Units (nicht Bibliotheks-Units) in ihren uses-Listen nennen: je Name einmal,
    /// wie er in uses steht, nach Name sortiert.</summary>
    class function UsedUnits(const AIndex: ISymbolIndex): TArray<string>; static;
    /// <summary>Bericht für AUnits (Namen wie in uses); leer = alle Units, die das Projekt verwendet. AAll: auch
    /// Units ohne Auffälligkeit. Ohne Unit-Suche oder ohne Fundorte (sie kennt IUnitHits nicht) ein leerer Bericht.
    /// </summary>
    class function Report(const ALookup: IUnitLookup; const AIndex: ISymbolIndex; const AUnits: TArray<string>;
      AAll: Boolean): TUnitSourceReport; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Arrays,
  Atlas.Common.Projects.UnitSources;

{ TIndexUnitSources }

class function TIndexUnitSources.UsedUnits(const AIndex: ISymbolIndex): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mUnit: TUnitIndex;
  mName: string;
begin
  Result := nil;
  if AIndex = nil then
  begin
    Exit;
  end;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mUnit in AIndex.Units do
    begin
      if mUnit.Library_ then
      begin
        Continue;
      end;
      for mName in mUnit.InterfaceUses + mUnit.ImplementationUses do
      begin
        TTextArrays.AddUniqueText(Result, mSeen, mName);
      end;
    end;
  finally
    mSeen.Free;
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const A, B: string): Integer
    begin
      Result := CompareText(A, B);
    end));
end;

class function TIndexUnitSources.Report(const ALookup: IUnitLookup; const AIndex: ISymbolIndex;
  const AUnits: TArray<string>; AAll: Boolean): TUnitSourceReport;
var
  mHits: IUnitHits;
  mUnits: TArray<string>;
begin
  Result := Default(TUnitSourceReport);
  if (ALookup = nil) or not Supports(ALookup, IUnitHits, mHits) then
  begin
    Exit;
  end;
  mUnits := AUnits;
  if Length(mUnits) = 0 then
  begin
    mUnits := UsedUnits(AIndex);
  end;
  Result := TUnitSourceAnalysis.Analyze(mHits, mUnits, AAll);
end;

end.
