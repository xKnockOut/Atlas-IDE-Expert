/// <summary>Lokale Variablen einer Routine im Syntaxbaum: innerste Routine um eine Zeile und deklarierter Typ einer
/// Variable.</summary>
/// <remarks>
/// Grundlage der Prüfregeln und Angebote, die nur lokale Objekte betreffen (fehlendes try…finally #42, „Freigabe
/// absichern“ #489). Gesucht wird ohne Namensauflösung: var-Abschnitt und Inline-Variablen der Routine, nicht die
/// ihrer verschachtelten Routinen und nicht ihre Parameter.</remarks>
unit Atlas.Common.Pascal.LocalVariables;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Suche nach Routine und lokaler Variable.</summary>
  TLocalVariables = class
  public
    /// <summary>Innerste Routine unter ANode, deren begin…end Zeile ALine umschließt; nil sonst.</summary>
    class function RoutineAt(ANode: TSyntaxNode; ALine: Integer): TSyntaxNode; static;
    /// <summary>Deklarierter Typ der lokalen Variable AName in ARoutine; es zählt die letzte Deklaration bis
    /// einschließlich Zeile ALine. False, wenn sie nicht lokal ist.</summary>
    class function TypeIn(ARoutine: TSyntaxNode; const AText, AName: string; ALine: Integer;
      out AType: string): Boolean; static;
    /// <summary>Deklarierter Typ der lokalen Variable AName der Routine um Zeile ALine, deklariert vor ALine
    /// (var-Abschnitt oder Inline-Variable); False, wenn sie dort nicht lokal ist, etwa ein Feld (#42).</summary>
    class function TypeOf(ATree: TSyntaxTree; const AText, AName: string; ALine: Integer;
      out AType: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Names;

function Covers(ANode: TSyntaxNode; ALine: Integer): Boolean;
begin
  Result := (ANode.StartPos.Line <= ALine) and (ANode.EndPos.Line >= ALine);
end;

/// <summary>Ist AChild eine Routine, deren begin…end Zeile ALine umschließt?</summary>
function IsRoutineAround(AChild: TSyntaxNode; ALine: Integer): Boolean;
var
  mBlock: TSyntaxNode;
begin
  if not Covers(AChild, ALine) or (AChild.Kind <> TSyntaxKind.RoutineDecl) then
  begin
    Exit(False);
  end;
  mBlock := AChild.FindChild(TSyntaxKind.Block);
  Result := (mBlock <> nil) and (mBlock.StartPos.Line < ALine) and (mBlock.EndPos.Line > ALine);
end;

/// <summary>Letzte passende Routine unter den Kindern von ANode; nil ohne.</summary>
function RoutineAmong(ANode: TSyntaxNode; ALine: Integer): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    if IsRoutineAround(ANode[mIndex], ALine) then
    begin
      Result := ANode[mIndex];
    end;
  end;
end;

/// <summary>Legt ANode als erledigt und darüber seine Kinder um Zeile ALine auf den Stapel.</summary>
procedure PushCovering(APending: TStack<TSyntaxPostOrderEntry>; ANode: TSyntaxNode; ALine: Integer);
var
  mIndex: Integer;
begin
  APending.Push(TSyntaxPostOrderEntry.Create(ANode, True));
  for mIndex := ANode.ChildCount - 1 downto 0 do
  begin
    if Covers(ANode[mIndex], ALine) then
    begin
      APending.Push(TSyntaxPostOrderEntry.Create(ANode[mIndex], False));
    end;
  end;
end;

class function TLocalVariables.RoutineAt(ANode: TSyntaxNode; ALine: Integer): TSyntaxNode;
var
  mPending: TStack<TSyntaxPostOrderEntry>;
  mEntry: TSyntaxPostOrderEntry;
begin
  // Eigener Stapel statt Rekursion. Die innerste Routine gewinnt: Ein Knoten wird erst geprüft,
  // wenn unter seinen Kindern keine passende Routine liegt; dann gilt die letzte passende unter ihnen.
  Result := nil;
  mPending := TStack<TSyntaxPostOrderEntry>.Create;
  try
    mPending.Push(TSyntaxPostOrderEntry.Create(ANode, False));
    while (Result = nil) and (mPending.Count > 0) do
    begin
      mEntry := mPending.Pop;
      if mEntry.Done then
      begin
        Result := RoutineAmong(mEntry.Node, ALine);
      end
      else
      begin
        PushCovering(mPending, mEntry.Node, ALine);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Typ hinter dem Doppelpunkt einer Deklaration "A, B: T = …;"; '' ohne.</summary>
function TypeOfDecl(const AText: string; ANode: TSyntaxNode): string;
var
  mSource: string;
  mColon, mStop: Integer;
begin
  mSource := Copy(AText, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
  mColon := Pos(':', mSource);
  if (mColon = 0) or (Copy(mSource, mColon, 2) = ':=') then
  begin
    Exit('');
  end;
  Result := Copy(mSource, mColon + 1, MaxInt);
  mStop := Pos(':=', Result);
  if mStop = 0 then
  begin
    mStop := Pos('=', Result);
  end;
  if mStop > 0 then
  begin
    Result := Copy(Result, 1, mStop - 1);
  end;
  Result := Trim(StringReplace(Result, ';', '', [rfReplaceAll]));
end;

/// <summary>Merkt den Typ, wenn ADecl AName deklariert.</summary>
procedure NoteDecl(ADecl: TSyntaxNode; const AText, AName: string; var AFound: string; var AAny: Boolean);
begin
  if TTextNames.InList(ADecl.Name, AName) then
  begin
    AFound := TypeOfDecl(AText, ADecl);
    AAny := True;
  end;
end;

procedure NoteSection(ASection: TSyntaxNode; const AText, AName: string; var AFound: string; var AAny: Boolean);
var
  mIndex: Integer;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    if ASection[mIndex].Kind = TSyntaxKind.VarDecl then
    begin
      NoteDecl(ASection[mIndex], AText, AName, AFound, AAny);
    end;
  end;
end;

class function TLocalVariables.TypeIn(ARoutine: TSyntaxNode; const AText, AName: string; ALine: Integer;
  out AType: string): Boolean;
var
  mRoot: TSyntaxNode;
  mText, mName, mFound: string;
  mLine: Integer;
  mAny: Boolean;
begin
  mRoot := ARoutine;
  mText := AText;
  mName := AName;
  mLine := ALine;
  mFound := '';
  mAny := False;
  // Walk statt Rekursion; die letzte Deklaration vor ALine gilt. Die Kinder stehen in
  // Quelltextreihenfolge, ein Knoten hinter ALine schließt also auch seine übrigen Geschwister aus.
  ARoutine.Walk(
    function(AChild: TSyntaxNode): Boolean
    begin
      Result := False;
      if AChild = mRoot then
      begin
        Result := True;
      end
      else if AChild.StartPos.Line > mLine then
      begin
        Result := False;
      end
      else if AChild.Kind = TSyntaxKind.VarSection then
      begin
        NoteSection(AChild, mText, mName, mFound, mAny);
      end
      else if AChild.Kind = TSyntaxKind.InlineVar then
      begin
        NoteDecl(AChild, mText, mName, mFound, mAny);
      end
      else
      begin
        // Verschachtelte Routinen haben eigene Variablen.
        Result := AChild.Kind <> TSyntaxKind.RoutineDecl;
      end;
    end);
  Result := mAny;
  if mAny then
  begin
    AType := mFound;
  end;
end;

class function TLocalVariables.TypeOf(ATree: TSyntaxTree; const AText, AName: string; ALine: Integer;
  out AType: string): Boolean;
var
  mRoutine: TSyntaxNode;
begin
  AType := '';
  Result := False;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mRoutine := RoutineAt(ATree.Root, ALine);
  if mRoutine <> nil then
  begin
    Result := TypeIn(mRoutine, AText, AName, ALine - 1, AType);
  end;
end;

end.
