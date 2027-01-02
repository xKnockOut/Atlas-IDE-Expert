/// <summary>Schlägt beim Aufteilen einer Unit (#3851) je Gruppe eine Rolle und einen Unit-Namen nach dem Rollenkonzept
/// vor.</summary>
/// <remarks>
/// Rollenvorschlag beim Aufteilen einer Unit (#3851, Stufe B): Jede Gruppe des Vorschlags bekommt eine Rolle
/// des Rollenkonzepts und einen Unit-Namen nach Ausgabeartefakt.Feature.Rolle.Sache.
///
/// - Contract: nur Interfaces, Records, Enums (und Konstanten) im interface. Providers: Klassen, die ein
///   Interface einer Contract-Gruppe umsetzen. Hosting: Klassen von Formularen, Frames, Datenmodulen. Internals:
///   die gemeinsam genutzte Gruppe. Alles andere: Root (kein Rollenbezeichner im Namen).
/// - Importregeln eines Hosted-Features (nur das eigene Feature): Contract → Contract; Internals → Contract,
///   Internals; Providers und Root → Contract, Internals, Root; Hosting → Contract, Hosting. Braucht eine
///   Contract-Gruppe eine andere Rolle, wird sie Root (dort erlaubt); jede übrige verbotene uses-Kante ist eine
///   Warnung.
/// - Der Name behält den Teil vor dem ersten Rollenbezeichner (sonst den ganzen Namen der Unit), fügt die
///   Rolle ein und hängt die Sache an: die größte Deklaration der Gruppe ohne Präfix T/I/E. Die Gruppe, die
///   den Namen der Ausgangsunit behält, behält ihn auch hier.</remarks>
unit Mcp.Internals.UnitSplit.Roles;

interface

uses
  System.JSON,
  Atlas.Common.Pascal.DeclarationParts,
  Atlas.Common.Architecture.UnitSplit;

type
  TUnitSplitRole = (Root, Contract, Internals, Providers, Hosting);

  TUnitSplitRoleSuggestion = record
    /// <summary>Name der Unit nach dem Schema (bei der Gruppe, die den Namen behält, unverändert).</summary>
    UnitName: string;
    Role: TUnitSplitRole;
    /// <summary>Verbotene uses-Kanten dieser Gruppe nach den Importregeln der Rollen.</summary>
    Warnings: TArray<string>;
  end;

  TUnitSplitRoles = class
  public
    /// <summary>Rolle, Name und Warnungen je Gruppe von AProposal (gleiche Reihenfolge); AParts: Teile der
    /// Ausgangsunit (TDeclarationParts.Collect).</summary>
    class function Suggest(const AParts: TArray<TDeclarationPart>; const AProposal: TUnitSplitProposal)
      : TArray<TUnitSplitRoleSuggestion>; static;
    /// <summary>Darf eine Unit der Rolle AFrom eine Unit der Rolle ATo (eigenes Feature) in uses aufnehmen.
    /// </summary>
    class function Allowed(AFrom, ATo: TUnitSplitRole): Boolean; static;
    /// <summary>Name nach Ausgabeartefakt.Feature.Rolle.Sache zu AUnitName, der Sache und der Rolle.</summary>
    class function NameFor(const AUnitName, ASache: string; ARole: TUnitSplitRole): string; static;
    /// <summary>Abschnitt für den Bericht: Tabelle Gruppe, Rolle, Vorschlag und die Warnungen.</summary>
    class function Markdown(const AProposal: TUnitSplitProposal; const ASuggestions: TArray<TUnitSplitRoleSuggestion>)
      : string; static;
    /// <summary>Wie Markdown als JSON-Array (unit, role, proposal, warnings); der Aufrufer übernimmt es.</summary>
    class function JsonArray(const AProposal: TUnitSplitProposal; const ASuggestions: TArray<TUnitSplitRoleSuggestion>)
      : TJSONArray; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TRolesText = (Head, TableHead, Violation, NoWarnings);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TRolesText] of TAtlasText = (
    (De: 'Rollen nach dem Rollenkonzept:'; En: 'Roles according to the role concept:'),
    (De: '| Unit | Rolle | Vorschlag |'; En: '| Unit | Role | Proposal |'),
    (De: '%s (%s) nimmt %s (%s) in uses auf: Importregel der Rollen verletzt.';
    En: '%s (%s) uses %s (%s): import rule of the roles violated.'),
    (De: 'Keine verbotenen Importe zwischen den Rollen.'; En: 'No forbidden imports between the roles.'));

  cRoleNames: array[TUnitSplitRole] of string = ('', 'Contract', 'Internals', 'Providers', 'Hosting');
  cHostingAncestors: array[0..5] of string = ('TForm', 'TFrame', 'TCustomForm', 'TDataModule', 'TCustomFrame',
    'TCustomControl');

