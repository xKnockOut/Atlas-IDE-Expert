/// <summary>Mehrfachauswahl und Umbauten in der Gliederung: Auswahl in einer Klasse halten, passende Umbauten
/// anbieten.</summary>
/// <remarks>
/// Mehrfachauswahl und Umbauten in der Gliederung (#2578) ohne VCL:
/// - Restrict hält eine Auswahl in einer Klasse: Nur Felder, Methoden und
///   Properties einer Klasse zählen; liegt eine gewählte Zeile in einer anderen
///   Klasse als die zuletzt geklickte (Anker), beginnt die Auswahl dort neu.
/// - Members beschreibt die Auswahl für die Umbauten (Name und Stelle des
///   Namens), ActionOf erkennt die Client-Befehle der Umbauten unter den
///   Code-Aktionen des Servers (atlas.moveMember nach oben bzw. unten,
///   atlas.extractInterface, atlas.extractSuperclass, atlas.safeDelete);
///   abgeschaltete Umbauten bietet der Server gar nicht an.
/// - SafeDeleteArguments ersetzt in den Argumenten von atlas.safeDelete die
///   Position durch die Liste aller gewählten Mitglieder (ein Durchgang).</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.MemberPlan;

interface

uses
  Atlas.Plugin.Outline.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Umbauten im Kontextmenü, in der Reihenfolge des Menüs.</summary>
  TAtlasOutlineRefactoring = (MoveUp, MoveDown, ExtractInterface, ExtractSuperclass, SafeDelete);
  {$SCOPEDENUMS OFF}

  /// <summary>Gewähltes Mitglied: Knoten, Name und Anfang des Namens (0-basiert).</summary>
  TAtlasOutlineMember = record
    Node: Integer;
    Name: string;
    Line: Integer;
    Character: Integer;
  end;

  TAtlasOutlineMembers = TArray<TAtlasOutlineMember>;

  /// <summary>Umbau, den der Server für die Auswahl anbietet: Client-Befehl und seine Argumente.</summary>
  TAtlasOutlineRefactorAction = record
    Refactoring: TAtlasOutlineRefactoring;
    Command: string;
    ArgumentsJson: string;
  end;

  TAtlasOutlineRefactorActions = TArray<TAtlasOutlineRefactorAction>;

  /// <summary>Umbauten, die der Server für die Mitglieder AMembers anbietet.</summary>
  TAtlasOutlineMemberActionsFunc = reference to function(const AMembers: TAtlasOutlineMembers):
    TAtlasOutlineRefactorActions;
  /// <summary>Umbau AAction für die Mitglieder AMembers starten.</summary>
  TAtlasOutlineRefactorProc = reference to procedure(const AAction: TAtlasOutlineRefactorAction;
    const AMembers: TAtlasOutlineMembers);

  TAtlasOutlineMemberPlan = class
  public const
    cMoveCommand = 'atlas.moveMember';
    cExtractInterfaceCommand = 'atlas.extractInterface';
    cExtractSuperclassCommand = 'atlas.extractSuperclass';
    cSafeDeleteCommand = 'atlas.safeDelete';
  public
    /// <summary>Typ des Mitglieds ANode (Feld, Methode oder Property einer Klasse); -1 sonst.</summary>
    class function OwnerOf(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer; static;
    /// <summary>Gewählte Knoten ASelected, beschränkt auf Mitglieder der Klasse des Ankers AAnchor (zuletzt
    /// geklickt); ist der Anker kein Mitglied, nur er selbst (oder nichts bei -1).</summary>
    class function Restrict(const ANodes: TAtlasOutlineNodes; AAnchor: Integer;
      const ASelected: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Steht ANode in ANodes?</summary>
    class function Contains(const ANodes: TArray<Integer>; ANode: Integer): Boolean; static;
    /// <summary>Mitglieder zu den Knoten ASelected; Knoten, die keine Mitglieder sind, fallen weg.</summary>
    class function Members(const ANodes: TAtlasOutlineNodes; const ASelected: TArray<Integer>): TAtlasOutlineMembers;
      static;
    /// <summary>Namen der Mitglieder (für die Vorauswahl der Dialoge).</summary>
    class function Names(const AMembers: TAtlasOutlineMembers): TArray<string>; static;
    /// <summary>Umbau zum Client-Befehl ACommand mit den Argumenten AArgumentsJson; False bei anderen Befehlen.
    /// </summary>
    class function ActionOf(const ACommand, AArgumentsJson: string; out AAction: TAtlasOutlineRefactorAction): Boolean;
      static;
    /// <summary>AActions in der Reihenfolge des Menüs, je Umbau einmal.</summary>
    class function Ordered(const AActions: TAtlasOutlineRefactorActions): TAtlasOutlineRefactorActions; static;
    /// <summary>Argumente von atlas.safeDelete ([uri, position]) mit allen Mitgliedern statt der Position;
    /// unverändert, wenn sie kein Array mit URI sind.</summary>
    class function SafeDeleteArguments(const AArgumentsJson: string; const AMembers: TAtlasOutlineMembers): string;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections;

const
  /// <summary>Art des Typs, dessen Mitglieder sich umbauen lassen.</summary>
  cClassDetail = 'class';
  cUp = 'up';
  cDown = 'down';

class function TAtlasOutlineMemberPlan.OwnerOf(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer;
var
  mParent: Integer;
begin
  Result := -1;
  if (ANode < 0) or (ANode > High(ANodes)) or ANodes[ANode].Hidden or not (ANodes[ANode].Category in
    [TAtlasOutlineCategory.Field, TAtlasOutlineCategory.Method, TAtlasOutlineCategory.PropertyDecl]) then
  begin
    Exit;
  end;
  mParent := ANodes[ANode].Parent;
  if (mParent >= 0) and (mParent <= High(ANodes)) and (ANodes[mParent].Category = TAtlasOutlineCategory.TypeDecl) and
    SameText(ANodes[mParent].Detail, cClassDetail) then
  begin
    Result := mParent;
  end;
end;

class function TAtlasOutlineMemberPlan.Restrict(const ANodes: TAtlasOutlineNodes; AAnchor: Integer;
  const ASelected: TArray<Integer>): TArray<Integer>;
var
  mOwner, mNode: Integer;
begin
  Result := nil;
  if AAnchor < 0 then
  begin
    Exit;
  end;
  mOwner := OwnerOf(ANodes, AAnchor);
  if mOwner < 0 then
  begin
    Result := [AAnchor];
    Exit;
  end;
  for mNode in ASelected do
  begin
    if OwnerOf(ANodes, mNode) = mOwner then
    begin
      Result := Result + [mNode];
    end;
  end;
  if Result = nil then
  begin
    Result := [AAnchor];
  end;
end;

class function TAtlasOutlineMemberPlan.Contains(const ANodes: TArray<Integer>; ANode: Integer): Boolean;
var
  mNode: Integer;
begin
  for mNode in ANodes do
  begin
    if mNode = ANode then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasOutlineMemberPlan.Members(const ANodes: TAtlasOutlineNodes;
  const ASelected: TArray<Integer>): TAtlasOutlineMembers;
var
  mNode: Integer;
  mMember: TAtlasOutlineMember;
begin
  Result := nil;
  for mNode in ASelected do
  begin
    if OwnerOf(ANodes, mNode) < 0 then
    begin
      Continue;
    end;
    mMember.Node := mNode;
    mMember.Name := ANodes[mNode].Name;
    mMember.Line := ANodes[mNode].NameLine;
    mMember.Character := ANodes[mNode].NameCharacter;
    Result := Result + [mMember];
  end;
end;

class function TAtlasOutlineMemberPlan.Names(const AMembers: TAtlasOutlineMembers): TArray<string>;
var
  mMember: TAtlasOutlineMember;
begin
  Result := nil;
  for mMember in AMembers do
  begin
    Result := Result + [mMember.Name];
  end;
end;

/// <summary>Drittes Argument (Richtung) von atlas.moveMember; '' ohne.</summary>
function DirectionOf(const AArgumentsJson: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    if (mValue is TJSONArray) and (TJSONArray(mValue).Count > 2) and (TJSONArray(mValue).Items[2] is TJSONString) then
    begin
      Result := TJSONArray(mValue).Items[2].Value;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasOutlineMemberPlan.ActionOf(const ACommand, AArgumentsJson: string;
  out AAction: TAtlasOutlineRefactorAction): Boolean;
var
  mDirection: string;
begin
  AAction := Default(TAtlasOutlineRefactorAction);
  AAction.Command := ACommand;
  AAction.ArgumentsJson := AArgumentsJson;
  Result := True;
  if SameText(ACommand, cMoveCommand) then
  begin
    mDirection := DirectionOf(AArgumentsJson);
    if SameText(mDirection, cDown) then
    begin
      AAction.Refactoring := TAtlasOutlineRefactoring.MoveDown;
    end
    else
    begin
      AAction.Refactoring := TAtlasOutlineRefactoring.MoveUp;
      Result := SameText(mDirection, cUp);
    end;
  end
  else if SameText(ACommand, cExtractInterfaceCommand) then
  begin
    AAction.Refactoring := TAtlasOutlineRefactoring.ExtractInterface;
  end
  else if SameText(ACommand, cExtractSuperclassCommand) then
  begin
    AAction.Refactoring := TAtlasOutlineRefactoring.ExtractSuperclass;
  end
  else if SameText(ACommand, cSafeDeleteCommand) then
  begin
    AAction.Refactoring := TAtlasOutlineRefactoring.SafeDelete;
  end
  else
  begin
    Result := False;
  end;
end;

class function TAtlasOutlineMemberPlan.Ordered(
  const AActions: TAtlasOutlineRefactorActions): TAtlasOutlineRefactorActions;
var
  mKind: TAtlasOutlineRefactoring;
  mAction: TAtlasOutlineRefactorAction;
begin
  Result := nil;
  for mKind := Low(TAtlasOutlineRefactoring) to High(TAtlasOutlineRefactoring) do
  begin
    for mAction in AActions do
    begin
      if mAction.Refactoring = mKind then
      begin
        Result := Result + [mAction];
        Break;
      end;
    end;
  end;
end;

/// <summary>{"line", "character"} der Stelle AMember; der Aufrufer übernimmt das Objekt.</summary>
function PositionJson(const AMember: TAtlasOutlineMember): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('line', TJSONNumber.Create(AMember.Line));
  Result.AddPair('character', TJSONNumber.Create(AMember.Character));
end;

class function TAtlasOutlineMemberPlan.SafeDeleteArguments(const AArgumentsJson: string;
  const AMembers: TAtlasOutlineMembers): string;
var
  mValue: TJSONValue;
  mList, mPositions: TJSONArray;
  mMember: TAtlasOutlineMember;
begin
  Result := AArgumentsJson;
  mValue := TJSONObject.ParseJSONValue(AArgumentsJson);
  try
    if not (mValue is TJSONArray) or (TJSONArray(mValue).Count = 0) or (AMembers = nil) then
    begin
      Exit;
    end;
    mList := TJSONArray.Create;
    try
      mList.AddElement(TJSONArray(mValue).Items[0].Clone as TJSONValue);
      mPositions := TJSONArray.Create;
      mList.AddElement(mPositions);
      for mMember in AMembers do
      begin
        mPositions.AddElement(PositionJson(mMember));
      end;
      Result := mList.ToJSON;
    finally
      mList.Free;
    end;
  finally
    mValue.Free;
  end;
end;

end.
