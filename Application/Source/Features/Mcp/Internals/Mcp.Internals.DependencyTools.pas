/// <summary>MCP-Werkzeug für Unit-Abhängigkeiten (#64).</summary>
/// <remarks>
/// get_unit_dependencies: direkte uses einer Unit und die Units, die sie verwenden, je mit Abschnitt; auf Wunsch die
/// transitiven Hüllen und die Zyklen durch die Unit mit vollständigem Pfad (wie uses-cycle). Die Daten liest der Host aus
/// dem Uses-Graphen (IMcpUnitDependencies); hier entsteht der Bericht als Markdown oder mit format=json als JSON.</remarks>
unit Mcp.Internals.DependencyTools;

interface

uses
  Mcp.Contract.UnitDependencies;

{$SCOPEDENUMS ON}

type
  /// <summary>Bericht und Argumente von get_unit_dependencies.</summary>
  TMcpDependencyTools = class
  public
    /// <summary>"uses", "usedBy" oder "both" ('' = both); False bei anderem Text.</summary>
    class function ParseDirection(const AText: string; out ADirection: TMcpUsesDirection): Boolean; static;
    /// <summary>get_unit_dependencies nach AQuery aus ASource, Pfade relativ zu ARoot; eine unbekannte Unit liefert
    /// einen Hinweistext.</summary>
    class function UnitDependencies(const ASource: IMcpUnitDependencies; const AQuery: TMcpUnitDependencyQuery;
      const ARoot: string; AJson: Boolean): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Projects.Paths,
  Atlas.Text.Names;

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMcpDependencyText = (FileText, AllDependenciesTransitive, ViaImplementationUses, None, UnitIsNotInThe, UsedBy,
    AllUsersTransitive, InterfaceUsesOnlyCompilerError, UsesText, Cycles);

const
  cTexts: array[TMcpDependencyText] of TAtlasText = (
    (De: 'Datei: '; En: 'File: '),
    (De: 'Alle Abhängigkeiten, transitiv'; En: 'All dependencies, transitive'),
    (De: '- %s (über implementation-uses)'; En: '- %s (via implementation uses)'),
    (De: '- keine'; En: '- none'),
    (De: 'Unit %s steht nicht im Uses-Graphen (nur Units der Projekte, ohne RTL/VCL; Index noch nicht vollständig?).';
     En: 'Unit %s is not in the uses graph (only units of the projects, without RTL/VCL; index not complete yet?).'),
    (De: '## Verwendet von (%d)'; En: '## Used by (%d)'),
    (De: 'Alle Nutzer, transitiv'; En: 'All users, transitive'),
    (De: '- %s (nur interface-uses, Compilerfehler wie F2047)';
     En: '- %s (interface uses only, compiler error like F2047)'),
    (De: '## Verwendet (%d)'; En: '## Uses (%d)'),
    (De: '## Zyklen'; En: '## Cycles'));

{ TMcpDependencyTools }

class function TMcpDependencyTools.ParseDirection(const AText: string; out ADirection: TMcpUsesDirection): Boolean;
begin
  Result := True;
  if (AText = '') or SameText(AText, 'both') then
  begin
    ADirection := TMcpUsesDirection.Both;
  end
  else if SameText(AText, 'uses') then
  begin
    ADirection := TMcpUsesDirection.Uses_;
  end
  else if SameText(AText, 'usedBy') then
  begin
    ADirection := TMcpUsesDirection.UsedBy;
  end
  else
  begin
    ADirection := TMcpUsesDirection.Both;
    Result := False;
  end;
end;

type
  /// <summary>Bericht von get_unit_dependencies für eine Unit, als Markdown und JSON.</summary>
  TDependencyReport = class
  private
    FFound: TMcpUnitDependencies;
    // Zeilen als string statt TStringList: Pfeile und andere Zeichen außerhalb der Codepage bleiben so auf jeder
    // Plattform erhalten.
    FOutput: string;
    FJson: TJSONObject;
    procedure Add(const ALine: string);
    procedure AddNames(const ATitle, AKey: string; const AUnits: TArray<string>);
    procedure AddUnit(AList: TJSONArray; const AUnit, ASection: string);
    procedure AddCycle(AList: TJSONArray; const ACycle: TMcpUsesCycle);
  public
    constructor Create(const AFound: TMcpUnitDependencies; const ARoot: string);
    destructor Destroy; override;
    procedure AddUses(ATransitive: Boolean);
    procedure AddUsedBy(ATransitive: Boolean);
    procedure AddCycles;
    function Text(AJson: Boolean): string;
  end;

{ TDependencyReport }

constructor TDependencyReport.Create(const AFound: TMcpUnitDependencies; const ARoot: string);
begin
  inherited Create;
  FFound := AFound;
  FJson := TJSONObject.Create;
  FJson.AddPair('unit', FFound.UnitName);
  FJson.AddPair('file', TProjectPaths.RelativeTo(ARoot, FFound.FileName));
  Add('# ' + FFound.UnitName);
  Add(cTexts[TMcpDependencyText.FileText].Text + TProjectPaths.RelativeTo(ARoot, FFound.FileName));
end;

destructor TDependencyReport.Destroy;
begin
  FJson.Free;
  inherited;
end;

procedure TDependencyReport.Add(const ALine: string);
begin
  FOutput := FOutput + ALine + sLineBreak;
end;

procedure TDependencyReport.AddNames(const ATitle, AKey: string; const AUnits: TArray<string>);
var
  mNames: TStringList;
  mName: string;
  mValues: TJSONArray;
