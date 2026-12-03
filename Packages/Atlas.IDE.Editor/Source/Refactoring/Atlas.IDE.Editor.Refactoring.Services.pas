unit Atlas.IDE.Editor.Refactoring.Services;

// Dienste der Refactorings im Editor (#3093): Fenster, Projekte, Editor und Zeitgeber aus dem Hosting
// (Atlas.IDE.Editor.Refactoring.Contract) und die Dienste von Base (Code-Änderungen, Ergebnisfenster, Vorschau).
// Die Komposition setzt sie beim Start über TAtlasRefactoringHost.Use und leert sie beim Abmelden. Ohne gesetzte
// Dienste tun die Abläufe nichts. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Editor.Refactoring.Contract;

type
  /// <summary>Alles, was die Abläufe von außen brauchen. Felder ohne Wert: Dienst fehlt.</summary>
  TAtlasRefactoringServices = record
    CodeEdits: IAtlasCodeEdits;
    Dialogs: IAtlasRefactoringDialogs;
    Projects: IAtlasRefactoringProjects;
    Editor: IAtlasRefactoringEditor;
    NewTimer: TAtlasRefactoringTimerFactory;
    ShowResults: TAtlasRefactoringShowResults;
    Preview: TAtlasRefactoringPreview;
    /// <summary>Meldungsansicht zeigen (#3433).</summary>
    ShowMessages: TProc;
  end;

  /// <summary>Die eine Stelle, an der die Abläufe die Dienste lesen.</summary>
  TAtlasRefactoringHost = record
  private class var
    FServices: TAtlasRefactoringServices;
  public
    /// <summary>Dienste setzen (Komposition beim Start); Default beim Abmelden.</summary>
    class procedure Use(const AServices: TAtlasRefactoringServices); static;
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
