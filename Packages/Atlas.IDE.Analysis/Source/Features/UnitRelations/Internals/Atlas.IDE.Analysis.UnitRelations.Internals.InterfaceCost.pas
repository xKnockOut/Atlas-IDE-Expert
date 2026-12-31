/// <summary>Kosten einer Änderung im interface-Teil, Kern ohne VCL und OTA: Antwort lesen, Stelle im interface-Teil
/// prüfen.</summary>
/// <remarks>
/// Kosten einer Änderung im interface-Teil (#554), Kern ohne VCL und OTA:
/// - Parse liest die Antwort von atlas.interfaceCost ({"found", "unit",
///   "file", "recompileCount", "units", "generation"}). {"pending": true}
///   heißt: Der Server baut den Uses-Graphen für das Projekt noch auf
///   (#3075); Parse liefert dann True mit Pending.
/// - InInterfacePart sagt, ob die Einfügemarke im interface-Teil einer Unit
///   steht (vom Schlüsselwort interface bis vor implementation, die
///   interface-uses eingeschlossen). Programme, Packages, Bibliotheken und
///   Include-Dateien haben keinen. Die Abschnitte liest
///   TAtlasSectionScanner (#1101) direkt aus dem Editortext.
/// - Visible: Feld in der Statusleiste nur mit build.showInterfaceCost, im
///   interface-Teil und wenn mindestens eine Unit neu übersetzt wird oder der
///   Wert noch berechnet wird.
/// - UnitList nennt die ersten Units („A, B, C“) und wie viele es außerdem
///   sind; die Wörter dazu setzt der Aufrufer 
///   (Atlas.IDE.Analysis.UnitRelations.Hosting.Texts).</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Internals.InterfaceCost;

interface

uses
  System.Generics.Collections,
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Editor.Sections,
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  TAtlasInterfaceCostModel = class
  public const
    cCommand = cAtlasInterfaceCostCommand;
  public
    /// <summary>[uri] für atlas.interfaceCost.</summary>
    class function Arguments(const AUri: string): string; static;
    /// <summary>Antwort von atlas.interfaceCost; False bei leerer oder unlesbarer Antwort.</summary>
    class function Parse(const AJson: string; out ACost: TAtlasInterfaceCost): Boolean; static;
    /// <summary>Steht die Stelle ALine/ACharacter (0-basiert) im interface-Teil einer Unit?</summary>
    class function InInterfacePart(const ASections: TAtlasUnitSections; ALine, ACharacter: Integer): Boolean;
      overload; static;
    /// <summary>Dieselbe Frage mit den Antworten auf die Teilfragen: Unit, hinter Beginn interface, hinter Beginn
    /// implementation.</summary>
    class function InInterfacePart(AIsUnit, APastInterface, APastImplementation: Boolean): Boolean; overload;
      static;
    /// <summary>Feld in der Statusleiste zeigen?</summary>
    class function Visible(AEnabled, AInInterface: Boolean; const ACost: TAtlasInterfaceCost): Boolean; static;
    /// <summary>Die Namen aus ACost.Units mit Komma; AMore = wie viele Units darüber hinaus neu übersetzt
    /// werden.</summary>
    class function UnitList(const ACost: TAtlasInterfaceCost; out AMore: Integer): string; static;
  end;

implementation

uses
  Atlas.Text.Json;

{ TAtlasInterfaceCostModel }

class function TAtlasInterfaceCostModel.Arguments(const AUri: string): string;
begin
  Result := TJsonText.List([AUri]);
end;

class function TAtlasInterfaceCostModel.Parse(const AJson: string; out ACost: TAtlasInterfaceCost): Boolean;
var
  mValue, mItem: TJSONValue;
  mRoot: TJSONObject;
begin
  ACost := Default(TAtlasInterfaceCost);
  Result := False;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    if (mRoot.GetValue('pending') is TJSONBool) and TJSONBool(mRoot.GetValue('pending')).AsBoolean then
    begin
      ACost.Pending := True;
      Exit(True);
    end;
    if not (mRoot.GetValue('recompileCount') is TJSONNumber) then
    begin
      Exit;
    end;
    ACost.Found := (mRoot.GetValue('found') is TJSONBool) and TJSONBool(mRoot.GetValue('found')).AsBoolean;
    if mRoot.GetValue('unit') is TJSONString then
    begin
      ACost.UnitName := mRoot.GetValue('unit').Value;
    end;
    if mRoot.GetValue('file') is TJSONString then
    begin
      ACost.FileName := mRoot.GetValue('file').Value;
    end;
    ACost.RecompileCount := TJSONNumber(mRoot.GetValue('recompileCount')).AsInt;
    if mRoot.GetValue('units') is TJSONArray then
    begin
      for mItem in TJSONArray(mRoot.GetValue('units')) do
      begin
        if mItem is TJSONString then
        begin
          ACost.Units := ACost.Units + [mItem.Value];
        end;
      end;
    end;
    if mRoot.GetValue('generation') is TJSONNumber then
    begin
      ACost.Generation := TJSONNumber(mRoot.GetValue('generation')).AsInt64;
    end;
    Result := True;
  finally
    mValue.Free;
  end;
end;

class function TAtlasInterfaceCostModel.InInterfacePart(const ASections: TAtlasUnitSections; ALine,
  ACharacter: Integer): Boolean;
begin
  Result := InInterfacePart(ASections.Kind = TAtlasSourceKind.Unit_, ASections.InterfacePart.Before(ALine,
    ACharacter), ASections.ImplementationPart.Before(ALine, ACharacter));
end;

class function TAtlasInterfaceCostModel.InInterfacePart(AIsUnit, APastInterface, APastImplementation: Boolean):
  Boolean;
begin
  Result := AIsUnit and APastInterface and not APastImplementation;
end;

class function TAtlasInterfaceCostModel.Visible(AEnabled, AInInterface: Boolean;
  const ACost: TAtlasInterfaceCost): Boolean;
begin
  Result := AEnabled and AInInterface and (ACost.Pending or (ACost.Found and (ACost.RecompileCount > 0)));
end;

class function TAtlasInterfaceCostModel.UnitList(const ACost: TAtlasInterfaceCost; out AMore: Integer): string;
begin
  Result := string.Join(', ', ACost.Units);
  AMore := ACost.RecompileCount - Length(ACost.Units);
  if AMore < 0 then
  begin
    AMore := 0;
  end;
end;

end.