begin
  mNames := TStringList.Create;
  try
    mNames.Sorted := True;
    mNames.Duplicates := dupIgnore;
    for mName in AUnits do
    begin
      mNames.Add(mName);
    end;
    mValues := TJSONArray.Create;
    FJson.AddPair(AKey, mValues);
    Add('');
    Add(Format('## %s (%d)', [ATitle, mNames.Count]));
    for mName in mNames do
    begin
      Add('- ' + mName);
      mValues.Add(mName);
    end;
  finally
    mNames.Free;
  end;
end;

procedure TDependencyReport.AddUnit(AList: TJSONArray; const AUnit, ASection: string);
var
  mItem: TJSONObject;
begin
  Add(Format('- %s (%s)', [AUnit, ASection]));
  mItem := TJSONObject.Create;
  AList.AddElement(mItem);
  mItem.AddPair('unit', AUnit);
  mItem.AddPair('section', ASection);
end;

procedure TDependencyReport.AddCycle(AList: TJSONArray; const ACycle: TMcpUsesCycle);
var
  mItem: TJSONObject;
  mSteps: TJSONArray;
  mText: TMcpDependencyText;
  mStep: string;
begin
  mText := TMcpDependencyText.ViaImplementationUses;
  if ACycle.InterfaceOnly then
  begin
    mText := TMcpDependencyText.InterfaceUsesOnlyCompilerError;
  end;
  Add(cTexts[mText].Fmt([string.Join(' → ', ACycle.Path)]));
  mItem := TJSONObject.Create;
  AList.AddElement(mItem);
  mSteps := TJSONArray.Create;
  mItem.AddPair('path', mSteps);
  for mStep in ACycle.Path do
  begin
    mSteps.Add(mStep);
  end;
  mItem.AddPair('interfaceOnly', TJSONBool.Create(ACycle.InterfaceOnly));
end;

procedure TDependencyReport.AddUses(ATransitive: Boolean);
var
  mList: TJSONArray;
  mEntry: TMcpUsesEntry;
begin
  mList := TJSONArray.Create;
  FJson.AddPair('uses', mList);
  Add('');
  Add(cTexts[TMcpDependencyText.UsesText].Fmt([Length(FFound.Uses_)]));
  for mEntry in FFound.Uses_ do
  begin
    AddUnit(mList, mEntry.UnitName, TTextNames.SectionKeyword(mEntry.InInterface));
  end;
  if ATransitive then
  begin
    AddNames(cTexts[TMcpDependencyText.AllDependenciesTransitive].Text, 'transitiveUses', FFound.AllUses);
  end;
end;

procedure TDependencyReport.AddUsedBy(ATransitive: Boolean);
var
  mList: TJSONArray;
  mUsers: TStringList;
  mEntry: TMcpUsesEntry;
  mText: string;
begin
  mList := TJSONArray.Create;
  FJson.AddPair('usedBy', mList);
  Add('');
  Add(cTexts[TMcpDependencyText.UsedBy].Fmt([Length(FFound.UsedBy)]));
  // Eingehende Kanten stehen in Ladereihenfolge; nach Unit-Namen sortiert ist die Ausgabe stabil.
  mUsers := TStringList.Create;
  try
    for mEntry in FFound.UsedBy do
    begin
      mUsers.Add(mEntry.UnitName + #9 + TTextNames.SectionKeyword(mEntry.InInterface));
    end;
    mUsers.CaseSensitive := False;
    mUsers.Sort;
    for mText in mUsers do
    begin
      AddUnit(mList, Copy(mText, 1, Pos(#9, mText) - 1), Copy(mText, Pos(#9, mText) + 1, MaxInt));
    end;
  finally
    mUsers.Free;
  end;
  if ATransitive then
  begin
    AddNames(cTexts[TMcpDependencyText.AllUsersTransitive].Text, 'transitiveUsedBy', FFound.AllUsedBy);
  end;
end;

procedure TDependencyReport.AddCycles;
var
  mList: TJSONArray;
  mCycle: TMcpUsesCycle;
begin
  mList := TJSONArray.Create;
  FJson.AddPair('cycles', mList);
  Add('');
  Add(cTexts[TMcpDependencyText.Cycles].Text);
  for mCycle in FFound.Cycles do
  begin
    AddCycle(mList, mCycle);
  end;
  if FFound.Cycles = nil then
  begin
    Add(cTexts[TMcpDependencyText.None].Text);
  end;
end;

function TDependencyReport.Text(AJson: Boolean): string;
begin
  if AJson then
  begin
    Result := FJson.ToJSON;
  end
  else
  begin
    Result := TrimRight(FOutput);
  end;
end;

class function TMcpDependencyTools.UnitDependencies(const ASource: IMcpUnitDependencies;
  const AQuery: TMcpUnitDependencyQuery; const ARoot: string; AJson: Boolean): string;
var
  mFound: TMcpUnitDependencies;
  mReport: TDependencyReport;
begin
  if not ASource.TryRead(AQuery, mFound) then
  begin
    Exit(cTexts[TMcpDependencyText.UnitIsNotInThe].Fmt([AQuery.UnitName]));
  end;
  mReport := TDependencyReport.Create(mFound, ARoot);
  try
    if AQuery.WantsUses then
    begin
      mReport.AddUses(AQuery.Transitive);
    end;
    if AQuery.WantsUsedBy then
    begin
      mReport.AddUsedBy(AQuery.Transitive);
    end;
    mReport.AddCycles;
    Result := mReport.Text(AJson);
  finally
    mReport.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.DependencyTools', cTexts);

end.