const
  /// <summary>Typen gehen bei der Wahl der Sache vor Konstanten und Routinen.</summary>
  cTypeBonus = 1000000;

function IsHostingAncestor(const AName: string): Boolean;
var
  mName: string;
begin
  for mName in cHostingAncestors do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function FindPart(const AParts: TArray<TDeclarationPart>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AParts) do
  begin
    if SameText(AParts[mIndex].Name, AName) and (AParts[mIndex].Kind <> TDeclarationPartKind.Routine) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Contract: nur Interfaces, Records, Enums und Konstanten im interface, mindestens ein Typ.</summary>
function IsContractGroup(const AParts: TArray<TDeclarationPart>; const AGroup: TUnitSplitGroup): Boolean;
var
  mName: string;
  mAt: Integer;
  mTypes: Integer;
begin
  mTypes := 0;
  for mName in AGroup.Members do
  begin
    mAt := FindPart(AParts, mName);
    if (mAt < 0) or not AParts[mAt].InInterface then
    begin
      Exit(False);
    end;
    if AParts[mAt].Kind = TDeclarationPartKind.Constant then
    begin
      Continue;
    end;
    if (AParts[mAt].Kind <> TDeclarationPartKind.TypeDecl) or
      not (AParts[mAt].Shape in [TDeclarationShape.InterfaceType, TDeclarationShape.RecordType,
      TDeclarationShape.EnumType]) then
    begin
      Exit(False);
    end;
    Inc(mTypes);
  end;
  Result := mTypes > 0;
end;

function HasHostingClass(const AParts: TArray<TDeclarationPart>; const AGroup: TUnitSplitGroup): Boolean;
var
  mName, mAncestor: string;
  mAt: Integer;
begin
  for mName in AGroup.Members do
  begin
    mAt := FindPart(AParts, mName);
    if mAt < 0 then
    begin
      Continue;
    end;
    for mAncestor in AParts[mAt].Ancestors do
    begin
      if IsHostingAncestor(mAncestor) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Namen der Interfaces in den Contract-Gruppen.</summary>
function ContractInterfaces(const AParts: TArray<TDeclarationPart>; const AProposal: TUnitSplitProposal;
  const ARoles: TArray<TUnitSplitRole>): TArray<string>;
var
  mGroup: Integer;
  mName: string;
  mAt: Integer;
begin
  Result := nil;
  for mGroup := 0 to High(AProposal.Groups) do
  begin
    if ARoles[mGroup] <> TUnitSplitRole.Contract then
    begin
      Continue;
    end;
    for mName in AProposal.Groups[mGroup].Members do
    begin
      mAt := FindPart(AParts, mName);
      if (mAt >= 0) and (AParts[mAt].Shape = TDeclarationShape.InterfaceType) then
      begin
        Result := Result + [mName];
      end;
    end;
  end;
end;

function ImplementsOneOf(const AParts: TArray<TDeclarationPart>; const AGroup: TUnitSplitGroup;
  const AInterfaces: TArray<string>): Boolean;
var
  mName, mAncestor, mInterface: string;
  mAt: Integer;
begin
  for mName in AGroup.Members do
  begin
    mAt := FindPart(AParts, mName);
    if (mAt < 0) or (AParts[mAt].Shape <> TDeclarationShape.ClassType) then
    begin
      Continue;
    end;
    for mAncestor in AParts[mAt].Ancestors do
    begin
      for mInterface in AInterfaces do
      begin
        if SameText(mAncestor, mInterface) then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Deklaration der Gruppe mit den meisten Zeilen, Typen vor Konstanten und Routinen, ohne Präfix T, I,
/// E vor einem Großbuchstaben.</summary>
function SacheOf(const AParts: TArray<TDeclarationPart>; const AGroup: TUnitSplitGroup): string;
var
  mName: string;
  mAt, mBest, mLines: Integer;
