/// <summary>Befehl atlas.server.groupAffected (#565): welche Projekte einer Projektgruppe neu zu bauen sind, über den
/// Fingerabdruck jedes Projekts in Gruppenreihenfolge.</summary>
/// <remarks>
/// Der Server liest die .groupproj samt Packages, fragt für jedes Projekt den Fingerabdruck
/// (Lsp.Providers.BuildFingerprint, mode check) und wählt mit Atlas.Common.Projects.GroupAffected die betroffenen
/// Projekte in Bau-Reihenfolge.
/// Argument: [{"groupFile": Pfad oder URI, "compiler": "37.0", "projects": [{"file", "config", "platform"}]
/// (Konfiguration und Plattform je Projekt, wie die IDE sie eingestellt hat)}]. Antwort:
///   { group, total: Zahl der Projekte, affected: [{ file, include, name, reason: "units" | "options" | "never" |
///     "dependsOn", detail }], pending: [Name] (Index noch nicht fertig, nicht bewertet) }
/// Der Befehl wartet nie auf den Index.</remarks>
unit Lsp.Adapters.GroupAffected;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.GroupOrder,
  Atlas.Common.Projects.GroupAffected,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Fragt den Fingerabdruck eines Projekts (mode check); der Aufrufer übernimmt das Objekt.</summary>
  TLspAffectedCheck = reference to function(const AProject, AConfig, APlatform,
    ACompiler: string): TJSONObject;

  TLspGroupAffected = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.groupAffected';
  private
    FCheck: TLspAffectedCheck;
    FReadText: TGroupReadText;
    /// <summary>Projekte der Gruppe AGroup aus der .groupproj; EJsonRpcError (InvalidParams), wenn die Datei fehlt oder
    /// nicht lesbar ist.</summary>
    function MembersOf(const AGroup: string): TArray<TGroupMember>;
    /// <summary>Eingabe für ein Projekt: Stand und betroffene Units aus der Fingerabdruck-Prüfung; Fehler der Prüfung
    /// ergeben einen unbekannten Stand.</summary>
    function InputOf(const AMember: TGroupMember; const AConfig, APlatform, ACompiler: string): TAffectedInput;
  public
    /// <summary>Befehl mit ACheck (Fingerabdruck eines Projekts) und AReadText (Dateien lesen).</summary>
    constructor Create(const ACheck: TLspAffectedCheck; const AReadText: TGroupReadText);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlender oder unlesbarer Gruppe. Der Aufrufer
    /// übernimmt das Objekt.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TLspGroupAffectedText = (NoGroup, NotReadable);

const
  cTexts: array[TLspGroupAffectedText] of TAtlasText = (
    (De: 'Es wurde keine Projektgruppe angegeben.'; En: 'No project group was given.'),
    (De: 'Die Projektgruppe %s ist nicht lesbar.'; En: 'The project group %s cannot be read.'));

{$SCOPEDENUMS OFF}

const
  cReasonNames: array[TAffectedReason] of string = ('units', 'options', 'never', 'dependsOn');

type
  /// <summary>Konfiguration und Plattform eines Projekts aus den Argumenten.</summary>
  TTarget = record
    FileName: string;
    Config: string;
    Platform: string;
  end;

function TargetsOf(AOptions: TJSONObject): TArray<TTarget>;
var
  mItem: TJSONObject;
  mTarget: TTarget;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AOptions, 'projects') do
  begin
    mTarget.FileName := TProjectPaths.Normalize(TDocumentUris.PathOrSelf(TJsonRead.Text(mItem, 'file')));
    mTarget.Config := TJsonRead.Text(mItem, 'config');
    mTarget.Platform := TJsonRead.Text(mItem, 'platform');
    Result := Result + [mTarget];
  end;
end;

function TargetOf(const ATargets: TArray<TTarget>; const AFileName: string): TTarget;
var
  mTarget: TTarget;
begin
  Result := Default(TTarget);
  for mTarget in ATargets do
  begin
    if TPathKeys.Same(mTarget.FileName, TProjectPaths.Normalize(AFileName)) then
    begin
      Result := mTarget;
    end;
  end;
end;

