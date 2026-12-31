/// <summary>Logik des Fensters „Unit aufteilen“ ohne VCL: Antwort lesen, Argumente bauen, Zuordnung ändern und
/// prüfen.</summary>
/// <remarks>
/// Logik des Fensters „Unit aufteilen“ (#2154, Stufe 2): Antwort von atlas.server.splitUnit lesen, Argumente bauen,
/// Mitglieder verschieben, Gruppen anlegen und umbenennen und prüfen, ob sich die Zuordnung anwenden lässt. Ohne VCL;
/// das Fenster erreicht sie über IAtlasUnitSplitProtocol (Atlas.IDE.Analysis.UnitSplit.Providers.Protocol).</remarks>
unit Atlas.IDE.Analysis.UnitSplit.Internals.Model;

interface

uses
  Atlas.IDE.Analysis.UnitSplit.Contract;

type
  TAtlasUnitSplitRules = class
  public
    /// <summary>Argumente für atlas.server.splitUnit zu AUri; mit AWithGroups samt der Gruppen aus AModel.</summary>
    class function Arguments(const AUri: string; const AModel: TAtlasUnitSplitModel; AWithGroups: Boolean): string;
      static;
    /// <summary>Liest die Antwort von atlas.server.splitUnit; False ohne Liste "groups".</summary>
    class function Parse(const AAnswer: string; out AModel: TAtlasUnitSplitModel): Boolean; static;
    /// <summary>Verschiebt das Mitglied AName in die Gruppe AGroup; ungültige Angaben ändern nichts.</summary>
    class procedure MoveMember(var AModel: TAtlasUnitSplitModel; const AName: string; AGroup: Integer); static;
    /// <summary>Legt eine leere Gruppe mit freiem Namen an und liefert ihren Index.</summary>
    class function AddGroup(var AModel: TAtlasUnitSplitModel): Integer; static;
    /// <summary>Benennt die Gruppe AGroup um (getrimmt); ungültige Indizes ändern nichts.</summary>
    class procedure RenameGroup(var AModel: TAtlasUnitSplitModel; AGroup: Integer; const AUnitName: string); static;
    /// <summary>Erster Grund gegen das Anwenden; AGroup = betroffene Gruppe oder -1.</summary>
    class function Problem(const AModel: TAtlasUnitSplitModel; out AGroup: Integer): TAtlasUnitSplitProblem; static;
    /// <summary>Gültiger Unit-Name: Bezeichner, durch Punkte getrennt.</summary>
    class function IsUnitName(const AName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json;

const
  /// <summary>Name einer neuen Gruppe: Unit plus Teil und Nummer.</summary>
  cNewGroupSuffix = '.Part';

function ReadDeclarations(ARoot: TJSONObject): TArray<TAtlasUnitSplitDeclaration>;
var
  mItem: TJSONObject;
  mDeclaration: TAtlasUnitSplitDeclaration;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'declarations') do
  begin
    mDeclaration := Default(TAtlasUnitSplitDeclaration);
    mDeclaration.Name := TJsonRead.Text(mItem, 'name');
    mDeclaration.Lines := TJsonRead.Int(mItem, 'lines');
    mDeclaration.InInterface := TJsonRead.Flag(mItem, 'interface');
    mDeclaration.IsType := TJsonRead.Flag(mItem, 'type');
    Result := Result + [mDeclaration];
  end;
end;

function ReadUses(AGroup: TJSONObject): TArray<TAtlasUnitSplitUse>;
var
  mItem: TJSONObject;
  mUse: TAtlasUnitSplitUse;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AGroup, 'uses') do
  begin
    mUse := Default(TAtlasUnitSplitUse);
    mUse.UnitName := TJsonRead.Text(mItem, 'unit');
    mUse.InInterface := TJsonRead.Flag(mItem, 'interface');
    mUse.Names := TJsonRead.Strings(mItem, 'names');
    Result := Result + [mUse];
  end;
end;

