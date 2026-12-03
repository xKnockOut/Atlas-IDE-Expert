unit Editing.TemplateContext;

// Ort der Schreibmarke für die Code-Vorlagen der IDE (#2656): Unit, Klasse und Methode laut Syntaxbaum und in einer
// DUnitX-Testunit die Klasse unter Test. Im Rumpf einer Methode zählt die äußerste Routine (lokale Prozeduren
// gehören zu ihr), sonst die innerste Typdeklaration und die Routine, auf deren Kopf die Marke steht. Die Klasse
// unter Test leitet sich aus dem Namen der Testklasse ab: TKundeTests und TKundeTest prüfen TKunde.

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  TTemplateContext = record
    UnitName: string;
    /// <summary>Klasse der Methode bzw. innerste Typdeklaration; '' außerhalb.</summary>
    ClassName: string;
    /// <summary>Name der Methode ohne Klasse; '' außerhalb einer Routine.</summary>
    MethodName: string;
    /// <summary>Klasse unter Test in einer Testunit; '' sonst.</summary>
    TestedClass: string;
  end;

  TTemplateContexts = class
  public
    /// <summary>Ort an AOffset in ATree; ohne Unit-Namen im Baum der Dateiname ohne Endung.</summary>
    class function At(ATree: TSyntaxTree; const AFileName: string; AOffset: Integer): TTemplateContext; static;
    /// <summary>Klasse unter Test zur Testklasse AFixture: ohne die Endung Tests bzw. Test (TOuter.TKundeTests →
    /// TKunde); '' ohne Endung oder wenn nichts übrig bliebe.</summary>
    class function TestedClassOf(const AFixture: string): string; static;
    /// <summary>Bindet die Unit DUnitX.TestFramework (bzw. TestFramework von DUnit) ein?</summary>
    class function IsTestUnit(ATree: TSyntaxTree): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.RoutineFlow;

const
  cTestSuffixes: array[0..1] of string = ('Tests', 'Test');
  cTestFrameworks: array[0..1] of string = ('DUnitX.TestFramework', 'TestFramework');

/// <summary>Teil hinter dem letzten Punkt.</summary>
function LastPart(const AName: string): string;
var
  mDot: Integer;
begin
  mDot := LastDelimiter('.', AName);
  Result := Copy(AName, mDot + 1, MaxInt);
end;

/// <summary>Teil vor dem letzten Punkt; '' ohne Punkt.</summary>
function OwnerPart(const AName: string): string;
var
  mDot: Integer;
begin
  mDot := LastDelimiter('.', AName);
  Result := '';
  if mDot > 0 then
  begin
    Result := Copy(AName, 1, mDot - 1);
  end;
end;

{ TTemplateContexts }

class function TTemplateContexts.TestedClassOf(const AFixture: string): string;
var
  mName, mSuffix: string;
begin
  Result := '';
  mName := LastPart(AFixture);
  for mSuffix in cTestSuffixes do
  begin
    if EndsText(mSuffix, mName) and (Length(mName) > Length(mSuffix) + 1) then
    begin
      Exit(Copy(mName, 1, Length(mName) - Length(mSuffix)));
    end;
  end;
end;

class function TTemplateContexts.IsTestUnit(ATree: TSyntaxTree): Boolean;
var
  mNode: TSyntaxNode;
  mFramework: string;
begin
  Result := False;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if mNode.Kind = TSyntaxKind.UsedUnit then
    begin
      for mFramework in cTestFrameworks do
      begin
        if SameText(mNode.Name, mFramework) then
        begin
          Exit(True);
        end;
      end;
    end;
  end;
end;

class function TTemplateContexts.At(ATree: TSyntaxTree; const AFileName: string;
  AOffset: Integer): TTemplateContext;
var
  mRoutine, mDeepest, mNode: TSyntaxNode;
begin
  Result := Default(TTemplateContext);
  Result.UnitName := ChangeFileExt(ExtractFileName(AFileName), '');
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  if ATree.Root.Name <> '' then
  begin
    Result.UnitName := ATree.Root.Name;
  end;
  mRoutine := TRoutineFlow.MethodAt(ATree, AOffset);
  if mRoutine <> nil then
  begin
    // Lokale Prozeduren gehören zu ihrer Methode.
    mNode := TSyntaxNodes.Enclosing(mRoutine, [TSyntaxKind.RoutineDecl]);
    while mNode <> nil do
    begin
      mRoutine := mNode;
      mNode := TSyntaxNodes.Enclosing(mRoutine, [TSyntaxKind.RoutineDecl]);
    end;
    Result.MethodName := LastPart(mRoutine.Name);
    Result.ClassName := OwnerPart(mRoutine.Name);
  end
  else
  begin
    mDeepest := TSyntaxNodes.DeepestAt(ATree.Root, AOffset);
    mNode := TSyntaxNodes.Nearest(mDeepest, [TSyntaxKind.RoutineDecl, TSyntaxKind.RoutineHeader]);
    if mNode <> nil then
    begin
      Result.MethodName := LastPart(mNode.Name);
      Result.ClassName := OwnerPart(mNode.Name);
    end;
    if (Result.ClassName = '') and (mDeepest <> nil) then
    begin
      Result.ClassName := mDeepest.EnclosingTypeName;
    end;
  end;
  if (Result.ClassName <> '') and IsTestUnit(ATree) then
  begin
    Result.TestedClass := TestedClassOf(Result.ClassName);
  end;
end;

end.
