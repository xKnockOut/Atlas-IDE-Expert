unit Lsp.GroupOrder;

// Befehl atlas.server.groupOrder (#557): prüft die Kompilierreihenfolge einer Projektgruppe und trägt auf Wunsch
// Abhängigkeiten in den Text der .groupproj ein. Das Plugin liest die Dateien nicht selbst und schreibt die Gruppe
// nur nach Rückfrage. Argument: [{"groupFile": Pfad oder URI, "apply": [{"project": Include, "dependency":
// Include}, …]}]; project und dependency sind Einträge Include der .groupproj. Antwort:
//   { group, members: [{ include, file, name }],
//     findings: [{ kind: "wrongOrder" | "cycle", project, package, projectName, packageName, projectInclude,
//                  packageInclude, cycle: [Name] }],
//     applied: Zahl der eingetragenen Abhängigkeiten, fixedText: neuer Text der .groupproj (nur bei applied > 0) }
// Die Logik liegt in Atlas.Common.Projects.GroupOrder.

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.GroupOrder;

type
  TLspGroupOrder = class
  public const
    cCommand = 'atlas.server.groupOrder';
  public
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlender Gruppe oder ungültigem XML. Der
    /// Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AReadText: TGroupReadText): TJSONObject; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspGroupOrderText = (NoGroup, NotReadable);

const
  cTexts: array[TLspGroupOrderText] of TAtlasText = (
    (De: 'Es wurde keine Projektgruppe angegeben.'; En: 'No project group was given.'),
    (De: 'Die Projektgruppe %s ist nicht lesbar.'; En: 'The project group %s cannot be read.'));

{$SCOPEDENUMS OFF}

const
  cKindNames: array[TGroupOrderKind] of string = ('wrongOrder', 'cycle');

function MemberOf(const AMembers: TArray<TGroupMember>; const AFileName: string): TGroupMember;
var
  mMember: TGroupMember;
begin
  Result := Default(TGroupMember);
  for mMember in AMembers do
  begin
    if SameText(TProjectPaths.Normalize(mMember.FileName), TProjectPaths.Normalize(AFileName)) then
    begin
      Result := mMember;
    end;
  end;
end;

function MembersJson(const AMembers: TArray<TGroupMember>): TJSONArray;
var
  mMember: TGroupMember;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mMember in AMembers do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('include', mMember.Include);
    mItem.AddPair('file', mMember.FileName);
    mItem.AddPair('name', TProjectPaths.BaseName(mMember.FileName));
    Result.AddElement(mItem);
  end;
end;

function FindingJson(const AFinding: TGroupOrderFinding; const AMembers: TArray<TGroupMember>): TJSONObject;
var
  mFile: string;
  mNames: TArray<string>;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', cKindNames[AFinding.Kind]);
  Result.AddPair('project', AFinding.Project);
  Result.AddPair('package', AFinding.Package);
  Result.AddPair('projectName', TProjectPaths.BaseName(AFinding.Project));
  Result.AddPair('packageName', TProjectPaths.BaseName(AFinding.Package));
  Result.AddPair('projectInclude', MemberOf(AMembers, AFinding.Project).Include);
  Result.AddPair('packageInclude', MemberOf(AMembers, AFinding.Package).Include);
  mNames := nil;
  for mFile in AFinding.Cycle do
  begin
    mNames := mNames + [TProjectPaths.BaseName(mFile)];
  end;
  Result.AddPair('cycle', TJsonBuild.Strings(mNames));
end;

/// <summary>Trägt die Abhängigkeiten aus apply in AText ein; Ergebnis = Zahl der eingetragenen.</summary>
function ApplyAll(AOptions: TJSONObject; var AText: string): Integer;
var
  mItem: TJSONObject;
begin
  Result := 0;
  for mItem in TJsonRead.Objects(AOptions, 'apply') do
  begin
    if TGroupOrder.AddDependency(AText, TJsonRead.Text(mItem, 'project'), TJsonRead.Text(mItem, 'dependency')) then
    begin
      Inc(Result);
    end;
  end;
end;

{ TLspGroupOrder }

class function TLspGroupOrder.Run(const AArguments: TJSONArray; const AReadText: TGroupReadText): TJSONObject;
var
  mOptions: TJSONObject;
  mGroup, mText: string;
  mMembers: TArray<TGroupMember>;
  mFindings: TJSONArray;
  mFinding: TGroupOrderFinding;
  mApplied: Integer;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mGroup := TDocumentUris.PathOrSelf(TJsonRead.Text(mOptions, 'groupFile'));
  if mGroup = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspGroupOrderText.NoGroup].Text);
  end;
  if not AReadText(mGroup, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspGroupOrderText.NotReadable].Fmt([mGroup]));
  end;
  try
    mMembers := TGroupOrder.Load(mGroup, AReadText);
    mApplied := ApplyAll(mOptions, mText);
  except
    on E: EProjectError do
    begin
      raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message);
    end;
  end;
  mFindings := TJSONArray.Create;
  for mFinding in TGroupOrder.Check(mMembers) do
  begin
    mFindings.AddElement(FindingJson(mFinding, mMembers));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('group', mGroup);
  Result.AddPair('members', MembersJson(mMembers));
  Result.AddPair('findings', mFindings);
  Result.AddPair('applied', TJSONNumber.Create(mApplied));
  if mApplied > 0 then
  begin
    Result.AddPair('fixedText', mText);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.GroupOrder', cTexts);

end.
