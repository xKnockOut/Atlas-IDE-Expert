/// <summary>IAtlasRefactoringServiceAccess: gibt den Abläufen der Umbauten ihre Dienste.</summary>
/// <remarks>
/// IAtlasRefactoringServiceAccess über Atlas.IDE.Editor.Refactoring.Internals.Services, wo die Abläufe die Dienste
/// lesen; die Composition des Features erzeugt die Instanz. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Providers.Services;

interface

uses
  Atlas.IDE.Editor.Refactoring.Contract;

type
  /// <summary>Setzt die Dienste, die alle Abläufe der Umbauten gemeinsam lesen.</summary>
  TAtlasRefactoringServiceAccess = class(TInterfacedObject, IAtlasRefactoringServiceAccess)
  public
    /// <inheritdoc/>
    procedure Use(const AServices: TAtlasRefactoringServices);
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.Services;

{ TAtlasRefactoringServiceAccess }

procedure TAtlasRefactoringServiceAccess.Use(const AServices: TAtlasRefactoringServices);
begin
  TAtlasRefactoringHost.Use(AServices);
end;

end.
