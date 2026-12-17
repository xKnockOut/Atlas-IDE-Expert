/// <summary>Ermittelt, welche Units des Projekts eine Komponente der Stückliste einbinden (#3618), für das Fenster
/// „Atlas Components“.</summary>
/// <remarks>
/// Welche Units des Projekts eine Komponente der Stückliste einbinden (#3618, Einzelheiten im Fenster „Atlas
/// Components“): Das Programm (.dpr bzw. .dpk), die Units des Projekts und die der Projektgruppe nennen in ihren
/// uses-Listen Units; jede, die zu einer Bibliothek, einer Bibliotheksgruppe der Installation oder einem Package der
/// Projektgruppe gehört, ordnet die Nutzung deren Komponente zu. Es zählen die Einträge, wie sie dastehen (bedingte
/// Zweige und Namensräume werden nicht ausgewertet); die Hülle der Stückliste (TSbomHull) bleibt unberührt. Hat die
/// Hülle die uses-Listen einer Unit schon gelesen (TSbomUnit.UsesKnown, #3618), zählen diese (aktive Zweige) und die
/// Datei wird nicht noch einmal gelesen.</remarks>
unit Atlas.Common.Sbom.Usage;

interface

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Text der Datei AFileName; False, wenn sie fehlt oder sich nicht lesen lässt.</summary>
  TSbomTextReader = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Die Units des Projekts, die eine Komponente einbinden.</summary>
  TSbomComponentUse = record
    /// <summary>Kennung der Komponente (TSbomComponent.Ref).</summary>
    Ref: string;
    /// <summary>Namen der einbindenden Units, ohne Doppelte, nach Namen sortiert; das Programm trägt seinen
    /// Dateinamen ohne Endung.</summary>
    Units: TArray<string>;
  end;

  TSbomUsage = class
  public
    /// <summary>Nutzung je Komponente von ADocument, nach Kennung sortiert; Komponenten, die niemand nennt, fehlen.
    /// AProgramFile ist das Programm (.dpr bzw. .dpk, '' ohne), AReadText liest die Quelltexte.</summary>
    class function Find(const ADocument: TSbomDocument; const AProgramFile: string;
      const AReadText: TSbomTextReader): TArray<TSbomComponentUse>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.Paths;

type
  /// <summary>Wer welche Komponente nennt: Kennung → Namen der Units (kleingeschrieben als Schlüssel).</summary>
  TUseMap = TObjectDictionary<string, TDictionary<string, string>>;

/// <summary>Gehört AUnit zur Komponente AComponent (Gruppe der Installation, Wurzel der Bibliothek, Package der
/// Projektgruppe)?</summary>
function Belongs(const AComponent: TSbomComponent; const AUnit: TSbomUnit): Boolean;
begin
  Result := False;
  if AUnit.Origin = TSbomUnitOrigin.Installation then
  begin
    Result := (AComponent.Kind = TSbomComponentKind.Installation) and SameText(AComponent.Name, AUnit.Group);
  end
  else if AUnit.Origin = TSbomUnitOrigin.Library_ then
  begin
    Result := (AComponent.Kind = TSbomComponentKind.Library_) and (AUnit.Root <> '') and
      SameText(TProjectPaths.Normalize(AComponent.Folder), TProjectPaths.Normalize(AUnit.Root));
  end
  else if AUnit.Origin = TSbomUnitOrigin.GroupProject then
  begin
    Result := (AComponent.Kind = TSbomComponentKind.GroupPackage) and SameText(AComponent.Name, AUnit.GroupProject);
  end;
end;

/// <summary>Kennung der Komponente von AUnit; '' ohne.</summary>
function RefOf(const ADocument: TSbomDocument; const AUnit: TSbomUnit): string;
var
  mComponent: TSbomComponent;
begin
  Result := '';
  for mComponent in ADocument.Components do
  begin
    if Belongs(mComponent, AUnit) then
    begin
      Exit(mComponent.Ref);
    end;
  end;
end;

procedure Note(AMap: TUseMap; const ARef, AName: string);
var
  mNames: TDictionary<string, string>;
