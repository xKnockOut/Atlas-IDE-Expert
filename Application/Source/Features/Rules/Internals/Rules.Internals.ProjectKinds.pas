/// <summary>Name einer Projektart in den Optionen der Regeln.</summary>
/// <remarks>
/// Für unused-unit (DeadCode) und unused-public-member (PublicMembers), die in der Option projectKinds nach
/// Projektarten auswählen.
/// </remarks>
unit Rules.Internals.ProjectKinds;

interface

uses
  Atlas.Common.Projects.Contract.Group;

/// <summary>Schlüssel der Projektart in Einstellungen: "application", "package", "library" oder ''.</summary>
function ProjectKindKey(AKind: TGroupProjectKind): string;

implementation

function ProjectKindKey(AKind: TGroupProjectKind): string;
begin
  case AKind of
    TGroupProjectKind.Application:
      Result := 'application';
    TGroupProjectKind.Package:
      Result := 'package';
    TGroupProjectKind.Library_:
      Result := 'library';
  else
    Result := '';
  end;
end;

end.
