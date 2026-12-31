/// <summary>Kern des Fensters „Projektoptionen“ ohne VCL und Open Tools API: Antwort lesen und Argumente
/// bauen.</summary>
/// <remarks>
/// Fenster „Projektoptionen“ (#525), Kern ohne VCL und Open Tools API:
///   - TAtlasProjectOptionsReader liest die Antwort von atlas.server.projectOptions in die Tabelle und baut die
///     Argumente des Befehls.
///   Die Auswahl der Zeilen („nur Abweichungen“, Suchtext) und die Texte der Zellen und Spaltenköpfe stehen als
///   Methoden der Records im Contract; mit zwei Projekten trägt jede Spalte den Namen ihres Projekts.</remarks>
unit Atlas.IDE.Build.ProjectOptions.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.ProjectOptions.Contract;

type
  TAtlasProjectOptionsReader = record
  public
    /// <summary>Antwort von atlas.server.projectOptions; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out AView: TAtlasProjectOptionsView): Boolean; static;
    /// <summary>Wie FromJson, aus dem Text der Antwort.</summary>
    class function FromText(const AText: string; out AView: TAtlasProjectOptionsView): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: die Projekte und, ob je Projekt die Spalte „Basis“ dazukommt.
    /// </summary>
    class function Arguments(const AProjects: TArray<string>; AWithBase: Boolean): string; static;
    /// <summary>Kern für die IDE-Seite: FromText und Arguments.</summary>
    class function Logic: TAtlasProjectOptionsLogic; static;
  end;

implementation

uses
  Atlas.Text.Json;

const
  cGroupNames: array[TAtlasProjectOptionGroup] of string = ('compiler', 'linker', 'searchPaths', 'defines', 'output',
    'versionInfo', 'other');

function GroupOf(const AName: string): TAtlasProjectOptionGroup;
var
  mGroup: TAtlasProjectOptionGroup;
begin
  Result := TAtlasProjectOptionGroup.Other;
  for mGroup := Low(TAtlasProjectOptionGroup) to High(TAtlasProjectOptionGroup) do
  begin
    if cGroupNames[mGroup] = AName then
    begin
      Result := mGroup;
    end;
  end;
end;

function ColumnOf(const AEntry: TJSONObject): TAtlasProjectOptionColumn;
begin
  Result := Default(TAtlasProjectOptionColumn);
  Result.Project := AEntry.GetValue<string>('project', '');
  Result.Config := AEntry.GetValue<string>('config', '');
  Result.Platform := AEntry.GetValue<string>('platform', '');
  Result.Caption := AEntry.GetValue<string>('caption', '');
  Result.IsBase := AEntry.GetValue<Boolean>('base', False);
end;

function CellOf(const AEntry: TJSONObject): TAtlasProjectOptionCell;
begin
  Result := Default(TAtlasProjectOptionCell);
  Result.Present := AEntry.GetValue<Boolean>('present', False);
  Result.Value := AEntry.GetValue<string>('value', '');
  Result.Origin := AEntry.GetValue<string>('origin', '');
  Result.Differs := AEntry.GetValue<Boolean>('differs', False);
  Result.OnlyHere := TJsonRead.Strings(AEntry, 'onlyHere');
end;

function RowOf(const AEntry: TJSONObject): TAtlasProjectOptionRow;
var
  mCells: TJSONValue;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasProjectOptionRow);
  Result.Name := AEntry.GetValue<string>('name', '');
  Result.Group := GroupOf(AEntry.GetValue<string>('group', ''));
  Result.IsList := AEntry.GetValue<Boolean>('list', False);
  Result.Differs := AEntry.GetValue<Boolean>('differs', False);
  mCells := AEntry.GetValue('cells');
  if mCells is TJSONArray then
  begin
    for mItem in TJSONArray(mCells) do
    begin
      if mItem is TJSONObject then
      begin
        Result.Cells := Result.Cells + [CellOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

{ TAtlasProjectOptionsReader }

class function TAtlasProjectOptionsReader.FromJson(const AValue: TJSONValue;
  out AView: TAtlasProjectOptionsView): Boolean;
var
  mColumns, mRows: TJSONValue;
  mItem: TJSONValue;
begin
  AView := Default(TAtlasProjectOptionsView);
  Result := AValue is TJSONObject;
  if not Result then
  begin
    Exit;
  end;
  mColumns := TJSONObject(AValue).GetValue('columns');
  mRows := TJSONObject(AValue).GetValue('rows');
  Result := (mColumns is TJSONArray) and (mRows is TJSONArray);
  if not Result then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mColumns) do
  begin
    if mItem is TJSONObject then
    begin
      AView.Columns := AView.Columns + [ColumnOf(TJSONObject(mItem))];
    end;
  end;
  for mItem in TJSONArray(mRows) do
  begin
    if mItem is TJSONObject then
    begin
      AView.Rows := AView.Rows + [RowOf(TJSONObject(mItem))];
    end;
  end;
end;

class function TAtlasProjectOptionsReader.FromText(const AText: string; out AView: TAtlasProjectOptionsView): Boolean;
var
  mRoot: TJSONValue;
begin
  AView := Default(TAtlasProjectOptionsView);
  mRoot := nil;
  if AText <> '' then
  begin
    mRoot := TJSONObject.ParseJSONValue(AText);
  end;
  try
    Result := FromJson(mRoot, AView);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasProjectOptionsReader.Arguments(const AProjects: TArray<string>; AWithBase: Boolean): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('projects', TJsonBuild.Strings(AProjects));
  mOptions.AddPair('withBase', TJSONBool.Create(AWithBase));
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mOptions);
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasProjectOptionsReader.Logic: TAtlasProjectOptionsLogic;
begin
  Result := Default(TAtlasProjectOptionsLogic);
  Result.Read :=
    function(const AText: string; out AView: TAtlasProjectOptionsView): Boolean
    begin
      Result := FromText(AText, AView);
    end;
  Result.Arguments :=
    function(const AProjects: TArray<string>; AWithBase: Boolean): string
    begin
      Result := Arguments(AProjects, AWithBase);
    end;
end;

end.
