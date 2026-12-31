/// <summary>Dienste der Refactorings im Editor: Fenster, Projekte, Editor, Zeitgeber und die Dienste von
/// Base.</summary>
/// <remarks>
/// Die Composition setzt sie beim Start über IAtlasRefactoringServiceAccess und leert sie beim Abmelden (#3093). Ohne
/// gesetzte Dienste tun die Abläufe nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.Services;

interface

uses
  Atlas.IDE.Editor.Refactoring.Contract;

type
  /// <summary>Die eine Stelle, an der die Abläufe die Dienste lesen.</summary>
  TAtlasRefactoringHost = record
  private class var
    FServices: TAtlasRefactoringServices;
  public
    /// <summary>Dienste setzen (Komposition beim Start); Default beim Abmelden.</summary>
    class procedure Use(const AServices: TAtlasRefactoringServices); static;
    /// <summary>Gesetzte Dienste; leer vor dem Start und nach dem Abmelden.</summary>
    class function Services: TAtlasRefactoringServices; static;
  end;

implementation

{ TAtlasRefactoringHost }

class procedure TAtlasRefactoringHost.Use(const AServices: TAtlasRefactoringServices);
begin
  FServices := AServices;
end;

class function TAtlasRefactoringHost.Services: TAtlasRefactoringServices;
begin
  Result := FServices;
end;

end.
