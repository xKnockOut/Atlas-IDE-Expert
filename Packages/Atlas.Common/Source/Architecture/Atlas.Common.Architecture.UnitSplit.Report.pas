/// <summary>Bericht zu „Unit aufteilen“ (#2154) für split_unit als Markdown oder JSON.</summary>
/// <remarks>
/// Bericht zu „Unit aufteilen“ (#2154) für split_unit: Markdown für das Sprachmodell oder JSON.
///
/// Markdown: Kopfzeile (Zeilen, Knoten, Gruppen, Grenze), Tabelle der Gruppen (Unit, bleibt/neu, Zeilen,
/// Mitglieder), uses zwischen den Gruppen, Sichtbarkeit (Deklarationen ins interface, private Mitglieder) und
/// Hinweise (Zyklen verschmolzen, Rückkanten, Internals-Vorschlag, Gruppen über der Grenze, Nacharbeit).
/// JSON: {"unit", "lines", "maxLines", "nodes", "mergedForCycles", "backEdges", "memberVisibility": [...],
/// "widelyUsed": [...], "declarations": [{"name", "lines", "interface", "type"}],
/// "groups": [{"unit", "keeps", "shared", "onCycle", "lines", "members": [...], "toInterface": [...],
/// "uses": [{"unit", "interface", "names": [...]}]}]}.</remarks>
unit Atlas.Common.Architecture.UnitSplit.Report;

interface

uses
  System.JSON,
  Atlas.Common.Architecture.UnitSplit;

type
  TUnitSplitReport = class
  public const
    /// <summary>Höchstens so viele Mitglieder je Gruppe in der Tabelle, der Rest als „… und N weitere“.
    /// </summary>
    cMaxMembers = 12;
  public
    /// <summary>Vorschlag als Markdown: Kopf mit Zahlen, Tabelle der Gruppen, uses und Sichtbarkeit; ein Satz, wenn die
    /// Unit keine Deklarationen hat.</summary>
    class function Markdown(const AProposal: TUnitSplitProposal): string; static;
    /// <summary>Vorschlag als JSON-Text.</summary>
    class function Json(const AProposal: TUnitSplitProposal): string; static;
    /// <summary>Wie Json als Objekt; der Aufrufer übernimmt es.</summary>
    class function JsonObject(const AProposal: TUnitSplitProposal): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TUnitSplitText = (Header, NoDeclarations, Within, TableHead, Keeps, NewUnit, More, UsesHead, UsesNone,
    VisibilityHead, ToInterface, MemberPublic, NotesHead, Merged, BackEdges, Internals, OverLimit, FollowUp,
    InterfaceKind, ImplementationKind);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TUnitSplitText] of TAtlasText = (
    (De: '%s · %d Codezeilen · %d Deklarationen → %d Units (Grenze %d Codezeilen)';
    En: '%s · %d code lines · %d declarations → %d units (limit %d code lines)'),
    (De: '%s enthält keine Deklarationen, die sich aufteilen lassen.';
    En: '%s contains no declarations that can be split.'),
    (De: 'Die Unit liegt unter der Grenze; Teilen ist nicht nötig. Der Vorschlag zeigt trotzdem die Gruppen.';
    En: 'The unit is below the limit; splitting is not necessary. The proposal shows the groups anyway.'),
    (De: '| Unit | | Codezeilen | Mitglieder |'; En: '| Unit | | Code lines | Members |'),
    (De: 'bleibt'; En: 'keeps'),
    (De: 'neu'; En: 'new'),
    (De: '… und %d weitere'; En: '… and %d more'),
    (De: 'uses zwischen den neuen Units:'; En: 'uses between the new units:'),
    (De: 'Keine Kanten zwischen den Gruppen.'; En: 'No edges between the groups.'),
    (De: 'Sichtbarkeit:'; En: 'Visibility:'),
    (De: '- %s: ins interface: %s'; En: '- %s: move to interface: %s'),
    (De: '- vermutlich public nötig (private/protected, von einer anderen Gruppe verwendet): %s';
    En: '- probably needs to become public (private/protected, used by another group): %s'),
    (De: 'Hinweise:'; En: 'Notes:'),
    (De: '- %d Gruppen wegen Zyklen im interface verschmolzen.';
    En: '- %d groups merged because of cycles in the interface.'),
    (De: '- %d Gruppenpaare verwenden sich gegenseitig, nur über uses im implementation-Teil (erlaubt).';
    En: '- %d pairs of groups use each other, only via uses in the implementation section (allowed).'),
    (De: '- %s braucht %d Deklarationen im interface: eine Unit %s.Internals für diese gemeinsamen Teile erwägen.';
    En: '- %s needs %d declarations in the interface: consider a unit %s.Internals for these shared parts.'),
    (De: '- %s bleibt mit %d Codezeilen über der Grenze: dort fehlt ein Schnitt zwischen Deklarationen (Klasse ' +
    'eventuell selbst zu groß).';
    En: '- %s stays above the limit with %d code lines: there is no cut between declarations (the class itself may ' +
    'be too large).'),
    (De: '- Die neuen Units übernehmen die uses der Ausgangsunit (ungenutzte danach entfernen); dazu .dpk/.dpr, ' +
    '.dproj (DCCReference), Testunit und Unit-Zuordnung. Verschieben: refactor mit moveClass bzw. moveMember.';
    En: '- The new units take over the uses of the original unit (remove unused ones afterwards); plus .dpk/.dpr, ' +
    '.dproj (DCCReference), test unit and unit assignment. Moving: refactor with moveClass or moveMember.'),
    (De: 'interface'; En: 'interface'),
    (De: 'implementation'; En: 'implementation'));