function ReadGroups(ARoot: TJSONObject): TArray<TAtlasUnitSplitGroup>;
var
  mItem: TJSONObject;
  mGroup: TAtlasUnitSplitGroup;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'groups') do
  begin
    mGroup := Default(TAtlasUnitSplitGroup);
    mGroup.UnitName := TJsonRead.Text(mItem, 'unit');
    mGroup.Keeps := TJsonRead.Flag(mItem, 'keeps');
    mGroup.Shared := TJsonRead.Flag(mItem, 'shared');
    mGroup.OnCycle := TJsonRead.Flag(mItem, 'onCycle');
    mGroup.Lines := TJsonRead.Int(mItem, 'lines');
    mGroup.Members := TJsonRead.Strings(mItem, 'members');
    mGroup.ToInterface := TJsonRead.Strings(mItem, 'toInterface');
    mGroup.Uses_ := ReadUses(mItem);
    Result := Result + [mGroup];
  end;
end;

/// <summary>Zeilen der Gruppe aus den Deklarationen ihrer Mitglieder.</summary>
function GroupLines(const AModel: TAtlasUnitSplitModel; AGroup: Integer): Integer;
var
  mName: string;
begin
  Result := 0;
  for mName in AModel.Groups[AGroup].Members do
  begin
    Inc(Result, AModel.LinesOf(mName));
  end;
end;

{ TAtlasUnitSplitRules }

class function TAtlasUnitSplitRules.Arguments(const AUri: string; const AModel: TAtlasUnitSplitModel;
  AWithGroups: Boolean): string;
var
  mArguments: TJSONArray;
  mOptions, mItem: TJSONObject;
  mGroups: TJSONArray;
  mGroup: TAtlasUnitSplitGroup;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AUri);
    if AWithGroups then
    begin
      mGroups := TJSONArray.Create;
      for mGroup in AModel.Groups do
      begin
        mItem := TJSONObject.Create;
        mItem.AddPair('unit', mGroup.UnitName);
        mItem.AddPair('members', TJsonBuild.Strings(mGroup.Members));
        mGroups.AddElement(mItem);
      end;
      mOptions := TJSONObject.Create;
      mOptions.AddPair('groups', mGroups);
      mArguments.AddElement(mOptions);
    end;
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasUnitSplitRules.Parse(const AAnswer: string; out AModel: TAtlasUnitSplitModel): Boolean;
var
  mRoot: TJSONObject;
begin
  AModel := Default(TAtlasUnitSplitModel);
  mRoot := TJsonRead.ParseObject(AAnswer);
  try
    Result := (mRoot <> nil) and (mRoot.GetValue('groups') is TJSONArray);
    if not Result then
    begin
      Exit;
    end;
    AModel.UnitName := TJsonRead.Text(mRoot, 'unit');
    AModel.Lines := TJsonRead.Int(mRoot, 'lines');
    AModel.MaxLines := TJsonRead.Int(mRoot, 'maxLines');
    AModel.Declarations := ReadDeclarations(mRoot);
    AModel.Groups := ReadGroups(mRoot);
    AModel.MemberVisibility := TJsonRead.Strings(mRoot, 'memberVisibility');
    AModel.WidelyUsed := TJsonRead.Strings(mRoot, 'widelyUsed');
  finally
    mRoot.Free;
  end;
end;

class procedure TAtlasUnitSplitRules.MoveMember(var AModel: TAtlasUnitSplitModel; const AName: string;
  AGroup: Integer);
var
  mFrom, mIndex: Integer;
  mMembers: TArray<string>;
begin
  mFrom := AModel.GroupOf(AName);
  if (mFrom < 0) or (mFrom = AGroup) or (AGroup < 0) or (AGroup > High(AModel.Groups)) then
  begin
    Exit;
  end;
  mMembers := nil;
  for mIndex := 0 to High(AModel.Groups[mFrom].Members) do
  begin
    if not SameText(AModel.Groups[mFrom].Members[mIndex], AName) then
    begin
      mMembers := mMembers + [AModel.Groups[mFrom].Members[mIndex]];
    end;
  end;
  AModel.Groups[mFrom].Members := mMembers;
  AModel.Groups[AGroup].Members := AModel.Groups[AGroup].Members + [AName];
  AModel.Groups[mFrom].Lines := GroupLines(AModel, mFrom);
  AModel.Groups[AGroup].Lines := GroupLines(AModel, AGroup);
