/// <summary>Argumente und Antworten von atlas.server.groupOrder ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Prüfung der Kompilierreihenfolge einer Projektgruppe (#557) und ihrer Ausgabeordner (#562): baut die Argumente des
/// Serverbefehls (prüfen, Abhängigkeiten eintragen) und liest Verstöße, Befunde der Ausgabeordner und den neuen Text
/// der .groupproj aus den Antworten.</remarks>
unit Atlas.IDE.Build.GroupOrder.Providers.View;

interface

uses
  Atlas.IDE.Build.GroupOrder.Contract;

type
  /// <summary>Baut Argumente und liest Antworten; ohne Zustand.</summary>
  TAtlasGroupOrderReader = class(TInterfacedObject, IAtlasGroupOrderLogic)
  public
    /// <inheritdoc/>
    function CheckArguments(const AGroupFile: string; AOutputDirs: Boolean): string;
    /// <inheritdoc/>
    function FixArguments(const AGroupFile: string; const AFixes: TArray<TAtlasGroupOrderFinding>): string;
    /// <inheritdoc/>
    function Read(const AAnswer: string; out AFindings: TArray<TAtlasGroupOrderFinding>): Boolean;
    /// <inheritdoc/>
    function ReadOutputDirs(const AAnswer: string): TArray<TAtlasOutputDirFinding>;
    /// <inheritdoc/>
    function FixedText(const AAnswer: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

const
  cConfigSeparator = ', ';
  cSharedFileKind = 'sharedFile';

function ReadFinding(AItem: TJSONObject): TAtlasGroupOrderFinding;
begin
  Result := Default(TAtlasGroupOrderFinding);
  if TJsonRead.Text(AItem, 'kind') = 'cycle' then
  begin
    Result.Kind := TAtlasGroupOrderKind.Cycle;
  end;
  Result.ProjectName := TJsonRead.Text(AItem, 'projectName');
  Result.PackageName := TJsonRead.Text(AItem, 'packageName');
  Result.ProjectInclude := TJsonRead.Text(AItem, 'projectInclude');
  Result.PackageInclude := TJsonRead.Text(AItem, 'packageInclude');
  Result.Cycle := TJsonRead.Strings(AItem, 'cycle');
end;

function ReadDifference(AItem: TJSONObject): TAtlasOutputDirDifference;
begin
  Result := Default(TAtlasOutputDirDifference);
  Result.Kind := TJsonRead.Text(AItem, 'kind');
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.ValueA := TJsonRead.Text(AItem, 'valueA');
  Result.ValueB := TJsonRead.Text(AItem, 'valueB');
  Result.OnlyA := TJsonRead.Strings(AItem, 'onlyA');
  Result.OnlyB := TJsonRead.Strings(AItem, 'onlyB');
end;

function ReadOutputDir(AItem: TJSONObject): TAtlasOutputDirFinding;
var
  mSide: TJSONObject;
  mDifference: TJSONObject;
begin
  Result := Default(TAtlasOutputDirFinding);
  Result.SharedFile := TJsonRead.Text(AItem, 'kind') = cSharedFileKind;
  Result.Target := TJsonRead.Text(AItem, 'target');
  mSide := TJsonRead.Obj(AItem, 'a');
  Result.NameA := TJsonRead.Text(mSide, 'projectName');
  Result.TargetsA := TJsonRead.Text(mSide, 'config') + cConfigSeparator + TJsonRead.Text(mSide, 'platform');
  mSide := TJsonRead.Obj(AItem, 'b');
  Result.NameB := TJsonRead.Text(mSide, 'projectName');
  Result.TargetsB := TJsonRead.Text(mSide, 'config') + cConfigSeparator + TJsonRead.Text(mSide, 'platform');
  for mDifference in TJsonRead.Objects(AItem, 'differences') do
  begin
    Result.Differences := Result.Differences + [ReadDifference(mDifference)];
  end;
end;

/// <summary>Anfang des Arguments: das Objekt mit der Gruppe, noch offen.</summary>
function GroupArgument(const AGroupFile: string): string;
begin
  Result := '[{"groupFile":' + TJsonText.Quote(AGroupFile);
end;

{ TAtlasGroupOrderReader }

function TAtlasGroupOrderReader.CheckArguments(const AGroupFile: string; AOutputDirs: Boolean): string;
begin
  Result := GroupArgument(AGroupFile);
  if AOutputDirs then
  begin
    Result := Result + ',"outputDirs":true';
  end;
  Result := Result + '}]';
end;

function TAtlasGroupOrderReader.FixArguments(const AGroupFile: string;
  const AFixes: TArray<TAtlasGroupOrderFinding>): string;
var
  mApply: TArray<string>;
  mIndex: Integer;
begin
  mApply := nil;
  SetLength(mApply, Length(AFixes));
  for mIndex := 0 to High(AFixes) do
  begin
    mApply[mIndex] := '{"project":' + TJsonText.Quote(AFixes[mIndex].ProjectInclude) + ',"dependency":' +
      TJsonText.Quote(AFixes[mIndex].PackageInclude) + '}';
  end;
  Result := GroupArgument(AGroupFile) + ',"apply":[' + string.Join(',', mApply) + ']}]';
end;

function TAtlasGroupOrderReader.Read(const AAnswer: string;
  out AFindings: TArray<TAtlasGroupOrderFinding>): Boolean;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  AFindings := nil;
  mRoot := TJsonRead.ParseObject(AAnswer);
  Result := mRoot <> nil;
  if Result then
  begin
    try
      Result := TJsonRead.Value(mRoot, 'findings') is TJSONArray;
      for mItem in TJsonRead.Objects(mRoot, 'findings') do
      begin
        AFindings := AFindings + [ReadFinding(mItem)];
      end;
    finally
      mRoot.Free;
    end;
  end;
end;

function TAtlasGroupOrderReader.ReadOutputDirs(const AAnswer: string): TArray<TAtlasOutputDirFinding>;
var
  mRoot: TJSONObject;
  mItem: TJSONObject;
begin
  Result := nil;
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot <> nil then
  begin
    try
      for mItem in TJsonRead.Objects(mRoot, 'outputDirs') do
      begin
        Result := Result + [ReadOutputDir(mItem)];
      end;
    finally
      mRoot.Free;
    end;
  end;
end;

function TAtlasGroupOrderReader.FixedText(const AAnswer: string): string;
var
  mRoot: TJSONObject;
begin
  Result := '';
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot <> nil then
  begin
    try
      Result := TJsonRead.Text(mRoot, 'fixedText');
    finally
      mRoot.Free;
    end;
  end;
end;

end.
