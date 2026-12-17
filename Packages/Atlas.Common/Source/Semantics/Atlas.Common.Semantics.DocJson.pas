/// <summary>XML-Doku als JSON je Abschnitt; Verweise tragen den Fundort ihres Ziels.</summary>
/// <remarks>
/// XML-Doku als JSON (#654, ins Common gezogen für den Doku-Browser #2429): je Abschnitt Art, Name und Teilstücke.
/// Verweise (cref) tragen den Fundort des Ziels (name, unit, file, line, character), damit Plugin und Doku-Browser
/// sie anklickbar machen (#588).</remarks>
unit Atlas.Common.Semantics.DocJson;

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.XmlDoc;

type
  /// <summary>Fundort eines cref (0-basiert, Position des Namens); FileName '' = ohne Sprungziel.</summary>
  TDocTarget = record
    Cref: string;
    Name: string;
    UnitName: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
  end;

  TDocJson = class
  public
    /// <summary>Fundorte aller cref in ADoc (Verweise und Exceptions), von AFromUnit bzw. AContainer aus
    /// aufgelöst; nicht auflösbare fehlen, ohne AResolver keine.</summary>
    class function Targets(AResolver: TNameResolver; const AFromUnit: TUnitIndex; const AContainer: string;
      const ADoc: TXmlDoc): TArray<TDocTarget>; static;
    /// <summary>Abschnitte und Teilstücke als JSON; Verweise mit Eintrag in ATargets tragen ihren Fundort, Doku
    /// vom Rumpf "origin" mit Datei und Zeile (1-basiert).</summary>
    class function ToJson(const ADoc: TXmlDoc; const ATargets: TArray<TDocTarget>): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

class function TDocJson.Targets(AResolver: TNameResolver; const AFromUnit: TUnitIndex;
  const AContainer: string; const ADoc: TXmlDoc): TArray<TDocTarget>;
var
  mSeen: TDictionary<string, Boolean>;
  mSection: TXmlDocSection;
  mRun: TXmlDocRun;

  procedure Add(const ACref: string);
  var
    mSymbol: TResolvedSymbol;
    mTarget: TDocTarget;
  begin
    if (ACref = '') or mSeen.ContainsKey(ACref) then
    begin
      Exit;
    end;
    mSeen.Add(ACref, True);
    if not AResolver.LocateCref(AFromUnit, AContainer, ACref, mSymbol) then
    begin
      Exit;
    end;
    mTarget.Cref := ACref;
    mTarget.Name := mSymbol.Name;
    mTarget.UnitName := mSymbol.UnitName;
    mTarget.FileName := mSymbol.FileName;
    mTarget.Line := mSymbol.SelectionRange.StartPos.Line;
    mTarget.Character := mSymbol.SelectionRange.StartPos.Character;
    Result := Result + [mTarget];
  end;

begin
  Result := nil;
  if AResolver = nil then
  begin
    Exit;
  end;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mSection in ADoc.Sections do
    begin
      if mSection.Kind = TXmlDocSectionKind.Exception then
      begin
        Add(mSection.Name);
      end;
      for mRun in mSection.Runs do
      begin
        if mRun.Kind = TXmlDocRunKind.Ref then
        begin
          Add(mRun.Target);
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

function FindTarget(const ATargets: TArray<TDocTarget>; const ACref: string; out ATarget: TDocTarget): Boolean;
var
  mTarget: TDocTarget;
begin
  for mTarget in ATargets do
  begin
    if mTarget.Cref = ACref then
    begin
      ATarget := mTarget;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Name, Unit und Fundort; ohne Datei (etwa Ersatz-Units der IDE) ohne Fundort, also ohne Sprungziel.
/// </summary>
procedure AddLocation(AObject: TJSONObject; const ATarget: TDocTarget);
begin
  AObject.AddPair('name', ATarget.Name);
  if ATarget.UnitName <> '' then
  begin
    AObject.AddPair('unit', ATarget.UnitName);
  end;
  if ATarget.FileName = '' then
  begin
    Exit;
  end;
  AObject.AddPair('file', ATarget.FileName);
  AObject.AddPair('line', TJSONNumber.Create(ATarget.Line));
  AObject.AddPair('character', TJSONNumber.Create(ATarget.Character));
end;

/// <summary>Ein Teilstück als JSON; ein Verweis mit Eintrag in ATargets trägt seinen Fundort.</summary>
function RunJson(const ARun: TXmlDocRun; const ATargets: TArray<TDocTarget>): TJSONObject;
var
  mTarget: TDocTarget;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', TXmlDoc.RunKindName(ARun.Kind));
  if ARun.Text <> '' then
  begin
    Result.AddPair('text', ARun.Text);
  end;
  if ARun.Target <> '' then
  begin
    Result.AddPair('target', ARun.Target);
  end;
  if TXmlDocStyle.Bold in ARun.Styles then
  begin
    Result.AddPair('bold', TJSONTrue.Create);
  end;
  if TXmlDocStyle.Italic in ARun.Styles then
  begin
    Result.AddPair('italic', TJSONTrue.Create);
  end;
  if ARun.Level > 0 then
  begin
    Result.AddPair('level', TJSONNumber.Create(ARun.Level));
  end;
  if (ARun.Kind = TXmlDocRunKind.Ref) and FindTarget(ATargets, ARun.Target, mTarget) then
  begin
    AddLocation(Result, mTarget);
  end;
end;

/// <summary>Doku vom Rumpf (#2426): "origin" mit Datei und Zeile (1-basiert).</summary>
procedure AddOrigin(AResult: TJSONObject; const ADoc: TXmlDoc);
var
  mOrigin: TJSONObject;
begin
  if ADoc.BodyFile = '' then
  begin
    Exit;
  end;
  mOrigin := TJSONObject.Create;
  mOrigin.AddPair('file', ADoc.BodyFile);
  mOrigin.AddPair('line', TJSONNumber.Create(ADoc.BodyLine + 1));
  AResult.AddPair('origin', mOrigin);
end;

class function TDocJson.ToJson(const ADoc: TXmlDoc; const ATargets: TArray<TDocTarget>): TJSONObject;
var
  mSections, mRuns: TJSONArray;
  mSection: TXmlDocSection;
  mRun: TXmlDocRun;
  mItem, mRefItem: TJSONObject;
  mTarget: TDocTarget;
begin
  Result := TJSONObject.Create;
  mSections := TJSONArray.Create;
  Result.AddPair('sections', mSections);
  for mSection in ADoc.Sections do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('kind', TXmlDoc.SectionName(mSection.Kind));
    if mSection.Name <> '' then
    begin
      mItem.AddPair('name', mSection.Name);
    end;
    if (mSection.Kind = TXmlDocSectionKind.Exception) and FindTarget(ATargets, mSection.Name, mTarget) then
    begin
      mRefItem := TJSONObject.Create;
      AddLocation(mRefItem, mTarget);
      mItem.AddPair('ref', mRefItem);
    end;
    mRuns := TJSONArray.Create;
    for mRun in mSection.Runs do
    begin
      mRuns.AddElement(RunJson(mRun, ATargets));
    end;
    mItem.AddPair('runs', mRuns);
    mSections.AddElement(mItem);
  end;
  AddOrigin(Result, ADoc);
end;

end.
