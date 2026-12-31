/// <summary>Sprungziele als LocationLink[] des LSP, für Definition und Implementierungen.</summary>
unit Lsp.Internals.DefinitionLinks;

interface

uses
  System.JSON,
  Atlas.Common.Semantics.Definitions;

type
  /// <summary>Sprungziele als Antwort des LSP.</summary>
  TDefinitionLinks = class
  public
    /// <summary>LocationLink[] des LSP ohne Ziele in Ersatz-Units der IDE. Der Aufrufer übernimmt das Objekt.
    /// </summary>
    class function ToJson(const ATargets: TArray<TDefinitionTarget>): TJSONArray; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Positions,
  Lsp.Internals.IdeUnits.Source,
  Atlas.Common.Localization.Texts;

{ TDefinitionLinks }

class function TDefinitionLinks.ToJson(const ATargets: TArray<TDefinitionTarget>): TJSONArray;
var
  mItem: TDefinitionTarget;
  mLocation: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mItem in ATargets do
  begin
    // Ersatz-Units der IDE (atlas-ide:…) gibt es nicht als Datei: kein Sprungziel für Strg+Klick.
    if TIdeUnitPaths.IsIdePath(mItem.FileName) then
    begin
      Continue;
    end;
    mLocation := TJSONObject.Create;
    mLocation.AddPair('uri', TDocumentUris.FromPath(mItem.FileName));
    mLocation.AddPair('range', TLspPositions.RangeToJson(mItem.SelectionRange));
    Result.AddElement(mLocation);
  end;
end;

end.