end;

class function TAtlasUnitSplitRules.AddGroup(var AModel: TAtlasUnitSplitModel): Integer;
var
  mNumber, mGroup: Integer;
  mName: string;
  mFree: Boolean;
begin
  mNumber := Length(AModel.Groups);
  repeat
    mName := AModel.UnitName + cNewGroupSuffix + IntToStr(mNumber);
    mFree := True;
    for mGroup := 0 to High(AModel.Groups) do
    begin
      mFree := mFree and not SameText(AModel.Groups[mGroup].UnitName, mName);
    end;
    Inc(mNumber);
  until mFree;
  Result := Length(AModel.Groups);
  SetLength(AModel.Groups, Result + 1);
  AModel.Groups[Result] := Default(TAtlasUnitSplitGroup);
  AModel.Groups[Result].UnitName := mName;
end;

class procedure TAtlasUnitSplitRules.RenameGroup(var AModel: TAtlasUnitSplitModel; AGroup: Integer;
  const AUnitName: string);
begin
  if (AGroup >= 0) and (AGroup <= High(AModel.Groups)) then
  begin
    AModel.Groups[AGroup].UnitName := Trim(AUnitName);
  end;
end;

class function TAtlasUnitSplitRules.IsUnitName(const AName: string): Boolean;
var
  mPart: string;
begin
  Result := AName <> '';
  for mPart in AName.Split(['.']) do
  begin
    Result := Result and IsValidIdent(mPart);
  end;
end;

/// <summary>Erster Fehler im Namen einer Gruppe mit Mitgliedern.</summary>
function NameProblem(const AModel: TAtlasUnitSplitModel; out AGroup: Integer): TAtlasUnitSplitProblem;
var
  mGroup, mOther: Integer;
begin
  AGroup := -1;
  Result := TAtlasUnitSplitProblem.None;
  for mGroup := 0 to High(AModel.Groups) do
  begin
    if Length(AModel.Groups[mGroup].Members) = 0 then
    begin
      Continue;
    end;
    AGroup := mGroup;
    if AModel.Groups[mGroup].UnitName = '' then
    begin
      Exit(TAtlasUnitSplitProblem.EmptyName);
    end;
    if not TAtlasUnitSplitRules.IsUnitName(AModel.Groups[mGroup].UnitName) then
    begin
      Exit(TAtlasUnitSplitProblem.BadName);
    end;
    for mOther := 0 to mGroup - 1 do
    begin
      if (Length(AModel.Groups[mOther].Members) > 0) and
        SameText(AModel.Groups[mOther].UnitName, AModel.Groups[mGroup].UnitName) then
      begin
        Exit(TAtlasUnitSplitProblem.DuplicateName);
      end;
    end;
  end;
  AGroup := -1;
end;

class function TAtlasUnitSplitRules.Problem(const AModel: TAtlasUnitSplitModel;
  out AGroup: Integer): TAtlasUnitSplitProblem;
var
  mFilled, mGroup: Integer;
  mKeeper: Boolean;
begin
  mFilled := 0;
  mKeeper := False;
  for mGroup := 0 to High(AModel.Groups) do
  begin
    if Length(AModel.Groups[mGroup].Members) > 0 then
    begin
      Inc(mFilled);
      mKeeper := mKeeper or SameText(AModel.Groups[mGroup].UnitName, AModel.UnitName);
    end;
  end;
  AGroup := -1;
  if mFilled < 2 then
  begin
    Exit(TAtlasUnitSplitProblem.Single);
  end;
  Result := NameProblem(AModel, AGroup);
  if Result <> TAtlasUnitSplitProblem.None then
  begin
    Exit;
  end;
  if not mKeeper then
  begin
    Exit(TAtlasUnitSplitProblem.KeeperRenamed);
  end;
  for mGroup := 0 to High(AModel.Groups) do
  begin
    if AModel.Groups[mGroup].OnCycle then
    begin
      AGroup := mGroup;
      Exit(TAtlasUnitSplitProblem.Cycle);
    end;
  end;
end;

end.