function MemberList(const AMembers: TArray<string>): string;
var
  mShown: TArray<string>;
begin
  if Length(AMembers) <= TUnitSplitReport.cMaxMembers then
  begin
    Exit(string.Join(', ', AMembers));
  end;
  mShown := Copy(AMembers, 0, TUnitSplitReport.cMaxMembers);
  Result := string.Join(', ', mShown) + ' ' +
    cTexts[TUnitSplitText.More].Fmt([Length(AMembers) - TUnitSplitReport.cMaxMembers]);
end;

procedure AddTable(ALines: TStrings; const AProposal: TUnitSplitProposal);
var
  mGroup: TUnitSplitGroup;
  mState: string;
begin
  ALines.Add(cTexts[TUnitSplitText.TableHead].Text);
  ALines.Add('|---|---|---|---|');
  for mGroup in AProposal.Groups do
  begin
    if mGroup.Keeps then
    begin
      mState := cTexts[TUnitSplitText.Keeps].Text;
    end
    else
    begin
      mState := cTexts[TUnitSplitText.NewUnit].Text;
    end;
    ALines.Add(Format('| %s | %s | %d | %s |', [mGroup.UnitName, mState, mGroup.Lines, MemberList(mGroup.Members)]));
  end;
end;

procedure AddUses(ALines: TStrings; const AProposal: TUnitSplitProposal);
var
  mGroup: TUnitSplitGroup;
  mUse: TUnitSplitUse;
  mKind: string;
  mAny: Boolean;
begin
  ALines.Add('');
  ALines.Add(cTexts[TUnitSplitText.UsesHead].Text);
  mAny := False;
  for mGroup in AProposal.Groups do
  begin
    for mUse in mGroup.Uses_ do
    begin
      mAny := True;
      if mUse.InInterface then
      begin
        mKind := cTexts[TUnitSplitText.InterfaceKind].Text;
      end
      else
      begin
        mKind := cTexts[TUnitSplitText.ImplementationKind].Text;
      end;
      ALines.Add(Format('- %s → %s (%s: %s)', [mGroup.UnitName, AProposal.Groups[mUse.Target].UnitName, mKind,
        MemberList(mUse.Names)]));
    end;
  end;
  if not mAny then
  begin
    ALines.Add(cTexts[TUnitSplitText.UsesNone].Text);
  end;
end;

procedure AddVisibility(ALines: TStrings; const AProposal: TUnitSplitProposal);
var
  mGroup: TUnitSplitGroup;
  mHead: Boolean;
begin
  mHead := Length(AProposal.MemberVisibility) > 0;
  for mGroup in AProposal.Groups do
  begin
    mHead := mHead or (Length(mGroup.ToInterface) > 0);
  end;
  if not mHead then
  begin
    Exit;
  end;
  ALines.Add('');
  ALines.Add(cTexts[TUnitSplitText.VisibilityHead].Text);
  for mGroup in AProposal.Groups do
  begin
    if Length(mGroup.ToInterface) > 0 then
    begin
      ALines.Add(cTexts[TUnitSplitText.ToInterface].Fmt([mGroup.UnitName, MemberList(mGroup.ToInterface)]));
    end;
  end;
  if Length(AProposal.MemberVisibility) > 0 then
  begin
    ALines.Add(cTexts[TUnitSplitText.MemberPublic].Fmt([MemberList(AProposal.MemberVisibility)]));
  end;
end;

procedure AddNotes(ALines: TStrings; const AProposal: TUnitSplitProposal);
var
  mGroup: TUnitSplitGroup;
