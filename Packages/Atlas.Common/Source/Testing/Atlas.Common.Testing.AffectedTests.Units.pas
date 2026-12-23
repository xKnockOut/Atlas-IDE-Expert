/// <summary>Bestimmt die Testunits, die genannte Units direkt oder über uses einbinden, für betroffene Tests ohne
/// Versionsverwaltung.</summary>
/// <remarks>
/// Testunits zu Units (#4053): Statt einer Änderung laut Versionsverwaltung nennt der Aufrufer Units (Name oder
/// Pfad); betroffen sind die Testunits, die eine davon direkt oder über uses einbinden. Grundlage ist der Uses-Graph
/// wie bei get_unit_dependencies; das Ergebnis geht durch dieselbe Ausgabe wie die betroffenen Tests einer Änderung
/// (Atlas.Common.Testing.AffectedTests.Report), je Testunit ein Eintrag mit dem Weg als Grund. Testunit ist, was zum
/// Muster testUnits.pattern passt oder ein Testframework einbindet, wie bei den betroffenen Tests einer Änderung und
/// in den Code-Abfragen.</remarks>
unit Atlas.Common.Testing.AffectedTests.Units;

interface

uses
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Testing.AffectedTests.Types;

type
  TAffectedUnits = class
  public
    /// <summary>Testunits (Name nach dem Muster von ATests oder ein Testframework in uses; die übrigen Units aus den
    /// uses der Testprogramme sind getestete Units), die eine der Units AUnits (Unit-Name oder Pfad ihrer Datei) einbinden: direkt oder
    /// über uses, höchstens ADepth Ebenen (0 = alle; eine gesuchte Testunit zählt selbst). Testprogramme zählen
    /// nicht. Namen ohne Knoten im Graphen stehen in AUnknown. Tests nach Name sortiert.</summary>
    class function Determine(AGraph: TUsesGraph; const AUnits: TArray<string>; ADepth: Integer;
      const ATests: TImpactTestScope; out AUnknown: TArray<string>): TAffectedResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Text.DUnitX.UnitNames,
  Atlas.Common.Pascal.UsesClauses;

/// <summary>Knoten zu einem Namen oder Pfad; ein Pfad, der keine Datei des Graphen ist, zählt mit dem Dateinamen
/// als Unit-Name. -1 ohne Knoten.</summary>
function NodeOf(AGraph: TUsesGraph; const AUnit: string): Integer;
var
  mName: string;
