/// <summary>Bestimmt die umgebende Routine bzw. den Unit-Abschnitt eines Regeltreffers als Teil des Baseline-Schlüssels
/// (#97).</summary>
/// <remarks>
/// Umgebende Routine eines Regeltreffers (#97), Teil des Baseline-Schlüssels:
/// - In einer Routine mit Rumpf der voll qualifizierte Name aus dem Kopf,
///   z. B. "TFoo.Bar"; lokale Routinen hängen ihren Namen mit Punkt an
///   ("TFoo.Bar.Lokal"). Kopf, lokale Deklarationen und Rumpf gehören dazu.
/// - Außerhalb einer Routine der Unit-Abschnitt: "interface",
///   "implementation", "initialization", "finalization"; vor dem ersten
///   Abschnitt und im Hauptblock von Programmen, Bibliotheken und Packages
///   die Art der Datei ("unit", "program", "library", "package").
/// Forward- und external-Deklarationen haben keinen Rumpf und zählen nicht als
/// Routine. Zeilen beginnen bei 0 wie im LSP.</remarks>
unit Atlas.Common.Findings.Scopes;

interface

uses
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Liest die Routinen und Abschnitte einer Datei.</summary>
  TFindingScopeReader = record
  public
    /// <summary>Bereiche aus ATree; nil ergibt eine leere Menge.</summary>
    class function FromTree(ATree: TSyntaxTree): TFindingScopes; static;
    /// <summary>Parst AText und liest die Bereiche.</summary>
    class function FromText(const AText: string): TFindingScopes; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.TreeCache;

function HasBody(ANode: TSyntaxNode): Boolean;
begin
  Result := (ANode.FindChild(TSyntaxKind.Block) <> nil) or (ANode.FindChild(TSyntaxKind.AsmBlock) <> nil);
end;

function Scope(const AName: string; ANode: TSyntaxNode): TFindingScope;
begin
  Result.Name := AName;
  Result.FirstLine := ANode.StartPos.Line;
  Result.LastLine := ANode.EndPos.Line;
end;

function SectionName(AKind: TSyntaxKind): string;
begin
  case AKind of
    TSyntaxKind.InterfaceSection:
      Result := 'interface';
    TSyntaxKind.ImplementationSection:
      Result := 'implementation';
    TSyntaxKind.InitializationSection:
      Result := 'initialization';
    TSyntaxKind.FinalizationSection:
      Result := 'finalization';
    TSyntaxKind.UnitFile:
      Result := 'unit';
    TSyntaxKind.ProgramFile:
      Result := 'program';
    TSyntaxKind.LibraryFile:
      Result := 'library';
    TSyntaxKind.PackageFile:
      Result := 'package';
  else
    Result := '';
  end;
end;

/// <summary>Trägt ANode als Routine (Name mit AOuter) oder als Abschnitt der obersten Ebene ein; liefert den
/// Namen der Routine, die seine Kinder umschließt.</summary>
function AddScope(ANode: TSyntaxNode; const AOuter: string; var ARoutines, ASections: TArray<TFindingScope>):
  string;
begin
  Result := AOuter;
  if (ANode.Kind = TSyntaxKind.RoutineDecl) and (ANode.Name <> '') and HasBody(ANode) then
  begin
    if AOuter = '' then
    begin
      Result := ANode.Name;
    end
    else
    begin
      Result := AOuter + '.' + ANode.Name;
    end;
    ARoutines := ARoutines + [Scope(Result, ANode)];
  end
  else if (AOuter = '') and (SectionName(ANode.Kind) <> '') then
  begin
    ASections := ASections + [Scope(SectionName(ANode.Kind), ANode)];
  end;
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht): neben jedem Knoten liegt der Name der umschließenden Routine auf
// dem Stapel.
procedure Collect(ARoot: TSyntaxNode; var ARoutines, ASections: TArray<TFindingScope>);
var
  mPending: TStack<TSyntaxNode>;
  mPendingOuter: TStack<string>;
  mIndex: Integer;
  mChild: TSyntaxNode;
  mName: string;
begin
  mPending := TStack<TSyntaxNode>.Create;
  mPendingOuter := TStack<string>.Create;
  try
    for mIndex := ARoot.ChildCount - 1 downto 0 do
    begin
      mPending.Push(ARoot[mIndex]);
      mPendingOuter.Push('');
    end;
    while mPending.Count > 0 do
    begin
      mChild := mPending.Pop;
      mName := AddScope(mChild, mPendingOuter.Pop, ARoutines, ASections);
      // Routinen stehen nie in Anweisungen und Ausdrücken; dort nicht absteigen (#1094).
      if not (mChild.Kind in [TSyntaxKind.Block .. TSyntaxKind.IfExpr]) then
      begin
        for mIndex := mChild.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mChild[mIndex]);
          mPendingOuter.Push(mName);
        end;
      end;
    end;
  finally
    mPendingOuter.Free;
    mPending.Free;
  end;
end;

{ TFindingScopeReader }

class function TFindingScopeReader.FromTree(ATree: TSyntaxTree): TFindingScopes;
var
  mSection: string;
  mRoutines, mSections: TArray<TFindingScope>;
begin
  mRoutines := nil;
  mSections := nil;
  if (ATree <> nil) and (ATree.Root <> nil) then
  begin
    mSection := SectionName(ATree.Root.Kind);
    if mSection <> '' then
    begin
      mSections := [Scope(mSection, ATree.Root)];
    end;
    Collect(ATree.Root, mRoutines, mSections);
  end;
  Result := TFindingScopes.Make(mRoutines, mSections);
end;

class function TFindingScopeReader.FromText(const AText: string): TFindingScopes;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := FromTree(mTree);
  finally
    mTree.Free;
  end;
end;

end.
