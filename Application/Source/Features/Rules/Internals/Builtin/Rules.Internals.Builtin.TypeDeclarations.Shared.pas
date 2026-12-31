/// <summary>Gemeinsame Teile der Regeln zu Typdeklarationen.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.TypeDeclarations (#3096).
/// </remarks>
unit Rules.Internals.Builtin.TypeDeclarations.Shared;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

const
  // Knoten, unter denen Klassendeklarationen stehen können (Anweisungen bleiben außen vor).
  cDeclarationKinds = [TSyntaxKind.UnitFile, TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile,
    TSyntaxKind.PackageFile, TSyntaxKind.InterfaceSection, TSyntaxKind.ImplementationSection,
    TSyntaxKind.TypeSection, TSyntaxKind.TypeDecl, TSyntaxKind.ClassType, TSyntaxKind.Visibility];
  // Aufrufkonventionen, die ein implements-Getter nicht haben darf (E2262).
  cForeignConventions: array[0..4] of string = ('cdecl', 'stdcall', 'pascal', 'safecall', 'winapi');

/// <summary>Name des Typs ANode innerhalb von AOwner (TAussen.TInnen); bei anderen Knoten AOwner.</summary>
function NestedTypeName(const AOwner: string; ANode: TSyntaxNode): string;

implementation

uses
  System.SysUtils;

/// <summary>Name des Typs ANode innerhalb von AOwner (TAussen.TInnen); bei anderen Knoten AOwner.</summary>
function NestedTypeName(const AOwner: string; ANode: TSyntaxNode): string;
begin
  Result := AOwner;
  if ANode.Kind <> TSyntaxKind.TypeDecl then
  begin
    Exit;
  end;
  if AOwner = '' then
  begin
    Result := ANode.Name;
  end
  else
  begin
    Result := AOwner + '.' + ANode.Name;
  end;
end;

end.