/// <summary>Stand eines Projekts aus der Antwort des Fingerabdrucks.</summary>
function StateOf(AAnswer: TJSONObject; out AUnits: TArray<string>): TAffectedState;
begin
  AUnits := nil;
  if (AAnswer = nil) or TJsonRead.Flag(AAnswer, 'pending') then
  begin
    Result := TAffectedState.Pending;
  end
  else if not TJsonRead.Flag(AAnswer, 'known') then
  begin
    Result := TAffectedState.NeverBuilt;
  end
  else if SameText(TJsonRead.Text(AAnswer, 'scope'), 'all') then
  begin
    Result := TAffectedState.OptionsChanged;
  end
  else if SameText(TJsonRead.Text(AAnswer, 'scope'), 'units') then
  begin
    Result := TAffectedState.UnitsChanged;
    AUnits := TJsonRead.Strings(AAnswer, 'units');
  end
  else
  begin
    Result := TAffectedState.Unchanged;
  end;
end;

function AffectedJson(const AProject: TAffectedProject): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AProject.FileName);
  Result.AddPair('include', AProject.Include);
  Result.AddPair('name', AProject.Name);
  Result.AddPair('reason', cReasonNames[AProject.Reason]);
  Result.AddPair('detail', AProject.Detail);
end;

{ TLspGroupAffected }

constructor TLspGroupAffected.Create(const ACheck: TLspAffectedCheck; const AReadText: TGroupReadText);
begin
  inherited Create;
  FCheck := ACheck;
  FReadText := AReadText;
end;

procedure TLspGroupAffected.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspGroupAffected.MembersOf(const AGroup: string): TArray<TGroupMember>;
var
  mText: string;
begin
  if not FReadText(AGroup, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspGroupAffectedText.NotReadable].Fmt([AGroup]));
  end;
  try
    Result := TGroupOrder.Load(AGroup, FReadText);
  except
    on E: EProjectError do
    begin
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
    end;
  end;
end;

function TLspGroupAffected.InputOf(const AMember: TGroupMember; const AConfig, APlatform,
  ACompiler: string): TAffectedInput;
var
  mAnswer: TJSONObject;
begin
  Result := Default(TAffectedInput);
  Result.Member := AMember;
  try
    mAnswer := FCheck(AMember.FileName, AConfig, APlatform, ACompiler);
  except
    on EJsonRpcError do
    begin
      mAnswer := nil;
    end;
  end;
  try
    Result.State := StateOf(mAnswer, Result.Units);
  finally
    mAnswer.Free;
  end;
end;

function TLspGroupAffected.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
  mOptions: TJSONObject;
  mGroup, mCompiler: string;
  mMembers: TArray<TGroupMember>;
  mTargets: TArray<TTarget>;
  mInputs: TArray<TAffectedInput>;
  mTarget: TTarget;
  mAffected: TJSONArray;
  mProject: TAffectedProject;
  mIndex: Integer;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mGroup := TDocumentUris.PathOrSelf(TJsonRead.Text(mOptions, 'groupFile'));
  if mGroup = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspGroupAffectedText.NoGroup].Text);
  end;
  mMembers := MembersOf(mGroup);
  mCompiler := TJsonRead.Text(mOptions, 'compiler');
  mTargets := TargetsOf(mOptions);
  SetLength(mInputs, Length(mMembers));
  for mIndex := 0 to High(mMembers) do
  begin
    mTarget := TargetOf(mTargets, mMembers[mIndex].FileName);
    mInputs[mIndex] := InputOf(mMembers[mIndex], mTarget.Config, mTarget.Platform, mCompiler);
  end;
  mAffected := TJSONArray.Create;
  for mProject in TGroupAffected.Select(mInputs) do
  begin
    mAffected.AddElement(AffectedJson(mProject));
  end;
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  mAnswer.AddPair('group', mGroup);
  mAnswer.AddPair('total', TJSONNumber.Create(Length(mMembers)));
  mAnswer.AddPair('affected', mAffected);
  mAnswer.AddPair('pending', TJsonBuild.Strings(TGroupAffected.PendingNames(mInputs)));
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.GroupAffected', cTexts);

end.
