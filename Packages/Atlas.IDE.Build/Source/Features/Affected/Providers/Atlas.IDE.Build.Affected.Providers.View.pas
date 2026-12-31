/// <summary>Kern von „Betroffene bauen“ ohne VCL und Open Tools API: baut die Argumente des Serverbefehls und liest
/// seine Antwort.</summary>
/// <remarks>
/// „Betroffene bauen“ (#565), Kern ohne VCL und Open Tools API: TAtlasAffectedReader baut die Argumente von
/// atlas.server.groupAffected und liest die Antwort (betroffene Projekte mit Grund, noch nicht beurteilte Projekte,
/// Zahl der Projekte der Gruppe).</remarks>
unit Atlas.IDE.Build.Affected.Providers.View;

interface

uses
  Atlas.IDE.Build.Affected.Contract;

type
  TAtlasAffectedReader = class(TInterfacedObject, IAtlasAffectedLogic)
  public
    /// <inheritdoc/>
    function Arguments(const AGroup, ACompiler, ATargets: string): string;
    /// <inheritdoc/>
    function Read(const AText: string; out AAnswer: TAtlasAffectedAnswer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

/// <summary>Grund nach dem Namen im JSON; unbekannte Namen zählen als geänderte Units.</summary>
function ReasonOf(const AName: string): TAtlasAffectedReason;
begin
  if SameText(AName, 'options') then
  begin
    Result := TAtlasAffectedReason.OptionsChanged;
  end
  else if SameText(AName, 'never') then
  begin
    Result := TAtlasAffectedReason.NeverBuilt;
  end
  else if SameText(AName, 'dependsOn') then
  begin
    Result := TAtlasAffectedReason.DependsOn;
  end
  else
  begin
    Result := TAtlasAffectedReason.UnitsChanged;
  end;
end;

/// <summary>Die betroffenen Projekte aus der Antwort ARoot; leer ohne.</summary>
function ReadProjects(ARoot: TJSONObject): TArray<TAtlasAffectedProject>;
var
  mItem: TJSONObject;
  mProject: TAtlasAffectedProject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'affected') do
  begin
    mProject.FileName := TJsonRead.Text(mItem, 'file');
    mProject.Name := TJsonRead.Text(mItem, 'name');
    mProject.Reason := ReasonOf(TJsonRead.Text(mItem, 'reason'));
    mProject.Detail := TJsonRead.Text(mItem, 'detail');
    Result := Result + [mProject];
  end;
end;

{ TAtlasAffectedReader }

function TAtlasAffectedReader.Arguments(const AGroup, ACompiler, ATargets: string): string;
begin
  Result := '[{"groupFile":' + TJsonText.Quote(AGroup) + ',"compiler":' + TJsonText.Quote(ACompiler) +
    ',"projects":' + ATargets + '}]';
end;

function TAtlasAffectedReader.Read(const AText: string; out AAnswer: TAtlasAffectedAnswer): Boolean;
var
  mRoot: TJSONObject;
begin
  AAnswer := Default(TAtlasAffectedAnswer);
  mRoot := TJsonRead.ParseObject(AText);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    AAnswer.Projects := ReadProjects(mRoot);
    AAnswer.Pending := TJsonRead.Strings(mRoot, 'pending');
    AAnswer.Total := TJsonRead.Int(mRoot, 'total');
  finally
    mRoot.Free;
  end;
end;

end.