begin
  Result := '';
  mBest := -1;
  for mName in AGroup.Members do
  begin
    mAt := FindPart(AParts, mName);
    mLines := 0;
    if mAt >= 0 then
    begin
      mLines := AParts[mAt].CodeLines;
      if AParts[mAt].Kind = TDeclarationPartKind.TypeDecl then
      begin
        Inc(mLines, cTypeBonus);
      end;
    end;
    if (mLines > mBest) or (Result = '') then
    begin
      mBest := mLines;
      Result := mName;
    end;
  end;
  if (Length(Result) > 1) and CharInSet(Result[1], ['T', 'I', 'E']) and CharInSet(Result[2], ['A'..'Z']) then
  begin
    Delete(Result, 1, 1);
  end;
end;

function IsRoleSegment(const ASegment: string): Boolean;
var
  mRole: TUnitSplitRole;
begin
  for mRole := Succ(Low(TUnitSplitRole)) to High(TUnitSplitRole) do
  begin
    if SameText(ASegment, cRoleNames[mRole]) then
    begin
      Exit(True);
    end;
  end;
  Result := SameText(ASegment, 'Adapters') or SameText(ASegment, 'Composition');
end;

/// <summary>Feature-Teil des Namens: alles vor dem ersten Rollenbezeichner, sonst der ganze Name der Unit.
/// </summary>
function FeaturePrefix(const AUnitName: string): string;
var
  mParts: TArray<string>;
  mIndex, mEnd: Integer;
begin
  mParts := AUnitName.Split(['.']);
  mEnd := Length(mParts);
  for mIndex := 1 to High(mParts) do
  begin
    if IsRoleSegment(mParts[mIndex]) then
    begin
      mEnd := mIndex;
      Break;
    end;
  end;
  Result := string.Join('.', Copy(mParts, 0, mEnd));
end;

function GroupRole(const AParts: TArray<TDeclarationPart>; const AGroup: TUnitSplitGroup): TUnitSplitRole;
begin
  if AGroup.Shared then
  begin
    Exit(TUnitSplitRole.Internals);
  end;
  if IsContractGroup(AParts, AGroup) then
  begin
    Exit(TUnitSplitRole.Contract);
  end;
  if HasHostingClass(AParts, AGroup) then
  begin
    Exit(TUnitSplitRole.Hosting);
  end;
  Result := TUnitSplitRole.Root;
end;

/// <summary>Name der Rolle im Bericht; der Root hat im Unit-Namen keinen Teil und heißt hier "Root".</summary>
function RoleLabel(ARole: TUnitSplitRole): string;
begin
  Result := cRoleNames[ARole];
  if Result = '' then
  begin
    Result := 'Root';
  end;
end;

/// <summary>Verwendet die Gruppe AGroup eine Gruppe, die kein Contract ist?</summary>
function UsesNonContract(const AProposal: TUnitSplitProposal; const ARoles: TArray<TUnitSplitRole>;
  AGroup: Integer): Boolean;
var
  mUse: TUnitSplitUse;
begin
  for mUse in AProposal.Groups[AGroup].Uses_ do
  begin
    if ARoles[mUse.Target] <> TUnitSplitRole.Contract then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Stuft Contract-Gruppen zu Root zurück, die etwas anderes als Contracts verwenden. Jede Rückstufung kann
/// die nächste auslösen, deshalb bis sich nichts mehr ändert.</summary>
procedure DemoteContracts(const AProposal: TUnitSplitProposal; var ARoles: TArray<TUnitSplitRole>);
var
  mGroup: Integer;
  mChanged: Boolean;
begin
  repeat
    mChanged := False;
    for mGroup := 0 to High(ARoles) do
    begin
      if (ARoles[mGroup] = TUnitSplitRole.Contract) and UsesNonContract(AProposal, ARoles, mGroup) then
      begin
        ARoles[mGroup] := TUnitSplitRole.Root;
        mChanged := True;
      end;
    end;
  until not mChanged;
end;

function CollectWarnings(const AProposal: TUnitSplitProposal; const ARoles: TArray<TUnitSplitRole>;
  AGroup: Integer): TArray<string>;
var
  mUse: TUnitSplitUse;
begin
  Result := nil;
  for mUse in AProposal.Groups[AGroup].Uses_ do
  begin
    if not TUnitSplitRoles.Allowed(ARoles[AGroup], ARoles[mUse.Target]) then
    begin
      Result := Result + [cTexts[TRolesText.Violation].Fmt([AProposal.Groups[AGroup].UnitName,
        RoleLabel(ARoles[AGroup]), AProposal.Groups[mUse.Target].UnitName, RoleLabel(ARoles[mUse.Target])])];
    end;
  end;
end;

{ TUnitSplitRoles }