begin
  ALines.Add('');
  ALines.Add(cTexts[TUnitSplitText.NotesHead].Text);
  if AProposal.MergedForCycles > 0 then
  begin
    ALines.Add(cTexts[TUnitSplitText.Merged].Fmt([AProposal.MergedForCycles]));
  end;
  if AProposal.BackEdges > 0 then
  begin
    ALines.Add(cTexts[TUnitSplitText.BackEdges].Fmt([AProposal.BackEdges]));
  end;
  for mGroup in AProposal.Groups do
  begin
    if not mGroup.Shared and (Length(mGroup.ToInterface) >= TUnitSplitter.cInternalsThreshold) then
    begin
      ALines.Add(cTexts[TUnitSplitText.Internals].Fmt([mGroup.UnitName, Length(mGroup.ToInterface),
        AProposal.UnitName]));
    end;
    if mGroup.Lines > AProposal.MaxLines then
    begin
      ALines.Add(cTexts[TUnitSplitText.OverLimit].Fmt([mGroup.UnitName, mGroup.Lines]));
    end;
  end;
  ALines.Add(cTexts[TUnitSplitText.FollowUp].Text);
end;

{ TUnitSplitReport }

class function TUnitSplitReport.Markdown(const AProposal: TUnitSplitProposal): string;
var
  mLines: TStringList;
begin
  if Length(AProposal.Groups) = 0 then
  begin
    Exit(cTexts[TUnitSplitText.NoDeclarations].Fmt([AProposal.UnitName]));
  end;
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TUnitSplitText.Header].Fmt([AProposal.UnitName, AProposal.TotalLines, AProposal.NodeCount,
      Length(AProposal.Groups), AProposal.MaxLines]));
    if AProposal.TotalLines <= AProposal.MaxLines then
    begin
      mLines.Add(cTexts[TUnitSplitText.Within].Text);
    end;
    mLines.Add('');
    AddTable(mLines, AProposal);
    AddUses(mLines, AProposal);
    AddVisibility(mLines, AProposal);
    AddNotes(mLines, AProposal);
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

function GroupJson(const AProposal: TUnitSplitProposal; const AGroup: TUnitSplitGroup): TJSONObject;
var
  mUses: TJSONArray;
  mUse: TUnitSplitUse;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('unit', AGroup.UnitName);
  Result.AddPair('keeps', TJSONBool.Create(AGroup.Keeps));
  Result.AddPair('shared', TJSONBool.Create(AGroup.Shared));
  Result.AddPair('onCycle', TJSONBool.Create(AGroup.OnCycle));
  Result.AddPair('lines', TJSONNumber.Create(AGroup.Lines));
  Result.AddPair('members', TJsonBuild.Strings(AGroup.Members));
  Result.AddPair('toInterface', TJsonBuild.Strings(AGroup.ToInterface));
  mUses := TJSONArray.Create;
  Result.AddPair('uses', mUses);
  for mUse in AGroup.Uses_ do
  begin
    mItem := TJSONObject.Create;
    mUses.AddElement(mItem);
    mItem.AddPair('unit', AProposal.Groups[mUse.Target].UnitName);
    mItem.AddPair('interface', TJSONBool.Create(mUse.InInterface));
    mItem.AddPair('names', TJsonBuild.Strings(mUse.Names));
  end;
end;

function NodesJson(const AProposal: TUnitSplitProposal): TJSONArray;
var
  mNode: TUnitSplitNode;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mNode in AProposal.Nodes do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('name', mNode.Name);
    mItem.AddPair('lines', TJSONNumber.Create(mNode.Lines));
    mItem.AddPair('interface', TJSONBool.Create(mNode.InInterface));
    mItem.AddPair('type', TJSONBool.Create(mNode.IsType));
  end;
end;

class function TUnitSplitReport.JsonObject(const AProposal: TUnitSplitProposal): TJSONObject;
var
  mGroups: TJSONArray;
  mGroup: TUnitSplitGroup;
begin
  Result := TJSONObject.Create;
  Result.AddPair('unit', AProposal.UnitName);
  Result.AddPair('lines', TJSONNumber.Create(AProposal.TotalLines));
  Result.AddPair('maxLines', TJSONNumber.Create(AProposal.MaxLines));
  Result.AddPair('nodes', TJSONNumber.Create(AProposal.NodeCount));
  Result.AddPair('mergedForCycles', TJSONNumber.Create(AProposal.MergedForCycles));
  Result.AddPair('backEdges', TJSONNumber.Create(AProposal.BackEdges));
  Result.AddPair('memberVisibility', TJsonBuild.Strings(AProposal.MemberVisibility));
  Result.AddPair('widelyUsed', TJsonBuild.Strings(AProposal.WidelyUsed));
  Result.AddPair('declarations', NodesJson(AProposal));
  mGroups := TJSONArray.Create;
  Result.AddPair('groups', mGroups);
  for mGroup in AProposal.Groups do
  begin
    mGroups.AddElement(GroupJson(AProposal, mGroup));
  end;
end;

class function TUnitSplitReport.Json(const AProposal: TUnitSplitProposal): string;
var
  mRoot: TJSONObject;
begin
  mRoot := JsonObject(AProposal);
  try
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Architecture.UnitSplit.Report', cTexts);

end.
