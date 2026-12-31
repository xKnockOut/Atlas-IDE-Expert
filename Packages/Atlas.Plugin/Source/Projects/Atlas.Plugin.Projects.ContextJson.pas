/// <summary>Schreibt den Projektkontext (TAtlasProjectContext) als Parameter für den Server.</summary>
unit Atlas.Plugin.Projects.ContextJson;

interface

uses
  System.JSON,
  Atlas.Plugin.Projects.Contract;

type
  /// <summary>Übersetzt den Projektkontext in das JSON von initialize und atlas/projectContext.</summary>
  TAtlasProjectContextJson = class
  public
    /// <summary>Parameter für atlas/projectContext; gehört dem Aufrufer.</summary>
    class function ToJson(const AContext: TAtlasProjectContext): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json;

{ TAtlasProjectContextJson }

class function TAtlasProjectContextJson.ToJson(const AContext: TAtlasProjectContext): TJSONObject;
var
  mKind: TAtlasProjectNamingKind;
  mPrefixes, mEntry: TJSONObject;
  mFunctions: TJSONArray;
  mItem: TAtlasProjectFormatFunction;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AContext.Project);
  Result.AddPair('configuration', AContext.Configuration);
  Result.AddPair('platform', AContext.Platform);
  if AContext.BdsVersion <> '' then
  begin
    Result.AddPair('bdsVersion', AContext.BdsVersion);
  end;
  Result.AddPair('defines', TJsonBuild.Strings(AContext.Defines));
  Result.AddPair('searchPaths', TJsonBuild.Strings(AContext.SearchPaths));
  Result.AddPair('namespaces', TJsonBuild.Strings(AContext.Namespaces));
  if Length(AContext.LibraryPaths) > 0 then
  begin
    Result.AddPair('libraryPaths', TJsonBuild.Strings(AContext.LibraryPaths));
  end;
  Result.AddPair('active', TJSONBool.Create(AContext.Active));
  mPrefixes := nil;
  for mKind := Low(TAtlasProjectNamingKind) to High(TAtlasProjectNamingKind) do
  begin
    if AContext.HasNaming[mKind] then
    begin
      if mPrefixes = nil then
      begin
        mPrefixes := TJSONObject.Create;
        Result.AddPair('naming', mPrefixes);
      end;
      mPrefixes.AddPair(TAtlasProjectContext.cNamingKeys[mKind], AContext.Naming[mKind]);
    end;
  end;
  if Length(AContext.FormatFunctions) > 0 then
  begin
    mFunctions := TJSONArray.Create;
    Result.AddPair('formatFunctions', mFunctions);
    for mItem in AContext.FormatFunctions do
    begin
      mEntry := TJSONObject.Create;
      mFunctions.AddElement(mEntry);
      mEntry.AddPair('name', mItem.Name);
      mEntry.AddPair('formatIndex', TJSONNumber.Create(mItem.FormatIndex));
    end;
  end;
end;

end.
