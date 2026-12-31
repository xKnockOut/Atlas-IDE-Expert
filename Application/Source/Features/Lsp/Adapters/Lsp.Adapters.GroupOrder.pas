/// <summary>Befehl atlas.server.groupOrder (#557): prüft die Kompilierreihenfolge einer Projektgruppe und trägt auf
/// Wunsch fehlende Abhängigkeiten in die .groupproj ein.</summary>
/// <remarks>
/// Befehl atlas.server.groupOrder (#557): prüft die Kompilierreihenfolge einer Projektgruppe und trägt auf Wunsch
/// Abhängigkeiten in den Text der .groupproj ein. Das Plugin liest die Dateien nicht selbst und schreibt die Gruppe
/// nur nach Rückfrage. Argument: [{"groupFile": Pfad oder URI, "apply": [{"project": Include, "dependency":
/// Include}, …], "outputDirs": true}]; project und dependency sind Einträge Include der .groupproj. Antwort:
///   { group, members: [{ include, file, name }],
///     findings: [{ kind: "wrongOrder" | "cycle", project, package, projectName, packageName, projectInclude,
///                  packageInclude, cycle: [Name] }],
///     outputDirs (nur mit "outputDirs": true, #562): [{ kind: "sharedDcu" | "sharedFile", target,
///                  a: { project, projectName, config, platform }, b: { … },
///                  differences: [{ kind: "defines" | "platform" | "switch", name, valueA, valueB,
///                                  onlyA: [Symbol], onlyB: [Symbol] }] }],
///     applied: Zahl der eingetragenen Abhängigkeiten, fixedText: neuer Text der .groupproj (nur bei applied &gt; 0) }
/// Die Logik liegt in Atlas.Common.Projects.GroupOrder.</remarks>
unit Lsp.Adapters.GroupOrder;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.GroupOrder,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspGroupOrder = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.groupOrder';
  private
    FReadText: TGroupReadText;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Liest die Gruppe und ihre Projekte über AReadText.</summary>
    constructor Create(const AReadText: TGroupReadText);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlender Gruppe oder ungültigem XML. Der
    /// Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AReadText: TGroupReadText): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.OutputDirs,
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
  cOutputKindNames: array[TOutputDirKind] of string = ('sharedDcu', 'sharedFile');
  cDifferenceNames: array[TOutputDirDifferenceKind] of string = ('defines', 'platform', 'switch');

function MemberOf(const AMembers: TArray<TGroupMember>; const AFileName: string): TGroupMember;
var
  mMember: TGroupMember;
begin
  Result := Default(TGroupMember);
  for mMember in AMembers do
  begin
    if TProjectPaths.Same(mMember.FileName, AFileName) then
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

function SideJson(const ASide: TOutputDirSide): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', ASide.Project);
  Result.AddPair('projectName', TProjectPaths.BaseName(ASide.Project));
  Result.AddPair('config', ASide.Config);
  Result.AddPair('platform', ASide.Platform);
end;

function DifferenceJson(const ADifference: TOutputDirDifference): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', cDifferenceNames[ADifference.Kind]);
  Result.AddPair('name', ADifference.Name);
  Result.AddPair('valueA', ADifference.ValueA);
  Result.AddPair('valueB', ADifference.ValueB);
  Result.AddPair('onlyA', TJsonBuild.Strings(ADifference.OnlyA));
  Result.AddPair('onlyB', TJsonBuild.Strings(ADifference.OnlyB));
end;

function OutputDirsJson(const AMembers: TArray<TGroupMember>; const AReadText: TGroupReadText): TJSONArray;
var
  mFinding: TOutputDirFinding;
  mItem: TJSONObject;
  mDifferences: TJSONArray;
  mDifference: TOutputDirDifference;
begin
  Result := TJSONArray.Create;
  for mFinding in TOutputDirs.Check(AMembers, AReadText) do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('kind', cOutputKindNames[mFinding.Kind]);
    mItem.AddPair('target', mFinding.Target);
    mItem.AddPair('a', SideJson(mFinding.A));
    mItem.AddPair('b', SideJson(mFinding.B));
    mDifferences := TJSONArray.Create;
    for mDifference in mFinding.Differences do
    begin
      mDifferences.AddElement(DifferenceJson(mDifference));
    end;
    mItem.AddPair('differences', mDifferences);
    Result.AddElement(mItem);
  end;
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

constructor TLspGroupOrder.Create(const AReadText: TGroupReadText);
begin
  inherited Create;
  FReadText := AReadText;
end;

function TLspGroupOrder.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments, FReadText);
end;

procedure TLspGroupOrder.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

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
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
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
  if TJsonRead.Flag(mOptions, 'outputDirs') then
  begin
    Result.AddPair('outputDirs', OutputDirsJson(mMembers, AReadText));
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.GroupOrder', cTexts);

end.