class function TUnitSplitRoles.Allowed(AFrom, ATo: TUnitSplitRole): Boolean;
begin
  case AFrom of
    TUnitSplitRole.Contract:
      Result := ATo = TUnitSplitRole.Contract;
    TUnitSplitRole.Internals:
      Result := ATo in [TUnitSplitRole.Contract, TUnitSplitRole.Internals];
    TUnitSplitRole.Hosting:
      Result := ATo in [TUnitSplitRole.Contract, TUnitSplitRole.Hosting];
  else
    Result := ATo in [TUnitSplitRole.Contract, TUnitSplitRole.Internals, TUnitSplitRole.Root];
  end;
end;

class function TUnitSplitRoles.NameFor(const AUnitName, ASache: string; ARole: TUnitSplitRole): string;
var
  mPrefix: string;
begin
  mPrefix := FeaturePrefix(AUnitName);
  Result := ASache;
  if ARole <> TUnitSplitRole.Root then
  begin
    Result := cRoleNames[ARole] + '.' + Result;
  end;
  if mPrefix <> '' then
  begin
    Result := mPrefix + '.' + Result;
  end;
end;

class function TUnitSplitRoles.Suggest(const AParts: TArray<TDeclarationPart>; const AProposal: TUnitSplitProposal)
  : TArray<TUnitSplitRoleSuggestion>;
var
  mRoles: TArray<TUnitSplitRole>;
  mInterfaces: TArray<string>;
  mGroup: Integer;
begin
  SetLength(mRoles, Length(AProposal.Groups));
  for mGroup := 0 to High(AProposal.Groups) do
  begin
    mRoles[mGroup] := GroupRole(AParts, AProposal.Groups[mGroup]);
  end;
  mInterfaces := ContractInterfaces(AParts, AProposal, mRoles);
  for mGroup := 0 to High(AProposal.Groups) do
  begin
    if (mRoles[mGroup] = TUnitSplitRole.Root) and ImplementsOneOf(AParts, AProposal.Groups[mGroup], mInterfaces) then
    begin
      mRoles[mGroup] := TUnitSplitRole.Providers;
    end;
  end;
  DemoteContracts(AProposal, mRoles);
  SetLength(Result, Length(AProposal.Groups));
  for mGroup := 0 to High(AProposal.Groups) do
  begin
    Result[mGroup].Role := mRoles[mGroup];
    Result[mGroup].Warnings := CollectWarnings(AProposal, mRoles, mGroup);
    if AProposal.Groups[mGroup].Keeps then
    begin
      Result[mGroup].UnitName := AProposal.Groups[mGroup].UnitName;
    end
    else
    begin
      Result[mGroup].UnitName := NameFor(AProposal.UnitName, SacheOf(AParts, AProposal.Groups[mGroup]),
        mRoles[mGroup]);
    end;
  end;
end;

class function TUnitSplitRoles.Markdown(const AProposal: TUnitSplitProposal;
  const ASuggestions: TArray<TUnitSplitRoleSuggestion>): string;
var
  mLines: TStringList;
  mIndex: Integer;
  mWarning: string;
  mAny: Boolean;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TRolesText.Head].Text);
    mLines.Add('');
    mLines.Add(cTexts[TRolesText.TableHead].Text);
    mLines.Add('| --- | --- | --- |');
    mAny := False;
    for mIndex := 0 to High(ASuggestions) do
    begin
      mLines.Add(Format('| %s | %s | %s |', [AProposal.Groups[mIndex].UnitName, RoleLabel(ASuggestions[mIndex].Role),
        ASuggestions[mIndex].UnitName]));
    end;
    mLines.Add('');
    for mIndex := 0 to High(ASuggestions) do
    begin
      for mWarning in ASuggestions[mIndex].Warnings do
      begin
        mLines.Add('- ' + mWarning);
        mAny := True;
      end;
    end;
    if not mAny then
    begin
      mLines.Add(cTexts[TRolesText.NoWarnings].Text);
    end;
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

class function TUnitSplitRoles.JsonArray(const AProposal: TUnitSplitProposal;
  const ASuggestions: TArray<TUnitSplitRoleSuggestion>): TJSONArray;
var
  mIndex: Integer;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to High(ASuggestions) do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('unit', AProposal.Groups[mIndex].UnitName);
    mItem.AddPair('role', RoleLabel(ASuggestions[mIndex].Role));
    mItem.AddPair('proposal', ASuggestions[mIndex].UnitName);
    mItem.AddPair('warnings', TJsonBuild.Strings(ASuggestions[mIndex].Warnings));
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.UnitSplit.Roles', cTexts);

end.