begin
  if not AMap.TryGetValue(ARef, mNames) then
  begin
    mNames := TDictionary<string, string>.Create;
    AMap.Add(ARef, mNames);
  end;
  mNames.AddOrSetValue(LowerCase(AName), AName);
end;

/// <summary>Trägt ein, welche Komponenten AUsed (Einträge der uses-Listen der Unit AName) nennt.</summary>
procedure NoteUses(const ADocument: TSbomDocument; AUnitIndex: TDictionary<string, Integer>; const AName: string;
  const AUsed: TArray<string>; AMap: TUseMap);
var
  mUsed, mRef: string;
  mIndex: Integer;
begin
  for mUsed in AUsed do
  begin
    if AUnitIndex.TryGetValue(LowerCase(mUsed), mIndex) then
    begin
      mRef := RefOf(ADocument, ADocument.Units[mIndex]);
      if mRef <> '' then
      begin
        Note(AMap, mRef, AName);
      end;
    end;
  end;
end;

function IsProjectUnit(const AUnit: TSbomUnit): Boolean;
begin
  Result := (AUnit.FileName <> '') and (AUnit.Origin in [TSbomUnitOrigin.Project, TSbomUnitOrigin.GroupProject]);
end;

function UsesOf(AMap: TUseMap): TArray<TSbomComponentUse>;
var
  mPair: TPair<string, TDictionary<string, string>>;
  mUse: TSbomComponentUse;
  mName: string;
begin
  Result := nil;
  for mPair in AMap do
  begin
    mUse := Default(TSbomComponentUse);
    mUse.Ref := mPair.Key;
    for mName in mPair.Value.Values do
    begin
      mUse.Units := mUse.Units + [mName];
    end;
    TArray.Sort<string>(mUse.Units, TComparer<string>.Construct(
      function(const ALeft, ARight: string): Integer
      begin
        Result := CompareText(ALeft, ARight);
        if Result = 0 then
        begin
          Result := CompareStr(ALeft, ARight);
        end;
      end));
    Result := Result + [mUse];
  end;
  TArray.Sort<TSbomComponentUse>(Result, TComparer<TSbomComponentUse>.Construct(
    function(const ALeft, ARight: TSbomComponentUse): Integer
    begin
      Result := CompareStr(ALeft.Ref, ARight.Ref);
    end));
end;

{ TSbomUsage }

class function TSbomUsage.Find(const ADocument: TSbomDocument; const AProgramFile: string;
  const AReadText: TSbomTextReader): TArray<TSbomComponentUse>;
var
  mMap: TUseMap;
  mUnitIndex: TDictionary<string, Integer>;
  mIndex: Integer;
  mText: string;
begin
  mMap := TUseMap.Create([doOwnsValues]);
  mUnitIndex := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(ADocument.Units) do
    begin
      mUnitIndex.TryAdd(LowerCase(ADocument.Units[mIndex].Name), mIndex);
    end;
    if (AProgramFile <> '') and AReadText(AProgramFile, mText) then
    begin
      NoteUses(ADocument, mUnitIndex, TProjectPaths.BaseName(AProgramFile), TPascalUses.UsedUnitsOf(mText), mMap);
    end;
    for mIndex := 0 to High(ADocument.Units) do
    begin
      if not IsProjectUnit(ADocument.Units[mIndex]) then
      begin
        Continue;
      end;
      if ADocument.Units[mIndex].UsesKnown then
      begin
        NoteUses(ADocument, mUnitIndex, ADocument.Units[mIndex].Name, ADocument.Units[mIndex].UsedUnits, mMap);
      end
      else if AReadText(ADocument.Units[mIndex].FileName, mText) then
      begin
        NoteUses(ADocument, mUnitIndex, ADocument.Units[mIndex].Name, TPascalUses.UsedUnitsOf(mText), mMap);
      end;
    end;
    Result := UsesOf(mMap);
  finally
    mUnitIndex.Free;
    mMap.Free;
  end;
end;

end.