begin
  mName := AUnit.Trim;
  if (mName.IndexOfAny(['/', '\']) < 0) and not mName.EndsWith('.pas', True) then
  begin
    Exit(AGraph.IndexOf(mName));
  end;
  Result := AGraph.IndexOfFile(mName);
  if Result < 0 then
  begin
    mName := mName.Substring(mName.LastIndexOfAny(['/', '\']) + 1);
    Result := AGraph.IndexOf(ChangeFileExt(mName, ''));
  end;
end;

/// <summary>Weg vom Knoten ANode über AVia (Vorgänger in Richtung der gesuchten Unit) bis zur gesuchten Unit.
/// </summary>
function PathOf(AGraph: TUsesGraph; ANode: Integer; const AVia: TDictionary<Integer, Integer>): TArray<string>;
var
  mNode, mNext: Integer;
begin
  mNode := ANode;
  Result := TArray<string>.Create(AGraph.Node(mNode).UnitName);
  // Startknoten sind ihr eigener Vorgänger; ein Knoten ohne Eintrag beendet den Weg ebenso.
  while AVia.TryGetValue(mNode, mNext) and (mNext <> mNode) do
  begin
    mNode := mNext;
    Result := Result + [AGraph.Node(mNode).UnitName];
  end;
end;

/// <summary>Ganze Testunit als Test mit dem Weg zur gesuchten Unit als Grund.</summary>
function TestOf(AGraph: TUsesGraph; ANode: Integer; const AVia: TDictionary<Integer, Integer>): TAffectedTest;
var
  mReason: TAffectedReason;
begin
  Result := Default(TAffectedTest);
  Result.UnitName := AGraph.Node(ANode).UnitName;
  Result.Name := Result.UnitName;
  Result.RunNames := TArray<string>.Create(Result.UnitName);
  Result.FileName := AGraph.Node(ANode).FileName;
  mReason := Default(TAffectedReason);
  mReason.Path := PathOf(AGraph, ANode, AVia);
  mReason.Change := mReason.Path[High(mReason.Path)];
  Result.Reasons := [mReason];
end;

/// <summary>Breitensuche über die Verwender ab den Startknoten in AVia (Vorgänger = sie selbst), höchstens ADepth
/// Ebenen (0 = alle). Jeder erreichte Knoten steht danach in AVia mit seinem Vorgänger; Ergebnis in
/// Reihenfolge des Erreichens.</summary>
function Reached(AGraph: TUsesGraph; ADepth: Integer; AVia: TDictionary<Integer, Integer>): TArray<Integer>;
var
  mLevel: TArray<Integer>;
  mNext: TArray<Integer>;
  mNode, mUser, mDepth: Integer;
begin
  mLevel := AVia.Keys.ToArray;
  // Feste Reihenfolge: Die Wege (Gründe) hängen davon ab, wer einen Verwender zuerst erreicht.
  TArray.Sort<Integer>(mLevel);
  Result := mLevel;
  mDepth := 0;
  while (mLevel <> nil) and ((ADepth <= 0) or (mDepth < ADepth)) do
  begin
    mNext := nil;
    for mNode in mLevel do
    begin
      for mUser in AGraph.DirectDependents(mNode, [TUsesSection.Interface_, TUsesSection.Implementation_]) do
      begin
        if not AVia.ContainsKey(mUser) then
        begin
          AVia.Add(mUser, mNode);
          mNext := mNext + [mUser];
        end;
      end;
    end;
    Result := Result + mNext;
    mLevel := mNext;
    Inc(mDepth);
  end;
end;

/// <summary>Testunit nach dem Muster (testUnits.pattern; leer = Vorgabe) oder nach dem Testframework in ihren uses.
/// </summary>
function IsTestUnit(AGraph: TUsesGraph; ANode: Integer; const ATests: TImpactTestScope): Boolean;
var
  mTested: string;
begin
  Result := TTestUnitNames.TestedUnitName(AGraph.Node(ANode).UnitName, ATests.Pattern, mTested) or
    TPascalUses.UsesTestFramework(AGraph.NamesOf(ANode));
end;

{ TAffectedUnits }

class function TAffectedUnits.Determine(AGraph: TUsesGraph; const AUnits: TArray<string>; ADepth: Integer;
  const ATests: TImpactTestScope; out AUnknown: TArray<string>): TAffectedResult;
var
  mVia: TDictionary<Integer, Integer>;
  mName: string;
  mNode: Integer;
  mTests: TList<TAffectedTest>;
begin
  Result := Default(TAffectedResult);
  Result.Units := AUnits;
  Result.Depth := ADepth;
  AUnknown := nil;
  mVia := TDictionary<Integer, Integer>.Create;
  mTests := TList<TAffectedTest>.Create;
  try
    for mName in AUnits do
    begin
      mNode := NodeOf(AGraph, mName);
      if mNode < 0 then
      begin
        AUnknown := AUnknown + [mName];
      end
      else if not mVia.ContainsKey(mNode) then
      begin
        mVia.Add(mNode, mNode);
      end;
    end;
    for mNode in Reached(AGraph, ADepth, mVia) do
    begin
      if not AGraph.Node(mNode).IsProgram and IsTestUnit(AGraph, mNode, ATests) then
      begin
        mTests.Add(TestOf(AGraph, mNode, mVia));
      end;
    end;
    Result.Tests := mTests.ToArray;
  finally
    mTests.Free;
    mVia.Free;
  end;
  TArray.Sort<TAffectedTest>(Result.Tests, TComparer<TAffectedTest>.Construct(
    function(const ALeft, ARight: TAffectedTest): Integer
    begin
      Result := CompareText(ALeft.Name, ARight.Name);
    end));
end;

end.
